"""Bake shared road, terrain and scenery. Run after monte.py and mc_art.py."""
import numpy as np, shapely as sh, triangle, json, sys, struct, zstandard
from scipy.ndimage import gaussian_filter1d as blur, map_coordinates, maximum_filter1d
from scipy.spatial import cKDTree
from pathlib import Path
from PIL import Image
src=Path('monte')
out=Path('monte')
pilot='--pilot' in sys.argv
id=int(sys.argv[1])
name=f'MC{id}'
raw=(src/(name+'.bin')).read_bytes()
info=json.loads((src/(name+'.json')).read_text())
n,b=struct.unpack_from('<II',raw)
rows=np.frombuffer(raw,'<f4',n*5,8).reshape(n,5).astype(float)
blocks=np.frombuffer(raw,dtype=[('key','i4',2),('h','i2',(65,65)),('trees','u1',(16,16))],offset=8+n*20,count=b)
lookup={tuple(k):i for i,k in enumerate(blocks['key'])}
dem=np.fromfile(src/('MC2.dem' if id<=4 else 'MC7.dem'),'i2').reshape(1500,1500)*.1
def far(p):
    x,z=(p-info['offset']).T
    return map_coordinates(dem,[749.5-z/32,749.5+x/32],order=1,mode='nearest')
def ground(p,wood=False):
    k=np.floor(p/64).astype(int)
    ix=np.array([lookup.get(tuple(v),-1) for v in k])
    x,z=(p-k*64).T
    if wood:return np.where(ix<0,0,blocks['trees'][ix,(z/4).astype(int),(x/4).astype(int)])
    return np.where(ix<0,far(p),map_coordinates(blocks['h'],[ix,z,x],order=1,output=float)*.1)
def xyz(p,y):return np.column_stack((p[:,0],y,p[:,1]-5000))
norm=lambda x:np.linalg.norm(x,axis=-1)
def smooth(x,s):return blur(x,s,axis=0,mode='nearest')
xy=rows[:,[0,2]]
width=smooth(rows[:,3],19)/2
p=smooth(xy,2.1)
for sigma in np.arange(2.6,{4:2.7,9:4.2}.get(id,6.6),.5):
    d=np.gradient(p,axis=0)
    k=np.gradient(np.unwrap(np.arctan2(d[:,1],d[:,0])))/norm(d)
    mask=maximum_filter1d(abs(k)*(width+.55)>.93,25)
    a=smooth(mask.astype(float),4)
    p+=(smooth(xy,sigma)-p)*a[:,None]
from mc_profile import profile
h=profile(rows[:,1])
d=np.gradient(p,axis=0)
r=np.column_stack((-d[:,1],d[:,0]))/norm(d)[:,None]
angle=np.unwrap(np.arctan2(d[:,1],d[:,0]))
k=np.gradient(angle)/norm(d)
bank=np.clip(smooth(k,7)*1.7,-.08,.08)
line=np.tanh(40*(smooth(k,4)-smooth(k,24)))*(width-1.25)
s=np.r_[0,np.cumsum(norm(np.diff(p,axis=0)))]
# Filter in metres, not station indices. Cap lateral speed to a
# 13-degree approach even at the wide junction on the col.
metres=np.arange(0,s[-1]+1.)
line=np.interp(s,metres,smooth(np.interp(metres,s,line),3.2))
line=np.clip(line,1.25-width,width-1.25)
for seq in (range(1,n),range(n-2,-1,-1)):
    for j in seq:
        prev=j-seq.step
        reach=.22*abs(s[j]-s[prev])
        line[j]=min(max(line[j],line[prev]-reach),line[prev]+reach)
assert (abs(line)+.76<width).all()
print('line max rate',max(abs(np.diff(line)/np.diff(s))))
station=s-s[150]
marked=((station<510)|((station>=2760)&(station<3180))|(station>=5470))&(id==2)

# Only apply inferred edge dashes on sustained wide road. Keep MC2's reviewed choices.
if id!=2:
    wide=width>=2.6
    marked=wide.copy()
    for part in np.split(np.arange(n),np.flatnonzero(np.diff(wide))+1):
        if not wide[part[0]] or np.ptp(s[part])<200:
            marked[part]=False
        else:
            print('inferred edges',round(station[part[0]]),round(station[part[-1]]))
structures=np.zeros(n,int)
for i,kind in info['structures']:
    structures[i+150]=kind
print(name,'shift',np.percentile(norm(p-xy),[95,100]),'length',s[-151]-s[150],'radius margin',min(1/np.maximum(abs(k),1e-6)-width))
data=bytearray(np.column_stack((p,h,width,r,bank,line)).astype('<f4').tobytes())
if pilot:
    start=np.searchsorted(s,s[150]+5520)
    p,h,width,r,k,s,bank,line,rows,marked=[v[start:] for v in (p,h,width,r,k,s,bank,line,rows,marked)]
    n=len(p)
