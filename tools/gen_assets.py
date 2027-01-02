#!/usr/bin/env python3
"""Generates every texture, material and sound of the project.

All assets are original: textures are painted procedurally into small
palettes with ordered dithering (PS1-style), sounds are synthesized.
Deterministic: the same script version always produces the same files.

    python3 tools/gen_assets.py          # from the project root
Needs numpy and Pillow.
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
TEX = ROOT / "assets" / "textures"
MAT = ROOT / "assets" / "materials"
AUD = ROOT / "assets" / "audio"

BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def hexc(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float64)


def bayer(h: int, w: int) -> np.ndarray:
    return np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[:h, :w]


def ramp(v: np.ndarray, colors: list[str], dither: float = 0.8) -> np.ndarray:
    """Maps a scalar field in [0,1] onto a color ramp with ordered dithering."""
    pal = np.stack([hexc(c) for c in colors])
    n = len(colors)
    h, w = v.shape
    x = np.clip(v, 0, 1) * (n - 1) + (bayer(h, w) - 0.5) * dither
    idx = np.clip(np.floor(x + 0.5), 0, n - 1).astype(int)
    return pal[idx]


def vnoise(size: int, cells: int, rng: np.random.Generator, h: int | None = None) -> np.ndarray:
    """Tileable bilinear value noise in [0,1]."""
    h = h or size
    ch = max(1, cells * h // size)
    g = rng.random((ch, cells))
    ys = np.arange(h) * ch / h
    xs = np.arange(size) * cells / size
    y0 = np.floor(ys).astype(int)
    x0 = np.floor(xs).astype(int)
    fy = (ys - y0)[:, None]
    fx = (xs - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    y1 = (y0 + 1) % ch
    x1 = (x0 + 1) % cells
    a = g[y0][:, x0]
    b = g[y0][:, x1]
    c = g[y1][:, x0]
    d = g[y1][:, x1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def fbm(size: int, rng: np.random.Generator, octaves=(4, 8, 16), h: int | None = None) -> np.ndarray:
    out = np.zeros((h or size, size))
    amp, tot = 1.0, 0.0
    for c in octaves:
        out += amp * vnoise(size, c, rng, h)
        tot += amp
        amp *= 0.5
    return out / tot


def write_import(path: Path, text: str) -> None:
    # Godot adds uid/dest to .import files; keep existing ones so ids stay stable.
    if not path.exists():
        path.write_text(text)


def save(name: str, rgb: np.ndarray, alpha: np.ndarray | None = None) -> None:
    img = np.clip(rgb, 0, 255).astype(np.uint8)
    if alpha is not None:
        img = np.dstack([img, (alpha * 255).astype(np.uint8)])
        Image.fromarray(img, "RGBA").save(TEX / f"{name}.png")
    else:
        Image.fromarray(img, "RGB").save(TEX / f"{name}.png")
    # Lossless, no mipmaps: keeps the pixels crisp and stops Godot from
    # switching to VRAM compression when it detects 3D usage.
    write_import(TEX / f"{name}.png.import",
        "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n"
        f"[deps]\n\nsource_file=\"res://assets/textures/{name}.png\"\n\n"
        "[params]\n\ncompress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=0\n"
        "process/fix_alpha_border=true\n"
    )


LIME = ["#5e5039", "#7d6a4c", "#9a8461", "#b39d76", "#c8b48a", "#dacaa0"]
PLASTER = ["#80694f", "#998264", "#ab9473", "#b6a07d", "#c0ad89", "#cbb993", "#d5c49e", "#e0d2ae"]
TERRA = ["#3e1a0e", "#5e2814", "#7c361c", "#a4522e", "#c06a3c", "#d98b55"]
WOOD = ["#2b1d12", "#3f2a19", "#57391f", "#6e4a2a", "#8a6038", "#a07446"]
PAVE = ["#524837", "#665a47", "#766953", "#84765f", "#94866e", "#a1957f", "#b2a488", "#c7b89a"]
EARTH = ["#503b27", "#644b31", "#735738", "#806441", "#8e7048", "#9e8057", "#ad9369", "#c2ac82"]
OLIVE = ["#1c220d", "#2a3214", "#3a4219", "#4b5320", "#5f6a2a", "#7d8036", "#9a9346"]
ROCK = ["#3b362e", "#554d40", "#6f6553", "#8a7e68", "#a3967c", "#bcae90"]
CLAY = ["#6e3b1f", "#8f5130", "#ad6a40", "#c4825a", "#d49b70", "#e2b48a"]
BRONZE = ["#3a2814", "#5c3f1e", "#7f5a2a", "#a87b3a", "#c9953f"]
GOLD = ["#4a3510", "#7a5a1a", "#a87b2a", "#c9953f", "#e0b860", "#f2d68a"]
SEA = ["#1f3442", "#2a4556", "#2f4a5e", "#3b5a6e", "#4f7480", "#5d8a85", "#86a9a6"]


def weathered_stone(rng, blocks, tones, palette):
    """Keep joints one pixel wide. Chips eat into both sides of a worn edge."""
    s = len(blocks)
    grain = rng.random(blocks.shape)
    pits = vnoise(s, 36, rng)
    seam = (blocks != np.roll(blocks, 1, 0)) | (blocks != np.roll(blocks, 1, 1))
    near = np.roll(seam, 1, 0) | np.roll(seam, 1, 1)
    far = np.roll(seam, -1, 0) | np.roll(seam, -1, 1)
    chips = (near & far) | ((near | far) & (pits + grain * 0.3 > 0.92))
    seam |= chips & (grain > 0.58)
    light = np.roll(seam, 1, 0) | np.roll(seam, 1, 1)
    shade = np.roll(seam, -1, 0) | np.roll(seam, -1, 1)
    field = tones[blocks] + (fbm(s, rng, (7, 17, 35)) - 0.5) * 0.38
    field += (pits - 0.5) * 0.12 + (grain - 0.5) * 0.085
    field += light * 0.17 - shade * 0.11
    field[(grain < 0.035) & (pits < 0.38)] -= 0.21
    field[seam] = (0.035 + 0.19 * pits + 0.08 * grain)[seam]
    return ramp(field, palette, dither=0.16)


def limestone(rng):
    s = 128
    y, x = np.indices((s, s))
    blocks = np.zeros_like(x)
    # Stagger the courses across the wrap as well as within a wall.
    for row in range(5):
        bounds = np.array([0, 42, 85]) + rng.integers(-6, 7, 3) + row * 17
        mask = y * 5 // s == row
        blocks[mask] = 3 * row + np.searchsorted(np.sort(bounds % s), x[mask]) % 3
    stone = ["#615039", "#796548", "#8c7555", "#9a8461", "#aa946e", "#b8a27a", "#c8b48a", "#dacaa0"]
    save("limestone", weathered_stone(rng, blocks, rng.uniform(0.41, 0.69, 15), stone))


def column(rng):
    s = 64
    x = np.arange(s)
    flute = 0.45 + 0.28 * np.cos((x % 8) / 8 * 2 * np.pi)
    field = np.tile(flute, (s, 1)) + (fbm(s, rng, (8, 16)) - 0.5) * 0.3
    save("column", ramp(field, LIME))


def plaster(rng):
    s = 128
    wash = fbm(s, rng, (4, 9, 21, 43))
    grain = rng.random((s, s))
    field = 0.61 + (wash - 0.5) * 0.39 + (grain - 0.5) * 0.09
    # Flaking lime exposes the warmer undercoat. Broken rims catch the light.
    bare = wash * 0.52 + vnoise(s, 19, rng) * 0.36 + grain * 0.12 < 0.264
    field[np.roll(bare, 1, 0) & ~bare] += 0.15
    field[bare] -= 0.21
    field[grain < 0.012] -= 0.16
    save("plaster", ramp(field, PLASTER, dither=0.14))


def tree_foliage(rng, name, needles=False, fringe=False):
    s = 128
    y, x = np.indices((s, s))
    layers = fbm(s, rng, (4, 8, 24))
    palette = (["#182b29", "#233932", "#304739", "#435c41", "#536e4d", "#738554", "#96a069"]
               if needles else ["#283729", "#3c4b32", "#52643d", "#697b4a", "#8c975e", "#a9b382", "#c5c89b"])
    field = 0.05 + layers * 0.52
    mask = np.zeros_like(field, dtype=bool)
    # Paired narrow leaves on forked sprays, with light on one side of the blade.
    for _ in range(90 if fringe else 210):
        cx, cy = rng.uniform(0, s, 2)
        angle = rng.uniform(-0.45, 0.45) if needles else rng.uniform(-1.6, 1.6)
        tone = rng.uniform(0.23, 0.68) + (layers[int(cy), int(cx)] - 0.5) * 0.52
        for j in range(6):
            a = angle + (-1 if j % 2 else 1) * rng.uniform(0.26, 0.96)
            dx = (x - cx - np.sin(angle) * j * 2 + 64) % s - 64
            dy = (y - cy + np.cos(angle) * j * 2 + 64) % s - 64
            u = dx * np.cos(a) + dy * np.sin(a)
            v = dx * np.sin(a) - dy * np.cos(a)
            length = rng.uniform(6, 13) if needles else rng.uniform(5, 10)
            blade = (u / 1.8)**2 + ((v - length / 2) / (length / 2))**2 < 1
            field[blade] = tone + 0.14 * (u[blade] < 0) + j * 0.018
            mask |= blade
    rgb = ramp(field, palette, 0.35)
    if fringe:
        radius = ((x - 64) / 64)**2 + ((y - 64) / 64)**2
        mask &= radius < 0.5 + 0.63 * layers
    save(name, rgb, mask if fringe else None)


def shrub_sprig(rng):
    # A fan of reddish stems and paired leaves with a lighter fold.
    img = Image.new("RGBA", (64, 64))
    draw = ImageDraw.Draw(img)
    shades = ["#344831", "#4d643b", "#6a8543", "#88a454", "#adbc67", "#cdd988"]
    for i in (0, 4, 1, 3, 2):
        a = (i - 2) * 0.32 + rng.uniform(-0.09, 0.09)
        axis = np.array([math.sin(a), -math.cos(a)])
        root = np.array([31 + (i - 2) * 2, 63])
        length = 50 - abs(i - 2) * 10 + rng.uniform(-3, 3)
        draw.line([tuple(root), tuple(root + axis * length)], "#827346", 2)
        for j in range(10):
            base = root + axis * length * (0.18 + j * 0.09)
            angle = a + (-1 if j % 2 else 1) * rng.uniform(0.52, 1.22)
            vec = np.array([math.sin(angle), -math.cos(angle)]) * rng.uniform(8, 13)
            side = np.array([-vec[1], vec[0]]) * 0.29
            tone = int(rng.integers(0, 3)) + j // 4
            for sign in (-1, 1):
                edge = base + side * sign
                draw.polygon([tuple(base), tuple(edge + vec * 0.33), tuple(edge + vec * 0.66),
                              tuple(base + vec)], shades[tone + int(sign > 0)])
    pixels = np.asarray(img)
    save("shrub_sprig", pixels[:, :, :3], pixels[:, :, 3] > 0)


def tree_bark(rng):
    s = 64
    x = np.arange(s)[None, :]
    warp = fbm(s, rng, (3, 5, 10))
    grain = (x / s * 12 + warp * 1.85) % 1
    field = 0.38 + fbm(s, rng, (7, 16, 32)) * 0.33 + grain * 0.16
    field[grain < 0.21] -= 0.26
    field[grain > 0.86] += 0.12
    save("tree_bark", ramp(field, ["#30231c", "#47362b", "#604b37", "#786047", "#8d795d", "#ae9873"], 0.46))


def house_tiles(rng):
    # Eight courses of shallow pans. Rounded covers run down the slope.
    s = 128
    y, x = np.indices((s, s))
    u, v = x % 16, y % 16
    pan = rng.uniform(-0.09, 0.09, (8, 8))[y // 16, x // 16]
    dust = fbm(s, rng, (5, 14, 33))
    field = 0.54 + pan + (dust - 0.5) * 0.23 + 0.12 * v / 16
    field += rng.normal(0, 0.033, field.shape)
    field -= 0.13 * np.exp(-((u - 5) / 2.0) ** 2)
    field += np.array([0.06, 0.23, 0.28, 0.12, -0.07, -0.22, -0.06, 0,
                       0, 0, 0, 0, 0, 0, 0.03, -0.13])[u]
    lip = (v + (u <= 4) * 2) % 16
    field[lip == 15] += 0.105
    field[lip == 0] -= 0.33
    field[lip == 1] -= 0.14
    field[(dust < 0.26) & (lip < 4)] -= 0.12
    palette = ["#4c251d", "#673321", "#85412b", "#9d5034", "#b56140",
               "#c7734b", "#d88b60", "#e7a974"]
    save("house_tiles", ramp(field, palette, 0.43))


def roof(rng):
    s = 64
    y, x = np.mgrid[0:s, 0:s]
    row = y // 8
    off = (row % 2) * 4
    u = ((x + off) % 8) / 8
    v = (y % 8) / 8
    tone = rng.uniform(-0.08, 0.08, (8, 8))[row, ((x + off) // 8) % 8]
    field = 0.25 + 0.45 * np.sin(np.pi * u) + 0.25 * v + tone + (vnoise(s, 16, rng) - 0.5) * 0.15
    field[(y % 8) == 0] -= 0.25
    save("roof", ramp(field, TERRA))


def wood_field(rng, s=64):
    y, x = np.mgrid[0:s, 0:s]
    edges = [0]
    while edges[-1] < s - 8:
        edges.append(edges[-1] + int(rng.integers(9, 13)))
    plank = np.zeros(s, int)
    for i, e in enumerate(edges):
        plank[e:] = i
    tones = rng.uniform(-0.1, 0.1, len(edges) + 1)
    n = vnoise(s, 8, rng)
    field = 0.5 + tones[plank][None, :] + 0.13 * np.sin(y * 0.45 + n * 6 + plank[None, :] * 2.1)
    gaps = np.isin(x, edges)
    field[gaps] = 0.05
    return field


def wood(rng):
    save("wood", ramp(wood_field(rng), WOOD))


def door(rng):
    s = 64
    field = wood_field(rng)
    field[10:15, :] += 0.18
    field[49:54, :] += 0.18
    rgb = ramp(field, WOOD)
    for yy in (12, 51):
        for xx in range(6, 64, 13):
            rgb[yy - 1:yy + 1, xx:xx + 2] = hexc("#c9953f")
            rgb[yy + 1, xx:xx + 2] = hexc("#5c3f1e")
    save("door", rgb)


def voronoi(s, n, rng):
    pts = rng.random((n, 2)) * s
    y, x = np.mgrid[0:s, 0:s]
    d = np.full((n, s, s), 1e9)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(x - px)
        dy = np.abs(y - py)
        dx = np.minimum(dx, s - dx)
        dy = np.minimum(dy, s - dy)
        d[i] = np.sqrt(dx * dx + dy * dy)
    order = np.sort(d, axis=0)
    return np.argmin(d, axis=0), order[1] - order[0]


def paving(rng):
    s = 128
    y, x = np.indices((s, s))
    # Jittered courses prevent sliver stones and long uninterrupted joints.
    u = x + 3.2 * vnoise(s, 15, rng)
    v = y + 3.2 * vnoise(s, 15, rng)
    distances = []
    for j, i in np.ndindex(6, 5):
        cx = (i + 0.45 * (j % 2) + rng.uniform(-0.3, 0.3)) * s / 5
        cy = (j + rng.uniform(-0.32, 0.32)) * s / 6
        dx = (u - cx + s/2) % s - s/2
        dy = (v - cy + s/2) % s - s/2
        distances.append(dx**2 + (dy * 1.23)**2)
    blocks = np.argmin(distances, axis=0)
    save("paving", weathered_stone(rng, blocks, rng.uniform(0.41, 0.70, len(distances)), PAVE))


def dig_soil(rng, name, palette, grit):
    """Periodic soil fields. Paint chips across tile edges, with a sunlit lip."""
    n = 128
    y, x = np.indices((n, n))
    broad = fbm(n, rng, (3, 7, 15, 31))
    grain = rng.random((n, n))
    field = 0.62 * broad + 0.24 * vnoise(n, 27, rng) + 0.14 * grain
    if name == "dig_cut":
        # Thin, discontinuous lenses, bowed by the coarser deposits.
        layer = vnoise(n, 9, rng, 512)
        field = field * 0.59 + 0.41 * layer[(4*y + 43*broad).astype(int) % 512, x]
    elif name == "dig_loose":
        clods = vnoise(n, 23, rng)
        field += 0.28 * (clods - 0.5) + 0.19 * (clods - np.roll(clods, 2, axis=0))
    else:
        # The gap between the two closest dry clods traces the hairline cracks.
        u = (x + 14*broad + 2*grain).astype(int) % n
        v = (y + 15*vnoise(n, 6, rng) + 2*grain).astype(int) % n
        _, edge = voronoi(n, 24, rng)
        dry = vnoise(n, 5, rng)
        cracks = (edge[v, u] < 1.65) & (dry > (0.44 if name == "dig_dust" else 0.71))
        field[np.roll(cracks, 1, axis=0)] += 0.1
        field[cracks] -= 0.3
    rgb = ramp(field, palette, dither=0.19)
    for _ in range(grit):
        i, j = rng.integers(n, size=2)
        if broad[i, j] < 0.32:
            continue
        width = rng.choice([1, 1, 1, 2, 2, 3])
        cols = (j + np.arange(width)) % n
        rgb[(i+1) % n, cols] = hexc(palette[1])
        rgb[i, cols] = hexc(palette[rng.choice([2, 5, 6])])
        if width == 3:
            rgb[i-1, cols[1]] = hexc(palette[6])
    save(name, rgb)


def soil_chips(rng, rgb, palette, count):
    s = len(rgb)
    for _ in range(count):
        y, x = rng.integers(s, size=2)
        width = rng.choice([1, 1, 2, 2, 3])
        cols = (x + np.arange(width)) % s
        rgb[(y + 1) % s, cols] = hexc(palette[1])
        rgb[y, cols] = hexc(palette[rng.choice([3, 5, 6])])
        if width == 3:
            rgb[y - 1, cols[1]] = hexc(palette[7])


def earth(rng):
    s = 128
    humus = fbm(s, rng, (4, 9, 18, 38))
    grit = rng.random((s, s))
    clods = vnoise(s, 32, rng)
    field = 0.48 + 0.60 * (humus - 0.5) + 0.13 * (grit - 0.5)
    field += 0.21 * (clods - np.roll(clods, (1, 1), (0, 1)))
    # Fine fissures only break through the driest crusts.
    y, x = np.indices((s, s))
    _, edge = voronoi(s, 68, rng)
    u = (x + 6 * clods).astype(int) % s
    cracks = (edge[y, u] < 1.4) & (humus > 0.59) & (grit > 0.14)
    field[np.roll(cracks, 1, 0)] += 0.12
    field[cracks] -= 0.28
    rgb = ramp(field, EARTH, dither=0.12)
    soil_chips(rng, rgb, EARTH, 105)
    blades(rgb, rng, humus, 90, ["#534529", "#756332", "#928045", "#af9659"], 0.51)
    save("earth", rgb)


def packed_path(rng):
    s = 128
    clay = ["#624832", "#755636", "#886942", "#99784f", "#a8865c", "#b59468", "#c5a778", "#d5bc8e"]
    dust = fbm(s, rng, (4, 9, 21, 43))
    field = 0.55 + 0.55 * (dust - 0.5) + 0.13 * (rng.random((s, s)) - 0.5)
    _, edge = voronoi(s, 45, rng)
    cracks = (edge < 1.15) & (vnoise(s, 9, rng) > 0.69)
    field[cracks] -= 0.23
    field[np.roll(cracks, 1, 0)] += 0.08
    rgb = ramp(field, clay, dither=0.14)
    soil_chips(rng, rgb, clay, 123)
    save("packed_path", rgb)


def blades(rgb, rng, cover, count, palette, threshold):
    """Tiny fans with a shared dark root, wrapping across both tile edges."""
    s = len(rgb)
    colors = np.stack([hexc(c) for c in palette])
    for _ in range(count):
        x, y = rng.integers(s, size=2)
        if cover[y, x] < threshold:
            continue
        lean = rng.uniform(-0.9, 0.65)
        tone = rng.integers(1, len(colors) - 1)
        for slope in (lean - 0.65, lean + 0.58, lean):
            length = rng.integers(2, 5)
            for k in range(1, length):
                j = (x + round(k * slope)) % s
                rgb[y - k, j] = colors[tone + int(k == length - 1)]
        rgb[y, x] = colors[tone - 1]


def grass(rng):
    s = 128
    meadow = ["#34341b", "#434323", "#505126", "#5a5d2b", "#686b32", "#787838", "#8d8846", "#a49b56"]
    cover = fbm(s, rng, (5, 11, 24, 45))
    tufts = vnoise(s, 33, rng)
    field = 0.39 + 0.65 * (cover - 0.5) + 0.26 * (tufts - 0.5)
    field += 0.16 * (tufts - np.roll(tufts, 2, 0)) + 0.1 * (rng.random((s, s)) - 0.5)
    rgb = ramp(field, meadow, dither=0.12)
    bare = cover + 0.18 * tufts < 0.38
    rgb[bare] = ramp(field, EARTH[1:6], dither=0.1)[bare]
    blades(rgb, rng, cover, 410, meadow[:7], 0.32)
    blades(rgb, rng, cover, 72, ["#63592b", "#82743a", "#9b8b46", "#b4a05f"], 0.53)
    save("grass", rgb)


def straw(rng):
    s = 128
    hay = ["#49361f", "#594325", "#684f28", "#765e30", "#856c38", "#967d43", "#a99151", "#c2a867"]
    cover = fbm(s, rng, (4, 9, 21, 43))
    field = 0.43 + 0.69 * (cover - 0.5) + 0.17 * (rng.random((s, s)) - 0.5)
    rgb = ramp(field, hay, dither=0.12)
    blades(rgb, rng, cover, 290, hay[:7], 0.37)
    save("straw", rgb)


def coastal_rock(rng):
    # Broken bedding planes and the pale lower lips of salt pits.
    s = 128
    y, _ = np.indices((s, s))
    stone = fbm(s, rng, (3, 7, 16, 32))
    warp = fbm(s, rng, (4, 8, 24))
    bed = (y / s * 6 + warp * 1.65) % 1
    field = 0.26 + 0.52 * stone + 0.14 * bed + rng.normal(0, 0.047, stone.shape)
    field[(bed < 0.075) & (stone < 0.6)] -= 0.24
    field[(bed > 0.93) & (stone < 0.6)] += 0.12
    pores = vnoise(s, 54, rng) + warp * 0.38 > 1.02
    field[np.roll(pores, 1, axis=0)] += 0.18
    field[pores] -= 0.38
    palette = ["514f48", "706b60", "888274", "a19a86", "bab29a", "d3c8a9", "eadfbd"]
    save("coastal_rock", ramp(field, palette, 0.45))


def rock(rng):
    s = 64
    n = fbm(s, rng, (4, 8, 16))
    ridged = 1 - np.abs(n - 0.5) * 2
    field = 0.25 + 0.6 * n
    field[ridged > 0.93] -= 0.3
    save("rock", ramp(field, ROCK))


def foliage(rng):
    s = 64
    field = np.full((s, s), 0.18)
    for _ in range(160):
        cx, cy = rng.uniform(0, s, 2)
        r = rng.uniform(1.5, 3.2)
        y, x = np.mgrid[0:s, 0:s]
        dx = (x - cx + s / 2) % s - s / 2
        dy = (y - cy + s / 2) % s - s / 2
        m = dx * dx + dy * dy < r * r
        shade = 0.45 + 0.25 * (-(dx + dy) / (2 * r)) + rng.uniform(-0.1, 0.15)
        field[m] = shade[m]
    save("foliage", ramp(field, OLIVE[:6]))


def bark(rng):
    s = 32
    field = 0.45 + (vnoise(s, 4, rng, s) - 0.5) * 0.3
    field += 0.25 * (vnoise(s, 16, rng) - 0.5)
    field = np.repeat(field[:, ::4], 4, axis=1) * 0.6 + field * 0.4
    save("bark", ramp(field, ["#2a231c", "#3d3328", "#524536", "#6a5a46", "#7d6b52"]))


def clay(rng):
    s = 64
    y = np.arange(s)[:, None]
    field = 0.6 + 0.06 * np.sin(y * 1.3) + (fbm(s, rng, (4, 8)) - 0.5) * 0.3
    field = np.broadcast_to(field, (s, s)).copy()
    field[6:10, :] = 0.12
    field[54:56, :] = 0.15
    save("clay", ramp(field, CLAY))


def redfigure(rng):
    s = 64
    black = hexc("#1b1512")
    black2 = hexc("#2c221c")
    orange = hexc("#c0703a")
    orange2 = hexc("#d98b55")
    rgb = np.empty((s, s, 3))
    rgb[:] = black
    rgb[rng.random((s, s)) > 0.85] = black2
    # meander (Greek key) band
    rgb[4:12, :] = orange
    key = ["11111111", "10000001", "10111101", "10100101", "10100001", "10111111"]
    for x0 in range(0, s, 8):
        for ky, line in enumerate(key):
            for kx, ch in enumerate(line):
                if ch == "1" and ky < 6:
                    rgb[5 + ky, x0 + kx] = black
    # two figures in reserved clay
    figs = [
        "..11..", "..11..", ".1111.", "111111", "1.11.1", "..11..", ".1111.", ".1..1.", ".1..1.", "11..11",
    ]
    for fx in (10, 40):
        for fy, line in enumerate(figs):
            for kx, ch in enumerate(line):
                if ch == "1":
                    rgb[22 + fy * 2:24 + fy * 2, fx + kx * 2:fx + kx * 2 + 2] = orange if fy % 3 else orange2
    rgb[50:58, :] = orange
    for x0 in range(0, s, 6):
        rgb[50:56, x0 + 2:x0 + 4] = black
    save("redfigure", rgb)


def bronze(rng):
    s = 32
    field = 0.6 + (fbm(s, rng, (4, 8)) - 0.5) * 0.6
    rgb = ramp(field, BRONZE)
    patina = vnoise(s, 6, rng) > 0.78
    rgb[patina] = ramp(vnoise(s, 16, rng), ["#4d7470", "#5d8a85", "#7aa39b"])[patina]
    save("bronze", rgb)


def gold(rng):
    s = 32
    y, x = np.mgrid[0:s, 0:s]
    r = np.hypot(x - 15.5, y - 15.5) / 16
    field = 0.75 - r * 0.4 + (vnoise(s, 8, rng) - 0.5) * 0.2
    # raised griffin-like relief: a rough blob with a beak stroke
    blob = ((x - 14) ** 2 / 30 + (y - 17) ** 2 / 18) < 1
    field[blob] += 0.2
    field[(y == 10) & (x > 16) & (x < 24)] += 0.25
    field[r > 0.9] = 0.45
    save("coin", ramp(field, GOLD))


def water(rng):
    s = 64
    field = 0.45 + (fbm(s, rng, (2, 4, 8)) - 0.5) * 0.5
    for _ in range(26):
        x, y = rng.integers(0, s, 2)
        ln = int(rng.integers(3, 9))
        for k in range(ln):
            field[y, (x + k) % s] += 0.3
    save("water", ramp(field, SEA))


def cloth(rng):
    s = 64
    x = np.arange(s)
    stripe = np.where((x // 8) % 2 == 0, 0.0, 1.0)
    fold = 0.12 * np.sin(x / 64 * 2 * np.pi * 4)
    base = fbm(s, rng, (4, 8)) * 0.25
    a = ramp(0.45 + fold[None, :] + base, ["#7a5a2a", "#a07a3a", "#c9953f", "#d9ae5c"])
    b = ramp(0.45 + fold[None, :] + base, ["#5e2814", "#7c361c", "#a4522e", "#c06a3c"])
    rgb = np.where(stripe[None, :, None] > 0, b, a)
    save("cloth", rgb)


def basket(rng):
    s = 32
    y, x = np.mgrid[0:s, 0:s]
    over = ((x // 4) + (y // 4)) % 2 == 0
    field = np.where(over, 0.65 - (y % 4) * 0.08, 0.4 - (x % 4) * 0.06)
    field += (vnoise(s, 8, rng) - 0.5) * 0.15
    save("basket", ramp(field, ["#4a3518", "#6b4f26", "#8d6c38", "#ad8a4c", "#c4a464"]))


def figurine(rng):
    s = 32
    field = 0.55 + (fbm(s, rng, (4, 8)) - 0.5) * 0.5
    rgb = ramp(field, CLAY)
    traces = vnoise(s, 12, rng) > 0.86
    rgb[traces] = hexc("#e2d3b5")
    save("figurine", rgb)


GREEK = {
    "Α": ["010", "101", "111", "101", "101"],
    "Β": ["110", "101", "110", "101", "110"],
    "Δ": ["010", "010", "101", "101", "111"],
    "Ε": ["111", "100", "110", "100", "111"],
    "Η": ["101", "101", "111", "101", "101"],
    "Ι": ["010", "010", "010", "010", "010"],
    "Κ": ["101", "110", "100", "110", "101"],
    "Λ": ["010", "010", "101", "101", "101"],
    "Ν": ["101", "111", "111", "101", "101"],
    "Ο": ["111", "101", "101", "101", "111"],
    "Π": ["111", "101", "101", "101", "101"],
    "Ρ": ["110", "101", "110", "100", "100"],
    "Σ": ["111", "100", "010", "100", "111"],
    "Τ": ["111", "010", "010", "010", "010"],
    "Υ": ["101", "101", "010", "010", "010"],
    "Χ": ["101", "101", "010", "101", "101"],
    "Ω": ["010", "101", "101", "010", "111"],
    " ": ["000"] * 5,
}


def inscription(rng):
    w, h = 128, 64
    field = 0.62 + (fbm(w, rng, (8, 16), h) - 0.5) * 0.3
    rgb = ramp(field, LIME)
    lines = ["ΠΑΙΡΙΣΑΔΗΣ", "ΛΕΥΚΩΝΟΣ", "ΑΡΧΩΝ ΒΟΣΠΟΡΟΥ", "ΑΠΟΛΛΩΝΙ"]
    dark, lit = hexc(LIME[0]), hexc(LIME[-1])
    for li, text in enumerate(lines):
        width = len(text) * 8
        x0 = (w - width) // 2
        y0 = 6 + li * 14
        for ci, ch in enumerate(text):
            g = GREEK[ch]
            for gy, row in enumerate(g):
                for gx, bit in enumerate(row):
                    if bit == "1":
                        px, py = x0 + ci * 8 + gx * 2, y0 + gy * 2
                        rgb[py:py + 2, px:px + 2] = dark
                        if py + 2 < h:
                            rgb[py + 2, px:px + 2] = np.maximum(rgb[py + 2, px:px + 2], lit * 0.9)
    save("inscription", rgb)


def sky(rng):
    # Panorama is magnified a lot on screen: smooth bands, no dither, like PS1 skies.
    w, h = 512, 256
    v = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    t = np.clip(v / 0.5, 0, 1)  # 0 = zenith, 1 = horizon
    field = t ** 2.4
    bands = ["#2b4356", "#344f63", "#3f5b6c", "#527077", "#738276", "#9a8a70", "#c08a62",
             "#d8925a", "#e6a466", "#efb678", "#f2c48c"]
    rgb = ramp(field, bands, 0.0)
    clouds = vnoise(w, 12, rng, h)
    for cy, thick, col in ((0.40, 0.012, "#c98a6a"), (0.445, 0.008, "#dba07a"), (0.33, 0.01, "#9a7a6a")):
        streak = (np.abs(v - cy - (clouds - 0.5) * 0.02) < thick) & (clouds > 0.48)
        rgb[streak] = hexc(col)
    rgb[v >= 0.5] = hexc("#d9a774")
    save("sky", rgb)


def sky_panorama(rng, name, bands, field_pow, clouds, stars=0, moon=None):
    """Banded panorama like sky(): no dither, the image is magnified a lot."""
    w, h = 512, 256
    v = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    t = np.clip(v / 0.5, 0, 1)
    rgb = ramp(t ** field_pow, bands, 0.0)
    noise = vnoise(w, 12, rng, h)
    for cy, thick, col in clouds:
        streak = (np.abs(v - cy - (noise - 0.5) * 0.02) < thick) & (noise > 0.48)
        rgb[streak] = hexc(col)
    for _ in range(stars):
        x = int(rng.integers(0, w))
        y = int(rng.integers(0, int(h * 0.42)))
        rgb[y, x] = hexc("#f2ecd8") if rng.random() < 0.7 else hexc("#c8d4f0")
    if moon:
        mx, my, r = moon
        yy, xx = np.mgrid[0:h, 0:w]
        d = np.hypot(xx - mx, (yy - my) * 1.0)
        rgb[d < r + 3] = rgb[d < r + 3] * 0.6 + hexc("#56607a") * 0.4
        rgb[d < r] = hexc("#e8e4d0")
        rgb[(d < r) & (xx > mx + r * 0.35)] = hexc("#c8c4b0")
    rgb[v >= 0.5] = hexc(bands[-1])
    save(name, rgb)


def sky_dusk(rng):
    sky_panorama(rng, "sky_dusk",
                 ["#232a44", "#2e3350", "#3d3a5a", "#57435e", "#7a4c5c", "#a2554e", "#c8603e", "#e07a42", "#ec9452"],
                 2.2, ((0.40, 0.012, "#5e3a48"), (0.445, 0.008, "#7e4248"), (0.33, 0.01, "#3e3450")), stars=25)


def sky_night(rng):
    sky_panorama(rng, "sky_night",
                 ["#070b18", "#0b1122", "#10182e", "#162038", "#1d2842", "#26324c"],
                 1.6, ((0.42, 0.01, "#1a2236"), (0.36, 0.008, "#151c30")), stars=420, moon=(140, 70, 9))


def skin(rng):
    s = 32
    field = 0.55 + (vnoise(s, 4, rng) - 0.5) * 0.25
    save("skin", ramp(field, ["#6e4630", "#8a5a3c", "#a2704c", "#b8865e"]))


def chiton(rng):
    s = 64
    x = np.arange(s)
    folds = 0.5 + 0.18 * np.sin(x / s * 2 * np.pi * 6 + vnoise(s, 4, rng)[0] * 3)
    field = np.tile(folds, (s, 1)) + (fbm(s, rng, (4, 8)) - 0.5) * 0.25
    rgb = ramp(field, ["#7a6a52", "#9a8a6c", "#b8a888", "#d0c2a2", "#e0d4b6"])
    rgb[56:60, :] = hexc("#7c361c")  # woven border
    save("chiton", rgb)


def hair(rng):
    s = 16
    field = 0.5 + (vnoise(s, 4, rng) - 0.5) * 0.5
    save("hair", ramp(field, ["#140e0a", "#22180f", "#33241a"]))


def mud(rng):
    s = 64
    field = 0.5 + (fbm(s, rng, (4, 8, 16)) - 0.5) * 0.6
    field[(np.arange(s)[:, None] % 11 == 0) & (np.ones((1, s)) > 0)] -= 0.2
    save("mud", ramp(field, ["#4a3426", "#634634", "#7c5a42", "#946e52", "#aa8464"]))


def net(rng):
    # Knotted diamond mesh, cut out by alpha (psx_cutout).
    s = 64
    y, x = np.mgrid[0:s, 0:s]
    cord = ((x + y) % 16 < 2) | ((x - y) % 16 < 2)
    knots = ((x + y) % 16 < 3) & ((x - y) % 16 < 3)
    field = 0.45 + vnoise(s, 8, rng) * 0.3 + knots * 0.15
    rgb = ramp(field, ["#3a3226", "#55493a", "#6e624e", "#857a63"], dither=0.0)
    alpha = (cord | knots).astype(np.float32)
    alpha[rng.random((s, s)) < 0.015] = 0.0  # a few torn strands
    save("net", rgb, alpha)


def fish(rng):
    # Silver flank, dark back, scale rows; v runs back (0) to belly (1).
    s = 32
    y, x = np.mgrid[0:s, 0:s]
    field = 0.25 + 0.6 * (y / s) + 0.08 * np.sin(x * 1.6 + (y % 4) * 1.2) + (vnoise(s, 4, rng) - 0.5) * 0.15
    save("fish", ramp(field, ["#1e2a30", "#34474e", "#5e7378", "#8fa3a2", "#b9c6c0", "#d8ddd2"]))


def sand(rng):
    # The long axes of the little ridges follow the waterline. All phases tile.
    s = 128
    y, x = np.indices((s, s)) * (math.tau / s)
    beds = fbm(s, rng, (4, 8, 16, 32))
    bend = 1.6 * np.sin(y + x) + 0.8 * np.cos(3 * y - x)
    ripples = np.sin(12 * x + bend + 4 * beds)
    grit = rng.random((s, s))
    field = 0.58 + 0.39 * (beds - 0.5) + 0.10 * ripples * vnoise(s, 6, rng)
    field += (grit - 0.5) * 0.11
    field[grit < 0.028] -= 0.24
    field[grit > 0.982] += 0.26
    save("sand", ramp(field, ["#87664c", "#a88662", "#bc9970", "#ceae80",
                              "#dcbe91", "#e8d1a5", "#f7e7c7"], 0.46))


def shingle(rng):
    # Rounded pebbles, bands of crushed shells and dark seams between stones.
    s = 128
    y, x = np.indices((s, s))
    bed = fbm(s, rng, (6, 12, 24))
    rgb = ramp(bed, ["#79614d", "#9e805e", "#b99c76", "#d6b98c", "#ead4b0"])
    for _ in range(830):
        cx, cy = rng.integers(s, size=2)
        r = rng.uniform(0.7, 2.8)
        dx = ((x - cx + 64) % s - 64) / r
        dy = ((y - cy + 64) % s - 64) / (r * rng.uniform(0.55, 1.35))
        inside = dx * dx + dy * dy < 1
        color = hexc(rng.choice(["#b17f61", "#c7a582", "#78665b", "#94897b", "#e3cda3", "#f8edd4"]))
        rgb[inside] = color * np.where((dx + dy)[inside, None] < -0.5, 1.14, 0.88)
        rgb[np.roll(inside, 1, axis=0) & ~inside] *= 0.77
    save("shingle", rgb)


def feather(rng):
    # Rows of rounded feather tips, light; tinted per breed in MATERIALS.
    s = 32
    y, x = np.mgrid[0:s, 0:s]
    row = y // 4
    tip = ((x + row * 2) % 6 - 2.5) ** 2 / 6.0 + (y % 4) / 4.0
    field = 0.75 - 0.35 * (tip > 1.0) + (vnoise(s, 4, rng) - 0.5) * 0.2
    save("feather", ramp(field, ["#8a7e6c", "#b4aa96", "#d6ccb6", "#ece4d0"]))


def fleece(rng):
    # Curly sheepskin: cream locks with grey-brown shadows.
    s = 32
    field = 0.55 + (vnoise(s, 8, rng) - 0.5) * 0.5 + (rng.random((s, s)) - 0.5) * 0.18
    save("fleece", ramp(field, ["#6e6250", "#9a8c74", "#c2b496", "#dccfb2", "#ece2c8"]))


def worn(rng):
    # Stone polished smooth by centuries of feet: pale, even, with a ragged
    # dithered edge (cut out by alpha) so it melts into the paving around it.
    s = 64
    y, x = np.mgrid[0:s, 0:s]
    r = np.hypot((x - s / 2) / (s / 2), (y - s / 2) / (s / 2))
    edge = r + (vnoise(s, 6, rng) - 0.5) * 0.5
    field = 0.6 + (vnoise(s, 4, rng) - 0.5) * 0.15
    rgb = ramp(field, ["#a89b80", "#bfb193", "#d2c4a4", "#ded2b4"], dither=0.3)
    alpha = (edge < 0.8).astype(np.float32)
    alpha[(edge >= 0.65) & (edge < 0.8) & (bayer(s, s) > 0.5)] = 0.0  # dithered rim
    save("worn", rgb, alpha)


def fur(rng):
    # Short tan dog's coat with darker streaks.
    s = 32
    y, x = np.mgrid[0:s, 0:s]
    streak = 0.08 * np.sin(x * 0.9 + vnoise(s, 4, rng) * 4)
    field = 0.55 + streak + (rng.random((s, s)) - 0.5) * 0.2
    save("fur", ramp(field, ["#4a3220", "#6e4a2c", "#8c6238", "#a87a48", "#c09060"]))


def dark(rng):
    s = 16
    save("dark", ramp(0.4 + vnoise(s, 4, rng) * 0.3, ["#140f0b", "#1f1813", "#2a211a"]))


def white(rng):
    save("white", np.full((8, 8, 3), 255.0))


TEXTURES = [limestone, column, plaster, roof, wood, door, paving, earth, grass, rock, foliage, bark,
            clay, redfigure, bronze, gold, water, cloth, basket, figurine, inscription, sky, dark, white]

# Screen-filling surfaces swim too much with full affine mapping.
AFFINE = {"path": 0.25, "sand": 0.25, "sand_wet": 0.25, "earth": 0.25, "grass": 0.25, "rock": 0.4, "coastal_rock": 0.15, "house_tiles": 0.12, "paving": 0.5, "distant_land": 0.0, "steppe_field": 0.16}
AFFINE.update(dig_dust=0.12, dig_floor=0.08, dig_cut=0.15, dig_loose=0.2)

# name: (shader, texture, tint, uv_scale)
MATERIALS = {
    "dig_dust": ("psx_lit", "dig_dust", "#ffffff", (0.31, 0.31)),
    "dig_floor": ("psx_lit", "dig_floor", "#ffffff", (0.47, 0.47)),
    "dig_cut": ("psx_lit", "dig_cut", "#ffffff", (0.62, 0.85)),
    "dig_loose": ("psx_lit", "dig_loose", "#ffffff", (1.1, 1.1)),
    "limestone": ("psx_lit", "limestone", "#ffffff", (0.5, 0.5)),
    "column": ("psx_lit", "column", "#ffffff", (1.0, 0.5)),
    "plaster": ("psx_lit", "plaster", "#ffffff", (0.4, 0.4)),
    "house_tiles": ("psx_lit", "house_tiles", "#ffffff", (1.0, 1.0)),
    "roof": ("psx_lit", "roof", "#ffffff", (0.5, 0.5)),
    "wood": ("psx_lit", "wood", "#ffffff", (0.6, 0.6)),
    "door": ("psx_lit", "door", "#ffffff", (1.0, 1.0)),
    "paving": ("psx_lit", "paving", "#ffffff", (0.35, 0.35)),
    "earth": ("psx_lit", "earth", "#ffffff", (0.22, 0.22)),
    "grass": ("psx_lit", "grass", "#ffffff", (0.24, 0.24)),
    "ground": ("psx_ground", "earth", "#ffffff", (0.22, 0.22)),
    # Dry steppe grass: the golden straw west of town.
    "steppe": ("psx_lit", "straw", "#ffffff", (0.18, 0.18)),
    "coastal_rock": ("psx_lit", "coastal_rock", "#ffffff", (0.46, 0.46)),
    "rock": ("psx_lit", "rock", "#ffffff", (0.3, 0.3)),
    "foliage": ("psx_lit", "olive_leaf", "#ffffff", (0.68, 0.68)),
    "shrub_sprig": ("psx_cutout", "shrub_sprig", "#ffffff", (1.0, 1.0)),
    "shrub_leaf": ("psx_lit", "olive_leaf", "#ffffff", (1.6, 1.6)),
    "olive_spray": ("psx_cutout", "olive_spray", "#ffffff", (1.0, 1.0)),
    "tree_bark": ("psx_lit", "tree_bark", "#ffffff", (1.0, 0.66)),
    "leaves_static": ("psx_lit", "foliage", "#ffffff", (0.8, 0.8)),
    # dark and green: a lighter grey-green went chalk-white in the low sun
    "cypress": ("psx_lit", "cypress_leaf", "#ffffff", (0.76, 0.63)),
    "bark": ("psx_lit", "bark", "#ffffff", (1.0, 0.5)),
    "clay": ("psx_lit", "clay", "#ffffff", (1.0, 1.0)),
    "redfigure": ("psx_lit", "redfigure", "#ffffff", (1.0, 1.0)),
    "bronze": ("psx_lit", "bronze", "#ffffff", (1.0, 1.0)),
    # Weathered bronze for statues: the same texture, tinted down and tiled fine,
    # so the patina reads as mottling and not as teal blotches a hand wide.
    "bronze_old": ("psx_lit", "bronze", "#6f6a52", (0.45, 0.45)),
    "gold": ("psx_lit", "coin", "#ffffff", (1.0, 1.0)),
    # Knucklebones: flat ivory, no texture, so a bone the size of a thumb reads
    # as bone and not as a chip of the paving it lies on.
    "bone": ("psx_lit", "white", "#d5c9a8", (1.0, 1.0)),
    "cloth": ("psx_lit", "cloth", "#ffffff", (0.5, 0.5)),
    "sail": ("psx_sail", "cloth", "#c8b8a0", (0.3, 0.3)),
    "hull": ("psx_lit", "wood", "#6a5a4a", (0.4, 0.4)),
    "basket": ("psx_lit", "basket", "#ffffff", (1.0, 1.0)),
    "figurine": ("psx_lit", "figurine", "#ffffff", (1.0, 1.0)),
    "inscription": ("psx_lit", "inscription", "#ffffff", (1.0, 1.0)),
    "dark": ("psx_lit", "dark", "#ffffff", (1.0, 1.0)),
    "distant_land": ("psx_lit", "earth", "#8a8070", (0.01, 0.01)),
    "marker": ("psx_unlit", "white", "#e8b34a", (1.0, 1.0)),
    "fire": ("psx_unlit", "white", "#ffb347", (1.0, 1.0)),
    "flame": ("psx_unlit", "white", "#ffd27a", (1.0, 1.0)),
    "skin": ("psx_lit", "skin", "#ffffff", (2.0, 2.0)),
    "chiton": ("psx_lit", "chiton", "#ffffff", (1.0, 1.0)),
    "chiton_dark": ("psx_lit", "chiton", "#a08a78", (1.0, 1.0)),
    # dyed cloth for the townspeople: madder, woad, ochre, as the dyers had
    "chiton_red": ("psx_lit", "chiton", "#c48068", (1.0, 1.0)),
    "chiton_blue": ("psx_lit", "chiton", "#8c9cb4", (1.0, 1.0)),
    "chiton_ochre": ("psx_lit", "chiton", "#d0b070", (1.0, 1.0)),
    "hem": ("psx_lit", "white", "#7c361c", (1.0, 1.0)),
    "trough_water": ("psx_lit", "white", "#3d5f70", (1.0, 1.0)),
    # The red cloth hung between two columns of the stoa: tied at the top, the hem free.
    "banner_red": ("psx_banner", "white", "#a8412f", (1.0, 1.0)),
    # Grey lead, for anchor stocks and the like.
    "lead": ("psx_lit", "white", "#6e7276", (1.0, 1.0)),
    "belt": ("psx_lit", "white", "#3a2618", (1.0, 1.0)),
    "face_bare": ("psx_lit", "face_bare", "#ffffff", (1.0, 1.0)),
    "face_short": ("psx_lit", "face_short", "#ffffff", (1.0, 1.0)),
    "face_beard": ("psx_lit", "face_beard", "#ffffff", (1.0, 1.0)),
    "face_woman": ("psx_lit", "face_woman", "#ffffff", (1.0, 1.0)),
    "hair": ("psx_lit", "hair", "#ffffff", (2.0, 2.0)),
    "mud": ("psx_lit", "mud", "#ffffff", (0.5, 0.5)),
    "sand": ("psx_lit", "sand", "#ffffff", (0.25, 0.25)),
    "sand_wet": ("psx_lit", "sand", "#8f8476", (0.25, 0.25)),
    "hen": ("psx_lit", "feather", "#c0864e", (1.0, 1.0)),
    "hen_white": ("psx_lit", "feather", "#ffffff", (1.0, 1.0)),
    "rooster": ("psx_lit", "feather", "#8a4a26", (1.0, 1.0)),
    "rooster_tail": ("psx_lit", "feather", "#2c3a2e", (1.0, 1.0)),
    "comb": ("psx_lit", "white", "#b42a1e", (1.0, 1.0)),
    "beak": ("psx_lit", "white", "#d8a440", (1.0, 1.0)),
    "fleece": ("psx_lit", "fleece", "#ffffff", (2.0, 2.0)),
    "worn": ("psx_cutout", "worn", "#ffffff", (1.0, 1.0)),
    "fur": ("psx_lit", "fur", "#ffffff", (2.0, 2.0)),
    "pigeon": ("psx_lit", "feather", "#8c93a2", (1.0, 1.0)),
    "wisp": ("psx_unlit", "white", "#bfe6ff", (1.0, 1.0)),
    "mask": ("psx_lit", "white", "#e6d8b8", (1.0, 1.0)),
    "mask_ochre": ("psx_lit", "white", "#c08a46", (1.0, 1.0)),
    "bread": ("psx_lit", "clay", "#e0b070", (1.0, 1.0)),
    "dough": ("psx_lit", "white", "#e6dcc0", (1.0, 1.0)),
    "path": ("psx_lit", "packed_path", "#ffffff", (0.25, 0.25)),
    "robe": ("psx_ghost", "cloth", "#3a3640", (0.5, 0.5)),
    "void": ("psx_ghost", "white", "#000000", (1.0, 1.0)),  # lit black stays black
    "window_glow": ("psx_lamp", "white", "#ffc46a", (1.0, 1.0)),
    "net": ("psx_cutout", "net", "#ffffff", (1.5, 1.5)),
    "fish": ("psx_lit", "fish", "#ffffff", (1.0, 1.0)),
    "water": ("psx_water", "water", "#ffffff", (1.0, 1.0)),
    # Dyed cloth for the market: flat colours on the white texture, so striped
    # awnings read at 640x360 without spending a texture out of the PS1 budget.
    "awning_red": ("psx_lit", "white", "#a8412f", (1.0, 1.0)),
    "awning_blue": ("psx_lit", "white", "#31527d", (1.0, 1.0)),
    "awning_cream": ("psx_lit", "white", "#d9c9a6", (1.0, 1.0)),
    "ribbon": ("psx_lit", "white", "#c66a34", (1.0, 1.0)),
    # The finds' own faces (drawn from their historical models, see the generators).
    "stater": ("psx_lit", "stater", "#ffffff", (1.0, 1.0)),
    "amphora_stamp": ("psx_lit", "amphora_stamp", "#ffffff", (1.0, 1.0)),
    "kerch_sherd": ("psx_lit", "kerch_sherd", "#ffffff", (1.0, 1.0)),
    "stag_plaque": ("psx_lit", "stag_plaque", "#ffffff", (1.0, 1.0)),
    "terracotta_goddess": ("psx_lit", "terracotta_goddess", "#ffffff", (1.0, 1.0)),
    # The mould's hollow: the same figure, dark - the negative it was pressed in.
    "mould_hollow": ("psx_lit", "terracotta_goddess", "#6a4030", (1.0, 1.0)),
    "marble_face": ("psx_lit", "marble_face", "#ffffff", (1.0, 1.0)),
    # The steppe in the wind (psx_sway): its blades lean with the gusts, and the
    # straw sheet over the plain only lightens as a gust runs over it.
    "steppe_sway": ("psx_sway", "straw", "#ffffff", (0.15, 0.15)),
    "steppe_field": ("psx_sway", "straw", "#ffffff", (0.18, 0.18)),
    # The priest's dark vestment: the robe's cloth and colour on the ordinary lit
    # shader. "robe" is psx_ghost (the dream's shrouded figure, which dissolves);
    # on a living man it left his body to the instance-uniform fade.
    "vestment": ("psx_lit", "cloth", "#3a3640", (0.5, 0.5)),
    # Hair that is not black (brown, chestnut, fair, grey, white): the pale
    # fleece, coloured per person by vertex tint (Figure). "hair" is near black
    # and no tint can lighten it.
    "hair_pale": ("psx_lit", "fleece", "#ffffff", (2.0, 2.0)),
    # The figures' sheet (figure_atlas()): each part keeps its own material's
    # tint and scale, carried per vertex; the tile comes in CUSTOM0 (psx_atlas).
    "figure_atlas": ("psx_atlas", "figure_atlas", "#ffffff", (1.0, 1.0)),
}
# psx_sway materials: (lean of a tip in a full gust in m, lightening, rooted)
SWAY = {"steppe_sway": (0.32, 0.3, True), "steppe_field": (0.0, 0.26, False)}
BRANCH_SWAY = {"olive_spray": 0.05, "foliage": 0.033, "cypress": 0.022}


def materials():
    for name, (shader, tex, tint, uv) in MATERIALS.items():
        c = hexc(tint) / 255
        ground = name == "ground"
        steps = 6 if ground else 3
        (MAT / f"{name}.tres").write_text(
            f"[gd_resource type=\"ShaderMaterial\" load_steps={steps} format=3]\n\n"
            f"[ext_resource type=\"Shader\" path=\"res://assets/shaders/{shader}.gdshader\" id=\"1_s\"]\n"
            f"[ext_resource type=\"Texture2D\" path=\"res://assets/textures/{tex}.png\" id=\"2_t\"]\n"
            + ('[ext_resource type="Texture2D" path="res://assets/textures/grass.png" id="3_g"]\n' if ground else "")
            + ('[ext_resource type="Texture2D" path="res://assets/textures/sand.png" id="4_s"]\n'
               '[ext_resource type="Texture2D" path="res://assets/textures/shingle.png" id="5_p"]\n' if ground else "")
            + "\n[resource]\n"
            f"resource_name = \"{name}\"\n"
            "shader = ExtResource(\"1_s\")\n"
            "shader_parameter/albedo_tex = ExtResource(\"2_t\")\n"
            f"shader_parameter/tint = Color({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}, 1)\n"
            f"shader_parameter/uv_scale = Vector2({uv[0]}, {uv[1]})\n"
            + ('shader_parameter/grass_tex = ExtResource("3_g")\n' if ground else "")
            + ('shader_parameter/sand_tex = ExtResource("4_s")\nshader_parameter/shingle_tex = ExtResource("5_p")\n' if ground else "")
            + (f"shader_parameter/affine_amount = {AFFINE[name]}\n" if name in AFFINE else "")
            + (f"shader_parameter/branch_sway = {BRANCH_SWAY[name]}\n" if name in BRANCH_SWAY else "")
            + (f"shader_parameter/sway = {SWAY[name][0]}\nshader_parameter/shimmer = {SWAY[name][1]}\n"
               f"shader_parameter/rooted = {'true' if SWAY[name][2] else 'false'}\n" if name in SWAY else "")
        )


# ---------------------------------------------------------------- audio

SR = 22050


LOOPS = {"wind", "waves", "fire", "dream_drone", "market", "wheel", "cicada", "symposium", "chorus", "rain", "gale",
         "music_title", "hoop", "lapping", "breakers", "leaves", "crickets"}


def write_wav(name: str, x: np.ndarray) -> None:
    if not np.isfinite(x).all() or not np.any(np.abs(x) > 1 / 32000):
        raise ValueError(f"{name}: invalid or silent audio")
    x = np.clip(x, -1, 1)
    data = (x * 32000).astype("<i2").tobytes()
    with wave.open(str(AUD / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    # Ambient beds loop seamlessly (they are filtered circularly); one-shots do not.
    loop = name in LOOPS
    write_import(AUD / f"{name}.wav.import",
        "[remap]\n\nimporter=\"wav\"\ntype=\"AudioStreamWAV\"\n\n"
        f"[deps]\n\nsource_file=\"res://assets/audio/{name}.wav\"\n\n"
        "[params]\n\nforce/8_bit=false\nforce/mono=true\nforce/max_rate=false\n"
        f"edit/trim=false\nedit/normalize=false\nedit/loop_mode={2 if loop else 0}\n"
        "edit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=0\n"
    )


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    # FFT brick-wall with a soft edge: fast and loop-safe for periodic signals.
    f = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (freqs / cutoff) ** 4)
    return np.fft.irfft(f, len(x))


def bandpass(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    f = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    f *= (1 / (1 + (freqs / hi) ** 4)) * (1 - 1 / (1 + (freqs / lo) ** 4))
    return np.fft.irfft(f, len(x))


def norm(x: np.ndarray, peak: float = 0.8) -> np.ndarray:
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def periodic_env(n: int, cycles: int, rng, sharp: float = 2.0) -> np.ndarray:
    t = np.arange(n) / n
    env = np.zeros(n)
    for k in range(1, 4):
        env += rng.uniform(0.3, 1.0) * np.sin(2 * np.pi * cycles * k * t + rng.uniform(0, 6.28)) / k
    env = (env - env.min()) / (env.max() - env.min())
    return env ** sharp


def wind(rng):
    n = SR * 16
    noise = rng.standard_normal(n)
    # FFT filtering is circular, so the result loops seamlessly.
    low = lowpass(noise, 500)
    whistle = bandpass(noise, 700, 1100)
    env = 0.35 + 0.65 * periodic_env(n, 2, rng, 1.5)
    env2 = periodic_env(n, 3, rng, 3.0)
    write_wav("wind", norm(low * env + 0.25 * whistle * env2, 0.6))


def waves(rng):
    n = SR * 18
    noise = rng.standard_normal(n)
    t = np.arange(n) / n
    swell = np.zeros(n)
    for k in range(3):  # 3 breakers per loop, slightly irregular
        c = (k + rng.uniform(0.1, 0.3)) / 3
        d = (t - c) % 1
        swell += np.where(d < 0.12, d / 0.12, np.exp(-(d - 0.12) * 9)) * rng.uniform(0.7, 1.0)
    crash = lowpass(noise, 2200) * swell
    rumble = lowpass(noise, 180) * (0.5 + 0.5 * swell)
    write_wav("waves", norm(crash + 0.8 * rumble, 0.7))


def gull(rng, idx):
    dur = rng.uniform(0.9, 1.4)
    n = int(SR * dur)
    out = np.zeros(n + SR // 2)
    calls = int(rng.integers(2, 4))
    pos = 0
    for _ in range(calls):
        ln = int(SR * rng.uniform(0.22, 0.35))
        t = np.arange(ln) / SR
        f0 = rng.uniform(1300, 1600)
        f = f0 + 500 * np.exp(-t * 18) - 350 * t / t[-1]
        phase = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sin(phase) + 0.5 * np.sin(2 * phase + 0.4) + 0.25 * np.sin(3 * phase)
        tone *= np.minimum(1, t / 0.02) * np.exp(-t * 5)
        tone += 0.15 * rng.standard_normal(ln) * np.exp(-t * 8)
        out[pos:pos + ln] += tone
        pos += ln + int(SR * rng.uniform(0.05, 0.15))
    write_wav(f"gull_{idx}", norm(bandpass(out, 600, 5000), 0.5))


def cluck(rng, idx):
    # A hen's few low, nasal clucks.
    out = np.zeros(int(SR * 0.9))
    pos = 0
    for _ in range(int(rng.integers(2, 5))):
        ln = int(SR * rng.uniform(0.06, 0.1))
        t = np.arange(ln) / SR
        f = rng.uniform(380, 520) * (1 + 0.25 * np.exp(-t * 40))
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sign(np.sin(ph)) * 0.4 + np.sin(2 * ph) * 0.5 + np.sin(3 * ph) * 0.3
        tone *= np.minimum(1, t / 0.008) * np.exp(-t * 30)
        out[pos:pos + ln] += tone
        pos += ln + int(SR * rng.uniform(0.07, 0.16))
    write_wav(f"cluck_{idx}", norm(bandpass(out, 300, 3500), 0.45))


def squawk(rng):
    # Alarm: a rising, rough cackle while scattering.
    ln = int(SR * 0.7)
    t = np.arange(ln) / SR
    f = 700 + 500 * np.abs(np.sin(t * 2 * np.pi * 7))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.4 * rng.standard_normal(ln) * 0.5
    tone *= np.minimum(1, t / 0.02) * np.exp(-t * 3.5) * (0.6 + 0.4 * np.sign(np.sin(t * 2 * np.pi * 9)))
    write_wav("squawk", norm(bandpass(tone, 400, 4500), 0.5))


def dream_drone(rng):
    """Seamless 24 s bed for the dream: a low D and its fifth beating slowly,
    with a breath of filtered noise. Every partial has a whole number of
    cycles in the loop and the noise is filtered circularly, so it loops."""
    dur = 24.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for f, a in ((36.75, 1.0), (55.125, 0.55), (73.5, 0.35), (110.25, 0.12)):
        f = round(f * dur) / dur  # whole cycles per loop
        beat = 1.0 + 0.25 * np.sin(2 * np.pi * (3 / dur) * t + rng.uniform(0, 6.28))
        out += a * np.sin(2 * np.pi * f * t) * beat
    breath = lowpass(rng.standard_normal(n), 300) * (0.6 + 0.4 * np.sin(2 * np.pi * (2 / dur) * t))
    out += 2.5 * breath
    write_wav("dream_drone", norm(out, 0.6))


def dog_howl(rng):
    """A dog howling far off: a long rising and falling cry with vibrato,
    softened and smeared as if heard through fog."""
    dur = 3.2
    n = int(SR * dur)
    t = np.arange(n) / SR
    contour = 470 + 230 * np.sin(np.pi * np.clip(t / 2.6, 0, 1)) ** 0.7 - 60 * np.clip((t - 2.0) / 1.0, 0, 1)
    f = contour * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)
    env = np.clip(t / 0.35, 0, 1) * np.clip((dur - t) / 0.9, 0, 1)
    tone *= env
    tone += 0.08 * lowpass(rng.standard_normal(n), 1500) * env
    write_wav("dog_howl", norm(reverb(bandpass(tone, 250, 2400), rng, 2.4, 0.5), 0.5))


def step(rng, idx, kind):
    """A footfall, and the two grounds must not be mistakable for one another.

    Paving rings: a bright tick, then the slab's own short ring, and a thump
    underneath it. Earth takes the tick away: a low thud with a scatter of grit,
    softer and a little longer. A sandal on stone is the loudest thing in the
    two sets; on the dry ground it is the quietest."""
    n = int(SR * 0.18)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    if kind == "stone":
        # A sole on a slab. The flat slap of the foot, a whisper of bright edge,
        # the body of the slab and one damped ring - the ring is the stone's own
        # voice, so the four takes must not share it: same ring on every step and
        # the walk turns into one sound repeated. Body, ring and the slap's band
        # come from the take's index, the ring gets a breath of jitter.
        lo, hi = ((330.0, 2700.0), (400.0, 3050.0), (360.0, 2850.0), (305.0, 2600.0))[idx % 4]
        slap = bandpass(noise, lo, hi) * np.exp(-t * 58)
        edge = bandpass(noise, 1800, 5000) * np.exp(-t * 260)
        body = np.sin(2 * np.pi * (118.0, 146.0, 130.0, 158.0)[idx % 4] * t) * np.exp(-t * 60)
        ring = np.sin(2 * np.pi * ((742.0, 806.0, 688.0, 768.0)[idx % 4] + rng.uniform(-6.0, 6.0)) * t)
        ring *= np.exp(-t * (30.0, 26.0, 34.0, 28.0)[idx % 4])
        x = slap + 0.08 * edge + 0.55 * body + 0.3 * ring
        write_wav(f"step_{kind}_{idx}", norm(x * np.minimum(1.0, (0.18 - t) / 0.02), 0.62))
    else:
        # the pitch varies by index rather than by draw: the generator's shared
        # stream has to stay where the old steps left it
        thump = np.sin(2 * np.pi * (62.0, 74.0, 68.0, 82.0)[idx % 4] * t) * np.exp(-t * 26)
        body = lowpass(noise, 380) * np.exp(-t * 22)
        grit = (rng.random(n) > 0.994) * rng.standard_normal(n) * np.exp(-t * 9)
        x = 0.85 * thump + 0.8 * body + 0.35 * bandpass(grit, 900, 4000)
        write_wav(f"step_{kind}_{idx}", norm(x * np.minimum(1.0, (0.18 - t) / 0.04), 0.30))


def fire(rng):
    n = SR * 8
    noise = rng.standard_normal(n)
    roar = lowpass(noise, 300) * 0.6
    crackle = np.zeros(n)
    for _ in range(140):
        p = int(rng.integers(0, n - 400))
        ln = int(rng.integers(40, 300))
        crackle[p:p + ln] += rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln / 4)) * rng.uniform(0.3, 1)
    write_wav("fire", norm(roar + bandpass(crackle, 1000, 7000), 0.6))


def market(rng):
    """The murmur of a market: voices too far off to make out, as one bed.
    Every gate closes a whole number of cycles over the loop, so the join is
    inaudible."""
    dur = 12.0
    n = SR * int(dur)
    t = np.arange(n) / SR
    voices = np.zeros(n)
    for i in range(8):
        # each voice is a narrow band of noise, opened and closed by a slow gate
        f = rng.uniform(180, 650) if i % 2 == 0 else rng.uniform(900, 2300)
        band = bandpass(rng.standard_normal(n), f * 0.8, f * 1.25)
        cycles = int(rng.integers(2, 9))
        gate = 0.5 + 0.5 * np.sin(2 * np.pi * cycles * t / dur + rng.uniform(0, 2 * np.pi))
        voices += band * (gate ** 2) * rng.uniform(0.35, 1.0)
    rumble = lowpass(rng.standard_normal(n), 200) * 0.5
    write_wav("market", norm(voices * 0.6 + rumble, 0.4))


def cicada(rng):
    """Cicadas in the dry grass on the hill: three of them, each a shrill
    carrier chopped by its own pulse rate, swelling and fading as the afternoon
    wears on. Every frequency closes a whole number of cycles over the loop and
    the noise is filtered circularly, so the bed loops without a seam."""
    dur = 12.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for f, rate, gain in ((4300.0, 88.0, 1.0), (5150.0, 71.0, 0.45), (3720.0, 131.0, 0.3)):
        cycles = round(f * dur)
        pulse = 0.5 + 0.5 * np.sin(2 * np.pi * round(rate * dur) * t / dur + rng.uniform(0, 2 * np.pi))
        swell = 0.55 + 0.45 * np.sin(2 * np.pi * round(rng.uniform(2.0, 4.0) * dur) * t / dur
                                       + rng.uniform(0, 2 * np.pi))
        body = np.sin(2 * np.pi * cycles / dur * t) + 0.35 * np.sin(2 * np.pi * 2 * cycles / dur * t)
        out += gain * body * pulse ** 8 * swell
    air = bandpass(rng.standard_normal(n), 2500, 8000) * 0.1
    write_wav("cicada", norm(bandpass(out + air, 2200, 8000), 0.45))


def market_cry(rng):
    """One shout across the square: a syllable with a formant, then gone."""
    n = int(SR * 0.7)
    t = np.arange(n) / SR
    f0 = rng.uniform(150, 210)
    sweep = f0 * (1.0 + 0.35 * np.minimum(t / 0.22, 1.0) - 0.25 * np.maximum(0.0, t - 0.3))
    phase = 2 * np.pi * np.cumsum(sweep) / SR
    voice = np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.3 * np.sin(3 * phase)
    env = np.exp(-t * 3.4) * (1 - np.exp(-t * 45))
    write_wav("market_cry", norm(bandpass(voice * env, 600, 2400), 0.4))


def wheel(rng):
    """The potter's wheel: a soft thump each half turn and wet clay slapped on."""
    dur = 2.4
    n = int(SR * dur)
    out = np.zeros(n)
    ln = int(SR * 0.22)
    tt = np.arange(ln) / SR
    for k in range(2):
        thump = np.sin(2 * np.pi * 72 * tt) * np.exp(-tt * 18) * 0.55
        slap = bandpass(rng.standard_normal(ln), 300, 1500) * np.exp(-tt * 30) * 0.3
        i0 = int(k * dur / 2.0 * SR)
        out[i0:i0 + ln] += thump + slap
    write_wav("wheel", norm(out, 0.35))


