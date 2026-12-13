#!/bin/bash
# Write the standard and Retina PNGs together, using the same wordmark as the app.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
exec xcrun swift "$here/dmg_artwork.swift" "${1:-$here/dmg_background.png}"