tree=cKDTree(p)
pending=[]
contacts=[]
def mesh(key,v,f,uv,extra=None,col=None,size=125):
    v=np.asarray(v)
    f=np.asarray(f,int).reshape(-1,3)
    if not len(f):return
    if key in ('grit','snow','road','ledge'):
        pending.append((key,v,f,uv,extra,col,size))
        return
    if key in ('stone','beam','front','plinth'):
        contacts.extend(v[::2,::2])
    emit(key,v,f,uv,extra,col,size)
def emit(key,v,f,uv,extra,col,size):
    # Match Godot's RGBA8 conversion and pack image coordinates to
    # subtexel precision. Never round the welded vertices or line data.
    if col is not None:col=np.round(col*255)/255
    if key not in ('road','grit','trees'):uv=np.round(uv*1024)/1024
    centers=v[f].mean(1)
    bins=np.floor(centers[:,[0,2]]/size).astype(int)
    idx=bins[:,0]*10000+bins[:,1]
    order=idx.argsort()
    for batch in np.split(order,np.flatnonzero(np.diff(idx[order]))+1):
        vi,fi=np.unique(f[batch].ravel(),return_inverse=True)
        data.extend(struct.pack('<12sII',key.encode(),len(vi),len(fi)))
        for buf in (v,uv,extra,col):
            if buf is not None:data.extend(np.asarray(buf)[vi].astype('<f4').tobytes())
        data.extend(fi.astype('<i4').tobytes())
def faces(count):
    a=np.arange(count-1)*2
    return np.stack([a,a+2,a+1,a+1,a+2,a+3],1).reshape(-1,3)
def pair(x,y):return np.stack((x,y),axis=1).reshape((-1,)+x.shape[1:])
edges=[]
barriers=[]
fans=[]
# Short flat crown at the camber break. Weld end cross-sections into
# the constrained triangulation, including the ditch inverts.
endpoints=[]
crown=.10
for side in [-1,1]:
    edge=p+r*(side*width[:,None])
    y=h-width*(.02+bank*side)
    uv=np.column_stack([np.repeat(s,2),pair(np.full(n,side*crown),side*width)])
    inner=p+r*side*crown
    inner_y=h-crown*(.02+bank*side)
    v=pair(xyz(inner,inner_y),xyz(edge,y))
    f=faces(n)[:,::side]
    cold=(h-1200)*.0065-rows[:,4]*1.6
    color=np.column_stack([np.clip((cold+12)/24,0,1),np.minimum(abs(k)*20,1),marked,np.ones(n)])
    # Grade multiplied by the change of edge direction bounds the twist of
    # a banked quad. Subdivide across the road if it approaches twice the
    # allowed 30 mm surface deviation. Keep the same centre and edge.
    twist=abs(np.diff(h))*width[1:]*norm(np.diff(r,axis=0))/norm(np.diff(p,axis=0))
    divisions=max(1,int(np.ceil(twist[150:-150].max()/.06)))
    sections=[(inner,inner_y)]
    for step in range(1,divisions+1):
        u=step/divisions
        sections.append((inner+u*(edge-inner),inner_y+u*(y-inner_y)))
        spans=side*(crown+(width-crown)*np.array([(step-1)/divisions,u])[:,None])
        uv=np.c_[np.repeat(s,2),spans.T.ravel()]
        v=pair(xyz(*sections[-2]),xyz(*sections[-1]))
        mesh('road',v,f,uv,np.repeat(np.c_[width,line],2,0),np.repeat(color,2,0))
    reach=np.clip(.8*(1/np.maximum(k*side,1e-5)-width),.12,1.7)
    dist,ix=tree.query(edge,k=32)
    room=np.where(abs(ix-np.arange(n)[:,None])>16,dist-width[ix],99).min(1)
    # Recover width for treads where two surveyed decks share a cut.
    # Reserve a gutter and only use a normal shoulder if the benches fit.
    dz=np.where(abs(ix-np.arange(n)[:,None])>16,abs(h[ix]-h[:,None]),0.)
    reserve=np.maximum(0,dz*.245-(dist-width[ix]-width[:,None])*.12).max(1)
    reach=np.minimum(reach,np.maximum(.14,room*.38-reserve))
    reach=-maximum_filter1d(-reach,9)*.8
    outer=edge+r*(side*reach[:,None])
    bottom=y-.11*reach
    edges.append((outer,bottom))
    mid=edge+(outer-edge)*.67
    for a,b1,c,d1 in [(edge,y,mid,y-.15*reach),(mid,y-.15*reach,outer,bottom)]:
        v=pair(xyz(a,b1),xyz(c,d1))
        distance=norm(v[:,[0,2]]+[0,5000]-np.repeat(edge,2,0))
        mesh('grit',v,f,np.c_[distance,np.repeat(cold,2)])
    endpoints.append([(mid,y-.15*reach)]+sections[::-1])
    barriers.append((side,edge,y,mid,reach))
