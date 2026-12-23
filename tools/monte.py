"""IGN offline importer. Run from repo root with path to monte_carlo_brief."""
import sys,json,time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import requests,numpy as np,shapely as sh,rasterio
from pyproj import Transformer,Proj
from shapely.geometry import shape
cache=Path('.mc-cache')
cache.mkdir(exist_ok=True)
project=Transformer.from_crs(4326,2154,always_xy=True).transform
routes={}
for name in ['turini','sisteron']:
    for f in json.loads((Path(sys.argv[1])/f'route-{name}.geojson').read_text())['features']:
        routes[f['properties']['id']]=sh.transform(shape(f['geometry']),project,interleaved=False)
def fetch(path,url,params,mime):
    if path.exists(): return
    for i in range(5):
        try:
            r=requests.get('https://data.geopf.fr/'+url,params=params,timeout=90)
            r.raise_for_status()
            if mime not in r.headers['Content-Type'].lower(): raise ValueError(r.content[:300])
            path.write_bytes(r.content)
            return
        except Exception as e:
            print(path,e,flush=True)
            if i==4: raise
            time.sleep(2**i)
def vector(k,layer='BDTOPO_V3:troncon_de_route'):
    p=cache/(k+layer.split(':')[1]+'.json')
    box=','.join(map(str,routes[k].buffer(350).bounds))
    fetch(p,'wfs/ows',dict(service='WFS',version='2.0.0',request='GetFeature',typeNames=layer,
          bbox=box+',EPSG:2154',srsName='EPSG:2154',outputFormat='application/json',count=5000),'json')
    data=json.loads(p.read_bytes())
    assert len(data['features'])<5000
    return data['features']
N=1500
def tiles(line):
    lo,hi=np.floor(np.array(line.buffer(280).bounds).reshape(2,2)/N).astype(int)
    for x in range(lo[0],hi[0]+1):
        for y in range(lo[1],hi[1]+1):
            if line.distance(sh.box(x*N,y*N,(x+1)*N,(y+1)*N))<280: yield x*N,y*N,1
def tile(key):
    x,y,d=key
    p=cache/(('lidar_' if d==1 else '')+f'{x}_{y}_{d}.tif')
    fetch(p,'wms-r/wms',dict(service='WMS',version='1.3.0',request='GetMap',
          layers='IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93' if d==1 else 'ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES',styles='',crs='EPSG:2154',
          bbox=f'{x},{y},{x+N*d},{y+N*d}',width=N,height=N,format='image/geotiff'),'tiff')
    with rasterio.open(p) as src:
        assert src.dtypes==('float32',) and src.width==N and src.height==N
        return src.read(1)[::-1].T
if __name__=='__main__' and 'download' in sys.argv:
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(vector,routes))
        for group in ['MC2','MC7']:
            centre=np.round(np.mean(np.array(routes[group].bounds).reshape(2,2),axis=0)).astype(int)
            tile((*list(centre-24000),32))
        for layer in ['BDTOPO_V3:haie','BDTOPO_V3:batiment','LANDCOVER.FORESTINVENTORY.V2:formation_vegetale']:
            for section in routes: vector(section,layer)
        keys=sorted(set(t for l in routes.values() for t in tiles(l)))
        print(len(keys), "native lidar tiles",flush=True)
        for a in pool.map(tile,keys): print(a.min(),a.max(),flush=True)
from collections import defaultdict
import heapq
from scipy.ndimage import gaussian_filter1d
def trace(keys):
    ref=sh.LineString([p for k in keys for p in routes[k].coords])
    graph=defaultdict(dict)
    features={f['id']:f for k in keys for f in vector(k)}
    for f in features.values():
        a=f['properties']
        if not a['nature'].startswith(('Route','Rond','Bretelle')): continue
        pts=np.array(f['geometry']['coordinates'])
        for u,v in zip(pts,pts[1:]):
            i,j=tuple(u[:2].round(2)),tuple(v[:2].round(2))
            if i==j: continue
            graph[i][j]=(u[2],a)
            graph[j][i]=(v[2],a)
    nodes=list(graph)
    dist=sh.distance(sh.points(nodes),ref)
    cost=dict(zip(nodes,1+(dist/5)**2))
    start,end=[nodes[np.argmin(np.linalg.norm(np.array(nodes)-p,axis=1))] for p in (ref.coords[0],ref.coords[-1])]
    queue=[(0,start)]
    prev={}; best={start:0}
    while queue:
        d,u=heapq.heappop(queue)
        if u==end: break
        if d>best[u]: continue
        for v in graph[u]:
            w=d+np.linalg.norm(np.subtract(u,v))*(cost[u]+cost[v])
            if w<best.get(v,np.inf):
                prev[v]=u
                best[v]=w
                heapq.heappush(queue,(w,v))
    path=[end]
    while path[-1]!=start: path.append(prev[path[-1]])
    for _ in range(2):
        path.reverse()
        extra=0
        while extra<220:
            u,v=path[-2:]
            def score(q):
                vec=np.subtract(q,v)
                return (graph[v][q][1]['cpx_numero']==graph[u][v][1]['cpx_numero'])+np.dot(vec/np.linalg.norm(vec),np.subtract(v,u))/np.linalg.norm(np.subtract(v,u))
            q=max((q for q in graph[v] if q not in path),key=score)
            extra+=np.linalg.norm(np.subtract(q,v))
            path.append(q)
    path.reverse()
    line=sh.LineString(path)
    attrs=[graph[u][v] for u,v in zip(path,path[1:])]+[graph[path[-1]][path[-2]]]
    return line,attrs
