/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 ZEDEDA, Inc.
 */

#include "evereleasefetcher.h"
#include "config.h"
#include "curlfetcher.h"

#include <QDebug>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QMap>
#include <QPair>
#include <QRegularExpression>
#include <QUrl>
#include <algorithm>
#include <limits>

// ── Constructor ───────────────────────────────────────────────────────────────

EveReleaseFetcher::EveReleaseFetcher(QObject *parent)
    : QObject(parent)
{
    _statusMessage = tr("No releases loaded");
}

// ── Private helpers ───────────────────────────────────────────────────────────

void EveReleaseFetcher::setLoading(bool v)
{
    if (_loading == v) return;
    _loading = v;
    emit loadingChanged();
}

void EveReleaseFetcher::setFetchFailed(bool v)
{
    if (_fetchFailed == v) return;
    _fetchFailed = v;
    emit fetchFailedChanged();
}

void EveReleaseFetcher::setStatusMessage(const QString &msg)
{
    if (_statusMessage == msg) return;
    _statusMessage = msg;
    emit statusMessageChanged();
}

// ── showNonLts property ───────────────────────────────────────────────────────

void EveReleaseFetcher::setShowNonLts(bool v)
{
    if (_showNonLts == v) return;
    _showNonLts = v;
    emit showNonLtsChanged();
    // Re-emit releasesReady so the QML version combo model is refreshed
    if (!_releases.isEmpty())
        emit releasesReady();
}

// ── Network fetch ─────────────────────────────────────────────────────────────

void EveReleaseFetcher::fetchReleases()
{
    if (_loading) return;     // Don't overlap fetches

    setLoading(true);
    setFetchFailed(false);
    setStatusMessage(tr("Loading releases…"));

    auto *fetcher = new CurlFetcher(this);
    connect(fetcher, &CurlFetcher::finished, this, &EveReleaseFetcher::onFetchFinished);
    connect(fetcher, &CurlFetcher::error,    this, &EveReleaseFetcher::onFetchError);
    fetcher->fetch(QUrl(QStringLiteral(OSLIST_URL)));
}

void EveReleaseFetcher::onFetchFinished(const QByteArray &data,
                                        const QUrl & /*url*/,
                                        const QUrl & /*effectiveUrl*/)
{
    setLoading(false);

    if (!parseReleases(data)) {
        setFetchFailed(true);
        setStatusMessage(tr("No EVE OS releases found"));
        emit fetchFailed(tr("The EVE-OS release list could not be read"));
        return;
    }

    if (_releases.isEmpty()) {
        setFetchFailed(true);
        setStatusMessage(tr("No EVE OS releases found"));
        emit fetchFailed(tr("The EVE-OS release list has no installer images"));
    } else {
        setFetchFailed(false);
        setStatusMessage(tr("Ready — %1 releases available").arg(_releases.size()));
        emit releasesReady();
    }
}

void EveReleaseFetcher::onFetchError(const QString &errorMessage, const QUrl & /*url*/)
{
    setLoading(false);
    setFetchFailed(true);
    setStatusMessage(tr("Error: %1").arg(errorMessage));
    qWarning() << "EveReleaseFetcher: fetch error:" << errorMessage;
    emit fetchFailed(errorMessage);
}

// ── Decompressed size of compressed images ───────────────────────────────────

// A zstd frame header is at most 18 bytes (4 magic + 1 descriptor + 1 window
// + 4 dictionary id + 8 content size); ask for a little more than that.
static const qint64 ZSTD_HEADER_PROBE_BYTES = 64;

