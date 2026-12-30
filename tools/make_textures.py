#!/usr/bin/env python3
"""Bakes the maps the pack ships with. Fixed seeds, all tileable.   needs: numpy numba scipy pillow"""
import pathlib, numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates
from make_noise import fbm2, worley, R
OUT = pathlib.Path(__file__).resolve().parent.parent / 'shaders/textures'
def flat(a):
    # every value equally often: a threshold of 0.3 then always covers 70 % of the paper
    r = np.empty(a.size); r[np.argsort(a, axis=None)] = np.linspace(0, 1, a.size); return r.reshape(a.shape)
def ripples(n=256):
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi; r = R(5); h = 0
    for _ in range(60):
        kx, ky = r.integers(-18, 19), r.integers(-18, 19); h = h + np.sin(kx * x + ky * y + r.random() * 6.28) / (np.hypot(kx, ky) + .1) ** 1.1
    h /= np.abs(h).max(); gx, gy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0); s = np.abs(np.stack([gx, gy])).max()
    c = 1 - worley(n, 12, 300); c = (c - c.min()) / (c.max() - c.min())
    return np.stack([gx / s * .5 + .5, gy / s * .5 + .5, h * .5 + .5, c], -1)
def paint(n=512):
    """Four hills-and-valleys maps. Cut at a height, each gives a brush stroke of wet paint: rounded
    where it is smooth, fingered where the paint ran into wet paper."""
    y, x = np.mgrid[0:n, 0:n].astype(float); out = []
    for k in range(4):
        s = 700 + 50 * k; big = fbm2(n, 3 + k % 2, 2, s)
        wx, wy = fbm2(n, 5, 4, s + 10), fbm2(n, 5, 4, s + 20) # pushed about, for the fingers
        a = map_coordinates(big, [y + wy * n * .11, x + wx * n * .11], order=1, mode='grid-wrap')
        fine = fbm2(n, 12, 3, s + 30); ran = np.clip(fbm2(n, 3, 2, s + 40) * 2.2 + .35, 0, 1)
        out.append(flat(a + fine * (.03 + .13 * ran)))
    return np.stack(out, -1)
def ball(n):
    """Directions for a ball folded flat into a square: an octahedron, one pixel of rim that repeats what is
    across the fold"""
    p = ((np.arange(n) + .5) / n - .5) / (.5 - 1 / n); X, Z = np.meshgrid(p, p)
    for _ in range(2): # over the rim: on the far side
        o = np.abs(X) > 1; X, Z = np.where(o, np.sign(X) * 2 - X, X), np.where(o, -Z, Z)
        o = np.abs(Z) > 1; X, Z = np.where(o, -X, X), np.where(o, np.sign(Z) * 2 - Z, Z)
    Y = 1 - np.abs(X) - np.abs(Z); b = Y < 0
    x, z = np.where(b, (1 - np.abs(Z)) * np.where(X < 0, -1, 1), X), np.where(b, (1 - np.abs(X)) * np.where(Z < 0, -1, 1), Z)
    d = np.stack([x, Y, z]); return d / np.linalg.norm(d, axis=0)
def noise(q, f, o, seed):
    """Smooth hills in space, seen on the ball"""
    s = 0
    for k in range(o):
        g = R(seed + k).normal(size=(16, 16, 16)); s = s + map_coordinates(g, [c * f * 2 ** k + 8 + .37 * k for c in q], order=3, mode='grid-wrap') * .5 ** k
    return s