cross=endpoints[0]+endpoints[1][::-1]
v=pair(*[xyz(*item) for item in cross[len(cross)//2-1:len(cross)//2+1]])
uv=np.column_stack([np.repeat(s,2),np.tile([-crown,crown],n)])
mesh('road',v,faces(n),uv,np.repeat(np.c_[width,line],2,0),np.repeat(color,2,0))
border=np.vstack([edges[0][0],[q[-1] for q,y in cross],edges[1][0][::-1],[q[0] for q,y in cross[::-1]]])
by=np.r_[edges[0][1],[y[-1] for q,y in cross],edges[1][1][::-1],[y[0] for q,y in cross[::-1]]]
poly=sh.Polygon(border)
assert poly.is_valid,sh.is_valid_reason(poly)
def grid(step,inner,outer):
    a=np.arange(-outer,outer+step,step)
    offsets=np.stack(np.meshgrid(a,a),-1).reshape(-1,2)
    cells=np.unique(np.round(p[::step]/step),axis=0)*step
    pts=np.unique((cells[:,None]+offsets).reshape(-1,2),axis=0)
    # Break long axis-aligned edges where single-precision vertical Jolt rays miss a BVH boundary.
    pts+=np.random.default_rng(209+step).uniform(-.15,.15,pts.shape)*step
    dist,ix=tree.query(pts)
    return pts[(dist<=outer)&(dist>inner)&(dist>width[ix]+2.25)]
points=np.vstack([border,grid(2,0,18),grid(8,18,96),grid(32 if id!=9 else 48,96,640)])
points[:,0]=points[:,0].astype('f4')
points[:,1]=(points[:,1]-5000).astype('f4').astype(float)+5000
seq=np.arange(len(border))
tri=triangle.triangulate(dict(vertices=points,segments=np.c_[seq,np.roll(seq,1)],holes=[p[n//2]]),'pcQ')
f=tri['triangles'].astype(int)
q=points[len(border):]
dist,ix=tree.query(q)
y=ground(q)
delta=dist-width[ix]
ey=h[ix]-width[ix]*.02-bank[ix]*np.sum((q-p[ix])*r[ix],1).clip(-width[ix],width[ix])
# Build a cut-and-fill bench. The nearest *edge*, rather than the
# centre, controls the level at switches in width. Average neighbouring
# stations on the same leg only, so a higher deck cannot lift its verge.
dd,ii=cKDTree(border).query(q,k=24)
weight=1/(dd**2+.24)**2
weight[abs(by[ii]-by[ii[:,0:1]])>1.2]=0
ey=(weight*by[ii]).sum(1)/weight.sum(1)
# A shallow drainage apron followed by a graded bank. Blend back to
# natural terrain over more distance on high cuts.
d0=dd[:,0]
rise=y-ey
graded=ey+.145*d0*np.tanh(rise/4)
if id==3:
    # Flatten the left swale where the toe starts on the descent.
    pocket=np.clip((20-abs(station[ix]-3163))/10,0,1)
    left=np.sum((q-p[ix])*r[ix],1)<0
    graded+=(ey-graded)*pocket*left*.25
if id==5:
    # Ease the right drainage bank approaching the switchback at 4.854.
    # Blend the fill over 48 m, retaining the surveyed shoulder level.
    pocket=np.clip((24-abs(station[ix]-4854))/14,0,1)
    right=np.sum((q-p[ix])*r[ix],1)>0
    graded+=(ey-graded)*pocket*right
t=np.clip((d0-11)/(10+np.minimum(abs(rise)*.45,12)),0,1)
y=graded+(y-graded)*t*t*(3-2*t)
v=xyz(points,np.r_[by,y])
def slopes(v,f):
    a,b,c=v[f].transpose(1,0,2)
    normal=np.cross(c-a,b-a)
    return normal/np.maximum(norm(normal)[:,None],1e-10)
from mc_terraces import benches
v,f=benches(v,f,len(border),cKDTree(border).query(points)[0])
points=v[:,[0,2]]+[0,5000]
normal=slopes(v,f)
near=cKDTree(border).query(points)[0][f].min(1)<9
steep=(normal[:,1]<2**-.5)
kind=np.zeros(len(f),int)
kind[steep & near]=1
kind[steep & ~near & (tree.query(points[f].mean(1))[0]<42)]=2
print('retaining',sum(kind==1),'max face',np.ptp(v[f[kind==1],1],1).max(initial=0))
# Bake hillside aspect and forest cover on the common terrain vertices.
shade=np.zeros(len(v))
count=np.zeros(len(v))
light=np.clip(normal@np.array([.55,.55,.63]),-.4,1)
for col in f.T:
    np.add.at(shade,col,light)
    np.add.at(count,col,1)
shade=.66+.32*shade/np.maximum(count,1)
mask=tree.query(points)[0]
woodland=ground(points,True)>0
forest_colour=np.where(mask<130,woodland,np.clip((1940-v[:,1])/460,0,1)*np.clip(shade,0,1))
forest_colour*=np.clip((mask-18)/24,0,1)
# Diffuse the slope colour over the coarse shell to hide facet boundaries.
from scipy.sparse import csr_matrix
i,j=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]).T
nbr=csr_matrix((np.ones(len(i)),(i,j)),shape=(len(v),len(v)))
nbr=nbr+nbr.T
denom=np.maximum(1,np.asarray(nbr.sum(1)).ravel())
fade=np.clip((mask-72)/110,0,1)
for _ in range(5):
    shade+=fade*(nbr@shade/denom-shade)*.68
shade*=1.-.29*fade
# Snow retention follows elevation, January aspect, and forest shade.
# Encode the same local winter potential as the road, with snow
# collecting on shaded ground away from the plough.
exposure=rows[tree.query(points)[1],4]*np.clip(1-mask/40,0,1)
cover=np.clip(.5+((v[:,1]-1200)*.0065-1.6*exposure+(1-shade)*.9)/24,0,1)
mesh('snow',v,f[kind==0],points/23,col=np.c_[shade,shade,forest_colour,cover],size=300)
outcrop=np.ones(len(v))
outcrop[f[kind!=2].ravel()]=0
pitch=np.zeros(len(v))
for col in f.T: np.add.at(pitch,col,normal[:,1])
pitch/=np.maximum(count,1)
facet=np.c_[shade,outcrop,np.clip(pitch-.22,0,1),cover]
for mat,key in [(1,'retaining'),(2,'ledge')]:
    for axis in [0,2]:
        mask=(kind==mat)&((abs(normal[:,0])>abs(normal[:,2]))==(axis==2))
        mesh(key,v,f[mask],v[:,[axis,1]]*[.13,-.16],col=facet if mat==2 else None,size=240)
if id in range(1,10):
    import matplotlib.tri as mt
    ti=mt.Triangulation(*points.T,f)
    at=mt.LinearTriInterpolator(ti,v[:,1])
    # On a sustained descent a sliding car can lose contact as the road
    # falls away. Use a taller containment profile sized to the loss of
    # elevation over a car and a half, limited to one extra beam course.
    descent=max(0,(h[150]-h[-151])/(s[-151]-s[150]))
    containment=min(.36,7*descent)
    for side,edge,y,mid,reach in barriers:
        # Judge the actual graded surface, including between the
        # one-metre stations. Do not resurrect the pre-earthwork cliff.
        def fall(t):
            q=edge+r*side*t
            return y-at(*q.T).filled(y)
        drop=np.maximum.reduce([fall(t) for t in np.arange(.125,5.13,.125)])
        approach=np.maximum.reduce([fall(t) for t in (6,7,8)])
        beyond=np.maximum.reduce([fall(t) for t in (10,12,14,15)])
        protect=(drop>1.60)|((approach>1.06)&(beyond>2.9))|(structures>0)
        for fraction in [.25,.5,.75]:
            offset=edge[:-1]*(1-fraction)+edge[1:]*fraction
            offset_y=y[:-1]*(1-fraction)+y[1:]*fraction
            step=(r[:-1]*(1-fraction)+r[1:]*fraction)*side
            for t in np.arange(.25,5.01,.25):
                high=offset_y-at(*(offset+step*t).T).filled(offset_y)>1.85
                protect[:-1]|=high
                protect[1:]|=high
        # Only the short terminal tapers may extend beyond a hazard.
        # Surveyed bridge decks keep their parapets throughout the span.
        protect=maximum_filter1d(protect,9)
        ground_drop=np.maximum(drop,approach)
        rear=edge+side*r*9
        behind=cKDTree([np.mean(foot,0) for ht,foot in info['buildings']]).query(rear)[0]<10
        wall=np.minimum.reduce([fall(t) for t in (3,5,7,8)])<-1.8
        hazard=(ground_drop>=1.)|behind|wall|(structures>0)
        assert not np.any((drop>2)&~protect)
        print('barriers',side,'required',sum(drop>2),'protected',sum(protect))
        # Find flat spectator pockets on the protected side of long runs.
        village=cKDTree([np.mean(foot,0) for height,foot in info['buildings']]).query(edge)[0]<45
        targets=(village|(abs(k)>.07)|((id==2)&(station>5700)))
        last_s=-300
        for j in np.flatnonzero(targets):
            if j<12 or j>n-12 or s[j]-last_s<260:continue
            group=np.arange(j-3,j+4)
            q=edge[group]+side*r[group]*2.15
            z=at(*q.T).filled(-500)
            if np.ptp(z)>.75 or np.max(abs(z-y[group]))>.64:continue
            if poly.distance(sh.LineString(q))<.42:continue
            # A spectator pocket needs a short crowd rail even on level ground.
            if any(sh.Polygon(foot).distance(sh.LineString(q))<4 for ht,foot in info["buildings"]):continue
            # Move crowds to protected pockets rather than fencing
            # a level field solely to make room for spectators.
            if not hazard[group].all():continue
            protect[j-7:j+8]=True
            fans.append((q,z))
            last_s=s[j]
        # Close short interruptions without manufacturing long runs.
        from scipy.ndimage import binary_closing
        protect|=binary_closing(protect,np.ones(11,bool)) & hazard
        print('runs',side,'total',sum(protect),'flat without hazard',sum(protect&~hazard))
        for run in np.split(np.arange(n),np.flatnonzero(np.diff(protect))+1):
            if not protect[run[0]] or len(run)<3:continue
            stone=np.mean(abs(k[run])>.045)>.13
            base=xyz(mid,y-.15*reach)[run]
            end=np.minimum(np.arange(len(run)),np.arange(len(run))[::-1])
            height=(1.08 if stone else 1.03)+containment
            top=base+np.c_[end*0,height*np.clip(end/3,.2,1),end*0]
            # Slight inward batter gives sliding contact a downward
            # component instead of lifting the chassis on the rail.
            # A sloping return redirects the initial contact down and
            # keeps suspension rays clear of the upper edge. Limit its
            # reach by the available verge at narrow apexes.
            lip=np.minimum(.16,reach[run]*.25)*np.clip(end/3,.2,1)
            top[:,::2]-=side*r[run]*lip[:,None]
            base[:,1]-=.04
            uv=np.c_[np.repeat(s[run]/(3 if stone else 2),2),np.tile([1,0],len(run))]
            mesh('stone' if stone else 'beam',pair(base,top),faces(len(run)),uv)
            # Back web and cap stop the body riding up and over a paper-thin face.
            outboard=np.c_[r[run,0],end*0,r[run,1]]*side*(.24 if stone else .13)
            # Upper catch fence anchored to the posts. Continue the face
            # above the bonnet so the roof catches it before the car rolls.
            high=top.copy()
            high[:,1]+=np.clip(end/3,0,1)*1.05
            high[:,::2]-=side*r[run]*np.minimum(.07,reach[run]*.1)[:,None]
            mesh('catch',pair(top,high),faces(len(run)),uv)
            back=top+outboard
            mesh('coping',pair(top,back),faces(len(run)),uv)
            mesh('web',pair(back,base+outboard),faces(len(run)),uv)
    # Use surveyed span endpoints. The tunnel bore, bridge fascia and
    # parapet cross-sections are inferred, never used to change the deck.
    if id!=2:
        for run in np.split(np.arange(n),np.flatnonzero(np.diff(structures))+1):
            kind=structures[run[0]]
            if kind==0 or len(run)<2:continue
            wall=width[run]+.65
            if kind<0:
                profile=[(-wall,-.3),(-wall,3.7),(-wall*.72,4.8),(wall*0,5.4),(wall*.72,4.8),(wall,3.7),(wall,-.3)]
            else:
                profile=[(-wall,-.1),(-wall,-1.),(wall,-1.),(wall,-.1)]
            last=None
            for distance,up in profile:
                section=xyz(p[run]+r[run]*distance[:,None],h[run]-bank[run]*distance+up)
                if last is not None:
                    uv=np.c_[np.repeat(s[run]/3,2),np.tile([1,0],len(run))]
                    mesh('vault',pair(last,section),faces(len(run)),uv)
                last=section
    houses=[]
    rng=np.random.default_rng(82)
    road_poly=poly.buffer(-.45)
    # Match IGN religious buildings by surveyed footprint centre.
    sacred=[]
    for rec in json.loads((Path('.mc-cache')/(name+'batiment.json')).read_text())['features']:
        if rec['properties']['nature'] in ('Chapelle','Eglise'):
            for piece in sh.get_parts(sh.geometry.shape(rec['geometry'])):
                sacred.append((np.array(piece.centroid.coords[0][:2])-info['origin'])*[1,-1])
    omissions=[]
    churches=0
    # Insert the exact ground crossings in every wall, so the base
    # follows each terrain plane even on a steep or terraced site.
    links=ti.edges
    spans=sh.linestrings(points[links])
    lookup_edges=sh.STRtree(spans)
    def supported(corners):
        path=sh.LineString(corners)
        cross=sh.intersection(spans[lookup_edges.query(path)],path)
        hits=sh.get_coordinates(cross)
        distances=sh.line_locate_point(path,sh.points(hits))
        breaks=np.r_[0,np.cumsum(norm(np.diff(corners,axis=0)))]
        steps=np.unique(np.r_[breaks,distances.round(6)])
        steps=steps[np.r_[True,np.diff(steps)>.0001]]
        return sh.get_coordinates(sh.line_interpolate_point(path,steps)),np.interp(steps,breaks,np.arange(5))
    def building(corners,roof,high,chapel=False):
        pts,u=supported(corners)
        base_y=at(*pts.T).filled(np.nan)
        if not np.isfinite(base_y).all():return False
        eave=max(np.median(base_y)+max(high,2.3),base_y.max()+.65)
        # Stepped stone plinth meets the facade on each terrace.
        floor=np.maximum(base_y-.06,eave-min(max(high,2.5),9))
        floor=np.minimum(np.minimum(eave-.38,base_y+1.15),np.ceil(floor*2)/2)
        base=xyz(pts,base_y-.11)
        upper=xyz(pts,np.full(len(pts),eave))
        join=xyz(pts,floor)
        mesh('plinth',pair(base,join),faces(len(pts)),np.c_[np.repeat(u*3,2),-pair(base,join)[:,1]/2.5],size=240)
        # Keep sill heights level. Long hotels have multiple window bays.
        # Choose a facade family per building. Measure each elevation
        # independently so that long hotels have regular window spacing.
        style=(house_id+id)%3 if not chapel else 0
        # Opposite Turini hotel footprints otherwise pick the same atlas.
        if id==2 and house_id==30 and not chapel:style=1
        pitch=(11.,9.,12.)[style]
        repeat=np.r_[0,np.cumsum(np.maximum(1,np.rint(norm(np.diff(corners,axis=0))/pitch)))]
        bays=np.interp(u,np.arange(5),repeat)
        uv=np.c_[np.repeat(bays,2),pair((eave-floor)/(8.4 if style==0 else 6.),np.zeros(len(u)))]
        uv[:,0]+=100*style+10*(house_id%4)
        mesh('front',pair(join,upper),faces(len(pts)),uv,size=240)
        top=xyz(corners[:4],np.full(4,eave))
        span=norm(corners[1]-corners[0])
        apex=top[[0,2]]*.5+top[[1,3]]*.5
        apex[:,1]+=roof if chapel else np.clip(span*(.24,.34,.16)[style],.55,3.2)
        apex+=(.16,.025,.22)[style]*(apex[::-1]-apex)
        rv=np.vstack([top,apex])
        mesh('roof',rv,[[0,1,4],[1,2,5],[1,5,4],[2,3,5],[3,0,4],[3,4,5]],rv[:,::2]/4,size=240)
        return True
    for house_id,(height,foot) in enumerate(info['buildings']):
        shape=sh.Polygon(foot)
        box=sh.minimum_rotated_rectangle(shape)
        if box.geom_type!='Polygon':
            omissions.append([house_id,'degenerate outline'])
            continue
        # Pull an overhanging bounding rectangle back inside the parcel.
        from shapely.affinity import scale
        for attempt in range(8):
            if box.distance(road_poly)>.65:break
            box=scale(box,.92,.92)
        if box.distance(road_poly)<.65:
            omissions.append([house_id,'intersects road clearance after fitting'])
            continue
        corners=np.array(box.exterior.coords)
        if norm(corners[1]-corners[0])>norm(corners[2]-corners[1]):
            corners=np.roll(corners[:4],1,0)
            corners=np.vstack([corners,corners[0]])
        if not building(corners,0,height):
            omissions.append([house_id,'foundation outside terrain'])
            continue
        houses.append(box.buffer(3.9))
        if any(shape.distance(sh.Point(pt))<.25 for pt in sacred):
            centre=corners[:4].mean(0)
            tower=centre+(corners-centre)*np.minimum(.46,3.6/max(norm(np.diff(corners,axis=0))))
            building(tower,3.4,height+4,True)
            churches+=1
    print('OMITTED',json.dumps(omissions),'chapels',churches)
    avoid=sh.union_all(houses)
    groups=0
    for q,z in fans:
        if avoid.intersects(sh.LineString(q)):continue
        for j in [0,2,4]:
            xy0=q[j:j+2]
            delta=xy0[1]-xy0[0]
            if norm(delta)<.25:continue
            foot=xy0.mean(0)+np.outer([-.31,.31],delta/norm(delta))
            feet=xyz(foot,at(*foot.T).filled(-500)-.04)
            band=(groups+j)%5
            front=pair(feet,feet+[0,1.77,0])
            mesh('fans',front,faces(2),np.c_[np.repeat([band/5,(band+1)/5],2),[1,0,1,0]])
        groups+=1
    print('spectator groups',groups)
    q=grid(7,3,40)+rng.uniform(-2,2,size=grid(7,3,40).shape)
    dist,ix=tree.query(q)
    species=ground(q,True)
    q=q[(species>0)&(dist>width[ix]+3)&~sh.contains_xy(sh.union_all(houses),*q.T)]
    dist,ix=tree.query(q)
    base=xyz(q,at(*q.T)-.35)
    typ=ground(q,True)
    j=np.where(typ==1,rng.integers(0,2,len(q)),rng.integers(2,5,len(q)))
    height=rng.uniform(7,15,len(q))
    top=base.copy()
    top[:,1]+=height
    frost=np.clip((base[:,1]-990)/650-rows[ix,4]*.13,0,.9)
    band=2*(h[ix]>base[:,1]+4).astype(int)
    # Stable asymmetric canopy widths. Stop either edge short of the road.
    tilt=rng.uniform(-.16,.16,len(q))[:,None]
    assert np.all(np.isfinite(base))
    assert not np.any(sh.contains_xy(sh.union_all(houses),*q.T))
    # Solid boles only within recovery distance. No mesh is drawn for them.
    trunks=base[dist<width[ix]+12]
    data.extend(struct.pack('<12sII',b'trunk',len(trunks),0))
    data.extend(trunks.astype('<f4').tobytes())
    clearance=sh.distance(sh.points(q),poly)
    for turn in [0,np.pi/2]:
        if turn==0:
            theta0=np.arctan2(r[ix,0],-r[ix,1])+rng.uniform(-.48,.48,len(q))
        theta=theta0+turn*(1.+tilt[:,0])
        side=np.c_[np.cos(theta),theta*0,np.sin(theta)]*np.minimum(height*.245,clearance*.84)[:,None]
        verts=np.stack((base-side,base+side,top-side+tilt*side,top+side+tilt*side),1)
        uv=np.stack([np.c_[(j+a)/5,(band+b)/4] for a,b in [(.01,.99),(.99,.99),(.01,.01),(.99,.01)]],1)
        # Two different crown views on crossed cards, never a reflected pair.
        if turn:
            uv[:,:,0]+=np.where(j<2,1-2*j,0)[:,None]/5.
        mask=dist<40
        mesh('trees',verts[mask].reshape(-1,3),np.arange(mask.sum())[:,None]*4+[0,1,2,2,1,3],uv[mask].reshape(-1,2))
    trees_xy=base[:,::2]
    trees_y=top[:,1]
    def strip(q,keep,height,limit=18):
        if len(q)<2:return
        good=keep[:-1]&keep[1:]&(norm(np.diff(q,axis=0))<limit)
        if not good.any():return
        y=at(*q.T).filled(-5000)
        base=xyz(q,y-height*.23)
        top=xyz(q,y+height*.77)
        length=np.r_[0,np.cumsum(norm(np.diff(q,axis=0)))]
        uv=np.c_[np.repeat(length/(height*3.2),2),np.tile([.495,.005],len(q))]
        ff=faces(len(q)).reshape(-1,6)[good]
        mesh('grove',pair(base,top),ff,uv)
    exclusion=sh.union_all(houses)
    for sign in [-1,1]:
        for distance in (28,43,64,87,113,148,195,248):
            q=p[::10]+sign*r[::10]*distance
            dist,jj=tree.query(q)
            keep=(dist>width[jj]+16)&~sh.contains_xy(exclusion,*q.T)&(ground(q,True)>0)
            # Reject vertical spans and folded rows on switchbacks.
            z=at(*q.T).filled(-5000)
            keep &= abs(np.gradient(z))<10
            strip(q,keep,20 if distance>40 else 15,limit=23)
    # The forest inventory omits narrow field boundaries. Use IGN linear hedges.
    hedge=json.loads((Path('.mc-cache')/(name+'haie.json')).read_text())
    lines=[]
    for feature in hedge['features']:
        for item in sh.get_parts(sh.geometry.shape(feature['geometry'])):
            path=sh.LineString((np.array(item.coords)[:,:2]-info['origin'])*[1,-1])
            if path.distance(poly)>145:continue
            q=sh.get_coordinates(sh.segmentize(path,8))
            d,jj=tree.query(q)
            good=(d>width[jj]+3)&(d<145)&~sh.contains_xy(exclusion,*q.T)
            for ix0 in np.split(np.flatnonzero(good),np.where(np.diff(np.flatnonzero(good))!=1)[0]+1):
                if len(ix0)>1:lines.append(q[ix0])
    if lines:
        # Break between adjacent belts instead of drawing across fields.
        q=np.vstack([np.vstack([line,line[-1]]) for line in lines])
        good=np.ones(len(q),bool)
        good[np.cumsum([len(line)+1 for line in lines])-1]=False
        strip(q,good,6)
    print('hedge strips',len(lines))
    print('houses',len(houses),'trees',len(ix))
    # Bake directional occlusion in coordinates along and across the
    # January sun. An elevated point shades everything below its ray.
    sun=np.array([np.sin(np.deg2rad(37)),np.cos(np.deg2rad(37))])
    basis=np.column_stack((sun,sun[::-1]*[1,-1]))
    slope=np.tan(np.deg2rad(19))
    def cast(pos):
        a=np.asarray(pos)[:,::2]@basis
        return np.c_[a,pos[:,1]-a[:,0]*slope]
    # Coarse downhill projection of crowns. Soft penumbrae come from
    # neighbouring sun rays rather than a per-pixel lighting function.
    forest=cast(np.c_[trees_xy[:,0],trees_y,trees_xy[:,1]])
    terrain=cast(v)
    minimum=np.floor(terrain[:,:2].min(0))-5
    extent=(np.ceil(terrain[:,:2].max(0))-minimum+6).astype(int)
    horizon=np.full(extent,-5000.,np.float32)
    def plot(z):
        ii=np.rint(z[:,:2]-minimum).astype(int)
        np.maximum.at(horizon,tuple(ii.T),z[:,2])
    for off in [-1,0,1]:
        plot(forest+[0,off,0])
    plot(terrain)
    np.maximum.accumulate(horizon[::-1],axis=0,out=horizon[::-1])
    ao=cKDTree(np.vstack([contacts,trees_xy]))
    def lighting(pos):
        projected=cast(pos)
        i,j=np.rint(projected[:,:2]-minimum).astype(int).T
        occluded=np.mean([np.clip((horizon[i+2,j+off]-projected[:,2]-.35)*.6,0,1) for off in [-1,0,1]],0)
        contact=np.exp(-ao.query(pos[:,::2])[0]**2/2.1)
        return np.round(occluded*24)/24,np.round(contact*12)/12
    terrain_light=lighting(v)
    for key,verts,faceset,uv,extra,col,size in pending:
        direct,contact=terrain_light if verts is v else lighting(verts)
        if key=='road':
            col=col.copy()
            col[:,3]=1-.36*direct-.22*contact
        elif key=='grit':
            uv=uv.copy()
            uv[:,0]+=4*np.round(24*(1-.36*direct-.22*contact))
        else:
            col=col.copy()
            col[:,0]*=1-.26*contact
            if key=='snow':col[:,1]=direct
        emit(key,verts,faceset,uv,extra,col,size)
    # Profile in each azimuth, painted from the far ridge to the near one.
    # Anchor the panorama at a high, exposed station in this section.
    anchor=-350 if id==2 else int(np.argmax(smooth(h,55)+12*rows[:,4]))
    origin=p[anchor]
    az=np.arange(2048)*np.pi/1024
    pano=np.asarray(Image.open(out/'art/sky.jpg').resize((2048,1024))).copy()
    pano=np.vstack([pano,np.tile(pano[-1:],(512,1,1))])
    prev=0
    for distance in np.geomspace(20000,260,850):
        z=far(origin+distance*np.c_[np.sin(az),np.cos(az)])
        row=(1024-2048/np.pi*np.arctan2(z-h[anchor],distance)).astype(int)
        slope=(z-prev)/distance*210
        across=np.gradient(z)*326/distance
        sun=np.clip(.91-.48*slope*np.cos(az-.65)-.48*across*np.sin(az-.65),.56,1.14)
        # Snowline, exposed crags and shaded conifer valleys from DEM gradient.
        grade=np.hypot(across,slope)
        snow=np.clip((z-1420+120*np.cos(az)-120*grade)/390,0,1)
        stone=np.clip((grade-.56)*2.6,0,1)
        needles=(np.sin(az*733+distance*.83)+np.cos(az*311+distance*.72))*5
        forest=np.array([43,62,55])+needles[:,None]
        rgb=forest+(np.array([124,122,119])-forest)*stone[:,None]
        rgb=(rgb+([228,231,238]-rgb)*snow[:,None])*sun[:,None]
        haze=1-np.exp(-distance/8100)
        rgb=rgb*(1-haze)+[181*haze,198*haze,215*haze]
        if np.isscalar(prev):
            for i in range(2048):pano[row[i]:,i]=rgb[i]
        else:
            lower=np.minimum(row,old)
            upper=np.maximum(row,old)
            for shift in range(int(max(upper-lower))+1):
                ok=lower+shift<=upper
                pano[lower[ok]+shift,ok]=rgb[ok]
        old=row
        prev=z
    Image.fromarray(np.vstack([pano,pano[-512:]])[::2,::-1]).save(out/'art'/('ridge.jpg' if id==2 else name+'.jpg'),quality=91)
(out/(name+'.ribbon')).write_bytes(struct.pack('<I',len(data))+zstandard.ZstdCompressor(level=12).compress(data))