qint64 EveReleaseFetcher::zstdFrameContentSize(const QByteArray &head)
{
    // Layout per RFC 8878, section 3.1.1.1 (all integers little-endian):
    //   Magic_Number (4) | Frame_Header_Descriptor (1) | [Window_Descriptor (1)]
    //   | [Dictionary_ID (0/1/2/4)] | [Frame_Content_Size (0/1/2/4/8)]
    const auto *b = reinterpret_cast<const unsigned char *>(head.constData());
    const qsizetype n = head.size();
    if (n < 6 || b[0] != 0x28 || b[1] != 0xB5 || b[2] != 0x2F || b[3] != 0xFD)
        return 0;

    const unsigned descriptor   = b[4];
    const unsigned fcsFlag      = descriptor >> 6;
    const bool     singleSegment = (descriptor >> 5) & 1;
    const unsigned dictFlag     = descriptor & 3;
    if (descriptor & 0x08)      // reserved bit must be zero
        return 0;

    static const int dictBytes[4] = {0, 1, 2, 4};
    static const int fcsBytesTab[4] = {0, 2, 4, 8};
    int fcsBytes = fcsBytesTab[fcsFlag];
    if (fcsFlag == 0 && singleSegment)
        fcsBytes = 1;
    if (fcsBytes == 0)          // frame does not state its content size
        return 0;

    qsizetype pos = 5;
    if (!singleSegment)
        pos += 1;               // Window_Descriptor
    pos += dictBytes[dictFlag];
    if (n < pos + fcsBytes)
        return 0;

    quint64 value = 0;
    for (int i = fcsBytes - 1; i >= 0; --i)
        value = (value << 8) | b[pos + i];
    if (fcsBytes == 2)
        value += 256;           // the 2-byte form is stored with an offset
    if (value > quint64(std::numeric_limits<qint64>::max()))
        return 0;
    return qint64(value);
}

void EveReleaseFetcher::probeImageSize(const QString &url)
{
    if (url.isEmpty() || !url.endsWith(QLatin1String(".zst"), Qt::CaseInsensitive))
        return;
    if (_imageSizes.contains(url))
        return;                 // already known
    const QUrl requestUrl(url);
    if (_pendingProbes.contains(requestUrl))
        return;                 // already on its way

    const bool wasIdle = _pendingProbes.isEmpty();
    _pendingProbes.insert(requestUrl, url);
    if (wasIdle)
        emit probingImageSizeChanged();

    auto *fetcher = new CurlFetcher(this);
    fetcher->setFirstBytesOnly(ZSTD_HEADER_PROBE_BYTES);
    connect(fetcher, &CurlFetcher::finished, this, &EveReleaseFetcher::onProbeFinished);
    connect(fetcher, &CurlFetcher::error,    this, &EveReleaseFetcher::onProbeError);
    fetcher->fetch(requestUrl);
}

qint64 EveReleaseFetcher::imageSize(const QString &url) const
{
    return _imageSizes.value(url, 0);
}

void EveReleaseFetcher::onProbeFinished(const QByteArray &data,
                                        const QUrl &url,
                                        const QUrl & /*effectiveUrl*/)
{
    const qint64 size = zstdFrameContentSize(data);
    if (size <= 0)
        qWarning() << "EveReleaseFetcher: no content size in the zstd header of" << url.toString();
    finishProbe(url, size);
}

void EveReleaseFetcher::onProbeError(const QString &errorMessage, const QUrl &url)
{
    qWarning() << "EveReleaseFetcher: could not read the image size of" << url.toString()
               << "-" << errorMessage;
    finishProbe(url, 0);
}

void EveReleaseFetcher::finishProbe(const QUrl &url, qint64 size)
{
    const QString assetUrl = _pendingProbes.take(url);
    if (!assetUrl.isEmpty() && size > 0) {
        _imageSizes.insert(assetUrl, size);
        emit imageSizeKnown(assetUrl, size);
    }
    if (_pendingProbes.isEmpty())
        emit probingImageSizeChanged();
}

// ── JSON parsing ──────────────────────────────────────────────────────────────

