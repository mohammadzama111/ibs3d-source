#!/usr/bin/env python3
"""Generate the ghat cut-face rock tile: irregular stone courses plus a height field.

Why a generator and not a painted image: what makes rock read as rock is masonry - blocks of
different sizes, joints between them, and a bevel on every block edge that catches light on one
side and shade on the other.

Why the courses are irregular: the previous tile laid five even beds of near-equal blocks and on
the wall it read as a brick wall, not as a face of rock cut by hand. A real ghat cut face has
courses of different heights (30 cm next to 90 cm), blocks of different lengths (a whole block
next to a broken half), courses that stop part way and are carried on by a tall block, and
vertical joints that never line up from one course to the next. All four are generated here.

The tile also carries a height field in its alpha channel: the shader turns it into a normal, so
the blocks are lit as relief instead of being painted on a flat wall.

Seamless both ways: the courses sum to exactly the tile height, every course wraps with a joint in
it, and the grit is a periodic hash.

    python3 tools/make_rock_tile.py assets/tex/rock_tile_512.png
"""
import math
import random
import sys

from PIL import Image

SIZE = 512
SEED = 20261229
# One tile covers 2.5 m of wall (the shader's uv scale is 0.4), so this is how many pixels a metre
# is. Every size below is written in metres and converted with it.
PX_PER_M = SIZE / 2.5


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

    # --- courses -------------------------------------------------------------------------------
    # Heights are drawn at random and then scaled so they fill the tile exactly, which is what makes
    # the vertical wrap seamless. A real cut face at this scale has courses from about 0.3 m to
    # about 0.9 m, so the draw is wide.
    n_courses = 6
    raw = [rnd.uniform(0.45, 2.0) for _ in range(n_courses)]
    tot = sum(raw)
    hs = [max(40, int(round(r * SIZE / tot))) for r in raw]
    hs[hs.index(max(hs))] += SIZE - sum(hs)
    assert sum(hs) == SIZE, hs

    courses = []
    y = 0
    for h in hs:
        courses.append({"y0": y, "h": h, "tone": rnd.uniform(-1.0, 1.0)})
        y += h

    # --- blocks in each course -----------------------------------------------------------------
    # Lengths run from a broken quarter block to a full one, and each course starts at its own
    # phase, so no vertical joint lines up with the course above or below.
    for c in courses:
        blocks = []
        x = rnd.randint(0, SIZE - 1)
        x0 = x
        while True:
            wl = rnd.uniform(0.30, 1.35) * PX_PER_M
            if x + wl >= x0 + SIZE - 40:
                wl = x0 + SIZE - x
            blocks.append({"x0": x % SIZE, "w": wl})
            x += wl
            if x >= x0 + SIZE:
                break
        c["blocks"] = blocks

    # --- tall blocks: a course that stops and is carried on by one block spanning two beds ------
    # This is the "course beech me ruk jaate hain" case. Each is a rectangle covering two courses
    # at one x range; the bed joint under it is suppressed, so the eye reads one tall stone.
    talls = []
    for i in range(len(courses) - 1):
        if rnd.random() > 0.75:
            continue
        c = courses[i]
        b = rnd.choice(c["blocks"])
        talls.append({
            "x0": b["x0"],
            "w": max(0.35 * PX_PER_M, min(b["w"], rnd.uniform(0.45, 1.0) * PX_PER_M)),
            "y0": c["y0"],
            "h": c["h"] + courses[i + 1]["h"],
            "tone": rnd.uniform(-1.0, 1.0),
        })

    # --- height and tone fields ----------------------------------------------------------------
    H = [0.0] * (SIZE * SIZE)
    TONE = [0.0] * (SIZE * SIZE)
    # Every block gets its own strata: amplitude, phase, tilt and frequency, drawn per block. One
    # set of straight bands repeated across the whole wall is what made the face look like planks.
    STR_A = [0.0] * (SIZE * SIZE)
    STR_P = [0.0] * (SIZE * SIZE)
    STR_T = [0.0] * (SIZE * SIZE)
    STR_F = [1.0] * (SIZE * SIZE)

    def fill_rect(x0: float, y0: int, w: float, h: int, tone: float, proud: float) -> None:
        """Fill a block's area with a slightly domed face, its own tone and its own strata."""
        bs = int(hash01(int(x0), int(y0), 77) * 1000)
        # a third of the blocks show no layering at all, the way a broken face often does
        amp = 0.0 if bs % 3 == 0 else rnd.uniform(0.008, 0.030)
        phase = rnd.uniform(0.0, math.tau)
        tilt = rnd.uniform(-0.16, 0.16)
        freq = rnd.uniform(0.45, 1.35)
        for yy in range(int(y0), int(y0) + int(h)):
            if yy < 0 or yy >= SIZE:
                continue
            fy = (yy - y0) / max(1.0, float(h))
            for k in range(int(round(w))):
                xx = int(x0 + k) % SIZE
                fx = k / max(1.0, w)
                # a stone face is proud in the middle and falls away to its edges
                dome = math.sin(math.pi * min(1.0, max(0.0, fx))) * math.sin(math.pi * min(1.0, max(0.0, fy)))
                idx = yy * SIZE + xx
                H[idx] = proud + 0.10 * dome
                TONE[idx] = tone
                STR_A[idx] = amp
                STR_P[idx] = phase
                STR_T[idx] = tilt
                STR_F[idx] = freq

    # draw courses first, then the tall blocks over them
    for c in courses:
        for b in c["blocks"]:
            fill_rect(b["x0"], c["y0"], b["w"], c["h"], rnd.uniform(-1.0, 1.0), rnd.uniform(0.62, 0.80))
    for t in talls:
        fill_rect(t["x0"], t["y0"], t["w"], t["h"], t["tone"], rnd.uniform(0.68, 0.84))

    # --- joints --------------------------------------------------------------------------------
    # A joint is a groove: the face drops away over about 4 cm on each side and the bottom of the
    # groove is flat. The bevel falls out of the height field itself.
    # A joint is a hole, and a hole is dark all the way down: the floor of the groove sits near
    # zero and the sides climb back to the face over 3-5 cm. Its width varies from 1 cm to 6 cm -
    # one width everywhere is what makes a joint look drawn instead of cut.
    ramp = max(3, int(0.025 * PX_PER_M))

    def groove_v(xc: float, y0: int, h: int, wj: int) -> None:
        for yy in range(y0, min(SIZE, y0 + h)):
            for d in range(-(wj + ramp), wj + ramp + 1):
                t = 0.0
                if abs(d) > wj:
                    t = (abs(d) - wj) / float(ramp)
                # smoothstep: the sides of the groove are stone, not a bevel line
                s2 = t * t * (3.0 - 2.0 * t)
                depth = 0.06 + 0.66 * s2
                idx = yy * SIZE + (int(xc) + d) % SIZE
                H[idx] = min(H[idx], depth)

    def groove_h(yc: int, x0: float, w: float, wj: int) -> None:
        for d in range(-(wj + ramp), wj + ramp + 1):
            yy = yc + d
            if yy < 0 or yy >= SIZE:
                continue
            t = 0.0
            if abs(d) > wj:
                t = (abs(d) - wj) / float(ramp)
            s2 = t * t * (3.0 - 2.0 * t)
            depth = 0.06 + 0.66 * s2
            for k in range(int(round(w))):
                idx = yy * SIZE + int(x0 + k) % SIZE
                H[idx] = min(H[idx], depth)

    # vertical joints: every block boundary of every course, and the tall blocks' own sides
    for c in courses:
        for b in c["blocks"]:
            groove_v(b["x0"], c["y0"], c["h"], rnd.randint(1, max(2, int(0.012 * PX_PER_M))))
    for t in talls:
        groove_v(t["x0"], t["y0"], t["h"], rnd.randint(1, max(2, int(0.012 * PX_PER_M))))
        groove_v(t["x0"] + t["w"], t["y0"], t["h"], rnd.randint(1, max(2, int(0.012 * PX_PER_M))))

    # bed joints, except where a tall block crosses the bed
    for i, c in enumerate(courses[:-1]):
        yb = c["y0"] + c["h"]
        spans = [(t["x0"], t["w"]) for t in talls if t["y0"] == c["y0"]]
        wj = rnd.randint(1, max(2, int(0.012 * PX_PER_M)))
        if not spans:
            groove_h(yb, 0, SIZE, wj)
            continue
        xs = 0
        for (sx, sw) in sorted(spans, key=lambda s: s[0]):
            if sx > xs:
                groove_h(yb, xs, sx - xs, wj)
            xs = max(xs, sx + sw)
        if xs < SIZE:
            groove_h(yb, xs, SIZE - xs, wj)

    # --- chipped edges: notches bitten out of a few block corners -------------------------------
    for _ in range(26):
        c = rnd.choice(courses)
        b = rnd.choice(c["blocks"])
        cx = int(b["x0"] + rnd.choice([0, b["w"]])) % SIZE
        cy = c["y0"] + rnd.choice([0, c["h"]])
        rad = rnd.randint(3, 9)
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if dx * dx + dy * dy > rad * rad:
                    continue
                yy = (cy + dy) % SIZE
                xx = (cx + dx) % SIZE
                idx = yy * SIZE + xx
                H[idx] = min(H[idx], 0.22 + 0.02 * (dx * dx + dy * dy) ** 0.5)

    # --- albedo --------------------------------------------------------------------------------
    px = bytearray(SIZE * SIZE * 4)
    for yy in range(SIZE):
        ri = 0
        for i, c in enumerate(courses):
            if c["y0"] <= yy < c["y0"] + c["h"]:
                ri = i
                break
        bed_warm = 0.06 * math.sin(ri * 1.7)
        for xx in range(SIZE):
            idx = yy * SIZE + xx
            h = H[idx]
            v = 0.50 + 0.15 * TONE[idx]
            # this block's own layering, tilted its own way, broken up so the bands do not run
            # the full width like a machined groove
            amp = STR_A[idx]
            if amp > 0.0:
                ph = (yy + STR_T[idx] * xx) * STR_F[idx] + STR_P[idx]
                brk = 0.45 + 0.55 * fbm(xx * 0.020, yy * 0.020, 31, 3)
                v += amp * math.sin(ph) * brk
            v += 0.05 * (fbm(xx * 0.055, yy * 0.055, 3) - 0.5)
            v += 0.035 * (fbm(xx * 0.24, yy * 0.24, 11) - 0.5)
            v += 0.045 * (hash01(xx, yy, 23) - 0.5)
            # the groove is a hole: dark at the bottom, climbing back to the face smoothly, so it
            # reads as depth and not as a line drawn on the stone
            if h < 0.72:
                t = max(0.0, min(1.0, (h - 0.06) / 0.66))
                sm = t * t * (3.0 - 2.0 * t)
                v *= 0.58 + 0.42 * sm
            # a little light on the upper and left side of every block, where the sun catches the
            # bevel; the shader adds the real relief on top of this
            hx = H[yy * SIZE + (xx + 1) % SIZE]
            hy = H[((yy + 1) % SIZE) * SIZE + xx]
            v += 0.07 * max(0.0, hx - h) - 0.05 * max(0.0, h - hx)
            v += 0.06 * max(0.0, h - hy)
            r = v * (1.0 + bed_warm)
            g = v
            bl = v * (1.02 - bed_warm * 0.5)
            i = idx * 4
            px[i] = max(0, min(255, int(r * 255)))
            px[i + 1] = max(0, min(255, int(g * 255)))
            px[i + 2] = max(0, min(255, int(bl * 255)))
            px[i + 3] = max(0, min(255, int(h * 255)))

    img = Image.frombytes("RGBA", (SIZE, SIZE), bytes(px))
    ip = img.load()

    # Cracks: a few wandering dark lines inside blocks, so the faces are not perfect rectangles.
    def shade(x: int, y: int, add: int) -> None:
        x %= SIZE
        y %= SIZE
        r, g, b, a = ip[x, y]
        ip[x, y] = (max(0, min(255, r + add)), max(0, min(255, g + add)), max(0, min(255, b + add)), a)

    # A wandering dark line reads as a pencil scribble on a wall this size, so the cracks are few,
    # short and shallow: a chip in the stone, not a drawn outline.
    for _ in range(6):
        c = rnd.choice(courses)
        x = rnd.randint(0, SIZE - 1)
        y = rnd.randint(c["y0"] + 8, max(c["y0"] + 9, c["y0"] + c["h"] - 8))
        ang = rnd.uniform(-0.4, 0.4)
        for _s in range(rnd.randint(10, 26)):
            ang += rnd.uniform(-0.14, 0.14)
            x += math.cos(ang)
            y += math.sin(ang)
            shade(int(x), int(y), -11)

    # Damp streaks: water runs down a cut face and leaves darker bands under the joints.
    for _ in range(8):
        x = rnd.randint(0, SIZE - 1)
        c = rnd.choice(courses)
        y = c["y0"] + 4
        for k in range(rnd.randint(20, 90)):
            shade(x + int(2 * math.sin(k * 0.2)), y + k, -10)

    img.save(path)
    print("wrote", path, SIZE, "x", SIZE, "courses(px)=", hs,
          "talls=", len(talls), "blocks=", sum(len(c["blocks"]) for c in courses))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "assets/tex/rock_tile_512.png")
