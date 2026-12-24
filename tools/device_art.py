#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = ["pillow", "numpy"]
# ///
"""Downloads Huawei's product photos and cuts them into layers for the connect card.

    uv run tools/device_art.py

Writes Resources/DeviceArt/<model>/<colour>/<layer>.png, which build.sh puts in
the app. The photos come from Huawei's public website and are (c) Huawei; that
folder is git-ignored. Without it the app shows its own drawings.

Each photo shows the case open. Closing it again takes six layers, back to front:

    lid      inside of the open lid, with what the buds covered filled in
    back     the case's opening
    buds     the buds sitting in it
    float    a bud held above the case (FreeClip 2 only)
    front    the case from its front rim down
    cover    outside of the closed lid, made from the front, which it mirrors

and "whole", the photo in one piece, for the colour picker.
"""
import io
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BASE = "https://consumer.huawei.com/content/dam/huawei-cbg-site/cn/mkt/pdp/headphones/"
OUT = Path(__file__).resolve().parent.parent / "Resources" / "DeviceArt"


def mirrored(points, axis):
    return [(2 * axis - x, y) for x, y in points]


# Outlines are in canvas pixels, traced on the photos; every colour of a model
# is the same render, so they fit all of them.
PRO_5_BUD = [(208, 600), (209, 480), (222, 448), (290, 408), (335, 352), (372, 320), (420, 308), (470, 317), (530, 358),
             (580, 418), (622, 474), (652, 467), (692, 480), (730, 513), (752, 548), (745, 566), (660, 580), (600, 600)]

MODELS = {
    "freebuds-pro-5": dict(
        url=BASE + "freebuds-pro-5/assets/pc/huawei-freebuds-pro-5-color-{}2.jpg",
        colours={"blue": "blue", "white": "white", "silver": "black", "gold": "gold"},
        box=(170, 35, 560, 355), upscale=4, output_width=720,
        # The case's back rim, then its front one; the front layer starts at the latter.
        back_rim=[(0, 600), (72, 600), (85, 556), (100, 525), (130, 507), (230, 485), (620, 459), (940, 459), (1330, 485),
                  (1432, 507), (1462, 525), (1477, 556), (1490, 600), (1560, 600)],
        front_rim=[(0, 520), (112, 520), (130, 540), (150, 558), (210, 574), (400, 581), (781, 583), (1162, 581), (1352, 574),
                   (1412, 558), (1432, 540), (1450, 520), (1560, 520)],
        buds=[PRO_5_BUD, mirrored(PRO_5_BUD, 781)], float=[],
        light=(781, 722, 66), seam=612, bottom=1180, cover_height=430, axis=781,
    ),
    "freeclip-2": dict(
        url=BASE + "freeclip2/assets/261026/huawei-freeclip-2-color-{}.png",
        colours={"blue": "blue", "white": "white", "black": "black", "rose-gold": "rose-gold",
                 "berry-purple": "berry-purple", "play": "play"},
        box=(900, 0, 1950, 1400), upscale=1, output_width=525,
        back_rim=[(0, 768), (1050, 768)],
        front_rim=[(0, 800), (60, 800), (90, 826), (130, 838), (250, 844), (330, 844), (430, 836), (520, 832), (600, 835),
                   (680, 843), (800, 848), (890, 842), (925, 826), (950, 800), (1050, 800)],
        buds=[("ellipse", 131, 503, 377, 761),
              [(370, 594), (440, 604), (500, 638), (545, 698), (570, 760), (577, 860), (524, 860), (522, 770), (500, 716),
               (465, 682), (420, 664), (370, 660)],
              [(118, 860), (124, 836), (145, 818), (185, 807), (245, 808), (300, 824), (335, 846), (335, 860)]],
        float=[("ellipse", 547, 41, 835, 329),
               [(582, 210), (530, 250), (495, 310), (479, 380), (479, 440), (498, 500), (540, 556), (600, 594), (660, 607),
                (720, 600), (764, 582), (795, 572), (830, 562), (870, 542), (910, 512), (945, 482), (972, 455), (990, 420),
                (990, 385), (972, 345), (937, 311), (890, 296), (840, 291), (790, 300), (750, 318), (714, 349), (689, 385),
                (680, 420), (683, 450), (699, 480), (708, 510), (690, 530), (650, 545), (610, 540), (572, 505), (546, 455),
                (540, 400), (550, 350), (575, 308), (600, 287), (624, 275)]],
        light=(500, 969, 14), scratch=(880, 60, 940, 140), seam=862, bottom=1384, cover_height=430, axis=500,
    ),
}


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=30) as reply:
        return Image.open(io.BytesIO(reply.read()))


