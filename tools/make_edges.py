#!/usr/bin/env python3
"""Writes textures/edges.png: how a shader tells which sides of water end in the air. It knows of a block of water only its
strength, how high it stands at its corners, which sides are land (from the shade) and which way it runs. This lets water run
over random land the way Minecraft does it (FlowingFluid) and counts what goes with what. The shader (airSides() in
lib/shore.glsl) tries all sixteen cases and takes the one that fits best.   needs: pip install numpy pillow
2048 x 48. Values are logarithms, 255 + 16 * ln(how likely, 1 for the likeliest); red, green, blue: none, one, both of the open
sides that meet at the corner are air. Strength 8 is a source.
Rows (strength - 1) * 4 + case, at the corner's height in 2048ths, exactly as the game's mesh rounds it. case: 0 no land at the
  corner, 1 only the block across, 2 one side, 3 one side and the block across
Rows 32 + strength - 1: red over 127 if there is air across the corner, though both sides have water
Rows 40 + strength - 1: 0 to 63 the height of a corner in 63rds, known only roughly, no side is land; 64 to 127 one side is;
  128 to 145 how much the stream runs toward a side, -1 to 1, and 146 a still one: red (value - 128) / 16 speaks for air"""
import multiprocessing as mp, pathlib, random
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
    # water that falls down here from above: stands a full block high, and spreads like a source
    drops=set()
    if r.random()<.5:
        for _ in range(r.randint(1,3)):
            a,b,w,h=r.randrange(2,n-3),r.randrange(2,n-3),1,r.choice((1,1,1,2,3))
            if r.random()<.5: w,h=h,w
            drops|={(x,z) for x in range(a,min(a+w,n-1)) for z in range(b,min(b+h,n-1))}
        if r.random()<.4: # a spring on a block: one drop on every side of it
            x,z=r.randrange(3,n-3),r.randrange(3,n-3); solid.add((x,z)); drops|={(x+i,z+j) for i,j in D4}
        drops-=solid; src-=drops
    inside=lambda p:0<=p[0]<n and 0<=p[1]<n
    amt={p:8 for p in src|drops}; source=src|drops; spring=set(src)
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
            if p in drops and ground[p]!='s': continue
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
            if q not in source and ground[q]=='s' and sum((q[0]+d[0],q[1]+d[1]) in spring for d in D4)>=2: source.add(q); spring.add(q); new[q]=8
        if new==amt: break
        amt=new
    return amt,source,solid,drops,n,ground
def corner(amt,solid,drops,p,di,dj):
    own=lambda q:-1. if q in solid else 1. if q in drops else amt.get(q,0)/9
    L=[own(p),own((p[0]+di,p[1])),own((p[0],p[1]+dj))]
    if L[1]>0 or L[2]>0: L.append(own((p[0]+di,p[1]+dj)))
    if max(L)>=1: return 1.
    t=n=0
    for v in L:
        if v>=.8: t+=v*10; n+=10
        elif v>=0: t+=v; n+=1
    return t/n
def land(solid,p,di,dj):
    a,b=(p[0]+di,p[1]) in solid,(p[0],p[1]+dj) in solid; return a+b+((p[0]+di,p[1]+dj) in solid or (a and b))
SIDES = ((-1, 0), (1, 0), (0, -1), (0, 1)); CORNERS = ((-1, -1), (1, -1), (-1, 1), (1, 1)); MEET = ((0, 2), (1, 2), (0, 3), (1, 3))
def job(seed):
    r = random.Random(seed); out = []
    for _ in range(260):
        amt, source, solid, drops, n, ground = world(r)
        for p, a in amt.items():
            if p in drops or not (1 <= p[0] < n - 1 and 1 <= p[1] < n - 1): continue
            near = [(p[0] + x, p[1] + z) for x, z in SIDES]; kind = [1 if q in solid else 0 if q in amt else 2 for q in near] # water, land, air
            over = [(p[0] + x, p[1] + z) for x, z in CORNERS]; run = np.zeros(2) # FluidState.getFlow
            for q, d in zip(near, SIDES):
                if q not in solid: run += np.array(d) * ((a - amt[q]) / 9 if q in amt else a / 9 if ground[q] == 'w' else 0)
            l = np.hypot(*run); run = run / l if l > 1e-9 else run
            out.append([a if p not in source else 8, *(corner(amt, solid, drops, p, *c) for c in CORNERS), *(land(solid, p, *c) for c in CORNERS), *kind, *(q not in amt and q not in solid for q in over), *run])
    return out