def sandals(rng):
    """A sandal coming down on stone."""
    n = int(SR * 0.16)
    t = np.arange(n) / SR
    x = bandpass(rng.standard_normal(n), 400, 3000) * np.exp(-t * 55)
    x += 0.4 * np.sin(2 * np.pi * rng.uniform(90, 130) * t) * np.exp(-t * 70)
    write_wav("sandals", norm(x, 0.4))


def sheep(rng):
    """A bleat from the far pasture: a voiced tone with a slow vibrato."""
    n = int(SR * 0.62)
    t = np.arange(n) / SR
    f0 = rng.uniform(300.0, 340.0)
    pitch = f0 * (1.0 + 0.06 * np.sin(2 * np.pi * 7.0 * t)) * (1.0 - 0.25 * t / 0.62)
    phase = 2 * np.pi * np.cumsum(pitch) / SR
    voice = np.sin(phase) + 0.45 * np.sin(2 * phase) + 0.25 * np.sin(3 * phase)
    env = np.minimum(t / 0.06, 1.0) * np.exp(-np.maximum(0.0, t - 0.18) * 6.0)
    write_wav("sheep", norm(bandpass(voice * env, 400, 2600), 0.35))

def door_creak(rng):
    """Heavy wooden doors swinging open on dry pivots: stick-slip groans whose
    rate rises and sags as the leaves move, ringing the wood's body, then a
    dull knock as they come to rest. Heard in a stone passage, so a long tail."""
    dur = 3.4
    n = int(SR * dur)
    t = np.arange(n) / SR
    # slip rate: slow at first, quicker as the leaves get going, dying at the end
    rate = 18 + 70 * np.sin(np.pi * np.clip(t / 2.8, 0, 1)) ** 0.8 + 12 * np.sin(2 * np.pi * 0.9 * t)
    phase = np.cumsum(rate) / SR
    ticks = np.zeros(n)
    idx = np.nonzero(np.diff(np.floor(phase)) > 0)[0]
    ticks[idx] = rng.uniform(0.5, 1.0, len(idx))
    body = np.zeros(n)
    for f, q in [(310, 40), (620, 55), (1150, 70)]:
        k = np.arange(int(SR * 0.05)) / SR
        body += np.convolve(ticks, np.sin(2 * np.pi * f * k) * np.exp(-k * q), mode="same")
    env = np.clip(t / 0.15, 0, 1) * np.clip((2.95 - t) / 0.4, 0, 1)
    x = body * env
    # the knock: two leaves meet the stone stops
    for at in (2.98, 3.05):
        k = t - at
        hit = (k > 0) * np.exp(-np.clip(k, 0, None) * 30)
        x += 0.9 * hit * lowpass(rng.standard_normal(n), 220)
    write_wav("door_creak", norm(reverb(bandpass(x, 120, 3200), rng, 2.6, 0.45), 0.6))


