/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 Raspberry Pi Ltd
 */

#include "platformhelper.h"
#include "platformquirks.h"

#ifndef CLI_ONLY_BUILD
#include <QGuiApplication>
#include <QIcon>

#ifdef Q_OS_MACOS
#include <QPainter>
#elif defined(Q_OS_LINUX)
#include <QProcess>
#include <QStandardPaths>
#endif
#endif

PlatformHelper::PlatformHelper(QObject *parent) : QObject(parent)
{
#if defined(Q_OS_LINUX) && !defined(CLI_ONLY_BUILD)
    // Resolve the Linux desktop preference in advance. A completed write
    // should never have to wait for an external settings service.
    if (qEnvironmentVariableIsSet("KDE_FULL_SESSION")) {
        const auto path = QStandardPaths::locate(QStandardPaths::GenericConfigLocation, "kdeglobals");
        if (!path.isEmpty())
            _reduceMotion = QSettings(path, QSettings::IniFormat).value("KDE/AnimationDurationFactor", 1).toDouble() == 0;
    } else {
        auto *settings = new QProcess(this);
        connect(settings, &QProcess::finished, this, [this, settings] {
            _reduceMotion = settings->readAllStandardOutput().trimmed() == "false";
            settings->deleteLater();
        });
        connect(settings, &QProcess::errorOccurred, settings, &QObject::deleteLater);
        settings->start("gsettings", {"get", "org.gnome.desktop.interface", "enable-animations"});
    }
#endif
}

bool PlatformHelper::prefersReducedMotion() const
{
#if defined(Q_OS_LINUX) && !defined(CLI_ONLY_BUILD)
    // Cached by the constructor so QML never waits on gsettings.
    return _reduceMotion;
#else
    return PlatformQuirks::prefersReducedMotion();
#endif
}

#ifndef CLI_ONLY_BUILD

void PlatformHelper::setAppIcon(const QUrl &source) const
{
    if (source.isEmpty()) {
        // Returning to Default lets macOS choose the bundled appearance again.
        if (!QGuiApplication::windowIcon().isNull())
            QGuiApplication::setWindowIcon(QIcon());
        return;
    }
    if (source.scheme() != QStringLiteral("qrc"))
        return;

    const QIcon icon(QStringLiteral(":") + source.path());
#ifdef Q_OS_MACOS
    // Match the inset of our .icns artwork when Qt supplies a custom Dock tile.
    QPixmap tile(1024, 1024);
    tile.fill(Qt::transparent);
    QPainter painter(&tile);
    icon.paint(&painter, QRect(100, 100, 824, 824));
    painter.end();
    QGuiApplication::setWindowIcon(QIcon(tile));
#else
    QGuiApplication::setWindowIcon(icon);
#endif
}
// QAccessible is Qt GUI, which the CLI build does not link. With no window
// there is nothing for an assistive technology to attach to either.
#include <QAccessible>
#include <QPointer>

namespace {

// One observer per process, forwarding to every PlatformHelper that has
// asked. QAccessible::installActivationObserver takes a bare pointer and
// keeps it, so this outlives any particular helper.
class AccessibilityWatcher : public QAccessible::ActivationObserver
{
public:
    // Deliberately never destroyed. QAccessible keeps the bare pointer it
    // is handed and there is no ordering guarantee between this object's
    // destruction and Qt's accessibility teardown, so a function-local
    // static would leave Qt holding a pointer to freed memory if an
    // activation change arrived during shutdown. Removing the observer from
    // a destructor has the same problem in the other direction: Qt's own
    // registry may already be gone. One small object for the life of the
    // process is the honest trade.
    static AccessibilityWatcher &instance()
    {
        static AccessibilityWatcher *watcher = new AccessibilityWatcher;
        return *watcher;
    }

    void watch(PlatformHelper *helper)
    {
        if (!_installed) {
            QAccessible::installActivationObserver(this);
            _installed = true;
        }
        for (const auto &known : _helpers) {
            if (known == helper)
                return;
        }
        _helpers.append(helper);
    }

    void accessibilityActiveChanged(bool) override
    {
        // QPointer: the singleton outlives the helpers, and a QML engine
        // teardown destroys them without telling us.
        _helpers.removeIf([](const QPointer<PlatformHelper> &h) { return h.isNull(); });
        for (const auto &helper : _helpers) {
            if (helper)
                emit helper->assistiveTechnologyActiveChanged();
        }
    }

private:
    QList<QPointer<PlatformHelper>> _helpers;
    bool _installed = false;
};

} // namespace
#endif

bool PlatformHelper::hasNetworkConnectivity() const
{
    return PlatformQuirks::hasNetworkConnectivity();
}

void PlatformHelper::beep() const
{
    PlatformQuirks::beep();
}

bool PlatformHelper::isScrollInverted(bool qtInvertedFlag) const
{
    return PlatformQuirks::isScrollInverted(qtInvertedFlag);
}

qreal PlatformHelper::textScaleFactor() const
{
    // Check for user override in settings first
    //
    // The default constructor, like every other reader in the tree. Naming
    // the organisation and application here resolved to the same file in
    // production -- main.cpp and cli.cpp set exactly those two strings --
    // but it ignored whatever identity the process actually has, so under
    // test it wrote a settings file shared by every concurrent test process
    // instead of the scoped one, and nothing cleaned it up.
    QSettings settings;
    QVariant override = settings.value("textScaleFactor");
    if (override.isValid()) {
        bool ok = false;
        qreal factor = override.toReal(&ok);
        if (ok && factor >= 0.5 && factor <= 3.0) {
            return factor;
        }
    }
    return PlatformQuirks::detectTextScaleFactor();
}

qreal PlatformHelper::fontDpiCorrection() const
{
    return PlatformQuirks::fontDpiCorrection();
}

void PlatformHelper::ensureAccessibilityObserver() const
{
#ifndef CLI_ONLY_BUILD
    AccessibilityWatcher::instance().watch(const_cast<PlatformHelper *>(this));
#endif
}

bool PlatformHelper::assistiveTechnologyActive() const
{
#ifdef CLI_ONLY_BUILD
    return false;
#else
    ensureAccessibilityObserver();
    return QAccessible::isActive();
#endif
}