def clouds(n=1024):
    """Banks of puffy clouds with flat bottoms and wide open sky between them. r: a cut at 1 - c covers the
    share c of the sky, g: light from the foot (0) to the top (1) of a cloud, b: washes within"""
    d = ball(n); r = R(77); total = np.zeros((n, n)); lit = np.zeros((n, n))
    q = d + np.stack([noise(d, 5, 3, 810 + 5 * j) for j in range(3)]) * .010 + np.stack([noise(d, 19, 2, 830 + 5 * j) for j in range(3)]) * .0035 # edges that ran
    banks = []
    while len(banks) < 26: # far ones small and close to the horizon, a few big ones above
        e = np.radians(5 + 62 * r.random() ** 1.5); a = r.random() * 2 * np.pi; c = np.array([np.cos(a) * np.cos(e), np.sin(e), np.sin(a) * np.cos(e)]); size = (.040 + .20 * np.sin(e)) * (.7 + .6 * r.random())
        if all(np.arccos(np.clip(c @ k, -1, 1)) > 1.6 * (size + z) for k, z in banks): banks.append((c, size))
    for c, size in banks:
        side = np.cross([0, 1, 0], c); side /= np.linalg.norm(side); above = np.cross(c, side); wide = size * (.9 + 1.0 * r.random()); peak = r.random() * 1.0 - .5
        u, v = np.tensordot(side, q, 1), np.tensordot(above, q, 1); front = np.tensordot(c, q, 1) > .2; puffs = []
        m = r.integers(6, 10)
        for k in range(m): # big puffs side by side, all standing on one line
            t = (k + .5) / m * 2 - 1 + r.normal() * .08; high = max(1 - (t - peak) ** 2 / (1 + abs(peak)) ** 2, .05)
            big = size * (.22 + .34 * high) * (.75 + .5 * r.random()); puffs.append((t * wide, big * .45 + size * .30 * high * r.random(), big))
        for x, y, big in puffs[:]: # small ones sit on their shoulders
            for _ in range(3): a = np.radians(90 + r.normal() * 55); puffs.append((x + np.cos(a) * big * .85, y + np.sin(a) * big * .85, big * (.28 + .27 * r.random())))
        w = np.zeros((n, n)); l = np.zeros((n, n)); k_ = 11 / size
        for x, y, big in puffs:
            s = np.hypot(u - x, v - y) - big; e = np.exp(np.clip(-s * k_ * 3.2, -60, 60)); w += e; l += e * np.clip((v - y) / big * .5 + .5, 0, 1) # light from above on every puff
        l = l / np.maximum(w, 1e-30) * .55 + np.clip(v / size, 0, 1) * .45
        one = np.where(front, -np.log(np.maximum(w, 1e-26)) / (k_ * 3.2), 9.); one = np.maximum(one, -(v + size * .06) * .9) / size ** .5
        e = np.exp(np.clip(-one * 55, -60, 60)); total += e; lit += e * l
    body = -np.log(total) / 55; light = lit / total
    body = np.minimum(body, 1.2) + noise(d, 2.6, 3, 840) * .040 + noise(d, 14, 3, 850) * .009
    top = d[1] > .02; rank = np.searchsorted(np.sort(-body[top]), -body) / top.sum() # by the sky one can see
    light = np.clip(light + noise(d, 9, 3, 860) * .06, 0, 1)
    return np.stack([rank, light, flat(noise(d, 5, 3, 870) + noise(d, 15, 2, 880) * .2), np.ones((n, n))], -1)
def dome(n=1024):
    """The same kind of maps as paint(), wrapped round a ball"""
    d = ball(n); out = []
    for k, f in enumerate((1.7, 1.9, 2.3, 2.8)):
        s = 500 + 40 * k; push = np.stack([noise(d, 3.1, 3, s + 5 * j) for j in range(3)]); q = d + push * .085
        ran = np.clip(noise(d, 2, 1, s + 20) * .5 + .4, 0, 1)
        out.append(flat(noise(q, f, 2, s + 25) + noise(d, 9, 2, s + 30) * (.03 + .16 * ran)))
    return np.stack(out, -1)
def paper(n=256):
    """The grain of cold-pressed paper: soft bumps, no dots"""
    a = fbm2(n, 24, 3, 900) + .5 * fbm2(n, 9, 2, 910); return flat(a) * .7 + .15
if __name__ == '__main__':
    b = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype('u1')
    r = ripples(); r[..., 3] = paper()
    Image.fromarray(b(r), 'RGBA').save(OUT / 'ripples.png', optimize=True)
    Image.fromarray(b(paint()), 'RGBA').save(OUT / 'paint.png', optimize=True)
    Image.fromarray(b(dome()), 'RGBA').save(OUT / 'dome.png', optimize=True)
    Image.fromarray(b(clouds())[..., :3], 'RGB').save(OUT / 'clouds.png', optimize=True)
    for f in ('ripples', 'paint', 'dome', 'clouds'): (OUT / f'{f}.png.mcmeta').write_text('{"texture":{"blur":true,"clamp":false}}\n')