def sections():
    for keys in (list(routes)[:4],list(routes)[4:]):
        line,attrs=trace(keys)
        arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(line.coords,axis=0),axis=1))]
        for k in keys:
            ref=routes[k]
            a,b=[line.project(sh.Point(p)) for p in (ref.coords[0],ref.coords[-1])]
            s=np.linspace(a-150,b+150,round(b-a)+301)
            assert s[0]>=0 and s[-1]<=line.length
            xy=sh.get_coordinates(sh.line_interpolate_point(line,s))
            survey=np.array([r[0] for r in attrs])
            valid=survey>0
            z=np.interp(s,arc[valid],survey[valid])
            meta=[attrs[i][1] for i in np.searchsorted(arc,s)-1]
            # Confirm that local Lambert-93 grid distortion is below 1:2000.
            to_geo=Transformer.from_crs(2154,4326,always_xy=True)
            lon,lat=to_geo.transform(*xy[::100].T)
            scale=Proj('EPSG:2154').get_factors(lon,lat).meridional_scale
            if np.max(abs(scale-1))>1/2000:
                raise ValueError(f'{k}: grid correction required')
            yield k,line,xy,z,meta

from scipy.ndimage import map_coordinates
from functools import lru_cache
from scipy.spatial import cKDTree
import struct
read=lru_cache(14)(tile)
out=Path('monte')
out.mkdir(exist_ok=True)
def dem(points):
    cells=np.floor(points/N).astype(int)
    h=np.empty(len(points))
    if np.all(cells==cells[0]):
        i,j=cells[0]
        h=map_coordinates(read((i*N,j*N,1)),(points-[i*N+.5,j*N+.5]).T,order=1,mode='nearest')
        assert h.min()>0
        return h
    for i,j in set(map(tuple,cells)):
        mask=(cells[:,0]==i)&(cells[:,1]==j)
        h[mask]=map_coordinates(read((i*N,j*N,1)),(points[mask]-[i*N+.5,j*N+.5]).T,order=1,mode='nearest')
    assert h.min()>0
    return h

def backdrop(k):
    group='MC2' if int(k[-1])<=4 else 'MC7'
    centre=np.round(np.mean(np.array(routes[group].bounds).reshape(2,2),axis=0)).astype(int)
    h=read((*list(centre-24000),32))
    # Unsurveyed areas outside France are flagged, never extrapolated.
    (out/(group+'.dem')).write_bytes(np.where(h.T<0,-32768,np.rint(h.T*10)).astype('<i2').tobytes())
    return centre,h