def rough(h, c): # the height of corner c from the other three and the tilt of the surface, which the mesh keeps in bytes
    g = np.stack([h[:, 1] - h[:, 0] + h[:, 3] - h[:, 2], h[:, 2] - h[:, 0] + h[:, 3] - h[:, 1]], 1) / 2
    v = np.stack([-g[:, 0], np.ones(len(h)), -g[:, 1]], 1); v = np.trunc(v / np.linalg.norm(v, axis=1)[:, None] * 127); gx, gz = -v[:, 0] / v[:, 1], -v[:, 2] / v[:, 1]
    row = (h[:, c ^ 2] - h[:, c ^ 3]) * (1 if c & 1 else -1); col = (h[:, c ^ 1] - h[:, c ^ 3]) * (1 if c & 2 else -1)
    return np.clip(((2 * gx - row) * (1 if c & 1 else -1) + h[:, c ^ 1] + (2 * gz - col) * (1 if c & 2 else -1) + h[:, c ^ 2]) / 2, 0, 1)
def likely(count, ways, least): # logarithms, and what never came up is like the nearest that did
    seen = np.nonzero(count.sum(1))[0]
    if not len(seen): return np.full(count.shape, 255)
    p = count[seen[np.argmin(np.abs(np.arange(len(count))[:, None] - seen), 1)]] / ways + least; return np.clip(255.5 + 16 * np.log(p / p.max(1, keepdims=True)), 0, 255)
def main():
    with mp.Pool() as pool: A = np.array(sum(pool.map(job, range(24)), []), float)
    a = A[:, 0].astype(int) - 1; h = A[:, 1:5]; n = np.where(h > 0.96, 0, A[:, 5:9]).astype(int); kind = A[:, 9:13].astype(int); air = kind == 2; run = A[:, 17:19]
    k = np.clip(np.floor((h - 0.001) * 2048 + 1e-6), 0, 2047).astype(int); two = np.array([1, 2, 1.]); one = np.array([1, 1, 1e9])
    fine = np.zeros((8, 4, 2048, 3)); far = np.zeros((8, 2, 64, 3)); tip = np.zeros((8, 2048, 2)); flow = np.zeros((8, 19, 2)); img = np.zeros((48, 2048, 3), 'u1')
    toward = np.stack([-run[:, 0], run[:, 0], -run[:, 1], run[:, 1]], 1); b = np.where((np.abs(run).sum(1) < 1e-6)[:, None], 18, np.clip(np.round((toward + 1) * 8.5), 0, 17)).astype(int)
    for c, (s, t) in enumerate(MEET):
        shut = (kind[:, s] == 1).astype(int) + (kind[:, t] == 1); case = np.where(shut == 0, np.minimum(n[:, c], 1), 2 + (n[:, c] > 1)); gone = air[:, s].astype(int) + air[:, t]; m = shut < 2
        np.add.at(fine, (a[m], case[m], k[m, c], gone[m]), 1); np.add.at(far, (a[m], shut[m], np.round(rough(h, c) * 63).astype(int)[m], gone[m]), 1)
        m = (shut == 0) & (gone == 0); np.add.at(tip, (a[m], k[m, c], A[m, 13 + c].astype(int)), 1)
        m = kind[:, c] != 1; np.add.at(flow, (a[m], b[m, c], air[m, c].astype(int)), 1)
    for q in range(8):
        for x in range(4): img[q * 4 + x] = likely(fine[q, x], two if x < 2 else one, 0.02)
        for x in range(2): img[40 + q, x * 64:x * 64 + 64] = likely(far[q, x], two if x == 0 else one, 0.3)
        img[32 + q, :, 0] = np.where(likely(tip[q], np.ones(2), 0.01)[:, 1] >= 254.5, 255, 0)
        share = (flow[q, :, 1] + 0.3) / (flow[q].sum(1) + 0.6); all_ = (flow[q, :, 1].sum() + 1) / (flow[q].sum() + 2)
        img[40 + q, 128:147, 0] = np.clip(128.5 + 16 * 0.7 * (np.log(share / (1 - share)) - np.log(all_ / (1 - all_))), 0, 255)
    f = pathlib.Path(__file__).resolve().parent.parent / 'shaders/textures/edges.png'; Image.fromarray(img).save(f, optimize=True); print(f'{len(A)} blocks of water; {f.stat().st_size} bytes')
if __name__ == '__main__': main()