def faces(rng):
    """32 px portraits. Hair and beard colour come from the sculpted silhouette."""
    y, x = np.indices((32, 32))
    side = np.minimum(x, 31 - x)
    for name in ["face_bare", "face_short", "face_beard", "face_woman"]:
        woman = name == "face_woman"
        field = 0.79 - 0.24 * (side < 4) - 0.13 * (side < 2)
        field -= 0.15 * (y < 6) + 0.12 * (y > 27)
        field += (vnoise(32, 4, rng) - 0.5) * 0.12
        rgb = ramp(field, ["#764632", "#93583b", "#af734e", "#c98c61", "#e0a879"], 0.18)
        # Keep cheek colour under the separate eye and mouth tiles.
        rgb[(side >= 4) & (side < 11) & (y >= 17) & (y <= 19)] = hexc("#c37c59" if woman else "#bd8059")
        if name in ("face_short", "face_beard"):
            # Soft stubble joins the tinted beard below the mouth.
            line = (16 if name == "face_beard" else 19) + np.minimum(side, 10)
            mask = (y >= line) | ((y == 22) & (side >= 11))
            rgb[mask] = ramp(vnoise(32, 8, rng), ["#563829", "#714937", "#845640"], 0.15)[mask]
        # Rows 0-4 hold three mouths, 5-12 hold four mirrored eye designs.
        rgb[13:] = rgb[np.rint(np.linspace(0, 31, 19)).astype(int)]
        rgb[:13] = hexc("#c98c61")
        eyes = [
            (".bbbbb..", "b.....b.", "........", ".llllll.", "..w*pw..", "..siii.."),
            ("..bbb...", ".b...bb.", "........", "..llll..", ".lw*piw.", "..wipiw.", "...sss.."),
            ("........", ".bbbbbb.", "......b.", "........", ".llllll.", "..w*pw.."),
            ("...bbb..", ".bb...b.", "........", ".lll....", "..w*pll.", "...iiiw.", "....ss.."),
        ]
        palette = dict(b="#502d21", l="#40271f", w="#efd8b9", s="#d29972", p="#211916")
        palette["*"] = "#f8dfa9"
        for i, rows in enumerate(eyes):
            palette["i"] = ("#623921", "#506047", "#372820", "#78542a")[i]
            for dy, row in enumerate(rows):
                for dx, mark in enumerate(row):
                    if mark != ".":
                        rgb[5 + dy, 8 * i + dx] = hexc(palette[mark])
        for i, line in enumerate(((2, 2, 2, 2, 2, 2, 2, 2),
                                  (1, 2, 2, 2, 2, 2, 2, 1),
                                  (1, 1, 2, 2, 2, 2, 1, 1))):
            start = 2 + i * 10
            for dx, row in enumerate(line):
                rgb[row, start + dx] = hexc("#803d30" if woman else "#71392b")
            rgb[3, start + 2:start + 6] = hexc("#b85d4d" if woman else "#ab694d")
            if i == 2:
                rgb[2, start + 2:start + 6] = hexc("#e3b999")
        save(name, rgb)


