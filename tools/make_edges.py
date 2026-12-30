#!/usr/bin/env python3
"""Writes textures/edges.png: which sides of a stream end in the air. A shader knows of a block of running water only how
strong it is and how high it stands at its corners. This lets water run over random land the way Minecraft does it
(FlowingFluid), and notes for every combination what the neighbours were.   needs: pip install numpy pillow
Red, at (height 1, (strength - 1) * 97 + height 2), heights of a side's two corners in 108ths, the lower one first:
0 water, 1 air, 2 to 127 air if the other two corners add up to at most (red - 2) 36ths, 128 and up: to at least (red - 128).
Green, at (height, (strength - 1) * 97): 1 if across this corner there is air, though both sides that meet there have water"""
import collections, multiprocessing as mp, pathlib, random
import numpy as np
from PIL import Image
D4=((1,0),(-1,0),(0,1),(0,-1))
def world(r,n=18):
    solid=set(); ground={}
    kind=r.random()
    for x in range(n):
        for z in range(n): ground[x,z]='s'
    # sea or holes
    if kind<.75:
        for _ in range(r.randint(1,4)):
            a,b,w,h=r.randrange(n),r.randrange(n),r.randint(1,14),r.randint(1,14); k=r.choice('wwh')
            for x in range(a,min(a+w,n)):
                for z in range(b,min(b+h,n)):
                    ground[x,z]=k
        for _ in range(r.randint(0,25)): x,z=r.randrange(n),r.randrange(n); ground[x,z]=r.choice('swh')
    for _ in range(r.randint(0,5)):
        a,b,w,h=r.randrange(n),r.randrange(n),r.randint(1,10),r.randint(1,3)
        if r.random()<.5: w,h=h,w
        for x in range(a,min(a+w,n)):
            for z in range(b,min(b+h,n)): solid.add((x,z))
    for _ in range(r.randint(0,14)): solid.add((r.randrange(n),r.randrange(n)))
    src={(r.randrange(3,n-3),r.randrange(3,n-3)) for _ in range(r.randint(1,4))}-solid
    if r.random()<.2:
        x,z=r.randrange(4,n-8),r.randrange(4,n-8); src|={(x+i,z+j) for i in range(r.randint(1,3)) for j in range(r.randint(1,3))}-solid
    inside=lambda p:0<=p[0]<n and 0<=p[1]<n
    amt={p:8 for p in src}; source=set(src)
    # a source may form between two sources over solid ground
    ok=lambda p:inside(p) and p not in solid
    hole=lambda p:ground[p]!='s'          # below: air, or the same liquid
    def slope(p,frm,dist):
        best=1000
        for d in D4:
            if d==frm: continue
            q=(p[0]+d[0],p[1]+d[1])
            if ok(q) and q not in source:
                if hole(q): return dist
                if dist<4: best=min(best,slope(q,(-d[0],-d[1]),dist+1))
        return best
    for step in range(24):
        new={p:8 for p in source}
        # who spreads where
        gets=set()
        for p,a in amt.items():
            if ground[p]=='h' and p not in source: continue     # falls
            if p not in source and hole(p): continue             # above water or a hole: goes no further
            if ground[p]=='h': pass
            if a-1<=0: continue
            c={}
            for d in D4:
                q=(p[0]+d[0],p[1]+d[1])
                if ok(q) and q not in source: c[q]=0 if hole(q) else slope(q,(-d[0],-d[1]),1)
            if c:
                m=min(c.values()); gets|={q for q,v in c.items() if v==m}
        for q in gets|(set(amt)-source):
            v=max([amt.get((q[0]+d[0],q[1]+d[1]),0) for d in D4])-1
            if v>0 and q not in solid: new[q]=max(new.get(q,0),v)
        for q in list(new):
            if q not in source and ground[q]=='s' and sum((q[0]+d[0],q[1]+d[1]) in source for d in D4)>=2: source.add(q); new[q]=8
        if new==amt: break
        amt=new
    return amt,source,solid,n
