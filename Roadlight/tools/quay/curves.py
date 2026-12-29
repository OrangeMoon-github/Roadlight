"""Continuous surfaces for architectural metalwork, fabric and marine fittings."""
from mesh import *
from math import copysign

def spline(anchors,sub=5):
    a=np.asarray(anchors,dtype=float)
    tangents=np.gradient(a,axis=0)
    result=[]
    for p,q,u,v in zip(a,a[1:],tangents,tangents[1:]):
        for t in np.arange(sub)/sub:
            result.append(p+(q-p)*t*t*(3-2*t)+t*(1-t)*((1-t)*u-t*v))
    return np.vstack([result,a[-1]])

def skin(rows,c,m=1,reverse=False,closed=False):
    n=len(rows[0]);f=[]
    for i in range(len(rows)-1):
        for j in range(n if closed else n-1):
            a=i*n+j;b=i*n+(j+1)%n
            corners=(a,b,b+n,a+n)
            f.append(corners[::-1] if reverse else corners)
    emit(np.asarray(rows).reshape(-1,3),f,c,m)

def unit(d):
    return d/max(np.linalg.norm(d),1.e-10)

def pipe(path,r,c,m=1,n=9):
    # Rotation-minimising section frames prevent twisted seams on curved pipes.
    path=np.array(path)
    rows=[]
    u=None
    a=(np.arange(n)*2*pi/n)[:,None]
    for i,d in enumerate(np.gradient(path,axis=0)):
        d=unit(d)
        if u is None:u=np.eye(3)[np.argmin(abs(d))]
        u=unit(u-d*(d@u))
        b=np.cross(d,u)
        rad=r if np.isscalar(r) else r[i]
        rows.append(path[i]+rad*(np.cos(a)*u+np.sin(a)*b))
    skin(rows,c,m,closed=True)
    emit(np.vstack((rows[0],rows[-1])),[range(n-1,-1,-1),range(n,2*n)],c,m)

def oval(x,y,z,w,h,d,c,m=1,power=.61):
    def sp(a):return copysign(abs(a)**power,a)
    rows=[]
    for t in np.linspace(-pi/2,pi/2,13):
        rows.append([(x+w*.5*sp(cos(t))*sp(cos(a)),y+h*.5*sp(sin(t)),z+d*.5*sp(cos(t))*sp(sin(a))) for a in np.arange(24)*pi/12])
    skin(rows,c,m,True,True)

def torus(x,y,z,rx,ry,th,c,m=1,n=36):
    path=[(x+rx*cos(t),y+ry*sin(t),z) for t in np.linspace(0,2*pi,n+1)]
    pipe(path,th,c,m,8)
