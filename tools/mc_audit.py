"""Inspect shipped artwork and indexed surfaces in the exact runtime binary."""
import numpy as np, shapely as sh, zstandard, struct
from pathlib import Path
from collections import defaultdict
import matplotlib.tri as mt
from scipy.spatial import cKDTree
import sys
path=Path('monte/MC'+(sys.argv[1] if len(sys.argv)>1 else '2'))
n=struct.unpack_from('<I',path.with_suffix('.bin').read_bytes())[0]
raw=path.with_suffix('.ribbon').read_bytes()
data=zstandard.ZstdDecompressor().decompress(raw[4:])
rows=np.frombuffer(data,'<f4',8*n).reshape(-1,8).astype(float)
cursor=32*n
def read(n,w,kind='<f4'):
    global cursor
    a=np.frombuffer(data,kind,w*n,cursor).reshape(n,w)
    cursor+=w*n*4
    return a
batches=defaultdict(list)
while cursor<len(data):
    k,nv,ni=struct.unpack_from('<12sII',data,cursor)
    cursor+=20
    key=k.rstrip(b'\0').decode()
    v=read(nv,3)
    if key=='trunk':
        trunks=v
        continue
    uv=read(nv,2)
    attr=read(nv,2) if key=='road' else None
    color=read(nv,4) if key in ('road','snow','ledge') else None
    faces=read(ni//3,3,'<i4')
    batches[key].append((v,uv,attr,color,faces))
def triangles(keys):
    return np.vstack([v[f] for key in keys for v,uv,a,c,f in batches[key]]).astype(float)
def xz(v):return v[...,[0,2]]
p=rows[:,[0,1]]-[0,5000]
r=rows[:,4:6]
w=rows[:,3]
edges=np.vstack([p-r*w[:,None],(p+r*w[:,None])[::-1]])
road=sh.Polygon(edges)
assert road.is_valid
surface=triangles(['grit','road','cut','snow','ledge','retaining'])
verts,ix=np.unique(surface.reshape(-1,3),axis=0,return_inverse=True)
f=ix.reshape(-1,3)
# A welded interior edge must have exactly two incident faces across all categories.
pairs=np.concatenate([f[:,[i,(i+1)%3]] for i in range(3)])
unique,count=np.unique(np.sort(pairs,1),axis=0,return_counts=True)
assert count.max()==2
border=unique[count==1]
assert cKDTree(p).query(xz(verts[border]).mean(1))[0].min()>100
sh.prepare(road)
terrain=mt.Triangulation(*xz(verts).T,f)
height=mt.LinearTriInterpolator(terrain,verts[:,1])
print('Welded triangles',len(f),'outer edges',len(border))
walls=triangles(['beam','stone'])
bottom=[]
for key in ('stone','beam'):
    for v,uv,a,c,f in batches[key]:
        feet=uv[f,1]>.5
        two=feet.sum(1)==2
        bottom.extend(v[f[two]][feet[two]].reshape(-1,2,3))
segments=xz(np.array(bottom))
assert not sh.intersects(road,sh.linestrings(segments)).any()
lower=np.array(bottom).reshape(-1,3)
error=lower[:,1]-height(*xz(lower).T)
print('barrier segments',len(segments),'foot range',error.min(),error.max())
assert abs(error).max()<.09
rail=cKDTree(xz(lower))
for sign in [-1,1]:
    edge=p+sign*r*w[:,None]
    samples=np.arange(150,len(p)-151,.25)
    def at(a):
        i=samples.astype(int)
        return a[i]+(a[i+1]-a[i])*(samples-i)[:,None]
    q=at(edge)
    y=height(*q.T)
    drop=np.max([y-height(*(q+sign*d*at(r)).T) for d in np.arange(.25,5.01,.25)],axis=0)
    unprotected=(drop>2)&(rail.query(q)[0]>1.6)
    print('drop side',sign,'unprotected',sum(unprotected))
    assert not unprotected.any()
buildings=triangles(['roof']) if batches['roof'] else []
boxes=[sh.MultiPoint(xz(b).reshape(-1,2)).convex_hull for b in buildings]
houses=sh.union_all(boxes)
assert not houses.intersects(road)
assert not sh.contains_xy(houses,*xz(trunks).T).any()
trees=triangles(['trees'])
centres=[]
for v,uv,a,c,f in batches['trees']:
    feet=uv[f,1]*4%1>.5
    two=feet.sum(1)==2
    centres.extend(v[f[two]][feet[two]].reshape(-1,2,3).mean(1))
centres=np.array(centres)
assert not sh.contains_xy(houses,*xz(centres).T).any()
assert not sh.contains_xy(road,*xz(centres).T).any()
assert not sh.intersects(road,sh.linestrings(xz(trees[:,:2]))).any()
assert not sh.contains_xy(road,*xz(trees).reshape(-1,2).T).any()
for key in ('fans','grove'):
    if batches[key]:
        assert not sh.intersects(road,sh.linestrings(xz(triangles([key])))).any(),key
# For every individual boot, the nearest road edge must lie beyond
# a real barrier segment. All three use world XZ, including the -5 km offset.
if batches['fans']:
    boots=np.vstack([v[uv[:,1]>.5] for v,uv,a,c,f in batches['fans']])
    from shapely.ops import nearest_points
    rails=sh.MultiLineString(list(segments))
    sh.prepare(rails)
    ranges=[]
    for boot in boots:
        foot,edge=nearest_points(sh.Point(xz(boot)),road)
        path=sh.LineString([foot,edge])
        assert 1.0<path.length<3.1 and rails.intersects(path),(boot,path.length)
        ranges.append(path.length)
    assert abs(boots[:,1]-height(*xz(boots).T)).max()<.09
    print("Fans behind barriers",len(boots)//2,"range",min(ranges),max(ranges))
feet=[]
for v,uv,a,c,f in batches['plinth']:
    # Bottom ring of the stepped wall is always the first vertex in each pair.
    feet.extend(v[f[:,1]].reshape(-1,3))
if feet:
    feet=np.array(feet)
    off=feet[:,1]-height(*xz(feet).T)
    print('foundation range',off.min(),off.max())
    assert off.max()<.01 and off.min()>-.2
rate=np.max(abs(np.diff(rows[:,7]))/np.linalg.norm(np.diff(p,axis=0),axis=1))
print('peak line change per metre',rate)
assert rate<.23
print('house roofs',len(boxes)//6,'trunks',len(trunks),'cards',len(centres))
# Intersect the paint's outer boundary with each triangle, measure against actual edge.
ranges=[]
for v,uv,a,c,f in batches['road']:
    tri=f[(c[f,2].min(1)>.5)]
    d=a[:,0]-abs(uv[:,1])
    for j in range(3):
        start,end=tri[:,j],tri[:,(j+1)%3]
        use=(d[start]<.15)&(d[end]>.15)
        i,k=start[use],end[use]
        ranges.extend(xz(v[i]+(v[k]-v[i])*(.15/(d[k]-d[i]))[:,None]))
if not ranges:
    assert not any(c[:,2].max()>.5 for v,uv,a,c,f in batches["road"])
    print("No edge dashes on this narrow section")
    sys.exit(0)
offsets=sh.distance(sh.points(ranges),sh.MultiLineString([edges[:n],edges[n:]]))
print('edge paint samples',len(offsets),'inset',offsets.min(),offsets.max())
assert offsets.min()>=.10 and offsets.max()<=.20