def achievement(rng):
    """A soft two-note chime for an unlocked achievement: G5 then D6, with the
    bell's overtones and a short tail."""
    n = int(SR * 1.2)
    out = np.zeros(n)

    def bell(freq, at, gain):
        ln = int(SR * 0.95)
        tt = np.arange(ln) / SR
        env = np.exp(-tt * 5.5) * (1 - np.exp(-tt * 90))
        tone = (np.sin(2 * np.pi * freq * tt) + 0.4 * np.sin(2 * np.pi * freq * 2.0 * tt)
                + 0.18 * np.sin(2 * np.pi * freq * 3.0 * tt))
        i0 = int(at * SR)
        out[i0:i0 + ln] += tone * env * gain

    bell(784.0, 0.0, 0.5)
    bell(1174.7, 0.16, 0.45)
    write_wav("achievement", norm(out, 0.5))


def lamp_ignite(rng):
    """A lamp catching: one short breath of flame and a few crackles."""
    n = int(SR * 0.7)
    t = np.arange(n) / SR
    whoosh = bandpass(rng.standard_normal(n), 200, 2500) * np.exp(-t * 6.0) * (1 - np.exp(-t * 90))
    crackle = np.zeros(n)
    for _ in range(9):
        p = int(rng.integers(0, n - 300))
        ln = int(rng.integers(30, 160))
        crackle[p:p + ln] += rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln / 4)) * rng.uniform(0.2, 0.7)
    write_wav("lamp_ignite", norm(whoosh * 0.8 + bandpass(crackle, 900, 6000), 0.5))


