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
    """Wide sheets of cloud, painted with a big brush: gathered in a few systems, with large open sky between.
    r: a cut at 1 - c covers the share c of the sky, g and b: washes that cross them, most where they are thick"""
    d = ball(n); w = d * np.array([1, 1.7, 1])[:, None, None] # lower and longer than high
    push = np.stack([noise(w, 2.2, 4, 700 + 5 * j) for j in range(3)]); q = w + push * .10
    where = noise(d, 1.05, 1, 725) # which part of the sky has any
    ran = np.clip(noise(d, 2, 1, 730) * .5 + .45, 0, 1)
    sheet = noise(q, 1.9, 2, 735); fine = noise(w + push * .05, 8, 3, 740) * (.05 + .17 * ran)
    body = where * 1.15 + sheet * .62 + fine; top = d[1] > .02
    rank = lambda a: np.searchsorted(np.sort(a[top]), a) / top.sum() # by the sky one can see
    r = rank(body)
    return np.stack([r, rank(noise(q, 2.1, 2, 750) + body * .55 + fine), rank(noise(q, 2.7, 2, 760) + body * .35 + fine * .8), np.ones((n, n))], -1)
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
def flakes(px=128, tall=8, many=58, near=0.05):
    """Snow as dabs of the brush, no two alike: one block wide, eight high. r: distance to the edge of the nearest one, 0.5 on
    it, g: how much paint is in it, b: how pale"""
    r = R(77); h = px * tall; y, x = np.mgrid[0:h, 0:px]; x = (x + .5) / px; y = (y + .5) / px
    best = np.full(x.shape, 9.); much = np.zeros(x.shape); pale = np.zeros(x.shape); spots = []
    def disc(p, q, c, s): return np.hypot(p - c[0], q - c[1]) - s
    def stroke(p, q, a, b, s, e): # from a to b, s thick at first and e in the end
        d = np.array(b) - a; t = np.clip(((p - a[0]) * d[0] + (q - a[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(p - a[0] - t * d[0], q - a[1] - t * d[1]) - (s + (e - s) * t)
    for k in range(many):
        kind = ('star', 'star', 'star', 'star', *['clump'] * 6, *['dab'] * 5, *['lump'] * 5, *['spray'] * 4)[k] if k < 24 else ('crumb', 'dab', 'lump')[k % 3]
        for _ in range(400): # not on top of each other
            size = {'star': r.uniform(.050, .085), 'clump': r.uniform(.035, .058), 'dab': r.uniform(.020, .045), 'lump': r.uniform(.016, .034), 'spray': r.uniform(.035, .05), 'crumb': r.uniform(.009, .016)}[kind]
            c = np.array([r.uniform(.09 + size, .91 - size), r.uniform(0, tall)])
            if kind == 'star': c = np.array([(.2, .7, .45, .8)[k], tall * (k + r.uniform(.2, .8)) / 4]) # far from one another
            if all(np.hypot(c[0] - o[0], (c[1] - o[1] + tall / 2) % tall - tall / 2) > size + s + .05 for o, s in spots): break
        spots.append((c, size)); p = x - c[0]; q = (y - c[1] + tall / 2) % tall - tall / 2; a = np.arctan2(q, p); turn = r.uniform(0, 6.28)
        if kind == 'star': # six arms, drawn by hand: none as long as the next
            d = disc(p, q, (0, 0), size * .16)
            for i in range(6):
                t = turn + i * np.pi / 3 + r.normal(0, .10); l = size * r.uniform(.72, 1.05); u = np.array([np.cos(t), np.sin(t)]); d = np.minimum(d, stroke(p, q, np.zeros(2), u * l, size * .15, size * .08))
                if r.random() < .8:
                    for s in (-1, 1): v = np.array([np.cos(t + s * .95), np.sin(t + s * .95)]); d = np.minimum(d, stroke(p, q, u * l * .52, u * l * .52 + v * l * r.uniform(.22, .38), size * .10, size * .06))
        elif kind == 'clump':
            d = np.full(x.shape, 9.)
            for i in range(r.integers(4, 7)): t = r.uniform(0, 6.28); d = np.minimum(d, disc(p, q, np.array([np.cos(t), np.sin(t)]) * size * r.uniform(.2, .62), size * r.uniform(.22, .48)))
        elif kind == 'dab': # one short, bent stroke
            u = np.array([np.cos(turn), np.sin(turn)]); v = np.array([-u[1], u[0]]) * size * r.uniform(-.5, .5); d = np.minimum(stroke(p, q, -u * size, v, size * .16, size * .42), stroke(p, q, v, u * size, size * .42, size * .10))
        elif kind == 'spray': # a drop and what flew off it
            d = disc(p, q, (0, 0), size * .36)
            for i in range(r.integers(3, 6)): t = r.uniform(0, 6.28); d = np.minimum(d, disc(p, q, np.array([np.cos(t), np.sin(t)]) * size * r.uniform(.62, 1.), size * r.uniform(.09, .20)))
        else: d = np.hypot(p, q) - size * (1 + .20 * np.sin(2 * a + turn) + .13 * np.sin(3 * a + turn * 2) + .06 * np.sin(5 * a + turn * 3))
        paint_ = r.uniform(.45, .95) if kind != 'star' else r.uniform(.7, .95); w = d < best
        best = np.where(w, d, best); much = np.where(w, paint_, much); pale = np.where(w, r.uniform(0, 1), pale)
    return np.stack([.5 - best / near * .5, much, pale], -1)
if __name__ == '__main__':
    b = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype('u1')
    r = ripples(); r[..., 3] = paper()
    Image.fromarray(b(r), 'RGBA').save(OUT / 'ripples.png', optimize=True)
    Image.fromarray(b(paint()), 'RGBA').save(OUT / 'paint.png', optimize=True)
    Image.fromarray(b(dome()), 'RGBA').save(OUT / 'dome.png', optimize=True)
    Image.fromarray(b(clouds())[..., :3], 'RGB').save(OUT / 'clouds.png', optimize=True)
    Image.fromarray(b(flakes()), 'RGB').save(OUT / 'flakes.png', optimize=True)
    for f in ('ripples', 'paint', 'dome', 'clouds', 'flakes'): (OUT / f'{f}.png.mcmeta').write_text('{"texture":{"blur":true,"clamp":false}}\n')
