"""Small metric mesh toolkit for the quay. World Y up, local shopfront on +Z.
Offline dependencies: numpy, matplotlib, shapely 2.1, URW Base35 fonts.
"""
import json, os, random
from contextlib import contextmanager
from functools import lru_cache
from math import sin, cos, pi, sqrt, atan2, hypot
from pathlib import Path
import numpy as np
import shapely
from matplotlib.textpath import TextPath
from matplotlib.font_manager import FontProperties

dest=Path(os.environ.get('QUAY_OUT','quay_bake'))
dest.mkdir(exist_ok=True)
manifest={}
groups={}
def begin(name,location=(0,0,0),yaw=0):
    global groups,info,M,O
    groups={}
    info=dict(at=location,yaw=yaw,boxes=[],lights=[],batches=[])
    manifest[name]=info
    M=np.identity(3);O=np.zeros(3)

def rot(a=0,b=0,c=0):
    A,B=cos(a),sin(a)
    C,D=cos(b),sin(b)
    E,F=cos(c),sin(c)
    return np.array([[A,0,B],[0,1,0],[-B,0,A]])@np.array([[1,0,0],[0,C,-D],[0,D,C]])@np.array([[E,-F,0],[F,E,0],[0,0,1]])

@contextmanager
def at(x,y,z,yaw=0,pitch=0,roll=0):
    global M,O
    old=M,O
    O=O+M@[x,y,z];M=M@rot(yaw,pitch,roll)
    try:yield
    finally:M,O=old

kind='shell'
def batch(k):
    global kind
    kind=k

def hit(x,y,z,w,h,d,ground=False):
    info['boxes'].append([*[round(float(i),5) for i in [*(O+M@[x,y,z]),*M.T.ravel(),w,h,d]],int(ground)])
def light(x,y,z,r=5,e=1,col='ffcf90'):
    info['lights'].append([*(O+M@[x,y,z]),r,e,col])

# Surface codes: 0 paint, 1 metal, 2 neon, 3 brick, 4 tile, 5 wood,
# 6 clear glass, 7 paving, 8 asphalt, 9 softly luminous, 10 ceramic.
@lru_cache(None)
def rgb(c):
    return [int(c[i:i+2],16) for i in (0,2,4)]
def emit(points,faces,c,m=0):
    v,f,col=groups.setdefault('glass' if m==6 else kind,([],[],[]))
    off=len(v)
    v.extend(np.asarray(points)@M.T+O)
    start=len(f)
    for poly in faces:
        for j in range(1,len(poly)-1):
            f.append((off+poly[0],off+poly[j],off+poly[j+1]))
    col.extend([[*rgb(c),m]]*(len(f)-start))