def pluck(freq: float, dur: float, rng, decay: float = 0.996) -> np.ndarray:
    """Karplus-Strong string: a lyre-like pluck."""
    n = int(SR * dur)
    period = max(2, int(round(SR / freq)))
    out = np.zeros(n)
    out[:period] = rng.uniform(-1, 1, period)
    for i in range(period, n):
        out[i] = decay * 0.5 * (out[i - period] + out[i - period - 1])
    return out * np.minimum(1, np.arange(n) / (SR * 0.004))


def reverb(x: np.ndarray, rng, seconds: float = 1.6, mix: float = 0.35) -> np.ndarray:
    n = int(SR * seconds)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (SR * seconds / 5))
    wet = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n))[:len(x)]
    return x * (1 - mix) + norm(wet, np.max(np.abs(x))) * mix


def trailer_theme(rng):
    """31.5 s score for the trailer, following the day: D drone and lyre plucks in
    D Dorian by day, a second voice at sunset (11.2 s), a soft swell as night
    falls (16.6 s), a hush for the dream (22.2 s: plucks stop, the drone sinks
    an octave and breathes), a low hit on the hill reveal (25.4 s), a last
    chord, fade."""
    dur = 31.5
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)

    def ramp(a, b):
        return np.clip((t - a) / (b - a), 0, 1)

    dream = ramp(22.0, 22.6) * (1 - ramp(25.2, 25.4))
    swell = ramp(0, 3.0) * (1 + 0.35 * ramp(11.2, 13.0) + 0.5 * ramp(16.4, 17.2) + 0.5 * ramp(25.4, 25.7)) \
        * (1 - 0.45 * dream) * np.clip((dur - t) / 2.0, 0, 1)
    drone = np.zeros(n)
    for f, a in ((73.42, 1.0), (110.0, 0.6), (146.83, 0.35)):
        ph = 2 * np.pi * f * t
        drone += a * (np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph))
    low = np.sin(2 * np.pi * 36.71 * t) * ramp(16.4, 18.0) * (1 + 0.8 * dream)
    drone = drone * (1 + 0.15 * np.sin(2 * np.pi * 0.25 * t)) + 0.8 * low
    out += lowpass(drone, 900) * swell * 0.33
    out += 0.5 * lowpass(rng.standard_normal(n), 250) * dream  # the dream breathes

    A3, C4, D4, E4, F4, G4, A4, C5, D5 = 220.0, 261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 523.25, 587.33
    day = [(0.6, A4), (1.4, D5), (2.2, C5), (2.8, A4), (3.6, G4), (4.4, F4), (5.0, E4), (5.6, D4),
           (6.4, A4), (7.0, C5), (7.6, D5), (8.4, A4), (9.2, G4), (9.8, F4), (10.4, E4)]
    sunset = [(11.2, D4), (11.25, A4), (12.0, F4), (12.8, E4), (13.4, D4), (14.0, C4), (14.05, G4),
              (14.8, A4), (15.6, G4), (16.0, F4)]
    night = [(16.6, D4), (16.65, A4), (17.8, F4), (18.8, E4), (19.4, D4), (19.45, A3), (20.6, F4), (21.4, E4)]
    reveal = [(25.4, D4), (25.43, A4), (25.46, D5), (26.6, F4), (27.6, A4), (28.6, D5), (29.4, A3), (29.45, D4)]
    for group, gain in ((day, 0.6), (sunset, 0.65), (night, 0.45), (reveal, 0.85)):
        for start, f in group:
            p = pluck(f, 2.6, rng) * gain
            i = int(start * SR)
            j = min(n, i + len(p))
            out[i:j] += p[:j - i]
    # hits: a soft one as night falls, the low one on the hilltop reveal
    for at, gain, decay in ((16.6, 0.45, 3.0), (25.4, 0.95, 2.0)):
        i = int(at * SR)
        m = int(SR * 2.4)
        tt = np.arange(m) / SR
        hit = np.sin(2 * np.pi * (48 + 30 * np.exp(-tt * 8)) * tt) * np.exp(-tt * decay)
        hit += 0.5 * lowpass(rng.standard_normal(m), 400) * np.exp(-tt * 6)
        out[i:i + m] += hit[:n - i] * gain
    write_wav("trailer_theme", norm(reverb(out, rng), 0.8))


def hammer(rng):
    """A smith at his anvil: four or five strikes, each a metal ring over a
    dull body, close enough together that the ear hears work."""
    out = np.zeros(int(SR * 1.4))
    pos = int(SR * 0.02)
    for _ in range(int(rng.integers(4, 6))):
        ln = int(SR * 0.4)
        if pos + ln > len(out):
            break
        t = np.arange(ln) / SR
        strike = rng.uniform(0.0, 2 * np.pi)
        tone = np.zeros(ln)
        for f, a, d in ((rng.uniform(760, 920), 0.7, 22.0),
                        (rng.uniform(1420, 1680), 0.45, 30.0),
                        (rng.uniform(2450, 2900), 0.3, 42.0)):
            tone += a * np.sin(2 * np.pi * f * t + strike) * np.exp(-t * d)
        tone += 0.55 * lowpass(rng.standard_normal(ln), 3200) * np.exp(-t * 55)
        out[pos:pos + ln] += tone * np.minimum(1, t / 0.002)
        pos += ln + int(SR * rng.uniform(0.16, 0.34))
    write_wav("hammer", norm(bandpass(out, 220, 6000), 0.5))


def loom(rng):
    """A warp-weighted loom behind a wall: the beater goes thud, the shuttle
    hisses across the warp, the beater goes thud."""
    out = np.zeros(int(SR * 1.7))
    for at, gain in ((0.05, 1.0), (1.2, 0.85)):
        ln = int(SR * 0.45)
        t = np.arange(ln) / SR
        thud = np.sin(2 * np.pi * rng.uniform(118, 152) * t) * np.exp(-t * 16)
        thud += 0.5 * lowpass(rng.standard_normal(ln), 420) * np.exp(-t * 30)
        i = int(at * SR)
        out[i:i + ln] += thud * gain * np.minimum(1, t / 0.004)
    ln = int(SR * 0.55)
    t = np.arange(ln) / SR
    hiss = bandpass(rng.standard_normal(ln), 900, 2600) * np.sin(np.pi * t / 0.55) ** 2 * 0.3
    i = int(0.55 * SR)
    out[i:i + ln] += hiss
    write_wav("loom", norm(out, 0.5))


def child_cry(rng):
    """A baby waking behind a door: one long cry that falls away, with the
    breath after it."""
    ln = int(SR * 1.9)
    t = np.arange(ln) / SR
    f = 540 + 150 * np.sin(2 * np.pi * 0.8 * t) - 95 * t
    ph = 2 * np.pi * np.cumsum(f) / SR
    voice = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)
    voice *= (0.6 + 0.4 * np.sin(2 * np.pi * 5.5 * t)) ** 2
    env = np.minimum(1, t / 0.12) * np.exp(-np.maximum(0.0, t - 0.85) * 1.7)
    breath = bandpass(rng.standard_normal(ln), 600, 3000) * 0.22 * np.exp(-((t - 1.45) / 0.22) ** 2)
    write_wav("child_cry", norm(bandpass(voice * env + breath, 300, 3200), 0.5))


def bark(rng):
    """Two or three short barks from a yard dog - not the night howl."""
    out = np.zeros(int(SR * 1.1))
    pos = int(SR * 0.02)
    for _ in range(int(rng.integers(2, 4))):
        ln = int(SR * rng.uniform(0.1, 0.16))
        if pos + ln > len(out):
            break
        t = np.arange(ln) / SR
        f = rng.uniform(420, 620) * (1 + 0.5 * np.exp(-t * 30))
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = (np.sin(ph) + 0.6 * rng.standard_normal(ln)) * np.exp(-t * 22)
        out[pos:pos + ln] += tone * np.minimum(1, t / 0.006)
        pos += ln + int(SR * rng.uniform(0.13, 0.24))
    write_wav("bark", norm(bandpass(out, 250, 2200), 0.5))


def hum(rng):
    """A woman humming three notes over her work, soft and close to the wall."""
    ln = int(SR * 3.0)
    t = np.arange(ln) / SR
    out = np.zeros(ln)
    for f0, a, b in ((196.0, 0.0, 1.15), (233.1, 1.15, 2.05), (196.0, 2.05, 3.0)):
        i0, i1 = int(a * SR), int(b * SR)
        tt = t[i0:i1] - a
        vib = 1 + 0.008 * np.sin(2 * np.pi * 5.0 * tt)
        ph = 2 * np.pi * np.cumsum(f0 * vib) / SR
        tone = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)
        env = np.minimum(1, tt / 0.15) * np.minimum(1, (b - a - tt) / 0.25)
        out[i0:i1] += tone * env
    write_wav("hum", norm(lowpass(out, 1200), 0.45))


def astragal(rng):
    """Knucklebones coming down on stone: five dry, hard little clicks in a
    scatter, each a narrow body under a bright ring, and two late ticks as they
    settle. Bones, not dice: no hollow rattle, no wood."""
    out = np.zeros(int(SR * 0.8))
    pos = int(SR * 0.01)
    for _ in range(int(rng.integers(5, 7))):
        ln = int(SR * 0.16)
        if pos + ln > len(out):
            break
        t = np.arange(ln) / SR
        # the body of the knock, then the ring of the bone on the slab
        body = lowpass(rng.standard_normal(ln), 2200) * np.exp(-t * 95)
        ring = (np.sin(2 * np.pi * rng.uniform(1900, 3100) * t)
                + 0.6 * np.sin(2 * np.pi * rng.uniform(3300, 4700) * t)) * np.exp(-t * 120)
        click = (body * 0.8 + ring * 0.5) * np.minimum(1, t / 0.001)
        out[pos:pos + ln] += click
        pos += ln + int(SR * rng.uniform(0.01, 0.05))
    for _ in range(2):
        ln = int(SR * 0.09)
        if pos + ln > len(out):
            break
        t = np.arange(ln) / SR
        tick = (np.sin(2 * np.pi * rng.uniform(2300, 3400) * t) * np.exp(-t * 170)
                + lowpass(rng.standard_normal(ln), 2600) * np.exp(-t * 130) * 0.5)
        out[pos:pos + ln] += tick * 0.45
        pos += ln + int(SR * rng.uniform(0.02, 0.06))
    write_wav("astragal", norm(bandpass(out, 400, 7000), 0.5))


# ---------------------------------------------------------------- finds, drawn
# Faces of the finds drawn from their historical models: a coin's dies, an
# amphora stamp, a painted sherd, a sewn plaque. Drawn large with strokes and
# polygons, shrunk to the PS1 size; struck or stamped relief is shaded from a
# height field, painted ground is flat colour.

# Greek capitals as strokes in a unit box (x right, y down), for small inscriptions.
GLYPHS = {
    "Π": [[(0, 1), (0, 0), (1, 0), (1, 1)]],
    "Α": [[(0, 1), (0.5, 0), (1, 1)], [(0.22, 0.6), (0.78, 0.6)]],
    "Ν": [[(0, 1), (0, 0), (1, 1), (1, 0)]],
    "Θ": [[(0.5, 0), (1, 0.3), (1, 0.7), (0.5, 1), (0, 0.7), (0, 0.3), (0.5, 0)], [(0.3, 0.5), (0.7, 0.5)]],
    "Σ": [[(1, 0), (0, 0), (0.55, 0.5), (0, 1), (1, 1)]],
    "Ι": [[(0.5, 0), (0.5, 1)]],
    "Ω": [[(0.1, 1), (0.35, 1), (0.1, 0.65), (0.1, 0.3), (0.5, 0), (0.9, 0.3), (0.9, 0.65), (0.65, 1), (0.9, 1)]],
    "Ο": [[(0.5, 0), (1, 0.3), (1, 0.7), (0.5, 1), (0, 0.7), (0, 0.3), (0.5, 0)]],
    "Ε": [[(1, 0), (0, 0), (0, 1), (1, 1)], [(0, 0.5), (0.7, 0.5)]],
    "Κ": [[(0, 0), (0, 1)], [(1, 0), (0, 0.55), (1, 1)]],
    "Λ": [[(0, 1), (0.5, 0), (1, 1)]],
    "Μ": [[(0, 1), (0, 0), (0.5, 0.6), (1, 0), (1, 1)]],
    "Τ": [[(0, 0), (1, 0)], [(0.5, 0), (0.5, 1)]],
    "Υ": [[(0, 0), (0.5, 0.5), (1, 0)], [(0.5, 0.5), (0.5, 1)]],
    "Δ": [[(0, 1), (0.5, 0), (1, 1), (0, 1)]],
    "Ρ": [[(0, 1), (0, 0), (0.8, 0), (1, 0.25), (0.8, 0.5), (0, 0.5)]],
    "Χ": [[(0, 0), (1, 1)], [(1, 0), (0, 1)]],
}


