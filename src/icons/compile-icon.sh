#!/bin/bash
# Compile the native macOS appearance catalog with Xcode 26 or newer.
# generate-app-icons.py owns the legacy .icns and Icon Composer layers.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp -R "$here/app_icon_macos.icon" "$work/AppIcon.icon"
mkdir "$work/compiled"
xcrun actool --compile "$work/compiled" --platform macosx \
    --minimum-deployment-target 12.0 --target-device mac --app-icon AppIcon \
    --output-partial-info-plist "$work/icon.plist" "$work/AppIcon.icon"
cp "$work/compiled/Assets.car" "$here/AppIcon-compiled.car"
