"""Run after mc_export.gd. Source coordinates and height tests at every game station."""
from monte import *
from scipy.signal import find_peaks
from scipy.optimize import linear_sum_assignment

def pins(line):
    s=np.arange(0,line.length,1.)
    p=sh.get_coordinates(sh.line_interpolate_point(line,s))
    dx,dy=np.diff(p,axis=0).T
    angle=np.unwrap(np.arctan2(dy,dx))
    turns=np.rad2deg(angle[70:]-angle[:-70])
    idx=find_peaks(abs(turns),height=135,distance=70)[0]
    return p[idx+35],np.sign(turns[idx])

targets=[6000,6200,5700,5600,8000,6300,7000,7200,8100]
lengths=[]
failed=False
for k,line,xy,z,meta in sections():
    game=np.loadtxt(cache/(k+'.csv'),delimiter=',')
    info=json.loads((out/(k+'.json')).read_bytes())
    coords=game[:,:2]+info['origin']
    length=game[-151,3]-game[150,3]
    lengths.append(length)
    # Also check midpoints, since the straight chord between stations can cut corners.
    planar=sh.distance(sh.points(np.vstack([coords,(coords[1:]+coords[:-1])/2])),line)
    dh=abs(game[:,2]-dem(coords))
    deck=np.array([int(m['position_par_rapport_au_sol'] or 0) for m in meta])
    expected,direction=pins(routes[k])
    actual,side=pins(sh.LineString(coords[150:-150]))
    dist=np.linalg.norm(expected[:,None]-actual[None,:],axis=2)
    like=np.where(direction[:,None]==side[None,:],dist,np.inf)
    dist[(direction[:,None]!=side[None,:])|(dist>15)]=1e6
    r,c=linear_sum_assignment(dist)
    good=int(np.sum(dist[r,c]<=15))
    p95=np.percentile(planar,95)
    h95=np.percentile(dh[deck==0],95)
    bytes_total=sum((out/(k+ext)).stat().st_size for ext in ['.bin','.json','.ribbon'])
    bytes_total+=(out/('MC2.dem' if int(k[-1])<=4 else 'MC7.dem')).stat().st_size
    ridge=out/"art"/("ridge.jpg" if k=="MC2" else k+".jpg")
    bytes_total+=ridge.stat().st_size
    assert bytes_total<=15000000,(k,bytes_total)
    raw=np.fromfile(out/(k+'.bin'),dtype='<f4',offset=8,count=len(game)*5).reshape(-1,5)
    assert np.max(abs(raw[:,3]-[m['largeur_de_chaussee'] or 5.5 for m in meta]))<.001
    assert np.max(abs(game[:,4]-gaussian_filter1d(raw[:,3],19,mode='nearest')))<.001
    print('REFERENCE',k,'GeoJSON',round(routes[k].length,1),'IGN gate path',len(game)-301,'bytes',bytes_total)
    for ix in set(range(len(expected)))-set(r[dist[r,c]<=15]):
        pt=sh.Point(expected[ix])
        near=sh.LineString(coords[150:-150])
        st=near.project(pt)
        steps=sh.get_coordinates(sh.line_interpolate_point(near,np.arange(max(0,st-55),min(near.length,st+56))))
        tang=np.unwrap(np.arctan2(*np.diff(steps,axis=0).T[::-1]))
        turn=np.degrees(tang[70:]-tang[:-70])*direction[ix]
        print('MISS',k,round(st),'m, reference offset from IGN',round(pt.distance(line),2),'m, max local 70m turn',round(max(turn,default=0),1),'deg, nearest like peak',round(like[ix].min(initial=np.inf),1))
    ok=abs(length/targets[int(k[-1])-1]-1)<=.01 and p95<=1 and planar.max()<=2.5 and h95<=.5 and good==len(expected)
    failed |= not ok
    print(f'CHECK {k} {length:.1f} {p95:.3f}/{planar.max():.3f} {h95:.3f} {good}/{len(expected)} {ok}',
          'bridge/tunnel samples and p95',[(len(dh[deck==d]),round(float(np.percentile(dh[deck==d],95)),2)) if np.any(deck==d) else None for d in [1,-1]])
for part,target in ((lengths[:4],23450),(lengths[4:],36600)):
    print('TOTAL',sum(part),target)
    failed |= abs(sum(part)/target-1)>.01
sys.exit(int(failed))
