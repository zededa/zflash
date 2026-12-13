#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 ZEDEDA, Inc.
"""Render the two Classic SVG masters for Windows, Linux and macOS.

    python3 -m pip install Pillow resvg-py
    python3 src/icons/generate-app-icons.py
    ./src/icons/compile-icon.sh  # macOS appearance catalog, Xcode 26+
"""
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET

import resvg_py
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
LINUX = HERE.parent / "linux" / "icon"
COMPOSER = HERE / "app_icon_macos.icon" / "Assets"
LIGHT = HERE / "app-icon.svg"
DARK = HERE / "app-icon-dark.svg"


def render(size, artwork=LIGHT):
    """Supersample the SVG so the diagonal remains sharp at small sizes."""
    n = max(512, size * 2)
    png = resvg_py.svg_to_bytes(svg_path=str(artwork), width=n, height=n, skip_system_fonts=True)
    image = Image.open(BytesIO(png)).convert("RGBA")
    return image.resize((size, size), Image.Resampling.LANCZOS)


def wizard_side(scale):
    """Side panel of the Windows installer, 164 x 314 at 1x."""
    k = 4 * scale
    image = Image.new("RGB", (164 * k, 314 * k), "#1b1e23")
    mark = render(92 * k)
    image.paste(mark, (36 * k, 66 * k), mark)
    font = ImageFont.truetype(str(HERE.parent / "fonts" / "Inter-SemiBold.ttf"), 17 * k)
    ImageDraw.Draw(image).text((82 * k, 187 * k), "ZFlash", anchor="mm",
                               font=font, fill="white")
    return image.resize((164 * scale, 314 * scale), Image.Resampling.LANCZOS)


def wizard_small(scale):
    """Header corner of the Windows installer, 55 x 58 at 1x."""
    image = Image.new("RGB", (55 * scale, 58 * scale), "white")
    mark = render(45 * scale)
    image.paste(mark, (5 * scale, (13 * scale) // 2), mark)
    return image


def main():
    # Keep the legacy macOS icon inset. Icon Composer masks full-bleed layers itself.
    mac = Image.new("RGBA", (1024, 1024))
    mac.alpha_composite(render(824), (100, 100))
    mac.save(HERE / "AppIcon-compiled.icns")
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    for source, target in [(LIGHT, "Classic.svg"), (DARK, "Classic-Dark.svg")]:
        svg = ET.parse(source)
        for tile in svg.findall("{*}rect"):
            tile.attrib.pop("rx", None)
        svg.write(COMPOSER / target, encoding="utf-8")
        if source == LIGHT:
            root = svg.getroot()
            root[:] = root.findall("{*}path")
            ET.indent(svg, space="  ")
            svg.write(COMPOSER / "Bolt.svg", encoding="utf-8")

    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    images = [render(size) for size in sizes]
    images[-1].save(HERE / "eve-imager.ico", sizes=[(s, s) for s in sizes],
                    append_images=images[:-1])
    (HERE / "rpi-imager.ico").write_bytes((HERE / "eve-imager.ico").read_bytes())
    images[-1].save(LINUX / "eve-imager.png")
    images[-2].save(LINUX / "eve-imager-128.png")
    (LINUX / "rpi-imager.svg").write_bytes(LIGHT.read_bytes())

    for scale, suffix in [(1, ""), (2, "-2x")]:
        wizard_side(scale).save(HERE / f"eve-wizard-image{suffix}.bmp")
        wizard_small(scale).save(HERE / f"eve-wizard-small{suffix}.bmp")


if __name__ == "__main__":
    main()
