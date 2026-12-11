#!/usr/bin/env python3
"""Generate tileable PBR-ish albedo textures for StormSiege (procedural, CC0)."""
import numpy as np
from PIL import Image, ImageFilter
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
S = 512


def noise(s, octaves=5, persistence=0.55):
    out = np.zeros((s, s))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        size = max(2, 2 ** (o + 2))
        small = rng.random((size, size))
        img = np.array(Image.fromarray((small * 255).astype(np.uint8)).resize((s, s), Image.BICUBIC)) / 255.0
        out += img * amp
        total += amp
        amp *= persistence
    return out / total


def save(arr, name):
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    img.save(os.path.join(OUT, name))
    print("saved", name)


def make_tileable(n):
    # blend edges to approximate tileability
    w = 64
    for arr in (n,):
        left = arr[:, :w].copy(); right = arr[:, -w:].copy()
        t = np.linspace(0, 1, w)[None, :]
        arr[:, :w] = arr[:, :w] * t + right * (1 - t)
        arr[:, -w:] = arr[:, -w:] * (1 - t) + left * t
        top = arr[:w, :].copy(); bot = arr[-w:, :].copy()
        t2 = np.linspace(0, 1, w)[:, None]
        arr[:w, :] = arr[:w, :] * t2 + bot * (1 - t2)
        arr[-w:, :] = arr[-w:, :] * (1 - t2) + top * t2
    return n


def colorize(n, c1, c2, c3=None):
    n = (n - n.min()) / (np.ptp(n) + 1e-6)
    if c3 is None:
        arr = c1[None, None, :] * (1 - n[..., None]) + c2[None, None, :] * n[..., None]
    else:
        mid = np.clip(n * 2, 0, 1)
        arr = np.where((n < .5)[..., None],
                       c1[None, None, :] * (1 - mid[..., None]) + c2[None, None, :] * mid[..., None],
                       c2[None, None, :] * (2 - mid[..., None]) + c3[None, None, :] * (mid[..., None] - 1))
    return arr * 255


C = lambda h: np.array([int(h[i:i+2], 16) for i in (1, 3, 5)], float)

# Sand (desert ground)
n = make_tileable(noise(S, 6)); rip = np.sin(np.linspace(0, 40, S)[None, :] + n * 12) * 0.08
save(colorize(np.clip(n + rip, 0, 1), C("#8a6f4d"), C("#c9ab7a"), C("#e6cf9e")), "sand_albedo.png")

# Stone blocks (castle walls)
n = make_tileable(noise(S, 5))
yy, xx = np.mgrid[0:S, 0:S]
bh, bw = 64, 128
rows = yy // bh
off = (rows % 2) * (bw // 2)
mx = ((xx + off) % bw); my = yy % bh
mortar = ((mx < 5) | (my < 5)).astype(float)
blocks = (np.clip(n * 1.2 - mortar * 0.45, 0, 1))
save(colorize(blocks, C("#5e5648"), C("#9a8f77"), C("#b8ad93")), "stone_blocks_albedo.png")

# Ruined plaster (city buildings)
n = make_tileable(noise(S, 6))
crack = np.abs(np.sin(n * 22)) < 0.06
arr = colorize(n, C("#a3957e"), C("#cfc4ab"))
arr[crack] *= 0.55
save(arr, "plaster_albedo.png")

# Concrete / rubble
n = make_tileable(noise(S, 7))
save(colorize(n, C("#6b6b66"), C("#9c9c94"), C("#b5b5ab")), "concrete_albedo.png")

# Metal (containers, weapons detail)
n = make_tileable(noise(S, 4, 0.4))
rust = make_tileable(noise(S, 5)) > 0.72
arr = colorize(n, C("#4c5257"), C("#7d848a"))
arr[rust] = arr[rust] * 0.5 + np.array([120, 66, 30]) * 0.5
save(arr, "metal_albedo.png")

# Wood (crates, bridges)
yy2 = np.linspace(0, 30, S)[:, None]
grain = np.sin(yy2 + noise(S, 3) * 8) * 0.12
n2 = np.clip(make_tileable(noise(S, 5)) + grain, 0, 1)
save(colorize(n2, C("#5d4226"), C("#8f6b3e"), C("#a9814e")), "wood_albedo.png")

# Grass / jungle ground
n = make_tileable(noise(S, 7))
save(colorize(n, C("#3d5a2a"), C("#5e7d37"), C("#86a04c")), "grass_albedo.png")

# Camouflage fabric (player gear / tents)
n = make_tileable(noise(S, 6))
blobs = rng.random((S, S))
blobs = np.array(Image.fromarray((blobs * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(18))) / 255.0
camo = np.digitize(n * 0.6 + blobs * 0.4, [0.33, 0.5, 0.68])
pal = np.array([C("#6b6242"), C("#7d7350"), C("#948a63"), C("#54503a")])
save(pal[camo], "camo_albedo.png")

# Rocky mountain
n = make_tileable(noise(S, 7, 0.6))
save(colorize(n, C("#6f6257"), C("#99897a"), C("#c2b4a4")), "rock_albedo.png")

print("done")
