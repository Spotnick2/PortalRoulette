"""Build the README screenshots from raw in-game shots.

    python Tools/make_screenshots.py [<screenshots folder>]

Crops only the addon (no chat, unit frames or other players' names),
pixelates the party member's name in the picker, and writes JPEGs to
docs/screenshots/. Boxes are measured in pixels on a 3840 px wide shot and
scaled to each shot's real size (WoW saves at screen resolution).

hero.jpg, wheels.jpg and scroll.jpg come from the v1.4.0 shots (build 71139).
states.jpg and launcher.jpg are older (v1.0, _classic_beta_), and their source
shots are gone. Retake them before rebuilding those two.
"""

import os
import sys

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "docs", "screenshots")

SHOTS = {
    "hero": "WoWScrnShot_113026_150710.jpg",      # Horde tripod, full frame (an NPC's nameplate only)
    "horde": "WoWScrnShot_113026_150251.jpg",     # Horde tripod, no party, plain rock behind the disc
    "picker": "WoWScrnShot_113026_150445.jpg",    # inn, party picker, Travel ready
    "alliance": "WoWScrnShot_113026_150556.jpg",  # Alliance diamond, preview
}

REFERENCE_WIDTH = 3840

# Header (and the PREVIEW tag above it), disc, both satellites, reagent strip.
WHEEL_BOX = (1900, 255, 3345, 1585)
# The same, widened left to take in the party picker.
PICKER_BOX = (1430, 255, 3345, 1585)
# The party member's name: in their row, and in "Travel to <Name>".
PICKER_NAMES = [(1548, 876, 1640, 920), (1740, 1026, 1824, 1068)]


def load(folder, key):
    return Image.open(os.path.join(folder, SHOTS[key])).convert("RGB")


def scaled(img, box):
    k = img.width / REFERENCE_WIDTH
    return tuple(round(v * k) for v in box)


def pixelate(img, boxes, block=12):
    for box in boxes:
        box = scaled(img, box)
        region = img.crop(box)
        w, h = region.size
        small = region.resize((max(1, w // block), max(1, h // block)), Image.BILINEAR)
        img.paste(small.resize((w, h), Image.NEAREST), box[:2])
    return img


def crop(img, box):
    return img.crop(scaled(img, box))


def side_by_side(images, gap=12, background=(14, 18, 28)):
    h = max(i.height for i in images)
    w = sum(i.width for i in images) + gap * (len(images) - 1)
    canvas = Image.new("RGB", (w, h), background)
    x = 0
    for img in images:
        canvas.paste(img, (x, (h - img.height) // 2))
        x += img.width + gap
    return canvas


def save(img, name, width=None):
    if width and img.width > width:
        img = img.resize((width, round(img.height * width / img.width)), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    img.save(path, "JPEG", quality=88, optimize=True, progressive=True)
    print("wrote", os.path.normpath(path), img.size)


def main(folder):
    save(load(folder, "hero"), "hero.jpg", width=1400)
    save(side_by_side([crop(load(folder, "horde"), WHEEL_BOX),
                       crop(load(folder, "alliance"), WHEEL_BOX)]), "wheels.jpg", width=1100)
    picker = pixelate(load(folder, "picker"), PICKER_NAMES)
    save(crop(picker, PICKER_BOX), "scroll.jpg", width=900)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else
         r"C:\Program Files (x86)\World of Warcraft\_forever_\Screenshots")
