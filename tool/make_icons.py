"""Builds the app logo, launcher icons, splash images and web icons from one
source picture.

    python tool/make_icons.py path/to/logo.jpg

Needs Pillow. The source is the square logo on a black background; the
black around the gold frame becomes transparent.
"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def cut_logo(path):
    """The framed logo, cropped square, with the outside made transparent."""
    im = Image.open(path).convert('RGB')
    bright = im.convert('L').point(lambda v: 255 if v > 40 else 0)
    l, t, r, b = bright.getbbox()
    side = max(r - l, b - t)
    cx, cy = (l + r) // 2, (t + b) // 2
    box = (cx - side // 2, cy - side // 2, cx - side // 2 + side, cy - side // 2 + side)
    im = im.crop(box)
    # Everything dark that touches the edge lies outside the gold frame.
    mask = im.convert('L').point(lambda v: 255 if v > 40 else 0)
    for seed in [(0, 0), (side - 1, 0), (0, side - 1), (side - 1, side - 1)]:
        if mask.getpixel(seed) == 0:
            ImageDraw.floodfill(mask, seed, 128)
    alpha = mask.point(lambda v: 0 if v == 128 else 255)
    im.putalpha(alpha)
    return im


def on_canvas(logo, size, scale, bg=None):
    """The logo centred on a size x size canvas, taking `scale` of its width."""
    canvas = Image.new('RGBA', (size, size), bg or (0, 0, 0, 0))
    s = round(size * scale)
    canvas.alpha_composite(logo.resize((s, s), Image.LANCZOS),
                           ((size - s) // 2, (size - s) // 2))
    return canvas


def save(img, *parts):
    path = os.path.join(*parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


def main(src):
    logo = cut_logo(src)
    # In-app logo (splash screen, About).
    save(logo.resize((768, 768), Image.LANCZOS), ROOT, 'assets', 'images', 'logo.png')

    for name, k in DENSITIES.items():
        folder = os.path.join(RES, 'mipmap-' + name)
        # Legacy launcher icon (before Android 8): the framed logo itself.
        save(on_canvas(logo, round(48 * k), 0.96), folder, 'ic_launcher.png')
        # Adaptive icon foreground: 108dp canvas, launchers show the middle
        # 72dp, so the logo fills a little more than that and the mask trims
        # only the black corners of the frame.
        save(on_canvas(logo, round(108 * k), 0.74), folder, 'ic_launcher_foreground.png')
        # Splash: a 240dp canvas, of which Android 12+ shows a 160dp circle.
        save(on_canvas(logo, round(240 * k), 0.5),
             os.path.join(RES, 'drawable-' + name), 'splash_logo.png')

    web = os.path.join(ROOT, 'web')
    if os.path.isdir(web):
        save(on_canvas(logo, 64, 1.0), web, 'favicon.png')
        for s in (192, 512):
            save(on_canvas(logo, s, 1.0), web, 'icons', f'Icon-{s}.png')
            save(on_canvas(logo, s, 0.8, (0, 0, 0, 255)), web, 'icons',
                 f'Icon-maskable-{s}.png')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
