"""Bake shared CC0 materials and original billboard sprites offline."""
from pathlib import Path
import json,sys,requests,random,math
import numpy as np
from PIL import Image,ImageDraw,ImageOps,ImageEnhance,ImageFilter
raw=Path('.mc-cache/art')
art=Path('monte/art')
for p in raw,art:p.mkdir(exist_ok=True,parents=True)
sources=['asphalt_02','asphalt_05','rock_wall_03','mossy_stone_wall','old_stone_wall','grey_roof_tiles','plaster_stone_wall_01','snow_02','winter_leaves','gravel','syferfontein_18d_clear_puresky']
def download():
    client=requests.Session()
    client.headers['User-Agent']='RallySim/1.0 (offline CC0 texture bake)'
    for name in sources:
        p=raw/(name+'.jpg')
        if p.exists():continue
        r=client.get('https://api.polyhaven.com/files/'+name,timeout=45)
        r.raise_for_status()
        data=r.json()
        if 'Diffuse' in data: url=data['Diffuse']['1k']['jpg']['url']
        elif 'hdri' in data: url=data['hdri']['2k']['hdr']['url'];p=p.with_suffix('.hdr')
        else: print(name,list(data));continue
        print(name,url,flush=True)
        if p.exists():continue
        r=client.get(url,timeout=90)
        r.raise_for_status()
        p.write_bytes(r.content)
if 'download' in sys.argv:download()

def photo(key,n=512):
    return Image.open(raw/(key+'.jpg')).convert('RGB').resize((n,n),Image.Resampling.LANCZOS)

def save(im,key):
    im.save(art/(key+'.jpg'),quality=92,subsampling=0)

def sky():
    # Decode Radiance scanlines, put the sun at the January morning azimuth.
    with next(raw.glob('*.hdr')).open('rb') as f:
        while not f.readline().startswith(b'-Y'):pass
        img=np.empty((1024,4,2048),np.uint8)
        for row in img:
            assert f.read(4)[:2]==b'\x02\x02'
            for plane in row:
                i=0
                while i<2048:
                    n=f.read(1)[0]
                    if n>128:
                        n-=128
                        plane[i:i+n]=f.read(1)[0]
                    else:plane[i:i+n]=np.frombuffer(f.read(n),np.uint8)
                    i+=n
    rgb=img[:,:3].transpose(0,2,1)*np.exp2(img[:,3,:,None].astype(float)-136)
    x=rgb[:512].sum(2).max(0).argmax()
    rgb=np.roll(rgb,round(37/360*2048)-x,axis=1)
    rgb=rgb/np.median(rgb[:500])*0.65
    save(Image.fromarray((255*(rgb/(rgb+0.65))**.45).astype('uint8')).crop((0,0,2048,512)),'sky')

def tree(species,snow,high):
    # Depth-sort actual 3D boughs projected from eye level or 26 degrees above.
    r=random.Random(731+species)
    im=Image.new('RGBA',(384,768))
    pen=ImageDraw.Draw(im)
    tilt=math.radians(high*26)
    def proj(x,y,z):
        return (192+x,748-y*math.cos(tilt)+z*math.sin(tilt))
    def twig(a,b,width,col):
        pen.line((proj(*a),proj(*b)),fill=col,width=max(1,int(width)))
    for i in range(72):
        twig((0,i*10,0),(0,i*10+10,0),max(1,15-i/5),(79,64,51))
    branches=[]
    conifer=species<3
    for j in range(185 if conifer else 24):
        y=r.uniform(81 if conifer else 160,711 if conifer else 590)
        length=(1-y/775)**[.7,1,0.45,.28,.16][species]*r.uniform(122,186)
        a=2.4*j+r.random()*.5
        branches.append((math.sin(a)*length,y,a,length))
    for depth,y,a,l in sorted(branches):
        x,z=l*math.cos(a),depth
        shade=.63+.25*math.cos(a-.5)+r.random()*.24
        if conifer:
            rise=r.uniform(-.34,.09)*l
            twig((0,y,0),(x,y+rise,z),3,(61,53,40))
            for k in range(46):
                f=k/46
                start=(x*f,y+rise*f,z*f)
                u=a+(-1 if k%2 else 1)*r.uniform(.65,1.45)
                size=(1-f*.75)*r.uniform(16,48)*min(l/75,1)
                dx,dz=size*math.cos(u),size*math.sin(u)
                dy=r.uniform(-1.5,.24)*size if species==1 else r.uniform(-.7,.5)*size
                tint=np.array([(50,78,62),(45,68,61),(105,86,54)][species])*shade
                for m in range(10):
                    t=m*.1
                    v=tuple(start[i]+(dx,dy,dz)[i]*t for i in range(3))
                    end=(v[0]+r.uniform(-6,6),v[1]+r.uniform(-12,7),v[2]+r.uniform(-6,6))
                    color=tuple(int(c*(.7+r.random()*.72)) for c in tint)
                    twig(v,end,r.uniform(1,4),color)
                if snow and r.random()<.64:
                    twig((start[0],start[1]+3,start[2]),(start[0]+dx,start[1]+dy+3,start[2]+dz),r.uniform(2,6),tuple(int(c*(.53+shade*.44)) for c in (208,221,237)))
        else:
            def fork(p,u,L,level):
                dx=L*math.cos(u)
                dz=L*math.sin(u)
                q=(p[0]+dx,p[1]+L*r.uniform(.52,1.78),p[2]+dz)
                twig(p,q,level**1.42*.72,(65,53,45) if species==4 else (93,84,78))
                if snow and level>2:twig((p[0],p[1]+2,p[2]),(q[0],q[1]+2,q[2]),level*.46,(173,185,202))
                if level:
                    for sign in (-1,1):
                        fork(q,u+sign*r.uniform(.34,1.65),L*r.uniform(.51,.78),level-1)
            fork((0,y,0),a,l*.43,6)
    return im.resize((256,512),Image.Resampling.LANCZOS)