def bake(k,line,xy,z,meta):
    centre,h=backdrop(k)
    origin=np.round((xy.min(0)+xy.max(0))/2)
    raw=dem(xy)
    structure=np.array([int(m['position_par_rapport_au_sol'] or 0) for m in meta])
    # Bare earth sees through bridges and over tunnels. Carry the road profile
    # through each structure and estimate its vertical datum from nearby approaches.
    from scipy.ndimage import median_filter, maximum_filter1d
    near=maximum_filter1d(abs(structure),size=17)>0
    residual=raw-z
    reliable=(~near)&(abs(residual)<3)
    idx=np.arange(len(z))
    bias=median_filter(np.interp(idx,idx[reliable],residual[reliable]),size=31)
    trend=z+bias
    # Robust local fit excludes parapets and isolated returns on cut slopes.
    # A steep rock face or ravine may be sampled instead of the pavement.
    # Use a moving median and MAD of the lidar minus independent BD TOPO
    # heights. Reject only sustained disagreement beyond both sources' noise.
    centre_bias=median_filter(bias,size=101)
    deviation=residual-centre_bias
    sigma=1.4826*median_filter(abs(deviation),size=101)
    conflict=(abs(deviation)>np.maximum(1.0,3*sigma)) & ~near
    conflict=maximum_filter1d(conflict,size=13)
    weight=gaussian_filter1d(conflict.astype(float),5)
    surface=np.where(near,trend,(1-weight)*raw+weight*(z+centre_bias))
    smooth=median_filter(surface,size=15)
    surface=np.where(abs(surface-smooth)>.45,smooth,surface)
    profile=gaussian_filter1d(surface,4.0)
    width=np.array([m['largeur_de_chaussee'] or 5.5 for m in meta])
    local=(xy-origin)*[1,-1]
    buildings=[]
    forest=[]
    if k in routes:
        for f in vector(k,'BDTOPO_V3:batiment'):
            geom=sh.geometry.shape(f['geometry'])
            for poly in sh.get_parts(geom):
                if line.distance(poly)>100: continue
                roof=f['properties']['hauteur'] or 6
                ring=(np.array(poly.exterior.coords)[:-1,:2]-origin)*[1,-1]
                buildings.append([roof,ring.round(2).tolist()])
        for f in vector(k,'LANDCOVER.FORESTINVENTORY.V2:formation_vegetale'):
            typ=f['properties']['tfv_g11']
            if 'Forêt' in typ:
                g=sh.geometry.shape(f['geometry'])
                sh.prepare(g)
                forest.append((g,1 if 'conifères' in typ else 2 if 'feuillus' in typ else 3))
    canopy=sh.STRtree([g for g,t in forest])
    def species(p):
        result=np.zeros(len(p),np.uint8)
        for j in sorted(canopy.query(sh.box(*p.min(0),*p.max(0)))):
            g,t=forest[j]
            result[sh.contains_xy(g,*p.T)]=t
        return result
    # Integrate direct January sunlight at 44 N over the terrain horizon.
    sun=np.zeros(len(xy))
    phi,dec=np.deg2rad([44,-20])
    for hour in np.deg2rad(np.arange(-60,61,15)):
        east=-np.cos(dec)*np.sin(hour)
        north=np.sin(dec)*np.cos(phi)-np.cos(dec)*np.sin(phi)*np.cos(hour)
        up=np.sin(dec)*np.sin(phi)+np.cos(dec)*np.cos(phi)*np.cos(hour)
        lit=np.ones(len(xy),bool)
        for dist in np.geomspace(32,12000,42):
            ground=map_coordinates(h,((xy-centre+[24000,24000]+dist*np.array([east,north]))/32-.5).T,order=1)
            lit &= ground<profile+dist*up
        shade=species(xy+np.array([east,north])*14)>0
        sun+=lit*up*np.where(shade,.22,1)
    sun=gaussian_filter1d(sun,4)
    stations=np.c_[local[:,0],profile,local[:,1],width,sun]
    info=dict(terrain_conflicts=np.flatnonzero(conflict).tolist(),origin=origin.tolist(),offset=((centre-origin)*[1,-1]).tolist(),buildings=buildings,
              fallback=[i-150 for i,m in enumerate(meta) if not m['largeur_de_chaussee']],
              structures=[[int(i)-150,int(structure[i])] for i in np.flatnonzero(structure)])
    (out/(k+'.json')).write_text(json.dumps(info,separators=(',',':')))
    tree=cKDTree(local)
    keys=np.unique((local//64).astype(int),axis=0)
    keys=sorted({(x+i,y+j) for x,y in keys for i in range(-3,4) for j in range(-3,4)
                 if tree.query([(x+i)*64+32,(y+j)*64+32])[0]<145})
    # Each block includes its east/south apron for bilinear interpolation.
    with (out/(k+'.bin')).open('wb') as fp:
        fp.write(struct.pack('<ii',len(xy),len(keys)))
        fp.write(stations.astype('<f4').tobytes())
        grid=np.indices((65,65)).reshape(2,-1)[::-1].T
        for x,y in keys:
            p=origin+(grid+[x*64,y*64])*[1,-1]
            fp.write(struct.pack('<ii',x,y))
            fp.write(np.rint(dem(p)*10).astype('<i2').tobytes())
            fp.write(species(p.reshape(65,65,2)[0:64:4,0:64:4].reshape(-1,2)).tobytes())
    print(k,len(keys),np.percentile(abs(profile-raw),95),sun.min(),sun.max(),len(buildings),flush=True)
if __name__=='__main__' and 'bake' in sys.argv:
    for args in sections():
        if len(sys.argv)<4 or args[0] in sys.argv[3:]: bake(*args)
if __name__=='__main__' and 'repeat' in sys.argv:
    reference=out
    out=cache/'repeat'
    out.mkdir(exist_ok=True)
    for args in sections():
        if len(sys.argv)<4 or args[0] in sys.argv[3:]: bake(*args)
    for copy in sorted(out.glob('MC*')):
        original=reference/copy.name
        if original.read_bytes()!=(out/original.name).read_bytes():
            raise ValueError(f'bake differs: {original}')
    print('Repeat bake matches every section and background byte for byte.')