namespace {

// One image entry ("url" present) of the release list, with the release it
// belongs to.
struct ListImage {
    QString     version;
    QJsonObject entry;
};

// The release (tag) an image belongs to. Release images are published on
// GitHub as .../releases/download/<tag>/<file>, so the tag comes from the URL.
// Otherwise fall back to the name of the top-level entry ("EVE-OS <version>").
QString releaseVersion(const QString &url, const QString &topLevelName)
{
    const QStringList segs = QUrl(url).path().split(QLatin1Char('/'), Qt::SkipEmptyParts);
    const qsizetype dl = segs.lastIndexOf(QStringLiteral("download"));
    if (dl >= 0 && dl + 2 < segs.size())
        return segs[dl + 1];

    QString name = topLevelName.trimmed();
    static const QRegularExpression prefixRe(QStringLiteral("^EVE(-OS)?\\s+"),
                                             QRegularExpression::CaseInsensitiveOption);
    name.remove(prefixRe);
    return name.section(QLatin1Char(' '), 0, 0);
}

// Collect the image entries below `list`. Entries with "subitems" are groups
// (a release, or a platform family such as NVIDIA Jetson) and are walked.
void collectImages(const QJsonArray &list, const QString &topLevelName, QList<ListImage> &out)
{
    for (const QJsonValue &v : list) {
        const QJsonObject o = v.toObject();
        const QString name = topLevelName.isEmpty() ? o[QLatin1String("name")].toString() : topLevelName;
        if (o.contains(QLatin1String("subitems"))) {
            collectImages(o[QLatin1String("subitems")].toArray(), name, out);
            continue;
        }
        const QString url = o[QLatin1String("url")].toString();
        if (url.isEmpty())
            continue;
        const QString version = releaseVersion(url, name);
        if (version.isEmpty()) {
            qWarning() << "EveReleaseFetcher: no release version for" << url;
            continue;
        }
        out.append({version, o});
    }
}

// Split "{arch}.{hv}.{platform}.installer..." into its parts. Older EVE
// releases (≤12.x) name the image just "{arch}.installer.img".
bool parseAssetName(const QString &fileName, QString &arch, QString &hypervisor, QString &platform)
{
    const qsizetype pos = fileName.indexOf(QLatin1String(".installer"));
    if (pos <= 0)
        return false;
    const QStringList parts = fileName.left(pos).split(QLatin1Char('.'));
    arch       = parts[0];
    hypervisor = parts.size() >= 2 ? parts[1] : QStringLiteral("kvm");
    platform   = parts.size() >= 3 ? parts.mid(2).join(QLatin1Char('.')) : QStringLiteral("generic");
    return !arch.isEmpty();
}

qint64 jsonSize(const QJsonObject &o, const char *key)
{
    return o[QLatin1String(key)].toVariant().toLongLong();
}

} // namespace

