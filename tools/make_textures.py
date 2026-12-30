#!/usr/bin/env python3
"""Bakes the noise maps the pack ships with. Fixed seeds, all tileable.   needs: numpy numba scipy pillow"""
import pathlib, numpy as np
from PIL import Image
from make_noise import vac, worley, R
OUT = pathlib.Path(__file__).resolve().parent.parent / 'shaders/textures'
def ripples(n=256):
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi; r = R(5); h = 0
    for _ in range(60):
        kx, ky = r.integers(-18, 19), r.integers(-18, 19); h = h + np.sin(kx * x + ky * y + r.random() * 6.28) / (np.hypot(kx, ky) + .1) ** 1.1
    h /= np.abs(h).max(); gx, gy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0); s = np.abs(np.stack([gx, gy])).max()
    c = 1 - worley(n, 12, 300); c = (c - c.min()) / (c.max() - c.min())
    return np.stack([gx / s * .5 + .5, gy / s * .5 + .5, h * .5 + .5, c], -1)
if __name__ == '__main__':
    b = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype('u1')
    Image.fromarray(b(vac(128, 1))).convert('RGB').save(OUT / 'dots.png', optimize=True)
    Image.fromarray(b(ripples()), 'RGBA').save(OUT / 'ripples.png', optimize=True)
    for f, blur in (('dots', False), ('ripples', True)): (OUT / f'{f}.png.mcmeta').write_text('{"texture":{"blur":%s,"clamp":false}}\n' % str(blur).lower())