def corner(amt,solid,p,di,dj):
    own=lambda q:-1. if q in solid else amt.get(q,0)/9
    L=[own(p),own((p[0]+di,p[1])),own((p[0],p[1]+dj))]
    if L[1]>0 or L[2]>0: L.append(own((p[0]+di,p[1]+dj)))
    t=n=0
    for v in L:
        if v>=.8: t+=v*10; n+=10
        elif v>=0: t+=v; n+=1
    return t/n
def land(solid,p,di,dj):
    a,b=(p[0]+di,p[1]) in solid,(p[0],p[1]+dj) in solid; return a+b+((p[0]+di,p[1]+dj) in solid or (a and b))
third = lambda v: int(round(v * 3))
def job(seed):
    r = random.Random(seed); sides = collections.Counter(); tips = collections.Counter()
    for _ in range(330):
        amt, source, solid, n = world(r)
        shut = lambda q: q in solid or q not in amt
        for p, a in amt.items():
            if p in source or not (1 <= p[0] < n - 1 and 1 <= p[1] < n - 1): continue
            c = {(i, j): corner(amt, solid, p, i, j) * 36 for i in (-1, 1) for j in (-1, 1)}
            for d in D4:
                q = (p[0] + d[0], p[1] + d[1])
                if q in solid: continue # known from the shade
                e = [(d[0], s) if d[0] else (s, d[1]) for s in (-1, 1)]; lo, hi = sorted(third(c[x]) for x in e)
                sides[a, lo, hi, round(sum(c.values()) - sum(c[x] for x in e)), q not in amt] += 1
            for (i, j), v in c.items():
                if not (shut((p[0] + i, p[1])) or shut((p[0], p[1] + j)) or (p[0] + i, p[1] + j) in solid): tips[a, third(v), (p[0] + i, p[1] + j) not in amt] += 1
    return sides, tips
def main():
    with mp.Pool() as pool: parts = pool.map(job, range(100, 116))
    sides, tips = (sum((p[k] for p in parts), collections.Counter()) for k in (0, 1)); N = 97; img = np.zeros((8 * N, N, 3), 'u1'); wrong = 0
    group = collections.defaultdict(dict)
    for (a, lo, hi, inner, air), k in sides.items(): group[a, lo, hi].setdefault(inner, [0, 0])[air] += k
    known = {}
    for key, g in group.items():
        xs = sorted(g); best = (sum(v[1] for v in g.values()), 0); best = min(best, (sum(v[0] for v in g.values()), 1))
        for t in xs: # air up to t, or from t on
            best = min(best, (sum(v[0] if x <= t else v[1] for x, v in g.items()), 2 + t), (sum(v[0] if x >= t else v[1] for x, v in g.items()), 128 + t))
        wrong += best[0]; known[key] = best[1]
    tip = {}
    for a in range(1, 8):
        for h in range(N):
            if tips[a, h, True] + tips[a, h, False]: tip[a, h] = int(tips[a, h, True] > tips[a, h, False]); wrong_tip = min(tips[a, h, True], tips[a, h, False])
    # what never came up is like the nearest that did
    for a in range(1, 8):
        ks = np.array([k[1:] for k in known if k[0] == a]); vs = [known[a, x, y] for x, y in ks]; ts = np.array([k[1] for k in tip if k[0] == a])
        for x in range(N):
            for y in range(N):
                lo, hi = min(x, y), max(x, y); img[(a - 1) * N + y, x, 0] = vs[int(np.argmin(np.abs(ks - (lo, hi)).sum(1)))]
            img[(a - 1) * N, x, 1] = tip[a, int(ts[np.argmin(np.abs(ts - x))])]
    f = pathlib.Path(__file__).resolve().parent.parent / 'shaders/textures/edges.png'; Image.fromarray(img).save(f, optimize=True)
    n = sum(sides.values()); print(f'{n} sides, {100 * wrong / n:.3f} % told wrongly; {f.stat().st_size} bytes')
if __name__ == '__main__': main()
