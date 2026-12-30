"""Generated noise maps (fixed seeds, all tileable). Writes ../work/noise.npz"""
import numpy as np, numba as nb
from scipy.spatial import cKDTree
R=np.random.default_rng
def fade(t): return t*t*t*(t*(t*6-15)+10)
def perlin2(n,f,seed):
    a=R(seed).random((f,f))*2*np.pi; gx,gy=np.cos(a),np.sin(a)
    p=np.arange(n)/n*f; i=p.astype(int); r=p-i; j=(i+1)%f
    X,Y=np.meshgrid(r,r); u,v=fade(X),fade(Y)
    g=lambda iy,ix,dx,dy: gx[np.ix_(iy,ix)]*dx+gy[np.ix_(iy,ix)]*dy
    a0=g(i,i,X,Y)*(1-u)+g(i,j,X-1,Y)*u; a1=g(j,i,X,Y-1)*(1-u)+g(j,j,X-1,Y-1)*u
    return a0*(1-v)+a1*v
def fbm2(n,f,o,seed): return sum(perlin2(n,f*2**k,seed+k)*.5**k for k in range(o))
def norm(a,lo=0,hi=100):
    l,h=np.percentile(a,[lo,hi]); return np.clip((a-l)/(h-l),0,1)
def worley(n,f,seed,d=2):
    g=np.stack(np.meshgrid(*[np.arange(f)]*d,indexing='ij'),-1).reshape(-1,d)
    pts=((g+R(seed).random(g.shape))/f)%1
    q=np.stack(np.meshgrid(*[(np.arange(n)+.5)/n]*d,indexing='ij'),-1).reshape(-1,d)
    return np.clip(1-cKDTree(pts,boxsize=1).query(q)[0].reshape((n,)*d)*f,0,1)
def perlin3(n,f,seed):
    g=R(seed).normal(size=(f,f,f,3)); g/=np.linalg.norm(g,axis=-1,keepdims=True)
    p=np.arange(n)/n*f; i=p.astype(int); r=p-i; out=0
    A=np.meshgrid(r,r,r,indexing='ij')
    for c in np.ndindex(2,2,2):
        gg=g[np.ix_((i+c[0])%f,(i+c[1])%f,(i+c[2])%f)]
        w=1; d=0
        for k in range(3):
            t=fade(A[k]); w=w*(t if c[k] else 1-t); d=d+gg[...,k]*(A[k]-c[k])
        out=out+w*d
    return out
@nb.njit
def vac(n,seed):
    # void-and-cluster blue noise
    np.random.seed(seed); s=1.9; K=9
    k=np.zeros((2*K+1,2*K+1))
    for y in range(-K,K+1):
        for x in range(-K,K+1): k[y+K,x+K]=np.exp(-(x*x+y*y)/(2*s*s))
    e=np.zeros((n,n)); b=np.zeros((n,n),nb.boolean); N=n*n; ones=N//10
    def add(y,x,v):
        for j in range(-K,K+1):
            for i in range(-K,K+1): e[(y+j)%n,(x+i)%n]+=v*k[j+K,i+K]
    def pick(val,big):
        best=-1e9 if big else 1e9; by=bx=0
        for y in range(n):
            for x in range(n):
                if b[y,x]==val and ((big and e[y,x]>best) or (not big and e[y,x]<best)): best=e[y,x];by=y;bx=x
        return by,bx
    c=0
    while c<ones:
        y=np.random.randint(n);x=np.random.randint(n)
        if not b[y,x]: b[y,x]=True;add(y,x,1.);c+=1
    while True:
        y,x=pick(True,True); b[y,x]=False;add(y,x,-1.)
        v,u=pick(False,False); b[v,u]=True;add(v,u,1.)
        if v==y and u==x: break
    rank=np.zeros((n,n)); b0=b.copy(); e0=e.copy()
    for r in range(ones-1,-1,-1):
        y,x=pick(True,True); b[y,x]=False;add(y,x,-1.); rank[y,x]=r
    b[:]=b0; e[:]=e0
    for r in range(ones,N):
        y,x=pick(False,False); b[y,x]=True;add(y,x,1.); rank[y,x]=r
    return (rank+.5)/N
def main():
    n=512
    sh=[]
    for k,f in enumerate((4,8,16)):
        p=norm(fbm2(n,f,5,10+k*10)); w=worley(n,f,40+k)*.6+worley(n,f*2,50+k)*.27+worley(n,f*4,55+k)*.13
        sh.append(norm(p*.55+w*.6))
    sh.append(norm(fbm2(n,3,4,77),1,99))
    m=64; det=[]
    for k,f in enumerate((4,8,16)):
        w=worley(m,f,90+k,3); det.append(norm(w*.75+norm(perlin3(m,f,95+k))*.35))
    det.append(np.zeros((m,)*3))
    y,x=np.mgrid[0:n,0:n]/n*2*np.pi; r=R(5); h=0
    for _ in range(60):
        kx,ky=r.integers(-18,19),r.integers(-18,19); q=np.hypot(kx,ky)+.1
        h=h+np.sin(kx*x+ky*y+r.random()*6.28)/q**1.1
    h=h/np.abs(h).max(); gx=(np.roll(h,-1,1)-np.roll(h,1,1)); gy=(np.roll(h,-1,0)-np.roll(h,1,0))
    s=np.abs(np.stack([gx,gy])).max()
    c=256; f=fbm2(c,4,4,200); flow=np.stack([np.roll(f,-1,0)-np.roll(f,1,0),-(np.roll(f,-1,1)-np.roll(f,1,1))],-1); flow/=np.abs(flow).max()
    np.savez('../work/noise.npz',blue_noise=np.stack([vac(128,1),vac(128,2)],-1).astype('f4'),
      cloud_shape=np.stack(sh,-1).astype('f4'),cloud_detail=np.stack(det,-1).astype('f4'),
      water_ripple=np.stack([gx/s,gy/s,h],-1).astype('f4'),cells=(1-worley(c,12,300)).astype('f4'),flow=flow.astype('f4'))
if __name__=='__main__': main()