bool EveReleaseFetcher::parseReleases(const QByteArray &json)
{
    _releases.clear();

    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(json, &err);
    if (err.error != QJsonParseError::NoError) {
        qWarning() << "EveReleaseFetcher: JSON parse error:" << err.errorString();
        return false;
    }
    if (!doc.isObject() || !doc.object()[QLatin1String("os_list")].isArray()) {
        qWarning() << "EveReleaseFetcher: expected an object with an \"os_list\" array";
        return false;
    }

    QList<ListImage> images;
    collectImages(doc.object()[QLatin1String("os_list")].toArray(), QString(), images);

    static const QRegularExpression ltsTagRe(
        QStringLiteral("^v?(\\d+)\\.(\\d+)\\.(\\d+)-lts$"),
        QRegularExpression::CaseInsensitiveOption);

    for (const ListImage &img : std::as_const(images)) {
        const QJsonObject &o = img.entry;
        const QString url = o[QLatin1String("url")].toString();
        const QString fileName = QUrl(url).fileName();

        AssetInfo asset;
        if (!parseAssetName(fileName, asset.arch, asset.hypervisor, asset.platform)) {
            qWarning() << "EveReleaseFetcher: unexpected image name" << fileName;
            continue;
        }
        const QString lower = fileName.toLower();
        asset.downloadUrl = url;
        asset.size        = jsonSize(o, "image_download_size");
        asset.imageSize   = jsonSize(o, "extract_size");
        asset.sha256      = o[QLatin1String("extract_sha256")].toString().trimmed().toLower().toLatin1();
        asset.isIso       = lower.endsWith(QLatin1String(".iso"));
        // .zst/.gz/.xz are compressed streams, and so is the legacy gzip'd
        // .installer.img: the download size is not the size on the drive.
        asset.isCompressed = lower.endsWith(QLatin1String(".zst")) || lower.endsWith(QLatin1String(".gz"))
                          || lower.endsWith(QLatin1String(".xz"))  || lower.endsWith(QLatin1String(".installer.img"));
        if (!asset.isCompressed && asset.imageSize <= 0)
            asset.imageSize = asset.size;
        if (asset.isIso)
            asset.sha256.clear();   // an ISO gets the configuration written into it

        // Find or create the release
        ReleaseInfo *rel = nullptr;
        for (ReleaseInfo &r : _releases)
            if (r.version == img.version) { rel = &r; break; }
        if (!rel) {
            ReleaseInfo r;
            r.version = img.version;
            const QRegularExpressionMatch m = ltsTagRe.match(r.version);
            r.isLts = m.hasMatch();
            if (r.isLts) {
                r.verMajor = m.captured(1).toInt();
                r.verMinor = m.captured(2).toInt();
                r.verPatch = m.captured(3).toInt();
            }
            _releases.append(r);
            rel = &_releases.last();
        }
        const QDateTime date = QDateTime::fromString(o[QLatin1String("release_date")].toString(), Qt::ISODate);
        if (date.isValid() && (!rel->publishedAt.isValid() || date > rel->publishedAt))
            rel->publishedAt = date;

        // Optional companion files of the same image: the installer ISO and
        // the network boot archive (installer-net.tar)
        const QString isoUrl = o[QLatin1String("iso_url")].toString();
        if (!isoUrl.isEmpty()) {
            AssetInfo iso = asset;
            iso.downloadUrl = isoUrl;
            iso.size = iso.imageSize = jsonSize(o, "iso_size");
            iso.sha256.clear();
            iso.isIso = true;
            iso.isCompressed = false;
            rel->isoAssets.append(iso);
        } else if (asset.isIso) {
            rel->isoAssets.append(asset);
        }
        const QString netTarUrl = o[QLatin1String("net_tar_url")].toString();
        if (!netTarUrl.isEmpty()) {
            AssetInfo tar = asset;
            tar.downloadUrl = netTarUrl;
            tar.size = tar.imageSize = jsonSize(o, "net_tar_size");
            tar.sha256.clear();
            tar.isIso = false;
            tar.isCompressed = false;
            rel->netTarAssets.append(tar);
        }

        // One image per arch/hv/platform. Should the list carry several,
        // prefer .raw.zst (smallest download) > .raw / legacy .img > .iso.
        auto priority = [](const AssetInfo &a) {
            return a.isIso ? 3 : a.downloadUrl.endsWith(QLatin1String(".zst")) ? 1 : 2;
        };
        bool merged = false;
        for (AssetInfo &existing : rel->assets) {
            if (existing.arch == asset.arch && existing.hypervisor == asset.hypervisor
                && existing.platform == asset.platform) {
                if (priority(asset) < priority(existing))
                    existing = asset;
                merged = true;
                break;
            }
        }
        if (!merged)
            rel->assets.append(asset);

        // The image size is known from the list: no need to read it from the file
        if (asset.isCompressed && asset.imageSize > 0)
            _imageSizes.insert(asset.downloadUrl, asset.imageSize);
    }

    // Newest first; the list's own order breaks ties
    std::stable_sort(_releases.begin(), _releases.end(),
                     [](const ReleaseInfo &a, const ReleaseInfo &b) {
                         return a.publishedAt > b.publishedAt;
                     });

    qDebug() << "EveReleaseFetcher:" << images.size() << "images in" << _releases.size() << "releases";
    return true;
}

// ── Property accessors ────────────────────────────────────────────────────────

