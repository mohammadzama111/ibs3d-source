#!/usr/bin/env python3
"""Generate the ghat cut-face rock tile: real stone blocks with bevels and strata.

Why a generator and not a painted image: the previous tile was a noise field, and on the wall it
read as crumpled paper. What makes rock read as rock is not noise, it is masonry - blocks of
different sizes, joints between them, and a bevel on every block edge that catches light on one
side and shade on the other.

Seamless both ways: rows are laid out to fill the tile exactly, joints are drawn at every block
boundary including the wrap, and the grit is generated with a periodic hash.

    python3 tools/make_rock_tile.py assets/tex/rock_tile_512.png
"""
import math
import random
import sys

from PIL import Image

SIZE = 512
SEED = 20261229


def hash01(x: int, y: int, s: int = 0) -> float:
    """Deterministic 0..1 hash, periodic in x and y over SIZE, so the tile wraps."""
    x %= SIZE
    y %= SIZE
    n = (x * 374761393 + y * 668265263 + s * 2147483647) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def value_noise(x: float, y: float, s: int) -> float:
    """Smooth periodic value noise: bilinear over a lattice that wraps at SIZE."""
    xi = int(math.floor(x))
    yi = int(math.floor(y))
    fx = x - xi
    fy = y - yi
    # smoothstep, so the lattice does not show as diamonds
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    a = hash01(xi, yi, s)
    b = hash01(xi + 1, yi, s)
    c = hash01(xi, yi + 1, s)
    d = hash01(xi + 1, yi + 1, s)
    return (a * (1 - sx) + b * sx) * (1 - sy) + (c * (1 - sx) + d * sx) * sy


def fbm(x: float, y: float, s: int, octaves: int = 4) -> float:
    total = 0.0
    amp = 1.0
    norm = 0.0
    f = 1.0
    for _ in range(octaves):
        total += value_noise(x * f, y * f, s) * amp
        norm += amp
        amp *= 0.5
        f *= 2.0
    return total / norm


def main(path: str) -> None:
    rnd = random.Random(SEED)
    # Rows of beds: heights chosen to sum exactly to SIZE so the tile wraps vertically.
    row_h = [104, 96, 112, 88, 112]
    assert sum(row_h) == SIZE

    # Each row gets its own joint positions. A joint is drawn at x=0 too, so the horizontal wrap
    # has a joint in it and the seam is invisible.
    rows = []
    y = 0
    for ri, h in enumerate(row_h):
        joints = [0]
        x = 0
        while x < SIZE - 40:
            step = rnd.randint(78, 148)
            x += step
            if x < SIZE - 30:
                joints.append(x)
        rows.append({"y0": y, "h": h, "joints": joints, "tone": rnd.uniform(-1.0, 1.0)})
        y += h

    px = bytearray(SIZE * SIZE * 3)
    # Base stone colour: grey, slightly cool, with a faint warm drift between beds so the strata
    # read as different beds of the same rock rather than a flat wall.
    for yy in range(SIZE):
        ri = 0
        acc = 0
        for i, r in enumerate(rows):
            if r["y0"] <= yy < r["y0"] + r["h"]:
                ri = i
                acc = yy - r["y0"]
                break
        bed_warm = 0.06 * math.sin(ri * 1.7)
        for xx in range(SIZE):
            # per-block colour, so no two blocks are the same stone
            row = rows[ri]
            bi = 0
            for j, jx in enumerate(row["joints"]):
                if jx <= xx:
                    bi = j
            bh = hash01(bi * 37 + ri * 91, ri * 17, 7)
            v = 0.50 + 0.10 * (bh - 0.5) + 0.05 * (row["tone"])
            v += 0.05 * (fbm(xx * 0.055, yy * 0.055, 3) - 0.5)
            v += 0.035 * (fbm(xx * 0.24, yy * 0.24, 11) - 0.5)
            # fine grit
            v += 0.045 * (hash01(xx, yy, 23) - 0.5)
            r = v * (1.0 + bed_warm)
            g = v
            b = v * (1.02 - bed_warm * 0.5)
            i = (yy * SIZE + xx) * 3
            px[i] = max(0, min(255, int(r * 255)))
            px[i + 1] = max(0, min(255, int(g * 255)))
            px[i + 2] = max(0, min(255, int(b * 255)))

    img = Image.frombytes("RGB", (SIZE, SIZE), bytes(px))
    ip = img.load()

    def shade(x: int, y: int, mul: float, add: float) -> None:
        x %= SIZE
        y %= SIZE
        r, g, b = ip[x, y]
        ip[x, y] = (
            max(0, min(255, int(r * mul + add))),
            max(0, min(255, int(g * mul + add))),
            max(0, min(255, int(b * mul + add))),
        )

    # Mortar joint between beds: a dark groove, then the bevel - light on the upper side (the sun
    # comes from above) and shade on the lower side. That pair is what makes an edge read as stone.
    for r in rows:
        y0 = r["y0"]
        for k in range(3):
            for xx in range(SIZE):
                shade(xx, y0 + k, 1.0, -80)
        for xx in range(SIZE):
            shade(xx, (y0 - 2) % SIZE, 1.0, 38)
            shade(xx, (y0 - 1) % SIZE, 1.0, 12)
            shade(xx, (y0 + 3) % SIZE, 1.0, -14)

    # Vertical joints between blocks in the same bed, with the same bevel pair (light on the left
    # because the sun is to the left in this world).
    for r in rows:
        y0 = r["y0"]
        h = r["h"]
        for jx in r["joints"]:
            for yy in range(y0, y0 + h):
                shade(jx, yy, 1.0, -72)
                shade(jx + 1, yy, 1.0, -40)
                shade(jx - 2, yy, 1.0, 34)
                shade(jx - 1, yy, 1.0, 8)
                shade(jx + 2, yy, 1.0, -8)

    # Cracks: a few wandering dark lines inside blocks, so the faces are not perfect rectangles.
    for _ in range(14):
        r = rnd.choice(rows)
        x = rnd.randint(0, SIZE - 1)
        y = rnd.randint(r["y0"] + 4, r["y0"] + r["h"] - 4)
        ang = rnd.uniform(-0.5, 0.5)
        for _s in range(rnd.randint(30, 90)):
            ang += rnd.uniform(-0.18, 0.18)
            x += math.cos(ang)
            y += math.sin(ang)
            shade(int(x), int(y), 1.0, -26)

    # Damp streaks: water runs down a cut face and leaves darker bands under the joints.
    for _ in range(8):
        x = rnd.randint(0, SIZE - 1)
        r = rnd.choice(rows)
        y = r["y0"] + 3
        length = rnd.randint(20, 90)
        for k in range(length):
            shade(x + int(2 * math.sin(k * 0.2)), y + k, 1.0, -10)

    img.save(path)
    print("wrote", path, SIZE, "x", SIZE)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "assets/tex/rock_tile_512.png")
