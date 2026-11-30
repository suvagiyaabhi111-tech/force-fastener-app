#!/usr/bin/env python3
"""Makes the Android app icons and the start-up logo from the screw mark.

Run from the repository root after changing assets/images/mark.png:

    python3 tool/make_icons.py

Needs Pillow (pip install pillow).

The icon is the mark on white, like the old Force Fastener app:
- Android 8 and newer: a white background layer and the mark as the
  foreground layer, sized to stay inside the circle every launcher keeps.
- Android 7: a white rounded square with the mark.
"""

import os

from PIL import Image, ImageDraw

MARK = 'assets/images/mark.png'
RES = 'android/app/src/main/res'

# Android density buckets: pixels per dp.
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def mark_at_height(px):
    mark = Image.open(MARK).convert('RGBA')
    mark = mark.crop(mark.getbbox())
    w = round(mark.width * px / mark.height)
    return mark.resize((w, px), Image.LANCZOS)


def centered(canvas_px, mark):
    out = Image.new('RGBA', (canvas_px, canvas_px), (0, 0, 0, 0))
    out.alpha_composite(mark, ((canvas_px - mark.width) // 2, (canvas_px - mark.height) // 2))
    return out


def main():
    for name, k in DENSITIES.items():
        folder = os.path.join(RES, f'mipmap-{name}')
        os.makedirs(folder, exist_ok=True)

        # Adaptive icon foreground: 108 dp layer, the mark 54 dp tall.
        fg = centered(round(108 * k), mark_at_height(round(54 * k)))
        fg.save(os.path.join(folder, 'ic_launcher_foreground.png'), optimize=True)

        # Older launchers: 48 dp white rounded square with the mark 38 dp tall.
        size = round(48 * k)
        scale = 4  # draw big, then shrink, for smooth corners
        big = Image.new('RGBA', (size * scale, size * scale), (0, 0, 0, 0))
        ImageDraw.Draw(big).rounded_rectangle(
            (round(2 * k * scale), round(2 * k * scale), size * scale - round(2 * k * scale) - 1, size * scale - round(2 * k * scale) - 1),
            radius=round(9 * k * scale),
            fill=(255, 255, 255, 255),
        )
        legacy = big.resize((size, size), Image.LANCZOS)
        legacy.alpha_composite(centered(size, mark_at_height(round(34 * k))))
        legacy.save(os.path.join(folder, 'ic_launcher.png'), optimize=True)

        # Start-up logo on Android 7 to 11: the mark 112 dp tall.
        folder = os.path.join(RES, f'drawable-{name}')
        os.makedirs(folder, exist_ok=True)
        mark_at_height(round(112 * k)).save(os.path.join(folder, 'launch_logo.png'), optimize=True)

    print('Icons written to', RES)


if __name__ == '__main__':
    main()