def crease_normals(p,face):
    """Join split UV seams by position. Angle weights keep highlights independent of tessellation."""
    v=np.rint(p.reshape(-1,3)*100000).astype('<i4')
    _,inv=np.unique(v.view('V12').ravel(),return_inverse=True)
    order=inv.argsort(kind='stable')
    ids=inv[order]
    left=np.roll(p,-1,axis=1)-p
    right=np.roll(p,1,axis=1)-p
    angles=np.arctan2(np.linalg.norm(np.cross(left,right),axis=2),(left*right).sum(axis=2))
    n=face[order//3]
    w=n*angles.reshape(-1)[order,None]
    acc=w.copy()
    # A 44 degree crease separates glazed bevels, facade planes and end caps.
    # Limit work at high valence points like the tip of a finial.
    for k in range(1,min(26,len(ids))):
        a=np.flatnonzero(ids[k:]==ids[:-k])
        if not len(a):break
        a=a[(n[a]*n[a+k]).sum(axis=1)>.71934]
        acc[a]+=w[a+k]
        acc[a+k]+=w[a]
    result=np.empty_like(acc)
    result[order]=acc/np.maximum(np.linalg.norm(acc,axis=1,keepdims=True),1e-12)
    return result.reshape(-1,3,3)

def save(smooth=False):
    name=list(manifest)[-1]
    for k,(verts,faces,cols) in groups.items():
        if not faces:continue
        path=name+'_'+k
        p=np.array(verts)[faces]
        n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
        ln=np.linalg.norm(n,axis=1)
        ok=ln>1e-9
        n=n[ok]/ln[ok,None];p=p[ok];cols=np.asarray(cols)[ok]
        # Flat panels with a little extra light on the bevels.
        a=np.empty((len(n),3,12),dtype='<f4')
        a[:,:,:3]=p[:,[0,2,1]]
        a[:,:,3:6]=crease_normals(p,n)[:,[0,2,1]] if smooth else n[:,None,:]
        a[:,:,6:9]=cols[:,None,:3]/255
        a[:,:,9]=1
        a[:,:,10]=cols[:,None,3]
        a[:,:,11]=np.clip(.86+.14*(a[:,:,1]-a[:,:,1].min(axis=1)[:,None]),.86,1)
        if smooth:a[:,:,11]=.964
        if k=="parallax":
            # Alpha tags a window's interior family, never opacity.
            if name in ('Officina','Fonderia','Vetro'):a[:,:,9]=.25
            # Unit pane coordinates after Godot winding conversion.
            a[:,:,10:]=np.tile([[0,0],[1,1],[1,0],[0,0],[0,1],[1,1]],(len(n)//2,1)).reshape(-1,3,2)
        a=a.reshape(-1,12)
        # Compact identical vertices before serialisation.
        a[:,:6]=np.round(a[:,:6],5)+0.
        _,i,idx=np.unique(a.view('V48').reshape(-1),return_index=True,return_inverse=True)
        u=a[i]
        with open(dest/(path+'.meshbin'),'wb') as out:
            for col in (u[:,:3],u[:,3:6],u[:,6:10],u[:,10:],idx.astype('<i4')):
                out.write(col.nbytes.to_bytes(4,'little'));out.write(col.tobytes())
        info['batches'].append(k)
    (dest/'district.json').write_text(json.dumps(manifest,separators=(',',':')))
    print(name,len(info['boxes']),flush=True)

def quad(a,b,c,d,color,m=0):emit([a,b,c,d],[(0,1,2,3)],color,m)

@lru_cache(None)
def bevel(w,h,d,b):
    half=[w/2,h/2,d/2]
    b=min(b,min(half)*.88)
    v=[];f=[];ids={}
    for axis in range(3):
        u,t=(axis+1)%3,(axis+2)%3
        for s in [-1,1]:
            face=[]
            for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]:
                sign=[s]*3;sign[u]=i;sign[t]=j*s
                face.append(len(v));ids[axis,*sign]=len(v)
                v.append([sign[k]*(half[k]-(b if k!=axis else 0)) for k in range(3)])
            f.append(face)
    if b:
        from itertools import product
        for sign in product([-1,1],repeat=3):
            tri=[ids[i,*sign] for i in range(3)]
            f.append(tri if sign[0]*sign[1]*sign[2]>0 else tri[::-1])
            for i in range(3):
                if sign[i]<0:continue
                neg=list(sign);neg[i]=-1
                j,k=(i+1)%3,(i+2)%3
                face=[ids[j,*sign],ids[k,*sign],ids[k,*neg],ids[j,*neg]]
                f.append(face if sign[j]*sign[k]<0 else face[::-1])
    return np.array(v),f

def box(x,y,z,w,h,d,c,m=0,b=0,solid=False):
    v,f=bevel(w,h,d,b)
    emit(v+[x,y,z],f,c,m)
    if solid:hit(x,y,z,w,h,d)

def lathe(x,y,z,profile,c,m=0,n=16,scale=1):
    pts=[];faces=[]
    for j,(dy,r) in enumerate(profile):
        for i in range(n):
            a=i*2*pi/n
            pts.append((x+r*cos(a),y+dy,z+r*sin(a)*scale))
            if j:
                k=j*n+i;l=j*n+(i+1)%n
                faces.append([k-n,k,l,l-n])
    faces.extend([range(n),range(len(pts)-1,len(pts)-n-1,-1)])
    emit(pts,faces,c,m)

def cyl(x,y,z,r,h,c,m=0,n=12):
    lathe(x,y,z,[(-h/2,r),(h/2,r)],c,m,n)

def pole(a,b,r,c,m=1,n=8):
    dx,dy,dz=np.subtract(b,a)
    with at(*a,atan2(dx,dz),atan2(hypot(dx,dz),dy)):
        h=sqrt(dx*dx+dy*dy+dz*dz)
        cyl(0,h/2,0,r,h,c,m,n)

def arc(x,y,z,r,th,depth,c,m=1,start=0,end=pi,n=28):
    v=[];f=[]
    for i in range(n+1):
        a=start+(end-start)*i/n
        v.extend([(x+cos(a)*rr,y+sin(a)*rr,z+dz) for rr,dz in [(r,-depth/2),(r+th,-depth/2),(r+th,depth/2),(r,depth/2)]])
        if i:
            for j in range(4):
                l=i*4+j;k=i*4+(j+1)%4
                f.append([l-4,l,k,k-4])
    f.extend([[0,1,2,3],[-1+len(v),-2+len(v),-3+len(v),-4+len(v)]])
    emit(v,f,c,m)

@lru_cache(None)
def glyphs(text,font):
    file=Path(os.getenv('QUAY_FONTS','/usr/share/fonts/opentype/urw-base35'))/(font+'.otf')
    paths=TextPath((0,0),text,size=32,prop=FontProperties(fname=file)).to_polygons()
    g=shapely.Polygon()
    for p in paths:
        g=g.symmetric_difference(shapely.Polygon(p).buffer(0))
    tris=shapely.constrained_delaunay_triangles(g)
    pts=np.array([list(t.exterior.coords)[:3] for t in tris.geoms])
    x,y,X,Y=g.bounds
    return (pts-[(x+X)/2,(y+Y)/2])/[X-x,Y-y]

def letters(x,y,z,w,h,text,c,m=2,font='NimbusSans-Bold'):
    tris=glyphs(text,font)*[w,h]+[x,y]
    a=np.column_stack([tris.reshape(-1,2),np.full(tris.size//2,z)])
    f=np.arange(len(a)).reshape(-1,3)
    emit(a,f[:,::-1],c,m)