def letters(d, text, x, y, h, w, gap, width, fill):
    for ch in text:
        for stroke in GLYPHS[ch]:
            d.line([(x + px * w, y + py * h) for px, py in stroke], fill=fill, width=width, joint="curve")
        x += w + gap
    return x


def relief_shade(height, colors, light=(-1, -1), dither=0.6, base=0.5, amp=1.6, lift=0.12):
    """A raised field lit from the top left: an edge facing the light catches it,
    the edge away from it falls into shadow, the flat tops stay mid-tone (a
    little brighter where higher), as a struck coin reads in a raking light."""
    gy, gx = np.gradient(height)
    lit = -(gx * light[0] + gy * light[1])
    field = base + amp * lit + lift * (height - 0.35)
    return ramp(np.clip(field, 0, 1), colors, dither)


GOLD_RELIEF = ["#5a3d12", "#8c6420", "#b88a30", "#dcb04a", "#f2d27a", "#fff0b8"]


def coin_face(draw_fn, size=64, ss=4):
    S = size * ss
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([2 * ss, 2 * ss, S - 2 * ss, S - 2 * ss], fill=90)  # the flan
    draw_fn(d, S)
    im = im.filter(ImageFilter.GaussianBlur(ss * 0.7)).resize((size, size), Image.LANCZOS)
    h = np.asarray(im, dtype=np.float64) / 255.0
    rgb = relief_shade(h * 2.2, GOLD_RELIEF)
    mask = h < 0.15
    rgb[mask] = hexc("#2a1e10")  # outside the flan (the disc mesh hides it)
    return rgb


def satyr(d, S):
    k = S / 64.0
    def P(pts): return [(x * k, y * k) for x, y in pts]
    # bearded head, three-quarter left: skull, brow, nose, beard, pointed ear, ivy
    d.ellipse(P([(20, 12), (46, 40)]), fill=200)
    d.polygon(P([(18, 26), (13, 31), (17, 33), (20, 31)]), fill=215)          # nose
    d.polygon(P([(18, 33), (16, 44), (22, 54), (32, 56), (40, 50), (42, 38), (30, 36)]), fill=185)  # beard
    for y in range(38, 54, 4):
        d.line(P([(20, y), (38, y + 2)]), fill=150, width=int(1.2 * k))
    d.polygon(P([(42, 18), (50, 8), (48, 22)]), fill=210)                       # goat's ear
    d.line(P([(21, 22), (30, 20)]), fill=235, width=int(2 * k))                 # brow
    d.ellipse(P([(24, 22), (28, 25)]), fill=120)                                # eye
    for cx, cy in [(24, 12), (31, 10), (38, 11), (44, 15)]:                     # ivy wreath
        d.ellipse(P([(cx - 3, cy - 2.5), (cx + 3, cy + 2.5)]), fill=240)
    d.line(P([(30, 46), (24, 48)]), fill=140, width=int(1 * k))                 # mouth


def griffin(d, S):
    k = S / 64.0
    def P(pts): return [(x * k, y * k) for x, y in pts]
    # ear of wheat along the bottom, the griffin walking left on it
    d.line(P([(10, 50), (54, 50)]), fill=170, width=int(1.5 * k))
    for i in range(7):
        x = 14 + i * 5.5
        d.ellipse(P([(x, 46), (x + 4, 49)]), fill=200)
        d.ellipse(P([(x, 51), (x + 4, 54)]), fill=200)
    d.ellipse(P([(22, 30), (46, 42)]), fill=200)                                 # body
    d.polygon(P([(32, 32), (40, 14), (50, 12), (46, 22), (52, 22), (44, 32)]), fill=225)  # wing
    d.line(P([(40, 16), (44, 28)]), fill=160, width=int(1 * k))
    d.line(P([(44, 15), (48, 26)]), fill=160, width=int(1 * k))
    d.polygon(P([(24, 32), (18, 22), (12, 22), (10, 26), (16, 28), (20, 34)]), fill=210)  # neck and head
    d.polygon(P([(10, 24), (6, 27), (10, 27)]), fill=220)                       # beak
    d.line(P([(15, 22), (13, 15)]), fill=230, width=int(1.6 * k))               # horn
    d.line(P([(4, 30), (16, 24)]), fill=235, width=int(1.2 * k))                # spear in the jaws
    for x0, x1 in [(24, 22), (28, 27), (40, 41), (44, 46)]:                     # legs
        d.line(P([(x0, 40), (x1, 47)]), fill=190, width=int(2 * k))
    d.line(P([(46, 36), (54, 30), (56, 34)]), fill=190, width=int(1.5 * k))     # tail
    letters(d, "ΠΑΝ", 20 * k, 6 * k, 6 * k, 4.5 * k, 2.5 * k, int(1.5 * k), 235)





def stater(rng):
    """The gold stater of Panticapaeum, both faces side by side (obverse left,
    reverse right): the bearded satyr's head in an ivy wreath; the horned
    griffin with a spear in its jaws on an ear of wheat, PAN above. Struck
    relief lit from the top left."""
    save("stater", np.concatenate([coin_face(satyr), coin_face(griffin)], axis=1))


# Thasian amphora stamp: a sunk rectangle, two lines raised in it and an emblem
def amphora_stamp(rng):
    W, H, ss = 64, 32, 4
    im = Image.new("L", (W * ss, H * ss), 150)          # the handle's clay
    d = ImageDraw.Draw(im)
    d.rectangle([3 * ss, 3 * ss, (W - 3) * ss, (H - 3) * ss], fill=70)   # the die's frame, sunk
    k = ss
    letters(d, "ΘΑΣΙΩΝ", 7 * k, 6 * k, 8 * k, 5 * k, 2.6 * k, int(2 * k), 230)
    letters(d, "ΚΛΕΩΝ", 9 * k, 18 * k, 8 * k, 5 * k, 2.6 * k, int(2 * k), 230)
    d.line([(50 * k, 18 * k), (55 * k, 27 * k)], fill=210, width=int(2.4 * k))   # emblem: a club
    d.ellipse([(48.5 * k, 16.5 * k), (52.5 * k, 20.5 * k)], fill=210)
    im = im.filter(ImageFilter.GaussianBlur(ss * 0.6)).resize((W, H), Image.LANCZOS)
    h = np.asarray(im, dtype=np.float64) / 255.0
    save("amphora_stamp", relief_shade(h * 2.0, ["#5a3020", "#8a4a2c", "#b0663c", "#c98250", "#dda070"]))


# Kerch-style red-figure sherd: a griffin - eagle's head with the beak open and
# the tongue out, a spiky mane down the neck, a lion's forepaw raised - painted in
# added white with the mane gilt, against the black; an Arimasp's spear from the right
def kerch_sherd(rng):
    S, ss = 64, 4
    im = Image.new("RGB", (S * ss, S * ss), (27, 21, 18))
    d = ImageDraw.Draw(im)
    k = ss
    def P(pts): return [(x * k, y * k) for x, y in pts]
    red = (192, 112, 58); white = (232, 224, 205); gild = (226, 176, 70); line = (60, 34, 22)
    d.rectangle(P([(0, 55), (64, 64)]), fill=red)
    for x in range(2, 64, 8):
        d.ellipse(P([(x, 57), (x + 4, 62)]), fill=(27, 21, 18))
    # neck and chest sweeping down to the body, out of the sherd at the bottom right
    d.polygon(P([(22, 20), (30, 22), (36, 34), (46, 40), (64, 42), (64, 55), (34, 55), (26, 42), (20, 30)]), fill=white)
    # the head: crown of the skull, the hooked upper beak, the open lower beak
    d.polygon(P([(12, 14), (20, 11), (26, 15), (26, 22), (20, 24), (14, 22)]), fill=white)
    d.polygon(P([(14, 15), (6, 17), (4, 21), (8, 20), (13, 19)]), fill=white)     # upper beak, hooked
    d.polygon(P([(13, 21), (6, 24), (13, 24)]), fill=white)                       # lower beak
    d.line(P([(7, 21), (12, 22)]), fill=(170, 60, 40), width=k)                   # tongue
    d.ellipse(P([(17, 14), (20, 17)]), fill=line)                                 # eye
    # the mane: gilt spikes down the back of the neck
    for i, (x, y) in enumerate([(24, 11), (27, 15), (30, 20), (33, 25), (37, 30)]):
        d.polygon(P([(x - 2, y + 3), (x + 4, y - 3), (x + 2, y + 4)]), fill=gild)
    # a lion's forepaw raised in front of the chest
    d.polygon(P([(26, 40), (16, 36), (12, 38), (14, 40), (24, 46)]), fill=white)
    for x in (11, 13, 15):
        d.line(P([(x, 37), (x - 1, 40)]), fill=line, width=k)
    d.line(P([(30, 30), (40, 38)]), fill=line, width=k)                           # muscle line
    # an Arimasp's spear thrust in from the right, plain red-figure
    d.line(P([(64, 18), (36, 30)]), fill=red, width=int(1.5 * k))
    d.polygon(P([(36, 30), (40, 26), (41, 30)]), fill=red)
    im = im.resize((S, S), Image.LANCZOS)
    save("kerch_sherd", np.asarray(im, dtype=np.float64))


# Gold plaque for sewing on: a stag lying with its legs folded under it, the
# antlers swept back along its body - the steppe's animal style; a raised rim
# and a hole at each corner
def stag_plaque(rng):
    S, ss = 64, 4
    im = Image.new("L", (S * ss, S * ss), 70)
    d = ImageDraw.Draw(im)
    k = ss
    def P(pts): return [(x * k, y * k) for x, y in pts]
    d.rectangle(P([(2, 2), (62, 62)]), fill=120)
    d.rectangle(P([(5, 5), (59, 59)]), fill=85)
    d.polygon(P([(14, 44), (18, 32), (30, 28), (46, 30), (54, 36), (54, 46), (44, 50), (18, 50)]), fill=200)  # body
    d.polygon(P([(18, 34), (14, 24), (8, 26), (6, 32), (10, 34), (16, 40)]), fill=205)  # neck and head
    d.polygon(P([(6, 30), (3, 36), (8, 34)]), fill=205)                          # muzzle, lowered
    d.ellipse(P([(9, 27), (12, 30)]), fill=140)                                  # eye
    d.line(P([(13, 24), (22, 14), (36, 12), (52, 16), (58, 24)]), fill=225, width=int(2.2 * k))  # antler beam over the back
    for x, y in [(22, 14), (30, 12), (38, 12), (46, 14), (54, 19)]:
        d.line(P([(x, y), (x + 3, y - 7)]), fill=225, width=int(1.8 * k))        # tines, curled up
        d.ellipse(P([(x + 1.5, y - 9), (x + 5, y - 5.5)]), fill=225)
    d.polygon(P([(20, 50), (30, 46), (34, 48), (24, 52)]), fill=160)             # folded forelegs
    d.polygon(P([(40, 50), (50, 46), (52, 49), (44, 52)]), fill=160)             # folded hind legs
    d.line(P([(26, 34), (34, 44)]), fill=150, width=int(1.2 * k))                # the shoulder, in a curl
    d.line(P([(42, 34), (48, 44)]), fill=150, width=int(1.2 * k))                # the haunch
    for (x, y) in [(8, 8), (56, 8), (8, 56), (56, 56)]:
        d.ellipse(P([(x - 2, y - 2), (x + 2, y + 2)]), fill=0)                   # sewing holes
    im = im.filter(ImageFilter.GaussianBlur(ss * 0.5)).resize((S, S), Image.LANCZOS)
    h = np.asarray(im, dtype=np.float64) / 255.0
    rgb = relief_shade(h * 2.0, GOLD_RELIEF)
    rgb[h < 0.08] = hexc("#1a1208")
    save("stag_plaque", rgb)


TERRA_RELIEF = ["#5c2c18", "#8a4426", "#b0603a", "#c97b4e", "#dc9c6c", "#ecc29a"]

def terracotta_goddess(rng):
    """The front of a mould-made seated goddess, as the Bosporan workshops made
    them: tall polos, a veil falling to the shoulders, the face, the chiton in
    folds over the knees, the hands laid on them, feet on a footstool; the
    throne's arms either side. Relief from the mould, with traces of the white
    slip they were coated in and a touch of red."""
    W, H, ss = 32, 64, 8
    im = Image.new("L", (W * ss, H * ss), 70)
    d = ImageDraw.Draw(im)
    k = ss
    def P(pts): return [(x * k, y * k) for x, y in pts]
    d.rectangle(P([(1, 30), (31, 56)]), fill=100)                      # throne
    d.rectangle(P([(1, 30), (5, 46)]), fill=130); d.rectangle(P([(27, 30), (31, 46)]), fill=130)  # its arms
    d.rectangle(P([(10, 1), (22, 9)]), fill=200)                        # polos
    d.polygon(P([(8, 10), (24, 10), (27, 28), (5, 28)]), fill=150)      # veil over the shoulders
    d.ellipse(P([(11, 9), (21, 21)]), fill=210)                         # face
    d.rectangle(P([(13, 13), (14.6, 14.6)]), fill=120); d.rectangle(P([(17.4, 13), (19, 14.6)]), fill=120)  # eyes
    d.line(P([(16, 14), (16, 17.5)]), fill=240, width=int(1.3 * k))    # nose
    d.line(P([(14.5, 18.6), (17.5, 18.6)]), fill=140, width=k)          # mouth
    for x in (11, 13.5, 16, 18.5, 21):
        d.ellipse(P([(x - 1.2, 8.4), (x + 1.2, 10.8)]), fill=220)       # hair in curls under the polos
    d.polygon(P([(9, 22), (23, 22), (25, 40), (7, 40)]), fill=185)      # body
    for x in (11, 14, 17, 20):
        d.line(P([(x, 24), (x + (x - 16) * 0.3, 40)]), fill=150, width=k)   # folds
    d.polygon(P([(6, 38), (26, 38), (26, 48), (6, 48)]), fill=200)      # knees, the lap
    d.ellipse(P([(8, 36), (13, 40)]), fill=225); d.ellipse(P([(19, 36), (24, 40)]), fill=225)  # hands on the knees
    for x in (9, 13, 17, 21, 24):
        d.line(P([(x, 48), (x, 56)]), fill=160, width=k)                # the skirt to the feet
    d.rectangle(P([(6, 56), (26, 60)]), fill=175)                       # footstool
    d.rectangle(P([(0, 60), (32, 64)]), fill=120)                       # base
    im = im.filter(ImageFilter.GaussianBlur(ss * 0.5)).resize((W, H), Image.LANCZOS)
    h = np.asarray(im, dtype=np.float64) / 255.0
    rgb = relief_shade(h * 2.0, TERRA_RELIEF)
    slip = (vnoise(32, 12, rng, 64) > 0.74) & (h > 0.55) & ~((np.arange(64)[:, None] > 7) & (np.arange(64)[:, None] < 22))
    rgb[slip] = hexc("#e8e0d0")                                       # the white slip, mostly gone
    red = (vnoise(32, 10, rng, 64) > 0.84) & (h > 0.6) & (np.arange(64)[:, None] > 24) & (np.arange(64)[:, None] < 48)
    rgb[red] = hexc("#b04a3a")                                        # a touch of red on the dress
    save("terracotta_goddess", rgb)


MARBLE_RELIEF = ["#6e6a62", "#948e84", "#b4aea2", "#cfc9bc", "#e4dfd2", "#f4f0e6"]

def marble_face(rng):
    """A calm classical face of the 4th century BCE, frontal, in marble: the
    brow running into a straight nose, heavy-lidded almond eyes, a small full
    mouth, a rounded chin; the hair parted and drawn back at the temples (the
    helmet over it is modelled, not painted)."""
    S, ss = 32, 8
    im = Image.new("L", (S * ss, S * ss), 120)
    d = ImageDraw.Draw(im)
    k = ss
    def P(pts): return [(x * k, y * k) for x, y in pts]
    d.ellipse(P([(6, 2), (26, 32)]), fill=170)                         # the face's oval
    d.polygon(P([(4, 2), (16, 6), (28, 2), (28, 12), (24, 8), (16, 8), (8, 8), (4, 12)]), fill=150)  # hair, parted
    d.line(P([(9, 12), (14.5, 11.5)]), fill=205, width=int(1.4 * k))   # brows
    d.line(P([(17.5, 11.5), (23, 12)]), fill=205, width=int(1.4 * k))
    d.polygon(P([(10, 14), (12, 13), (14.5, 14), (12, 15)]), fill=110)  # eyes, almond
    d.polygon(P([(17.5, 14), (20, 13), (22, 14), (20, 15)]), fill=110)
    d.polygon(P([(15, 12), (17, 12), (18, 21), (14, 21)]), fill=215)   # nose
    d.line(P([(13, 25), (19, 25)]), fill=125, width=int(1.2 * k))      # mouth
    d.ellipse(P([(14, 25.5), (18, 27.5)]), fill=190)                   # lower lip
    d.ellipse(P([(13, 28), (19, 32)]), fill=195)                       # chin
    im = im.filter(ImageFilter.GaussianBlur(ss * 0.6)).resize((S, S), Image.LANCZOS)
    h = np.asarray(im, dtype=np.float64) / 255.0
    save("marble_face", relief_shade(h * 2.6, MARBLE_RELIEF, dither=0.5, base=0.5, lift=0.25))


