"""Build the README screenshots from raw in-game shots and recordings.

    python Tools/make_screenshots.py [<screenshots folder>] [<videos folder>]

Crops only the addon (no chat, unit frames or other players' names),
pixelates the party member's name in the picker, and writes the images to
docs/screenshots/. Boxes are measured in pixels on a 3840 px wide shot and
scaled to each shot's real size (WoW saves at screen resolution). The two
recordings are 1080p; ffmpeg reads them.

hero.jpg, wheels.jpg, scroll.jpg, hover.jpg and both GIFs are v1.4.0 (build
71139). launcher.jpg is older (v1.0, _classic_beta_), and its source shot is
gone.
"""

import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "docs", "screenshots")

SHOTS = {
    "hero": "WoWScrnShot_113026_150710.jpg",      # Horde tripod, full frame (an NPC's nameplate only)
    "horde": "WoWScrnShot_113026_150251.jpg",     # Horde tripod, no party, plain rock behind the disc
    "picker": "WoWScrnShot_113026_150445.jpg",    # inn, party picker, Travel ready
    "alliance": "WoWScrnShot_113026_150556.jpg",  # Alliance diamond, preview
}

VIDEOS = {
    # Kargath: the opening, two hovers, a cast aborted. Only one frame is used:
    # the rest shows the game UI or other players' nameplates.
    "hover": "2026-11-30 15-28-35.mp4",
    # A quiet spot, no other players: UI hidden from 2.09 s, the cast starts
    # at about 6.5 s and teleports at 17 s (loading screen, then the full UI).
    "opening": "2026-11-30 15-31-55.mp4",
}
HOVER_AT = "5.5"                 # a hover on Orgrimmar: both spells, the rune count
OPENING = ("2.10", "8.2")        # UI hidden -> the camera settled behind the cast
# The GIF's zoom strip, on the 1080p frame: x, y, width, height.
GIF_STRIP = (1108, 150, 640, 200)

REFERENCE_WIDTH = 3840

# Header (and the PREVIEW tag above it), disc, both satellites, reagent strip.
WHEEL_BOX = (1900, 255, 3345, 1585)
# The same, widened left to take in the party picker.
PICKER_BOX = (1430, 255, 3345, 1585)
# The party member's name: in their row, and in "Travel to <Name>".
PICKER_NAMES = [(1548, 876, 1640, 920), (1740, 1026, 1824, 1068)]
# Header, disc and the hover's info line (it runs right of the disc).
HOVER_BOX = (1920, 310, 3520, 1580)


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


def video_frame(path, at):
    with tempfile.TemporaryDirectory() as tmp:
        png = os.path.join(tmp, "frame.png")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", at, "-i", path,
                        "-frames:v", "1", png], check=True)
        return Image.open(png).convert("RGB")


def save_gif(path, start, end, name, width, fps, quality, lossy):
    # The whole frame on top, and under it a strip of the wheel's top at 1:1
    # (title, buttons, Orgrimmar and its hover line), so the text stays
    # readable when the GIF is small (the owner's Buffy GIF does the same).
    # ffmpeg renders the frames; gifski encodes them, far smaller than
    # ffmpeg's own GIF encoder: the camera never stops, so frames barely
    # compress otherwise.
    gifski = shutil.which("gifski")
    if not gifski:
        sys.exit("gifski not found (https://gif.ski)")
    out = os.path.join(OUT, name)
    x, y, w, h = GIF_STRIP
    graph = (f"[0:v]fps={fps},split[s][z];"
             f"[s]scale={width}:{width * 9 // 16}:flags=lanczos[top];"
             f"[z]crop={w}:{h}:{x}:{y},scale={width}:{width * h // w}:flags=lanczos[bot];"
             "[top][bot]vstack")
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", start, "-to", end, "-i", path,
                        "-filter_complex", graph, os.path.join(tmp, "f%03d.png")], check=True)
        frames = sorted(os.path.join(tmp, f) for f in os.listdir(tmp))
        subprocess.run([gifski, "-q", "-r", str(fps), "-Q", str(quality),
                        "--lossy-quality", str(lossy), "-o", out, *frames], check=True)
    print("wrote", os.path.normpath(out), os.path.getsize(out), "bytes")


def main(folder, videos):
    save(load(folder, "hero"), "hero.jpg", width=1400)
    save(side_by_side([crop(load(folder, "horde"), WHEEL_BOX),
                       crop(load(folder, "alliance"), WHEEL_BOX)]), "wheels.jpg", width=1100)
    picker = pixelate(load(folder, "picker"), PICKER_NAMES)
    save(crop(picker, PICKER_BOX), "scroll.jpg", width=900)
    save(crop(video_frame(os.path.join(videos, VIDEOS["hover"]), HOVER_AT), HOVER_BOX), "hover.jpg")
    opening = os.path.join(videos, VIDEOS["opening"])
    # GitHub's copy: 640 px, 10 fps, about 6 MB.
    save_gif(opening, *OPENING, "opening.gif", width=640, fps=10, quality=80, lossy=80)
    # CurseForge's upload limit is 2 MB: 448 px, 8 fps, about 1.4 MB.
    save_gif(opening, *OPENING, "opening-curseforge.gif", width=448, fps=8, quality=65, lossy=50)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else
         r"C:\Program Files (x86)\World of Warcraft\_forever_\Screenshots",
         sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser(r"~\Videos"))
