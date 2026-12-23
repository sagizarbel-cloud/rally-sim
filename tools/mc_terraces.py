import numpy as np
from scipy.sparse import csr_matrix
from scipy.spatial import cKDTree

def benches(v,f,locked,distance):
    # Spread deck-to-deck relief over the available width first. The
    # constrained road and gutter vertices are Dirichlet boundaries.
    work=f[distance[f].min(1)<10]
    i,j=np.vstack((work[:,[0,1]],work[:,[1,2]],work[:,[2,0]])).T
    length=np.linalg.norm(v[i,::2]-v[j,::2],axis=1)
    graph=csr_matrix((1/np.maximum(length,.01),(i,j)),(len(v),)*2)
    graph=graph+graph.T
    mass=np.asarray(graph.sum(1)).ravel().clip(.001)
    steep=abs(v[i,1]-v[j,1])>.75*length
    blend=np.zeros(len(v))
    blend[np.r_[i[steep],j[steep]]]=1
    for _ in range(4):blend=np.maximum(blend,np.minimum(1,graph@blend/mass*2.2))
    blend[:locked]=0
    for _ in range(24):
        v[:,1]+=.68*blend*(graph@v[:,1]/mass-v[:,1])
    # Avoid little spurious retaining faces on grade changes. Relax
    # each moderate facet along its steepest horizontal gradient.
    a,b,c=v[work,::2].transpose(1,0,2)
    edges=np.stack([b-c,c-a,a-b],1)
    area=(b-a)[:,0]*(c-a)[:,1]-(b-a)[:,1]*(c-a)[:,0]
    gradients=edges/np.maximum(abs(area),.00001)[:,None,None]
    for _ in range(35):
        g=(gradients*v[work,1,None]).sum(1)
        mag=np.linalg.norm(g,axis=1)
        use=(mag>.24)&(mag<.88)
        fi=work[use]
        jac=(gradients[use]*g[use,None,:]).sum(2)/mag[use,None]
        jac[fi<locked]=0
        corr=jac*((.24-mag[use])/np.maximum(.05,(jac*jac).sum(1)))[:,None]
        v[:,1]+=np.bincount(fi.ravel(),corr.ravel(),minlength=len(v))/np.maximum(1,np.bincount(fi.ravel(),minlength=len(v)))
    # Cut matching courses on both sides of every shared steep edge.
    # Each 1.94 m course reserves the wider part for a level tread.
    elevation=list(v[:,1])
    new=[]
    ranges={}
    step=1.94
    for l,h in zip(i,j):
        if v[l,1]>v[h,1]:l,h=h,l
        if (l,h) in ranges:continue
        lo,hi=v[l,1],v[h,1]
        if hi-lo<.65 or hi-lo<.75*np.linalg.norm(v[h,::2]-v[l,::2]):continue
        if max(l,h)<locked and min(abs(l-h),locked-abs(l-h))<=1:continue
        mid=np.arange(np.floor(lo/step),np.ceil(hi/step)+1)*step
        levels=np.array([mid-.03,mid+.03]).T.ravel()
        z=np.array([mid-step/2,mid+step/2]).T.ravel()
        use=(levels>lo+.06)&(levels<hi-.06)
        if not use.any():continue
        q=v[l]+((levels[use]-lo)/(hi-lo))[:,None]*(v[h]-v[l])
        q[:,1]=np.clip(z[use],lo,hi)
        ranges[l,h]=list(range(len(v)+len(new),len(v)+len(new)+len(q)))
        new.extend(q)
        elevation.extend(levels[use])
    if not new:return v,f
    # A course on both short sides needs an opposite anchor, even
    # when the longer side extends onto shallow ground.
    face_order=np.flatnonzero(distance[f].min(1)<15)
    for ix in face_order[np.argsort(np.ptp(v[f[face_order],1],1))]:
        face=f[ix]
        a,b,c=face[np.argsort(v[face,1])]
        if (a,b) in ranges and (b,c) in ranges and (a,c) not in ranges:
            ranges[a,c]=[len(v)+len(new)]
            new.append((v[a]+v[c])/2)
            elevation.append(new[-1][1])
    v=np.vstack([v,new]).astype('f4').astype(float)
    add=[]
    used=np.zeros(len(f),bool)
    for ix in np.flatnonzero(distance[f].min(1)<15):
        tri=f[ix]
        a,b,c=tri[np.argsort(v[tri,1])]
        ac=ranges.get((a,c),[])
        ab=ranges.get((a,b),[])
        bc=ranges.get((b,c),[])
        if not(ac or ab or bc):continue
        used[ix]=True
        if not ac:
            for path,k in [([a]+ab+[b],c),([b]+bc+[c],a)]:
                if len(path)>2:
                    add.extend((x,y,k) for x,y in zip(path,path[1:]))
                    break
            continue
        # Zip opposing chains in elevation order. Anchor both end caps
        # first so the triangulation never joins three collinear points.
        left=ac
        right=ab+[b]+bc
        add.extend([(a,left[0],right[0]),(c,right[-1],left[-1])])
        u=t=0
        while u<len(left)-1 or t<len(right)-1:
            if t==len(right)-1 or (u<len(left)-1 and elevation[left[u+1]]<=elevation[right[t+1]]):
                add.append((left[u],right[t],left[u+1]))
                u+=1
            else:
                add.append((left[u],right[t],right[t+1]))
                t+=1
    newf=np.asarray(add)
    a,b,c=v[newf,::2].transpose(1,0,2)
    reverse=(b-a)[:,0]*(c-a)[:,1]<(b-a)[:,1]*(c-a)[:,0]
    newf[reverse]=newf[reverse,::-1]
    f=np.vstack([f[~used],newf])
    # Project each local plane onto the soil grade cone or a steep
    # riser. Limit individual rises to one masonry lift.
    active=f[np.min(cKDTree(v[:locked,::2]).query(v[:,::2])[0][f],1)<8.7]
    a,b,c=v[active,::2].transpose(1,0,2)
    area=(b-a)[:,0]*(c-a)[:,1]-(b-a)[:,1]*(c-a)[:,0]
    gradients=np.stack([b-c,c-a,a-b],1)/np.maximum(abs(area),.0000001)[:,None,None]
    grade=np.linalg.norm((gradients*v[active,1,None]).sum(1),axis=1)
    focus=active[((grade>.25)&(grade<1.1))|(np.ptp(v[active,1],1)>2.20)].ravel()
    for _ in range(2):
        sel=np.isin(active,focus[focus>=locked]).any(1)
        focus=active[sel].ravel()
    active=active[sel]
    gradients=gradients[sel]
    # Consecutive faces in a colour share no movable vertex.
    todo=np.ones(len(active),bool)
    colors=[]
    while todo.any():
        used=set()
        batch=[]
        for ix in np.flatnonzero(todo):
            if not used.isdisjoint(active[ix]):continue
            used.update(active[ix])
            batch.append(ix)
        colors.append(np.asarray(batch))
        todo[batch]=False

    for _ in range(100):
        for batch in colors:
            fi=active[batch]
            z=v[fi,1]
            g=(gradients[batch]*z[:,:,None]).sum(1)
            mag=np.linalg.norm(g,axis=1)
            use=(mag>.26)&(mag<1.1)
            if use.any():
                jj=fi[use]
                jac=(gradients[batch[use]]*g[use,None,:]).sum(2)/mag[use,None]
                jac[jj<locked]=0
                target=np.where(mag[use]>.53,1.12,.255)
                corr=jac*((target-mag[use])/np.maximum(.01,(jac*jac).sum(1)))[:,None]
                v[jj,1]+=np.clip(corr,-.06,.06)
            z=v[fi,1]
            high=z.argmax(1)
            low=z.argmin(1)
            gap=z.max(1)-z.min(1)
            ix=np.flatnonzero(gap>2.20)
            u,w=fi[ix,high[ix]],fi[ix,low[ix]]
            d=(gap[ix]-2.2)/np.where((u>=locked)&(w>=locked),2.,1.)
            v[u,1]-=d*(u>=locked)
            v[w,1]+=d*(w>=locked)

    # Finish residual transitions with a level tread, bounded by
    # a thin masonry riser. Preserve original perimeter edges exactly.
    for _ in range(2):
        a,b,c=v[f].transpose(1,0,2)
        normal=np.cross(b-a,c-a)
        mag=np.linalg.norm(normal[:,::2],axis=1)/np.maximum(abs(normal[:,1]),1e-9)
        sel=(mag>.285)&(mag<1.03)&(np.min(cKDTree(v[:locked,::2]).query(v[:,::2])[0][f],1)<8.25)&(np.ptp(v[f,1],1)>.18)
        if not sel.any():break
        sides=f[sel]
        tri=v[sides]
        ring=tri*.865+tri.mean(1,keepdims=True)*.135
        z=tri[:,:,1]
        ring[:,:,1]=np.where(z.mean(1)>.5*(z.min(1)+z.max(1)),z.min(1),z.max(1))[:,None]
        ids=np.arange(ring.size//3).reshape(-1,3)+len(v)
        v=np.vstack([v,ring.reshape(-1,3)])
        tail=[f[~sel],ids]
        for j in range(3):
            k=(j+1)%3
            tail.extend([np.c_[sides[:,j],sides[:,k],ids[:,j]],np.c_[sides[:,k],ids[:,k],ids[:,j]]])
        f=np.vstack(tail)
    # When the toe and top both lie near contour boundaries a whole
    # riser and a partial riser can join. Give the residual lift a
    # horizontal shelf. Split both incident faces on the same edge.
    while True:
        near=np.min(cKDTree(v[:locked,::2]).query(v[:,::2])[0][f],1)<9
        bad=f[near & (np.ptp(v[f,1],1)>2.42)]
        if not len(bad):break
        t=bad[0]
        a,b=t[v[t,1].argmin()],t[v[t,1].argmax()]
        use=np.where((f==a).any(1)&(f==b).any(1))[0]
        m=len(v)
        q=v[a]+np.array([.26,.74])[:,None]*(v[b]-v[a])
        q[:,1]=(v[a,1]+v[b,1])/2
        v=np.vstack([v,q])
        extra=[]
        for j in use:
            tri=np.roll(f[j],-int(np.argmax(f[j]==a)))
            if tri[1]==b:
                f[j]=[a,m,tri[2]]
                extra.extend([[m,m+1,tri[2]],[m+1,b,tri[2]]])
            else:
                f[j]=[a,tri[1],m]
                extra.extend([[m,tri[1],m+1],[m+1,tri[1],b]])
        f=np.vstack([f,extra])
    return v,f
