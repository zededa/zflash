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

#ifndef CLI_ONLY_BUILD
bool PlatformHelper::prefersReducedMotion() const
{
#if defined(Q_OS_MACOS) || defined(Q_OS_WIN)
    return PlatformQuirks::prefersReducedMotion();
#elif defined(Q_OS_LINUX)
    return _reduceMotion;
#else
    return false;
#endif
}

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
    QSettings settings;   // organization and application name set in main()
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

bool PlatformHelper::prefersReducedMotion() const
{
    return PlatformQuirks::prefersReducedMotion();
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