QStringList EveReleaseFetcher::versions() const
{
    // Check whether any LTS releases exist at all
    bool anyLts = false;
    for (const ReleaseInfo &r : _releases) {
        if (r.isLts) { anyLts = true; break; }
    }

    // LTS filter active: show the newest patch release of every LTS line (X.Y).
    //
    // "Newest" is decided by the patch number, not the publication date, so a
    // back-ported patch on an older line cannot shadow anything.
    //
    // The newest patch is tracked per architecture: if the newest patch of a
    // line was published without (say) arm64 assets, the newest older patch
    // that does have them is listed as well, so no architecture loses access
    // to a line. In the normal case every architecture agrees and the line
    // contributes exactly one entry.
    if (!_showNonLts && anyLts) {
        struct Pick { int patch = -1; QString version; };
        // (major, minor) -> arch -> newest patch offering that arch
        QMap<QPair<int, int>, QHash<QString, Pick>> lines;
        for (const ReleaseInfo &r : _releases) {
            if (!r.isLts) continue;
            QHash<QString, Pick> &byArch = lines[qMakePair(r.verMajor, r.verMinor)];
            for (const AssetInfo &a : r.assets) {
                Pick &p = byArch[a.arch];
                if (r.verPatch > p.patch) {
                    p.patch = r.verPatch;
                    p.version = r.version;
                }
            }
        }

        // Newest line first; within a line, newest patch first.
        QStringList result;
        for (auto line = lines.constEnd(); line != lines.constBegin(); ) {
            --line;
            QMap<int, QString> byPatch;   // patch -> version (de-duplicates arches)
            for (const Pick &p : line.value())
                byPatch.insert(p.patch, p.version);
            for (auto v = byPatch.constEnd(); v != byPatch.constBegin(); ) {
                --v;
                result.append(v.value());
            }
        }
        return result;
    }

    // Non-LTS mode (or no LTS releases found): return everything as-is.
    QStringList result;
    result.reserve(_releases.size());
    for (const ReleaseInfo &r : _releases)
        result.append(r.version);
    return result;
}

bool EveReleaseFetcher::isLtsVersion(const QString &version) const
{
    for (const ReleaseInfo &r : _releases) {
        if (r.version == version)
            return r.isLts;
    }
    return false;
}

QString EveReleaseFetcher::releaseDate(const QString &version) const
{
    for (const ReleaseInfo &release : _releases) {
        if (release.version == version)
            return QLocale().toString(release.publishedAt.date(), QStringLiteral("MMM d, yyyy"));
    }
    return {};
}

// ── Cascading combo helpers ───────────────────────────────────────────────────

QStringList EveReleaseFetcher::archesForVersion(const QString &version) const
{
    QStringList result;
    for (const ReleaseInfo &r : _releases) {
        if (r.version != version) continue;
        for (const AssetInfo &a : r.assets)
            if (!result.contains(a.arch))
                result.append(a.arch);
        break;
    }
    return result;
}

QStringList EveReleaseFetcher::hypervisorsFor(const QString &version,
                                              const QString &arch) const
{
    QStringList result;
    for (const ReleaseInfo &r : _releases) {
        if (r.version != version) continue;
        for (const AssetInfo &a : r.assets)
            if (a.arch == arch && !result.contains(a.hypervisor))
                result.append(a.hypervisor);
        break;
    }
    return result;
}

QStringList EveReleaseFetcher::platformsFor(const QString &version,
                                            const QString &arch,
                                            const QString &hypervisor) const
{
    QStringList result;
    for (const ReleaseInfo &r : _releases) {
        if (r.version != version) continue;
        for (const AssetInfo &a : r.assets)
            if (a.arch == arch && a.hypervisor == hypervisor
                && !result.contains(a.platform))
                result.append(a.platform);
        break;
    }
    return result;
}

// ── Asset lookup ──────────────────────────────────────────────────────────────

const EveReleaseFetcher::AssetInfo *
EveReleaseFetcher::findAsset(const QString &version,
                             const QString &arch,
                             const QString &hypervisor,
                             const QString &platform) const
{
    for (const ReleaseInfo &r : _releases) {
        if (r.version != version) continue;
        for (const AssetInfo &a : r.assets)
            if (a.arch == arch && a.hypervisor == hypervisor && a.platform == platform)
                return &a;
        break;
    }
    return nullptr;
}