def pictures():
    sky()
    trees=Image.new('RGBA',(1280,2048))
    for high in range(2):
        for ice in range(2):
            for species in range(5):
                im=tree(species,ice,high)
                trees.paste(im,(species*256,(high*2+ice)*512))
    # Expand edge RGB under transparent texels to avoid dark mip halos.
    from scipy.ndimage import distance_transform_edt
    def cutout(im,name):
        data=np.array(im)
        mask=data[:,:,3]<50
        coords=distance_transform_edt(mask,return_distances=False,return_indices=True)
        data[mask,:3]=data[tuple(coords[:,mask])][:,:3]
        Image.fromarray(data).save(art/(name+'.png'))
    cutout(trees,'trees')
    grove=Image.new('RGBA',(1024,512))
    r=random.Random(121)
    for band in range(2):
        for i in range(62):
            j=r.choice([0,1,1,2,3])
            h=r.randint(112,236)
            im=trees.crop((j*256,band*512,(j+1)*256,band*512+512)).resize((h//2,h))
            grove.alpha_composite(im,(r.randrange(-45,980),band*256+253-h))
    cutout(grove,'grove')
    asphalt=photo('asphalt_02',1024)
    asphalt=ImageEnhance.Contrast(asphalt).enhance(1.25)
    brush=ImageDraw.Draw(asphalt,'RGBA')
    for k in range(17):
        x=r.randrange(0,1024);y=r.randrange(0,1024)
        if k%4==0:
            brush.rectangle((x,y,x+r.randrange(100,300),y+r.randrange(70,190)),(41,43,45,63),outline=(36,32,32,125),width=3)
        for i in range(r.randrange(12,54)):
            x1=x+r.gauss(2,6);y1=y+r.gauss(4,5)
            brush.line((x,y,x1,y1),(33,31,29,126),r.choice([1,1,2,3]))
            x,y=x1,y1
    save(asphalt,'road')
    for key,src in [('cut','rock_wall_03'),('stone','old_stone_wall'),('roof','grey_roof_tiles'),('snow','snow_02'),('litter','winter_leaves'),('grit','gravel')]:
        img=photo(src)
        if key=='stone':img=Image.blend(img,photo('mossy_stone_wall'),.22)
        save(img,key)
    front=photo('plaster_stone_wall_01',1024)
    front=Image.blend(front,Image.new('RGB',front.size,(212,189,149)),.48)
    pen=ImageDraw.Draw(front,'RGBA')
    for row in range(3):
        for col in range(4):
            x,y=col*256+75, row*341+68
            pen.rectangle((x-49,y-8,x+182,y+204),(46,34,28,94))
            pen.rectangle((x-7,y-7,x+112,y+179),(236,228,197))
            pen.rectangle((x,y,x+105,y+172),(33,47,60))
            for j in range(3):
                for i in range(2):
                    u,v=x+i*52+5,y+j*57+4
                    pen.rectangle((u,v,u+42,v+48),(67+9*j,83+5*i,96+5*i))
            for u in [x-60,x+114]:
                pen.rectangle((u,y,u+49,y+173),(84,44,33))
                for v in range(y+8,y+170,7): pen.line((u+2,v,u+48,v),(143,85,65),3)
            pen.rectangle((x-13,y+179,x+120,y+187),(229,222,201))
    save(front,'front')
    rail=Image.new('RGBA',(512,128))
    pen=ImageDraw.Draw(rail)
    for i in range(64):
        v=int(151+52*math.sin(i*.21)+24*math.cos(i*.1))
        pen.line((0,i+5,512,i+5),(v,v+4,min(255,v+10)))
    pen.rectangle((230,69,254,127),(89,92,93))
    for y in [17,50]:
        pen.ellipse((235,y,242,y+7),fill=(45,49,52),outline=(217,218,222))
    cutout(rail,'beam')
if 'pictures' in sys.argv:pictures()