def smooth(points):
    """A closed curve through the points (Catmull-Rom)."""
    p = np.asarray(points, float)
    before, after, later = np.roll(p, 1, 0), np.roll(p, -1, 0), np.roll(p, -2, 0)
    curve = []
    for t in np.linspace(0, 1, 8, endpoint=False):
        curve.append(0.5 * (2 * p + (after - before) * t + (2 * before - 5 * p + 4 * after - later) * t**2
                            + (3 * p - before - 3 * after + later) * t**3))
    return [tuple(q) for q in np.stack(curve, 1).reshape(-1, 2)]


def mask(size, shapes, feather=1.0):
    """Anti-aliased 0...1 mask of polygons and ellipses."""
    image = Image.new("L", size, 0)
    draw = ImageDraw.Draw(image)
    for shape in shapes:
        if shape[0] == "ellipse":
            draw.ellipse(shape[1:], fill=255)
        else:
            draw.polygon([tuple(p) for p in shape], fill=255)
    return np.asarray(image.filter(ImageFilter.GaussianBlur(feather)), float) / 255


def fill(rgb, known):
    """Fills unknown pixels smoothly from the known ones around them, coarse to fine."""
    height, width = known.shape
    if min(height, width) <= 2 or known.all():
        average = rgb[known].mean(0) if known.any() else np.zeros(3)
        return np.where(known[..., None], rgb, average)
    padded = (height + height % 2, width + width % 2)
    k = np.zeros(padded); k[:height, :width] = known
    c = np.zeros(padded + (3,)); c[:height, :width] = rgb * known[..., None]
    blocks = lambda a: a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]
    count = blocks(k)
    coarse = fill(blocks(c) / np.maximum(count, 1)[..., None], count > 0)
    up = Image.merge("RGB", [Image.fromarray(np.uint8(np.clip(coarse[..., i], 0, 255))) for i in range(3)])
    up = np.asarray(up.resize((padded[1], padded[0]), Image.BILINEAR), float)[:height, :width]
    return np.where(known[..., None], rgb, up)


def load(spec, source):
    """The photo on the canvas, as RGB 0...255 and alpha 0...1."""
    image = fetch(spec["url"].format(source))
    image = image.convert("RGBA" if "transparency" in image.info or image.mode in ("RGBA", "P") else "RGB").crop(spec["box"])
    size = (image.width * spec["upscale"], image.height * spec["upscale"])
    image = image.resize(size, Image.LANCZOS)
    if image.mode == "RGBA":
        pixels = np.array(image, float)
        left, top, right, bottom = spec["scratch"]   # a stray mark in the photo
        pixels[top:bottom, left:right, 3] = 0
        return pixels[..., :3], pixels[..., 3] / 255
    return np.asarray(image, float), None


def silhouette(rgb):
    """Cuts a dark product out of its plain pale background, a hair inside the edge to leave no fringe."""
    background = rgb[5, 5]
    solid = np.abs(rgb - background).max(-1) > 40
    image = Image.fromarray(np.uint8(solid) * 255)
    # Close the highlights inside, then trim the blended edge pixels.
    outside = image.copy()
    ImageDraw.floodfill(outside, (2, 2), 128)
    image = Image.fromarray(np.uint8(np.asarray(outside) != 128) * 255)
    image = image.filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 if v > 190 else 0)
    return np.asarray(image.filter(ImageFilter.GaussianBlur(2)), float) / 255


