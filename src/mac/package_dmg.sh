#!/bin/bash
# Package an already deployed .app without changing its signature.
set -euo pipefail

app="$1"
out="$2"
here="$(cd "$(dirname "$0")" && pwd)"
bundle="$(basename "$app")"
name="${bundle%.app}"
icon="$app/Contents/Resources/AppIcon.icns"
[[ -d "$app" && -f "$icon" ]] || { echo "Missing app or icon in $app" >&2; exit 1; }
work="$(mktemp -d "$(dirname "$out")/dmg.XXXXXX")"
trap 'rm -rf "$work"' EXIT
bash "$here/generate_dmg_background.sh" "$work/background.png"

# Coordinates are Finder points. Allow for the title bar above the 660 x 440 art.
width=660 height=462
left=154 right=506 row=195
icon_size=104 text_size=14

if command -v dmgbuild >/dev/null; then
    # Headless builds use dmgbuild, which combines the PNG pair into a HiDPI TIFF.
    # Keep supporting files below the picture for people who show hidden files.
    cat > "$work/settings.py" <<PY
import os
app = defines["app"]
files = [app]
icon = defines["icon"]
symlinks = {"Applications": "/Applications"}
background = defines["background"]
window_rect = ((220, 160), ($width, $height))
icon_size = $icon_size
text_size = $text_size
icon_locations = {
    os.path.basename(app): ($left, $row), "Applications": ($right, $row),
    ".background.tiff": (147, 578), ".VolumeIcon.icns": (329, 578), ".DS_Store": (511, 578)
}
format = "UDZO"
PY
    dmgbuild -s "$work/settings.py" -Dapp="$app" -Dicon="$icon" \
        -Dbackground="$work/background.png" "$name" "$work/installer.dmg"
elif command -v create-dmg >/dev/null; then
    # Local macOS builds can keep using the existing Finder-based tool.
    tiffutil -cathidpicheck "$work/background.png" "$work/background@2x.png" -out "$work/background.tiff"
    mkdir "$work/contents"
    ditto "$app" "$work/contents/$bundle"
    create-dmg --volname "$name" --volicon "$icon" --background "$work/background.tiff" \
        --window-pos 220 160 --window-size "$width" "$height" \
        --icon-size "$icon_size" --text-size "$text_size" \
        --icon "$bundle" "$left" "$row" --app-drop-link "$right" "$row" \
        "$work/installer.dmg" "$work/contents"
else
    echo "Install dmgbuild (pipx install dmgbuild) or create-dmg (brew install create-dmg)." >&2
    exit 1
fi
mv -f "$work/installer.dmg" "$out"
