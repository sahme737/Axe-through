import json,numpy as np,collections
d=json.load(open('build/house/house.json'))['parts']
P=[]
for i,p in enumerate(d):
    if p['s']!='Block' or p['t']>.2: continue
    R=np.array(p['c'][3:]).reshape(3,3)
    if np.abs(np.abs(R).max(0)-1).max()>1e-3: continue
    e=np.abs(R)@np.array(p['z'])/2; c=np.array(p['c'][:3]); P.append((c-e,c+e,i))
lo=np.array([a for a,b,i in P]);hi=np.array([b for a,b,i in P]);ix=[i for *_,i in P]
out=[]
for a in range(len(P)):
    for ax in range(3):
        for F in (lo,hi):
            m=np.abs(F[a+1:,ax]-F[a,ax])<0.012
            for b in np.nonzero(m)[0]+a+1:
                o=[k for k in range(3) if k!=ax]
                s=[min(hi[a][k],hi[b][k])-max(lo[a][k],lo[b][k]) for k in o]
                if min(s)>.15 and s[0]*s[1]>1.5:
                    p,q=d[ix[a]],d[ix[b]]
                    dc=np.abs(np.array(p['k'])-np.array(q['k'])).max()
                    if p['m']!=q['m'] or dc>.02:
                        # hidden inside other part? test point slightly outside face
                        pt=np.zeros(3); pt[ax]=F[a,ax]+(.03 if F is hi else -.03)
                        for k in o: pt[k]=(min(hi[a][k],hi[b][k])+max(lo[a][k],lo[b][k]))/2
                        if ((pt>lo)&(pt<hi)).all(1).any(): continue
                        if (np.abs(pt)[1]<-.3): continue
                        out.append((s[0]*s[1],'xyz'[ax],'+' if F is hi else '-',F[a,ax],pt.round(1).tolist(),p['m'],q['m'],p['k'],q['k']))
out.sort(key=lambda x:-x[0]); print(len(out))
for o in out[:60]: print(round(o[0],1),*o[1:])