def layers(spec, rgb, alpha):
    height, width = alpha.shape
    size, whole = (width, height), [(width, height), (0, height)]
    below_back = mask(size, [spec["back_rim"] + whole])
    below_front = mask(size, [spec["front_rim"] + whole])
    curves = lambda shapes: [shape if shape[0] == "ellipse" else smooth(shape) for shape in shapes]
    buds, floating = mask(size, curves(spec["buds"])), mask(size, curves(spec["float"]))
    covered = mask(size, spec["buds"] + spec["float"], 6) > 0.005

    # What a bud hides on one side of the lid may be in view on the other.
    flip = lambda a: np.roll(a[:, ::-1], int(round(2 * spec["axis"] - (width - 1))), axis=1)
    lid_area = (1 - below_back) > 0.5
    other_side = covered & ~flip(covered) & lid_area if spec["float"] else np.zeros_like(covered)
    bare = np.where(other_side[..., None], flip(rgb), rgb)
    bare_alpha = np.where(other_side, flip(alpha), alpha)
    known = (~covered | other_side) & (bare_alpha > 0.9)
    lid = fill(bare, known & lid_area)
    # It reaches a little behind the case, so no gap shows between them.
    tucked = mask(size, [[(x, y + 10) for x, y in spec["back_rim"]] + whole])
    lid_alpha = np.where(covered & ~other_side, 1, bare_alpha) * (1 - tucked)
    opening = fill(rgb, ~covered & (alpha > 0.9) & (below_back > 0.5) & (below_front < 0.5))
    x, y, r = spec["light"]
    unlit = fill(rgb, (mask(size, [("ellipse", x - r, y - r, x + r, y + r)]) < 0.02) & (alpha > 0.9))

    # The closed lid: the front, without its light, turned over.
    seam, bottom, tall = spec["seam"], spec["bottom"], spec["cover_height"]
    turned = np.dstack([unlit, alpha * 255])[seam:bottom][::-1]
    turned[-6:, :, :3] *= 0.8   # the seam
    turned = Image.fromarray(np.uint8(np.clip(turned, 0, 255)), "RGBA").resize((width, tall), Image.LANCZOS)
    cover = Image.new("RGBA", size)
    cover.paste(turned, (0, seam - tall))

    def picture(colour, opacity):
        return Image.fromarray(np.uint8(np.clip(np.dstack([colour, opacity * 255]), 0, 255)), "RGBA")

    result = {
        "lid": picture(lid, lid_alpha),
        "back": picture(opening, alpha * below_back),
        "buds": picture(rgb, alpha * buds * (1 - floating)),
        "front": picture(rgb, alpha * below_front),
        "cover": cover,
    }
    if spec["float"]:
        result["float"] = picture(rgb, alpha * floating)
    result["whole"] = picture(rgb, alpha)
    return result


def main():
    for model, spec in MODELS.items():
        photos = {name: load(spec, source) for name, source in spec["colours"].items()}
        for name, (rgb, alpha) in photos.items():
            if alpha is None:
                # Pale colours vanish into the pale background, so borrow a dark one's outline.
                # The blue case is leather-clad and a touch bigger, so it needs its own.
                alpha = silhouette(rgb if name == "blue" else photos["silver"][0])
            folder = OUT / model / name
            folder.mkdir(parents=True, exist_ok=True)
            for layer, image in layers(spec, rgb, alpha).items():
                width = 220 if layer == "whole" else spec["output_width"]
                small = image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)
                small.save(folder / f"{layer}.png", optimize=True)
            print(f"{model}/{name}")


if __name__ == "__main__":
    sys.exit(main())