const EveReleaseFetcher::AssetInfo *
EveReleaseFetcher::findIsoAsset(const QString &version,
                                const QString &arch,
                                const QString &hypervisor,
                                const QString &platform) const
{
    for (const ReleaseInfo &r : _releases) {
        if (r.version != version) continue;
        for (const AssetInfo &a : r.isoAssets)
            if (a.arch == arch && a.hypervisor == hypervisor && a.platform == platform)
                return &a;
        break;
    }
    return nullptr;
}

const EveReleaseFetcher::AssetInfo *
EveReleaseFetcher::findNetTarAsset(const QString &version,
                                   const QString &arch,
                                   const QString &hypervisor,
                                   const QString &platform) const
{
    for (const ReleaseInfo &r : _releases) {
        if (r.version != version) continue;
        for (const AssetInfo &a : r.netTarAssets)
            if (a.arch == arch && a.hypervisor == hypervisor && a.platform == platform)
                return &a;
        break;
    }
    return nullptr;
}

QString EveReleaseFetcher::netTarDownloadUrl(const QString &version,
                                             const QString &arch,
                                             const QString &hypervisor,
                                             const QString &platform) const
{
    const AssetInfo *a = findNetTarAsset(version, arch, hypervisor, platform);
    return a ? a->downloadUrl : QString();
}

qint64 EveReleaseFetcher::netTarDownloadSize(const QString &version,
                                             const QString &arch,
                                             const QString &hypervisor,
                                             const QString &platform) const
{
    const AssetInfo *a = findNetTarAsset(version, arch, hypervisor, platform);
    return a ? a->size : 0;
}

QString EveReleaseFetcher::isoDownloadUrl(const QString &version,
                                          const QString &arch,
                                          const QString &hypervisor,
                                          const QString &platform) const
{
    const AssetInfo *a = findIsoAsset(version, arch, hypervisor, platform);
    return a ? a->downloadUrl : QString();
}

qint64 EveReleaseFetcher::isoDownloadSize(const QString &version,
                                          const QString &arch,
                                          const QString &hypervisor,
                                          const QString &platform) const
{
    const AssetInfo *a = findIsoAsset(version, arch, hypervisor, platform);
    return a ? a->size : 0;
}

QString EveReleaseFetcher::downloadUrl(const QString &version,
                                       const QString &arch,
                                       const QString &hypervisor,
                                       const QString &platform) const
{
    const AssetInfo *a = findAsset(version, arch, hypervisor, platform);
    return a ? a->downloadUrl : QString();
}

qint64 EveReleaseFetcher::downloadSize(const QString &version,
                                       const QString &arch,
                                       const QString &hypervisor,
                                       const QString &platform) const
{
    const AssetInfo *a = findAsset(version, arch, hypervisor, platform);
    return a ? a->size : 0;
}

bool EveReleaseFetcher::isIsoAsset(const QString &version,
                                   const QString &arch,
                                   const QString &hypervisor,
                                   const QString &platform) const
{
    const AssetInfo *a = findAsset(version, arch, hypervisor, platform);
    return a ? a->isIso : false;
}

QString EveReleaseFetcher::imageSha256(const QString &version,
                                       const QString &arch,
                                       const QString &hypervisor,
                                       const QString &platform) const
{
    const AssetInfo *a = findAsset(version, arch, hypervisor, platform);
    return a ? QString::fromLatin1(a->sha256) : QString();
}

bool EveReleaseFetcher::isCompressedAsset(const QString &version,
                                          const QString &arch,
                                          const QString &hypervisor,
                                          const QString &platform) const
{
    const AssetInfo *a = findAsset(version, arch, hypervisor, platform);
    return a ? a->isCompressed : false;
}

QString EveReleaseFetcher::assetFileName(const QString &version,
                                         const QString &arch,
                                         const QString &hypervisor,
                                         const QString &platform) const
{
    const AssetInfo *a = findAsset(version, arch, hypervisor, platform);
    return a ? QUrl(a->downloadUrl).fileName() : QString();
}
