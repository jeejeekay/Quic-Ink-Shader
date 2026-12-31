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
    """Sixteen snowflakes in 4 x 4 fields, every one with six equal arms. Units: 1 is the size of the flake, a field reaches out
    to 1.25. r: distance to its edge, 0.5 on it, g: the wash inside"""
    m = n // 4; y, x = np.mgrid[0:m, 0:m]; x = (x + .5) / m * 2.5 - 1.25; y = (y + .5) / m * 2.5 - 1.25; out = np.zeros((n, n, 3)); wash = flat(fbm2(n, 7, 3, 990))
    # folded into half of one arm: whatever is drawn there comes out twelve times
    h = np.hypot(x, y); a = np.abs((np.arctan2(y, x) + np.pi / 6) % (np.pi / 3) - np.pi / 6); u, v = h * np.cos(a), h * np.sin(a)
    def line(p, q, s, e): # from p to q, s thick at first and e in the end
        p = np.array(p, float); d = np.array(q, float) - p; t = np.clip(((u - p[0]) * d[0] + (v - p[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(u - p[0] - t * d[0], v - p[1] - t * d[1]) - (s + (e - s) * t)
    hexagon = lambda s: h * np.cos(np.pi / 6 - a) - s # corners on the arms
    def twig(f, l, s, lean=np.pi / 3): return line((f, 0), (f + l * np.cos(lean), l * np.sin(lean)), s, s * .6)
    def arm(s, l=1., e=None): return line((0, 0), (l, 0), s, s * .7 if e is None else e)
    dot = lambda f, s: np.hypot(u - f, v) - s
    kite = lambda f, l, w: np.maximum(np.abs(u - f) / l + v / w - 1, -9) * min(l, w) * .8 # a leaf on the arm
    J = lambda *d: np.minimum.reduce(d); cut = lambda d, *c: np.maximum.reduce([d, *[-k for k in c]])
    D = [J(arm(.085), twig(.42, .34, .07), twig(.70, .22, .06)), # a fir branch
         J(arm(.075), twig(.30, .22, .06), twig(.52, .32, .06), twig(.76, .20, .055)), # a fern
         J(arm(.09), twig(.58, .36, .075)), # a plain star with one fork
         J(arm(.08), dot(.94, .13), twig(.50, .26, .065)), # with knobs
         J(arm(.075), cut(hexagon(.46), hexagon(.30)), twig(.72, .24, .06)), # a ring in the middle
         J(arm(.07), cut(hexagon(.62), hexagon(.48)), cut(hexagon(.30), hexagon(.16))), # two rings
         J(kite(.66, .36, .20), arm(.07), hexagon(.20)), # six leaves
         J(kite(.74, .27, .17), arm(.07), twig(.36, .26, .065)), # leaves and twigs
         J(arm(.10, 1., .03), hexagon(.26)), # needles
         J(arm(.08), twig(.40, .30, .065, np.pi / 2.2), twig(.70, .20, .06, np.pi / 2.2)), # square twigs
         J(arm(.08), twig(.80, .28, .065, np.pi * .72), twig(.46, .20, .06)), # barbs that point back
         cut(J(hexagon(.66), arm(.08)), kite(.38, .20, .10)), # a plate with six windows
         J(arm(.07), line((.62, 0), (.62 * .75, .62 * .433), .06, .06), twig(.80, .20, .055)), # a web
         J(arm(.08), dot(.50, .11), dot(.92, .09), hexagon(.18)), # pearls on a string
         J(arm(.075), twig(.24, .52, .06), twig(.62, .28, .055)), # long inner twigs
         J(cut(hexagon(.40), hexagon(.24)), arm(.08), kite(.84, .18, .15))]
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
