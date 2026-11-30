"""Build the music button's note from its image_gen source (never hand-edit the TGA).

    python Tools/make_music_art.py

Source and prompt: Tools/Art/Music/ (note.png, prompt.txt; Codex's built-in
image_gen, #57). The source is a gold note on flat black: the black is keyed
to transparency (alpha from brightness, colour un-premultiplied), then the
note is scaled to 64x64 in premultiplied space so its edge stays clean.
Writes Media/Glass/MusicNote_64.tga. Requires Pillow and numpy.
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "Tools" / "Art" / "Music" / "note.png"
OUT = ROOT / "Media" / "Glass" / "MusicNote_64.tga"
SIZE = 64
# Brightness at and above which a pixel is fully opaque: the note's darkest
# edge gold is well above it, the keyed black is 0.
OPAQUE_AT = 0.30


def main():
    with Image.open(SOURCE) as img:
        rgb = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    if rgb.shape[0] != rgb.shape[1]:
        raise ValueError(f"expected a square source, got {rgb.shape[1]}x{rgb.shape[0]}")
    alpha = np.clip(rgb.max(axis=2) / OPAQUE_AT, 0.0, 1.0)
    # The source is the note over black, i.e. already premultiplied by alpha.
    premul = np.dstack([rgb, alpha])
    channels = [
        np.asarray(Image.fromarray(premul[..., i]).resize((SIZE, SIZE), Image.Resampling.LANCZOS))
        for i in range(4)
    ]
    out = np.clip(np.dstack(channels), 0.0, 1.0)
    a = out[..., 3:4]
    color = np.where(a > 1e-4, np.clip(out[..., :3] / np.maximum(a, 1e-4), 0.0, 1.0), 0.0)
    rgba = (np.dstack([color, a]) * 255.0 + 0.5).astype(np.uint8)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(OUT, compression=None)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