def main() -> None:
    for d in (TEX, MAT, AUD):
        d.mkdir(parents=True, exist_ok=True)
    for i, fn in enumerate(TEXTURES):
        fn(np.random.default_rng(1000 + i))
    materials()
    rng = np.random.default_rng(7)
    wind(rng)
    waves(rng)
    for i in range(3):
        gull(rng, i)
    for i in range(4):
        step(rng, i, "stone")
        step(rng, i, "dirt")
    fire(rng)
    trailer_theme(np.random.default_rng(77))
    # Separate generators: adding these must not change any existing asset.
    sky_dusk(np.random.default_rng(500))
    sky_night(np.random.default_rng(501))
    skin(np.random.default_rng(502))
    chiton(np.random.default_rng(503))
    hair(np.random.default_rng(504))
    mud(np.random.default_rng(505))
    net(np.random.default_rng(506))
    fish(np.random.default_rng(507))
    sand(np.random.default_rng(508))
    feather(np.random.default_rng(509))
    for i in range(3):
        cluck(np.random.default_rng(510 + i), i)
    squawk(np.random.default_rng(513))
    fleece(np.random.default_rng(514))
    dream_drone(np.random.default_rng(515))
    dog_howl(np.random.default_rng(516))
    worn(np.random.default_rng(517))
    fur(np.random.default_rng(518))
    lamp_ignite(np.random.default_rng(519))
    market(np.random.default_rng(520))
    market_cry(np.random.default_rng(521))
    wheel(np.random.default_rng(522))
    sandals(np.random.default_rng(523))
    achievement(np.random.default_rng(524))
    sheep(np.random.default_rng(525))
    door_creak(np.random.default_rng(526))
    faces(np.random.default_rng(527))
    cicada(np.random.default_rng(537))
    # What goes on behind the walls of the side streets: one generator and one
    # seed each, so a new voice never touches a sound that already exists.
    hammer(np.random.default_rng(538))
    loom(np.random.default_rng(539))
    child_cry(np.random.default_rng(540))
    bark(np.random.default_rng(541))
    hum(np.random.default_rng(542))
    astragal(np.random.default_rng(543))
    # the supper party behind a door on the Street of Jars, after dark
    symposium(np.random.default_rng(544))
    # the evening's play in the hill theatre: chorus and aulos
    chorus(np.random.default_rng(545))
    # a shower off the strait (Weather)
    rain(np.random.default_rng(546))
    # the finds' own faces, drawn from their historical models
    stater(np.random.default_rng(547))
    amphora_stamp(np.random.default_rng(548))
    kerch_sherd(np.random.default_rng(549))
    stag_plaque(np.random.default_rng(550))
    terracotta_goddess(np.random.default_rng(551))
    marble_face(np.random.default_rng(552))
    # the storm (Weather): thunder after the bolts, and the gale under the rain
    thunder(np.random.default_rng(553))
    gale(np.random.default_rng(554))
    # the ship that comes in to the pier (Arrival): timbers, a line landing, a hail
    creak(np.random.default_rng(555))
    line_thrown(np.random.default_rng(556))
    hail(np.random.default_rng(557))
    # the town in the rain (WeatherTown): rain on the tiles, drips after it
    rain_roof(np.random.default_rng(558))
    drips(np.random.default_rng(559))
    # the cobbler at his door on the Street of Jars (StreetLife)
    cobbler(np.random.default_rng(560))
    # the music (Music): the title, dusk, the dream, a find, phrases by day
    music_title(np.random.default_rng(561))
    music_dusk(np.random.default_rng(562))
    music_dream(np.random.default_rng(563))
    music_find(np.random.default_rng(564))
    music_day(np.random.default_rng(565))
    # the crossroads (Crossroads): the children's hoop, the barber's strop
    hoop(np.random.default_rng(566))
    strop(np.random.default_rng(567))
    dig_soil(np.random.default_rng(568), "dig_dust",
             ["#694832", "#805a3b", "#956e4b", "#a78158", "#b58f65", "#c89f72", "#dbbb8d"], 185)
    dig_soil(np.random.default_rng(569), "dig_floor",
             ["#462e22", "#543827", "#67472f", "#77533a", "#855f43", "#976f4d", "#b28a64"], 98)
    dig_soil(np.random.default_rng(570), "dig_cut",
             ["#65402b", "#81543a", "#9d704d", "#b68760", "#cc9e76", "#dfb689", "#f0d7aa"], 138)
    dig_soil(np.random.default_rng(571), "dig_loose",
             ["#513322", "#684327", "#835837", "#996943", "#b07f53", "#c69465", "#debe8c"], 240)
    shore_beds(np.random.default_rng(572))
    grove_beds(np.random.default_rng(573))
    dig_sounds(np.random.default_rng(574))
    packed_path(np.random.default_rng(575))
    straw(np.random.default_rng(576))
    shingle(np.random.default_rng(577))
    backwash(np.random.default_rng(578))
    coastal_rock(np.random.default_rng(579))
    house_tiles(np.random.default_rng(580))
    tree_foliage(np.random.default_rng(581), "olive_leaf")
    tree_foliage(np.random.default_rng(582), "cypress_leaf", needles=True)
    tree_foliage(np.random.default_rng(583), "olive_spray", fringe=True)
    tree_bark(np.random.default_rng(584))
    shrub_sprig(np.random.default_rng(585))
    # the figures' parts in one texture, so a person draws in a call a limb
    figure_atlas()
    print(f"textures: {len(TEXTURES)}, materials: {len(MATERIALS)}, audio: {len(list(AUD.glob('*.wav')))}")


def backwash(rng):
    # A short cascade of stones as the water draws back.
    x = np.zeros(int(1.7 * SR))
    t = np.arange(int(0.055 * SR)) / SR
    for _ in range(310):
        start = int(rng.triangular(0, 0.38, 1.59) * SR)
        f = rng.uniform(430, 2500)
        pulse = np.sin(math.tau * t * f) + 0.62 * np.sin(math.tau * t * f * 1.73)
        pulse += rng.standard_normal(t.size) * 0.75
        x[start:start+t.size] += pulse * np.exp(-t * rng.uniform(150, 380)) * rng.uniform(0.1, 0.9)
    write_wav("backwash", norm(x, 0.43))


def shore_beds(rng):
    n = SR * 11
    t = np.arange(n) / SR
    # Circular distance lets the backwash run across the loop boundary.
    for storm, name in enumerate(("lapping", "breakers")):
        wash = np.zeros(n)
        for centre in np.linspace(0, 11, 5 if storm else 12, endpoint=False):
            dt = (t - centre - rng.uniform(0, 0.6)) % 11
            wash += (1 - np.exp(-dt * 13)) * np.exp(-dt * (1 if storm else 4)) * rng.uniform(.4, 1)
        foam = bandpass(rng.standard_normal(n), 480, 4500 if storm else 1900)
        body = bandpass(rng.standard_normal(n), 55 if storm else 170, 390)
        x = foam * wash + body * (0.25 + wash) * (3.4 if storm else 1.3)
        write_wav(name, norm(x, .78 if storm else .44))


def grove_beds(rng):
    n = SR * 9
    leaves = bandpass(rng.standard_normal(n), 850, 5800)
    flutter = periodic_env(n, 37, rng) * .3 + periodic_env(n, 7, rng) * .5
    write_wav("leaves", norm(leaves * (.25 + flutter), .48))
    night = np.zeros(n)
    t = np.arange(int(.19 * SR)) / SR
    for start in (.32, .67, 1.03, 2.98, 3.28, 5.72, 6.09, 6.44, 7.95):
        i = int(start * SR)
        song = np.sin(2 * np.pi * rng.uniform(3650, 3780) * t)
        night[i:i+len(t)] += song * np.sin(np.pi * 24 * t)**6 * np.hanning(len(t)) * rng.uniform(.4, 1)
    write_wav("crickets", norm(night, .19))


def dig_sounds(rng):
    for i in range(3):
        t = np.arange(int(.56 * SR)) / SR
        thud = bandpass(rng.standard_normal(len(t)), 85, 570) * np.exp(-34*t)
        impact = norm(thud, .74) + .17 * np.sin(2*np.pi*rng.uniform(880, 1100)*t) * np.exp(-27*t)
        for at in rng.uniform(.035, .46, 34):
            d = np.maximum(0, t-at)
            impact += np.sin(2*np.pi*rng.uniform(370, 2600)*d) * np.exp(-190*d) * .09 * (1.1-2*at)
        write_wav(f"pick_{i}", norm(impact * np.minimum(1, t*900), .8))
        t = np.arange(int(.29 * SR)) / SR
        bristles = bandpass(rng.standard_normal(len(t)), 680, 6200)
        grains = np.abs(lowpass(rng.standard_normal(len(t)), 86))
        write_wav(f"brush_{i}", norm(bristles * (.08 + grains) * np.hanning(len(t)), .6))


def symposium(rng):
    """A supper party heard through a door at night: a few men talking over one
    another, a laugh now and then, and the aulos - a double pipe, one reed
    holding a drone while the other plays a slow tune in a minor mode, reedy
    (odd harmonics), with a breath of vibrato. Ten seconds, looped: the talk is
    gated in whole cycles over the loop and the tune fades in and out at the
    join, so it loops without a seam."""
    dur = 10.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    talk = np.zeros(n)
    for i in range(5):
        f = rng.uniform(150, 420)
        band = bandpass(rng.standard_normal(n), f * 0.75, f * 1.4)
        cycles = int(rng.integers(3, 11))
        syll = 0.5 + 0.5 * np.sin(2 * np.pi * int(rng.integers(30, 45)) * t / dur + rng.uniform(0, 6.3))
        gate = np.clip(np.sin(2 * np.pi * cycles * t / dur + rng.uniform(0, 6.3)) * 1.4, 0, 1)
        talk += band * gate * syll * rng.uniform(0.4, 1.0)
    laugh = np.zeros(n)
    for _ in range(2):
        at = int(rng.uniform(0.5, dur - 1.5) * SR)
        ln = int(SR * 0.9)
        tt = np.arange(ln) / SR
        f0 = rng.uniform(170, 240)
        burst = (np.sign(np.sin(2 * np.pi * 6.0 * tt)) * 0.5 + 0.5) * np.exp(-tt * 2.5)
        laugh[at:at + ln] += np.sin(2 * np.pi * f0 * tt) * burst * 0.6
    pipe = np.zeros(n)
    # a slow tune: (start s, length s, Hz) - D, F, E, D, C, D in a minor mode
    tune = ((0.6, 1.5, 293.7), (2.1, 1.1, 349.2), (3.2, 1.4, 329.6), (4.6, 1.6, 293.7), (6.2, 1.2, 261.6), (7.4, 1.9, 293.7))
    for a, ln_s, f0 in tune:
        i0, i1 = int(a * SR), int((a + ln_s) * SR)
        tt = t[i0:i1] - a
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * tt)
        ph = 2 * np.pi * np.cumsum(f0 * vib) / SR
        tone = np.sin(ph) + 0.45 * np.sin(3 * ph) + 0.25 * np.sin(5 * ph) + 0.12 * np.sin(7 * ph)
        env = np.minimum(1, tt / 0.08) * np.minimum(1, (ln_s - tt) / 0.15)
        pipe[i0:i1] += tone * env
    # the drone pipe on D below, fading in and out at the loop's join
    drone_env = np.minimum(1, t / 0.4) * np.minimum(1, (dur - t) / 0.4)
    dph = 2 * np.pi * 146.8 * t
    pipe += (np.sin(dph) + 0.4 * np.sin(3 * dph) + 0.2 * np.sin(5 * dph)) * 0.45 * drone_env
    # all of it behind a wall: the top end muffled
    write_wav("symposium", norm(lowpass(talk * 0.55 + laugh + pipe * 0.5, 1800), 0.45))


def chorus(rng):
    """The play in the hill theatre heard from the seats: a chorus of men
    chanting in unison on a few notes (a sung "a" - harmonics shaped by two
    formants, each voice a little off pitch and time so they thicken into a
    body), over an aulos holding a drone and doubling the tune. Twelve
    seconds, looped: every phrase ends before the join and the drone fades in
    and out across it."""
    dur = 12.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    voices = np.zeros(n)
    # the chant: (start s, length s, Hz) - A, A, C, B, A, G, A in a narrow mode
    tune = ((0.4, 1.1, 220.0), (1.5, 0.9, 220.0), (2.4, 1.4, 261.6), (3.8, 1.0, 246.9),
            (5.6, 1.2, 220.0), (6.8, 1.4, 196.0), (8.2, 2.6, 220.0))
    for v in range(5):
        detune = 1 + rng.uniform(-0.012, 0.012)
        lag = rng.uniform(0.0, 0.06)
        for a, ln_s, f0 in tune:
            i0, i1 = int((a + lag) * SR), int((a + lag + ln_s) * SR)
            tt = t[i0:i1] - a - lag
            vib = 1 + 0.008 * np.sin(2 * np.pi * rng.uniform(4.5, 6.0) * tt)
            ph = 2 * np.pi * np.cumsum(f0 * detune * vib) / SR
            tone = np.zeros(i1 - i0)
            for h in range(1, 14):
                fh = f0 * h
                # an open "a": formants near 700 and 1150 Hz
                g = np.exp(-((fh - 700) / 260) ** 2) + 0.6 * np.exp(-((fh - 1150) / 300) ** 2) + 0.25 / h
                tone += g * np.sin(h * ph)
            env = np.minimum(1, tt / 0.12) * np.minimum(1, (ln_s - tt) / 0.25)
            voices[i0:i1] += tone * env
    pipe = np.zeros(n)
    for a, ln_s, f0 in tune:
        i0, i1 = int(a * SR), int((a + ln_s) * SR)
        tt = t[i0:i1] - a
        ph = 2 * np.pi * np.cumsum(f0 * 2 * (1 + 0.005 * np.sin(2 * np.pi * 5.5 * tt))) / SR
        tone = np.sin(ph) + 0.45 * np.sin(3 * ph) + 0.25 * np.sin(5 * ph) + 0.12 * np.sin(7 * ph)
        pipe[i0:i1] += tone * np.minimum(1, tt / 0.06) * np.minimum(1, (ln_s - tt) / 0.15)
    drone_env = np.minimum(1, t / 0.5) * np.minimum(1, (dur - t) / 0.5)
    dph = 2 * np.pi * 110.0 * t
    pipe += (np.sin(dph) + 0.4 * np.sin(3 * dph) + 0.2 * np.sin(5 * dph)) * 0.4 * drone_env
    # out in the open air: a breath of the night under it
    air = lowpass(rng.standard_normal(n), 900) * 0.04
    write_wav("chorus", norm(lowpass(voices * 0.35 + pipe * 0.45 + air, 3200), 0.5))


def rain(rng):
    """A shower: the hiss of many drops (noise, its top end rolled off), and
    close drops ticking on stone and tile one by one. Eight seconds, looped:
    the hiss is noise wrapped round the loop (its last samples blended into
    its first) and no tick crosses the join."""
    dur = 8.0
    n = int(SR * dur)
    fade = int(SR * 0.5)
    noise = rng.standard_normal(n + fade)
    noise[:fade] = noise[:fade] * np.linspace(0, 1, fade) + noise[n:] * np.linspace(1, 0, fade)
    hiss = bandpass(noise[:n], 400, 5000)
    hiss = lowpass(hiss, 3500)
    ticks = np.zeros(n)
    for _ in range(260):
        at = int(rng.uniform(0.0, dur - 0.05) * SR)
        ln = int(SR * 0.03)
        tt = np.arange(ln) / SR
        f = rng.uniform(1800, 4200)
        ticks[at:at + ln] += np.sin(2 * np.pi * f * tt) * np.exp(-tt * 180) * rng.uniform(0.2, 1.0)
    write_wav("rain", norm(hiss * 0.6 + ticks * 0.5, 0.5))



def thunder(rng):
    """Thunder some kilometres off: a crack (a short burst of broadband noise,
    already dulled by the distance), then a long rolling rumble of low noise
    that swells two or three times as the sound comes back off the hills and
    the strait, and dies away. Five seconds, played once per bolt."""
    dur = 5.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    crack = bandpass(rng.standard_normal(n), 150, 2400) * np.exp(-t * 9.0) * (t < 0.6)
    rumble = lowpass(rng.standard_normal(n), 120)
    swell = np.zeros(n)
    for at in (0.15, 0.9 + rng.uniform(0, 0.4), 1.9 + rng.uniform(0, 0.6)):
        w = rng.uniform(0.5, 1.0)
        swell += w * np.exp(-((t - at) / 0.55) ** 2)
    env = (swell + 0.35 * np.exp(-t * 0.9)) * np.minimum(1, t / 0.04) * np.minimum(1, (dur - t) / 0.8)
    write_wav("thunder", norm(lowpass(crack * 0.5 + rumble * env * 2.2, 1400), 0.85))


def gale(rng):
    """A storm wind: a deep roar under a higher whistle that rises and falls in
    gusts (whole cycles over the loop, so it joins without a seam). Eight
    seconds, looped; Weather swells it with its own gusts on top."""
    dur = 8.0
    n = int(SR * dur)
    fade = int(SR * 0.5)
    noise = rng.standard_normal(n + fade)
    noise[:fade] = noise[:fade] * np.linspace(0, 1, fade) + noise[n:] * np.linspace(1, 0, fade)
    noise = noise[:n]
    roar = lowpass(noise, 260)
    whistle = bandpass(noise, 500, 1300)
    gusts = 0.45 + 0.55 * periodic_env(n, 2, rng, 1.5)
    write_wav("gale", norm(roar * 1.4 * (0.6 + 0.4 * gusts) + whistle * 0.5 * gusts, 0.6))


