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
def flakes(n=512):
    """Sixteen snowflakes as one would paint them, in 4 x 4 fields. Units: 1 is the size of the flake, a field reaches out to 1.25.
    r: distance to its edge, 0.5 on it, g: the wash inside"""
    r = R(77); m = n // 4; y, x = np.mgrid[0:m, 0:m]; x = (x + .5) / m * 2.5 - 1.25; y = (y + .5) / m * 2.5 - 1.25; out = np.zeros((n, n, 3))
    wash = fbm2(n, 7, 3, 990); wash = flat(wash)
    disc = lambda c, s: np.hypot(x - c[0], y - c[1]) - s
    way = lambda t: np.array([np.cos(t), np.sin(t)])
    def stroke(a, b, s, e): # from a to b, s thick at first and e in the end
        d = b - a; t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(x - a[0] - t * d[0], y - a[1] - t * d[1]) - (s + (e - s) * t)
    O = np.zeros(2)
    def star(twigs, thick, heart, tip=0.):
        d = disc(O, heart); turn = r.uniform(0, 1)
        for i in range(6): # drawn by hand: no arm quite like the next
            t = turn + i * np.pi / 3 + r.normal(0, .05); l = r.uniform(.86, 1.02); u = way(t); d = np.minimum(d, stroke(O, u * l, thick * 1.15, thick * .7))
            if tip: d = np.minimum(d, disc(u * l, tip))
            for f, s in twigs:
                for k in (-1, 1): d = np.minimum(d, stroke(u * l * f, u * l * f + way(t + k * r.uniform(.85, 1.1)) * s * r.uniform(.85, 1.15), thick * .85, thick * .5))
        return d
    def plate(petals, deep): # a flower-like plate
        a = np.arctan2(y, x); h = np.hypot(x, y); return (h - (.80 + deep * np.cos(petals * a + r.uniform(0, 6)) + .04 * np.sin(2 * a + 1))) * .8
    def clump(k): # several that stuck together
        d = np.full(x.shape, 9.)
        for i in range(k): t = i * 6.28 / k + r.normal(0, .5); d = np.minimum(d, disc(way(t) * r.uniform(.28, .46), r.uniform(.32, .46)))
        return d
    D = [star([(.55, .34)], .10, .20), star([(.38, .26), (.68, .28)], .085, .16), star([(.62, .24)], .10, .30, .13), star([], .13, .24, .17),
         star([(.50, .40)], .09, .14), plate(6, .16), plate(6, .24), plate(5, .20), clump(4), clump(5), clump(6), clump(3), star([(.30, .30), (.74, .22)], .10, .18), plate(6, .09), plate(3, .10) + .12, plate(2, .14) + .10]
    for k, d in enumerate(D):
        i, j = k // 4 * m, k % 4 * m; out[i:i + m, j:j + m, 0] = np.clip(.5 - d / .8, 0, 1); out[i:i + m, j:j + m, 1] = wash[i:i + m, j:j + m]
    return out
if __name__ == '__main__':
    b = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype('u1')
    r = ripples(); r[..., 3] = paper()
    Image.fromarray(b(r), 'RGBA').save(OUT / 'ripples.png', optimize=True)
    Image.fromarray(b(paint()), 'RGBA').save(OUT / 'paint.png', optimize=True)
    Image.fromarray(b(dome()), 'RGBA').save(OUT / 'dome.png', optimize=True)
    Image.fromarray(b(clouds())[..., :3], 'RGB').save(OUT / 'clouds.png', optimize=True)
    Image.fromarray(b(flakes()), 'RGB').save(OUT / 'flakes.png', optimize=True)
    for f in ('ripples', 'paint', 'dome', 'clouds', 'flakes'): (OUT / f'{f}.png.mcmeta').write_text('{"texture":{"blur":true,"clamp":false}}\n')