def creak(rng):
    """A hull working against her lines: two or three slow groans of wet timber,
    a rubbed tone that wanders in pitch under a dry grain of friction. Played now
    and then by Arrival, never looped, so the pier does not drone."""
    dur = 2.4
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for at, ln in ((0.05, 0.7), (0.9 + rng.uniform(0, 0.2), 0.55), (1.6 + rng.uniform(0, 0.2), 0.6)):
        i0, i1 = int(at * SR), min(n, int((at + ln) * SR))
        tt = t[i0:i1] - t[i0]
        f0 = rng.uniform(70, 110) * (1 + 0.35 * np.sin(np.pi * tt / ln) + 0.05 * np.sin(2 * np.pi * 9 * tt))
        ph = 2 * np.pi * np.cumsum(f0) / SR
        # friction: a sawtooth-ish rub, its grain from noise bursts at the stick-slip rate
        rub = np.sign(np.sin(ph)) * 0.5 + np.sin(2 * ph) * 0.3
        grain = 0.6 + 0.4 * (rng.standard_normal(i1 - i0) > 0.8)
        env = np.sin(np.pi * tt / ln) ** 1.5
        out[i0:i1] += rub * grain * env
    write_wav("creak", norm(bandpass(out, 90, 1500), 0.5))


def line_thrown(rng):
    """A mooring line coming ashore: the swish of the coil through the air, the
    heavy wet slap of the rope on the planks, and a splash where its tail drops
    in the water."""
    dur = 1.4
    n = int(SR * dur)
    t = np.arange(n) / SR
    swish = bandpass(rng.standard_normal(n), 700, 3500) * np.exp(-((t - 0.25) / 0.12) ** 2) * 0.5
    slap_t = t - 0.48
    slap = lowpass(rng.standard_normal(n), 900) * np.exp(-np.maximum(slap_t, 0) * 30) * (slap_t > 0)
    thud = np.sin(2 * np.pi * 85 * t) * np.exp(-np.maximum(slap_t, 0) * 18) * (slap_t > 0)
    sp_t = t - 0.75
    splash = bandpass(rng.standard_normal(n), 400, 5000) * np.exp(-np.maximum(sp_t, 0) * 8) * (sp_t > 0) * 0.45
    write_wav("line_thrown", norm(swish + slap * 1.1 + thud * 0.6 + splash, 0.8))


def hail(rng):
    """A sailor's call across the water as the ship comes alongside: a long
    vowel on a falling pitch, "ho-o-e", a man's voice through formants, and a
    second shorter answer further off."""
    dur = 2.6
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for at, ln, f_hi, f_lo, gain in ((0.05, 1.2, 190.0, 140.0, 1.0), (1.5, 0.8, 170.0, 150.0, 0.55)):
        i0, i1 = int(at * SR), min(n, int((at + ln) * SR))
        tt = t[i0:i1] - t[i0]
        f0 = f_hi + (f_lo - f_hi) * (tt / ln) ** 1.3
        f0 = f0 * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * tt))
        ph = 2 * np.pi * np.cumsum(f0) / SR
        # a buzzy glottal source, shaped by "o" then "e" formant bands
        src = sum(np.sin(k * ph) / k for k in range(1, 16))
        o = bandpass(src, 400, 900)
        e = bandpass(src, 1700, 2600)
        mix = np.clip((tt - ln * 0.55) / (ln * 0.3), 0, 1)
        voice = o * (1 - mix * 0.6) + e * mix * 0.7 + lowpass(src, 400) * 0.6
        env = np.minimum(1, tt / 0.08) * np.minimum(1, (ln - tt) / 0.3)
        out[i0:i1] += voice * env * gain
    write_wav("hail", norm(lowpass(out, 3000), 0.55))


def rain_roof(rng):
    """Rain on a tiled roof heard from under it: a dense patter of small hard
    ticks on fired clay over the hiss of the shower, and the run-off gurgling
    at the eaves. Six seconds, looped (the hiss and the gurgle cross-faded at
    the join, the ticks scattered evenly round it)."""
    dur = 6.0
    n = int(SR * dur)
    fade = int(SR * 0.5)
    noise = rng.standard_normal(n + fade)
    noise[:fade] = noise[:fade] * np.linspace(0, 1, fade) + noise[n:] * np.linspace(1, 0, fade)
    noise = noise[:n]
    hiss = bandpass(noise, 1800, 7000) * 0.25
    ticks = np.zeros(n)
    for _ in range(int(dur * 140)):
        at = int(rng.uniform(0, n))
        ln = int(SR * 0.012)
        tt = np.arange(ln) / SR
        tick = np.sin(2 * np.pi * rng.uniform(1800, 4200) * tt) * np.exp(-tt * 600) * rng.uniform(0.3, 1.0)
        idx = (at + np.arange(ln)) % n
        ticks[idx] += tick
    gurgle = lowpass(noise, 500) * (0.6 + 0.4 * periodic_env(n, 3, rng, 1.5)) * 0.5
    write_wav("rain_roof", norm(hiss + ticks * 0.6 + gurgle, 0.6))


def drips(rng):
    """After the rain: water dripping off the eaves into puddles, irregular
    plinks with a short bubble of resonance, now near, now further. Eight
    seconds, looped (no drip across the join)."""
    dur = 8.0
    n = int(SR * dur)
    out = np.zeros(n)
    t_at = 0.2
    while t_at < dur - 0.5:
        ln = int(SR * 0.25)
        tt = np.arange(ln) / SR
        f = rng.uniform(900, 2200)
        # a drop into water: a pitch that rises as the bubble closes
        sweep = f * (1 + 0.8 * tt / 0.25)
        ph = 2 * np.pi * np.cumsum(sweep) / SR
        plink = np.sin(ph) * np.exp(-tt * rng.uniform(25, 45)) * rng.uniform(0.3, 1.0)
        i0 = int(t_at * SR)
        out[i0:i0 + ln] += plink[: max(0, min(ln, n - i0))]
        t_at += rng.uniform(0.25, 1.1)
    write_wav("drips", norm(lowpass(out, 5000), 0.5))


def cobbler(rng):
    """A cobbler at work: four or five small hammer taps on a sole held over an
    iron last, a dull leather thud under a short bright ring, unevenly spaced,
    the last one softer. Played now and then (StreetLife), not looped."""
    dur = 1.6
    n = int(SR * dur)
    out = np.zeros(n)
    at = 0.02
    k = int(rng.integers(4, 6))
    for i in range(k):
        ln = int(SR * 0.12)
        t = np.arange(ln) / SR
        thud = lowpass(rng.standard_normal(ln), 700) * np.exp(-t * 70)
        ring = np.sin(2 * np.pi * rng.uniform(1300, 1700) * t) * np.exp(-t * 90) * 0.5
        g = 1.0 if i < k - 1 else 0.55
        i0 = int(at * SR)
        out[i0:i0 + ln] += (thud + ring)[: max(0, min(ln, n - i0))] * g
        at += rng.uniform(0.18, 0.32)
    write_wav("cobbler", norm(out, 0.6))


def hoop(rng):
    """A bronze hoop rolling over stone: a low rumble of the rim on the ground
    and an uneven run of small bright ticks where it jumps a joint. A loop
    (filtered circularly), played while it rolls (Crossroads)."""
    n = int(SR * 2.0)
    out = lowpass(rng.standard_normal(n), 260) * 0.5
    out *= 0.7 + 0.3 * periodic_env(n, 6, rng, 1.0)
    for _ in range(int(rng.integers(9, 13))):
        ln = int(SR * 0.05)
        t = np.arange(ln) / SR
        tick = np.sin(2 * np.pi * rng.uniform(2200, 3400) * t) * np.exp(-t * 140)
        tick += lowpass(rng.standard_normal(ln), 1800) * np.exp(-t * 200) * 0.6
        i = int(rng.uniform(0, 1) * n)
        np.add.at(out, (np.arange(ln) + i) % n, tick * rng.uniform(0.4, 1.0))
    write_wav("hoop", norm(out, 0.5))


def strop(rng):
    """A razor stropped on a leather strap: four quick strokes, each a soft
    rising-falling swish, the blade turned between them. One-shot (Crossroads)."""
    dur = 1.5
    n = int(SR * dur)
    out = np.zeros(n)
    at = 0.03
    for i in range(4):
        ln = int(SR * rng.uniform(0.17, 0.22))
        t = np.linspace(0, 1, ln)
        swish = bandpass(rng.standard_normal(ln), 1800, 5200) * np.sin(np.pi * t) ** 1.5
        i0 = int(at * SR)
        out[i0:i0 + ln] += swish[: max(0, min(ln, n - i0))] * (1.0 if i % 2 == 0 else 0.8)
        at += ln / SR + rng.uniform(0.08, 0.14)
    write_wav("strop", norm(out, 0.5))


# ---------------------------------------------------------------- music
# Lyre (Karplus-Strong, `pluck`) and aulos (a double reed: odd-heavy harmonics
# through a reedy band, breath, a late vibrato) in D Dorian - the trailer's
# key, so the game and its trailer sound of one place. No sources are claimed:
# the tunes are the game's own, the instruments only what they were.

# D Dorian from D3: D E F G A B C D ... (index 7 = D4, 14 = D5)
MUSIC_SCALE = [146.83, 164.81, 174.61, 196.0, 220.0, 246.94, 261.63,
               293.66, 329.63, 349.23, 392.0, 440.0, 493.88, 523.25,
               587.33, 659.25, 698.46]


def _put(out: np.ndarray, x: np.ndarray, at: float, wrap: bool = False) -> None:
    """Adds `x` at `at` seconds; with `wrap` the tail comes round to the start
    (a loop's last notes ring on into its first bars)."""
    i = int(at * SR)
    if wrap:
        np.add.at(out, (np.arange(len(x)) + i) % len(out), x)
    else:
        j = min(len(out), i + len(x))
        out[i:j] += x[:j - i]


def aulos(freq: float, dur: float, rng, vib: float = 5.2, bright: float = 1.0) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = freq * (1 + 0.007 * np.sin(2 * np.pi * vib * t) * np.clip((t - 0.25) / 0.5, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.zeros(n)
    for k in range(1, 11):
        tone += (1.0 if k % 2 else 0.55) / k ** (1.1 - 0.25 * bright) * np.sin(k * ph)
    tone = bandpass(tone, 280, 2400 + 1200 * bright) + 0.04 * bandpass(rng.standard_normal(n), 1500, 4500)
    env = np.clip(t / 0.07, 0, 1) * np.clip((dur - t) / 0.18, 0, 1)
    return tone * env


def _drone(n: int, freqs, loop: bool = False) -> np.ndarray:
    """A soft drone; looped, each partial makes whole cycles over the loop."""
    t = np.arange(n) / SR
    out = np.zeros(n)
    for f, a in freqs:
        if loop:
            f = round(f * n / SR) * SR / n
        ph = 2 * np.pi * f * t
        out += a * (np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph))
    return out


def _wrap_reverb(x: np.ndarray, rng, seconds: float = 2.2, mix: float = 0.35) -> np.ndarray:
    """Reverb that wraps round, for a loop: the tail of the end lands on the start."""
    n = len(x)
    m = int(SR * seconds)
    ir = rng.standard_normal(m) * np.exp(-np.arange(m) / (SR * seconds / 5))
    wet = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, n), n)
    return x * (1 - mix) + norm(wet, np.max(np.abs(x))) * mix


def _phrase(out, notes, beat, at, rng, gain=0.6, wrap=False, ring=2.8):
    """notes: (beat, scale index) pairs, played on the lyre, each a little
    early or late and louder or softer, as a hand plays."""
    for b, k in notes:
        p = pluck(MUSIC_SCALE[k], ring, rng) * gain * rng.uniform(0.8, 1.05)
        _put(out, p, at + b * beat + rng.uniform(-0.012, 0.012), wrap)


def music_title(rng):
    """The title screen: a slow lyre tune over a quiet drone, 38.4 s, looping
    without a seam (the drone makes whole cycles, the last notes and the
    reverb ring on into the first bars)."""
    beat = 0.6
    dur = 64 * beat
    n = int(SR * dur)
    out = 0.16 * _drone(n, ((73.42, 1.0), (110.0, 0.5), (146.83, 0.3)), loop=True)
    a = [(0, 11), (2, 14), (3, 13), (4, 11), (6, 10), (7, 9), (8, 8), (10, 7), (12, 11), (14, 9)]
    b = [(0, 9), (1, 10), (2, 11), (4, 13), (6, 11), (7, 10), (8, 9), (9, 8), (10, 9), (12, 7), (12, 4)]
    for at, notes, gain in ((0, a, 0.6), (16, b, 0.55), (32, a, 0.6), (48, b, 0.5)):
        _phrase(out, notes, beat, at * beat, rng, gain, wrap=True)
    # a low string under the start of each half
    for at in (0, 32):
        _put(out, pluck(MUSIC_SCALE[0], 4.0, rng, 0.998) * 0.5, at * beat, wrap=True)
    write_wav("music_title", norm(_wrap_reverb(out, rng), 0.7))


def music_dusk(rng):
    """When the lamps are lit: the aulos over its own drone pipe, slower and
    lower than the day, the lyre answering; 26 s, fading out."""
    dur = 26.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    _put(out, aulos(MUSIC_SCALE[7], dur - 1.0, rng, vib=4.0, bright=0.3) * 0.22, 0.5)
    tune = [(0.8, 11, 1.6), (2.4, 10, 0.8), (3.2, 9, 1.2), (4.4, 8, 0.6), (5.0, 9, 2.4),
            (8.0, 11, 1.0), (9.0, 12, 0.8), (9.8, 11, 1.2), (11.0, 10, 0.8), (11.8, 9, 3.0),
            (15.6, 9, 0.8), (16.4, 8, 0.8), (17.2, 7, 4.0)]
    for at, k, d in tune:
        _put(out, aulos(MUSIC_SCALE[k], d + 0.15, rng, bright=0.8) * 0.5, at)
    _phrase(out, [(0, 7), (0.05, 11), (1.5, 9), (3, 7)], 1.0, 21.0, rng, 0.45, ring=4.0)
    out *= np.clip(t / 1.5, 0, 1) * np.clip((dur - t) / 4.0, 0, 1)
    write_wav("music_dusk", norm(reverb(out, rng, 2.4, 0.4), 0.65))


def music_dream(rng):
    """Falling asleep in the sanctuary: low single strings far apart, an aulos
    a long way off bending down to D, much reverb; 28 s, played over the
    dream's own drone."""
    dur = 28.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for at, k in ((0.5, 0), (4.0, 4), (8.5, 2), (13.0, 0), (17.5, 3), (22.0, 0)):
        _put(out, pluck(MUSIC_SCALE[k], 5.0, rng, 0.998) * 0.55, at)
    for at, k, d in ((6.0, 11, 3.0), (14.5, 10, 2.5), (19.0, 9, 2.0), (21.2, 7, 4.5)):
        _put(out, lowpass(aulos(MUSIC_SCALE[k], d, rng, vib=3.5, bright=0.2), 1200) * 0.3, at)
    out *= np.clip(t / 2.0, 0, 1) * np.clip((dur - t) / 5.0, 0, 1)
    write_wav("music_dream", norm(reverb(out, rng, 3.5, 0.55), 0.6))


def music_find(rng):
    """A find: the lyre runs up D - A - D and rests on A and D together; 3.2 s."""
    dur = 3.2
    out = np.zeros(int(SR * dur))
    _phrase(out, [(0, 7), (1, 11), (2, 14), (3.2, 11), (3.24, 14)], 0.12, 0.02, rng, 0.6, ring=2.6)
    t = np.arange(len(out)) / SR
    out *= np.clip((dur - t) / 0.6, 0, 1)
    write_wav("music_find", norm(reverb(out, rng, 1.8, 0.3), 0.6))


def music_day(rng):
    """Phrases by day, one now and then when a new place is reached: three
    short lyre tunes, 9-11 s each, each from the same mode but its own."""
    tunes = [
        [(0, 11), (1, 13), (2, 14), (4, 13), (5, 11), (6, 10), (8, 11)],
        [(0, 7), (1, 9), (2, 11), (3, 10), (4, 9), (6, 8), (7, 7), (7.05, 4)],
        [(0, 14), (1.5, 13), (2, 11), (3, 12), (4, 11), (5, 9), (6, 10), (8, 9), (8.05, 7)],
    ]
    for i, notes in enumerate(tunes):
        dur = notes[-1][0] * 0.62 + 3.5
        out = np.zeros(int(SR * dur))
        _phrase(out, notes, 0.62, 0.05, rng, 0.55)
        t = np.arange(len(out)) / SR
        out *= np.clip((dur - t) / 1.5, 0, 1)
        write_wav("music_day_%d" % i, norm(reverb(out, rng, 2.0, 0.35), 0.55))
# The figure atlas: the textures people are made of, packed into one 128 px
# sheet so each limb of a figure is one surface (one draw call) instead of two
# or three (docs/AUDIT.md). texture name -> (x, y, size) in pixels; each texture
# is scaled (nearest) to fill its tile once. `cloth` (64 px) stays out: it would
# have to be halved, and few wear it. MeshKit.ATLAS_TILES mirrors this layout;
# test_figure_atlas compares them.
ATLAS_TILES = {
    "chiton": (0, 0, 64),
    "skin": (64, 0, 32), "hair": (96, 0, 32),
    "fleece": (64, 32, 32), "basket": (96, 32, 32),
    "fur": (0, 64, 32), "white": (32, 64, 32), "face_bare": (64, 64, 32), "face_short": (96, 64, 32),
    "face_beard": (0, 96, 32), "face_woman": (32, 96, 32),
}


def figure_atlas():
    """Composes the sheet from the textures already written; no rng, so it
    changes only when one of them does."""
    sheet = np.zeros((128, 128, 3), np.uint8)
    for name, (x, y, size) in ATLAS_TILES.items():
        img = Image.open(TEX / f"{name}.png").convert("RGB")
        # one repeat of the texture fills the tile, so UVs keep their scale
        a = np.asarray(img.resize((size, size), Image.NEAREST))
        sheet[y:y + size, x:x + size] = a
    save("figure_atlas", sheet)


if __name__ == "__main__":
    main()
