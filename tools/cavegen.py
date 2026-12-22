"""Builds the cave. Edit ROOMS / TUNNELS / LEDGES, then run:
     python tools/cavegen.py
     godot --headless --path <project> --script res://tools/bake.gd
Needs: numpy, scipy"""
import numpy as np, json, sys, os
from scipy.ndimage import gaussian_filter, map_coordinates
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f"{ROOT}/tools/raw"
rng = np.random.default_rng(11)
V = 0.62
LO = np.array([-40., -76., -70.]); HI = np.array([36., 14., 14.])
N = np.ceil((HI-LO)/V).astype(int)
# name, centre, radii, floor height, rock colour, floor colour
ROOMS = [
 ("camp",   (0,0,0),        (10.5,7,10.5),  -3.0, (.66,.42,.28), (.80,.60,.36)),
 ("pebble", (0,-4,-25),     (12,6,10),    -7.0, (.62,.46,.27), (.40,.52,.24)),
 ("nook",   (-17,-4,-30),   (7,5,6.5),    -7.2, (.58,.45,.30), (.42,.50,.26)),
 ("amber",  (18,-28,-46),   (13,8,12),    -33., (.68,.34,.20), (.74,.47,.24)),
 ("grotto", (-10,-36,-53),  (15,9,12.5),  -42., (.20,.40,.48), (.24,.50,.46)),
 ("star",   (-12,-64,-20),  (15,10,14),   -71., (.38,.24,.50), (.50,.33,.56)),
]
# start, end, radius, room whose colours it uses
TUNNELS = [
 ((0,-1.0,-6),(0,-4.8,-17),1.9,"camp"),
 ((-9,-5,-27),(-14,-5,-29),1.8,"pebble"),
 ((9,-4.5,-28),(18,-5,-33),2.1,"pebble"),
 ((18,-4,-33),(18,-27,-37),3.0,"amber"),
 ((8,-30,-48),(1,-37,-51),2.2,"amber"),
 ((-20,-38,-46),(-27,-41,-36),2.2,"grotto"),
 ((-27,-40,-36),(-25,-61,-31),3.0,"star"),
 ((-25,-61,-31),(-18,-65,-26),2.6,"star"),
 ((-20,-5,-31.5),(-20,-63,-30),2.5,"star"),       # the long drop
 ((0,2,1.5),(0,16,1.5),2.0,"camp"),             # skylight
]
# rock shelves: centre, half size
LEDGES = [((16.2,-9.5,-34),(1.5,.5,1.6)),((19.9,-14,-35),(1.5,.5,1.6)),((16.4,-18.5,-36),(1.6,.5,1.6)),((20,-23,-36.5),(1.4,.5,1.6)),
 ((-28.6,-45,-34.8),(1.5,.5,1.6)),((-24.6,-50,-33.5),(1.4,.5,1.6)),((-27.4,-55,-32.5),(1.5,.5,1.6)),
 ((22,-30.5,-50),(2.2,2.5,2.0)),((13,-31.6,-42),(1.6,1.4,1.6)),
 ((-14,-40,-56),(2.2,2.0,2.2)),((-5,-41,-49),(1.7,1.2,1.7)),((-18,-39.5,-50),(1.7,2.6,1.7)),
 ((-6,-68.5,-15),(2.4,2.5,2.4)),((-19,-69.5,-14),(2.0,1.6,2.0)),((-12,-70,-20),(1.8,1.2,1.8)),
 ((6,-6.3,-27),(1.5,.8,1.4)),((-5,-6.2,-30),(1.7,.9,1.5))]
ax = [LO[i]+np.arange(N[i])*V for i in range(3)]
X,Y,Z = [a.astype(np.float32) for a in np.meshgrid(*ax, indexing="ij")]
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def noise(s,seed):
    n=gaussian_filter(np.random.default_rng(seed).standard_normal(N).astype(np.float32), s/V, mode="wrap"); return n/n.std()
def capsule(a,b,r,X,Y,Z):
    a=np.array(a,float); b=np.array(b,float); d=b-a
    t=np.clip(((X-a[0])*d[0]+(Y-a[1])*d[1]+(Z-a[2])*d[2])/(d@d),0,1)
    return np.sqrt((X-a[0]-t*d[0])**2+(Y-a[1]-t*d[1])**2+(Z-a[2]-t*d[2])**2)-r
big, small = noise(1.7,1), noise(.75,2)
f=np.full(N,1e3,np.float32); W={}
for name,c,r,fl,*_ in ROOMS:
    k=np.sqrt(((X-c[0])/r[0])**2+((Y-c[1])/r[1])**2+((Z-c[2])/r[2])**2)
    d=(k-1)*min(r)+big*.55+small*.22
    W[name]=np.maximum(d,0)
    f=smin(f,np.maximum(d,(fl+big*(.03 if name=='camp' else .10))-Y).astype(np.float32),.8)
for a,b,r,name in TUNNELS:
    d=capsule(a,b,r,X,Y,Z)+big*.22+small*.12
    W[name]=np.minimum(W[name],np.maximum(d,0)); f=smin(f,d.astype(np.float32),.8)
for c,h in LEDGES:
    q=np.stack([np.abs(X-c[0])-h[0],np.abs(Y-c[1])-h[1],np.abs(Z-c[2])-h[2]])
    d=np.linalg.norm(np.maximum(q,0),axis=0)+np.minimum(q.max(0),0)-.25+small*.12
    f=np.maximum(f,-d)
f[[0,-1]]=1;f[:,[0,-1]]=1;f[:,:,[0,-1]]=1
samp=lambda F,P: map_coordinates(F,((P-LO)/V).T,order=1,mode="nearest")
# --- surface nets ---
ins=f<0
C=[ins[i:N[0]-1+i,j:N[1]-1+j,k:N[2]-1+k] for i in(0,1) for j in(0,1) for k in(0,1)]
cnt=sum(c.astype(np.int8) for c in C); act=(cnt>0)&(cnt<8)
ids=np.full(act.shape,-1); ids[act]=np.arange(act.sum()); cells=np.argwhere(act)
P=np.zeros((len(cells),3)); cn=np.zeros(len(cells))
cor=[(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]
for a in cor:
    for b in cor:
        if sum(b)-sum(a)==1 and all(y>=x for x,y in zip(a,b)):
            fa=f[tuple((cells+a).T)]; fb=f[tuple((cells+b).T)]; m=(fa<0)!=(fb<0)
            t=np.where(m,fa/np.where(m,fa-fb,1),0)
            P[m]+=(np.array(a)+t[:,None]*(np.array(b)-np.array(a)))[m]; cn[m]+=1
P=LO+(cells+P/cn[:,None])*V
T=[]
for d in range(3):
    s=[slice(None)]*3; e=[slice(None)]*3; s[d]=slice(0,-1); e[d]=slice(1,None)
    ch=np.argwhere(ins[tuple(s)]!=ins[tuple(e)]); u,v=[(1,2),(2,0),(0,1)][d]
    ch=ch[(ch[:,u]>0)&(ch[:,v]>0)&(ch[:,u]<N[u]-1)&(ch[:,v]<N[v]-1)]
    eu=np.eye(3,dtype=int)[u]; ev=np.eye(3,dtype=int)[v]
    q=[ids[tuple(p.T)] for p in(ch-eu-ev,ch-ev,ch,ch-eu)]
    air=ins[tuple(ch.T)]; q=np.stack(q,1); q[air]=q[air][:,::-1]
    def nn(a,b,c):
        m=np.cross(P[q[:,b]]-P[q[:,a]],P[q[:,c]]-P[q[:,a]]); return m/np.maximum(np.linalg.norm(m,axis=1),1e-9)[:,None]
    # pick the diagonal that doesn't fold over
    s0=(nn(0,1,2)*nn(0,2,3)).sum(1); s1=(nn(1,2,3)*nn(1,3,0)).sum(1); alt=s1>s0+1e-6
    T+= [q[~alt][:,[0,1,2]],q[~alt][:,[0,2,3]],q[alt][:,[1,2,3]],q[alt][:,[1,3,0]]]
T=np.concatenate(T)
A=P[T]; n=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); ln=np.linalg.norm(n,axis=1); ok=ln>1e-6
A,n=A[ok],n[ok]/ln[ok][:,None]; cen=A.mean(1)
if np.mean(samp(f,cen+n*.3)<0)<.5: n=-n; A=A[:,::-1]
print("triangles",len(A),"normals into air",np.mean(samp(f,cen+n*.3)<0))
# --- which room owns each face ---
names=[r[0] for r in ROOMS]; w=np.stack([1/(samp(W[k],cen)+.35)**3 for k in names],1); w/=w.sum(1,keepdims=True); own=w.argmax(1)
rock=w@np.array([r[4] for r in ROOMS]); flr=w@np.array([r[5] for r in ROOMS])
k=np.clip((n[:,1]-.45)/.3,0,1)[:,None]; col=rock*(1-k)+flr*k
col*=(1+rng.normal(0,.055,(len(col),1)))*(1+.09*samp(big,cen))[:,None]
# --- props ---
def drop(p,mx=60):
    y=0.
    for _ in range(int(mx/.15)):
        if samp(f,np.array([p-[0,y,0]]))[0]>0: break
        y+=.15
    return y
taken=[]
def far(p,d): return all(np.linalg.norm(p-q)>d for q in taken)
def pick(room,num,kind,gap,avoid=()):
    out=[]; o=names.index(room); fl=ROOMS[o][3]
    inroom=(own==o)&(np.abs(cen-np.array(ROOMS[o][1])).max(1)<17)
    if kind=="floor": m=inroom&(n[:,1]>.9)
    elif kind=="wall": m=inroom&(np.abs(n[:,1])<.55)&(cen[:,1]-fl<2.1)&(cen[:,1]-fl>.35)
    elif kind=="high": m=inroom&(np.abs(n[:,1])<.6)&(cen[:,1]-fl<4.5)&(cen[:,1]-fl>2.2)
    elif kind=="roof": m=inroom&(n[:,1]<-.6)
    for i in rng.permutation(np.flatnonzero(m)):
        p=cen[i]
        if not far(p,gap) or any(np.linalg.norm(p-np.array(a[0]))<a[1] for a in avoid): continue
        if samp(f,np.array([p+n[i]*.7]))[0]>-.3: continue
        taken.append(p); out.append((p,n[i]))
        if len(out)==num: break
    if len(out)<num: print("only",len(out),"of",num,room,kind)
    return out
J=dict(ores=[],stones=[],lanterns=[],shrooms=[],crystals=[],frames=[],rooms={r[0]:dict(c=r[1],r=r[2],floor=r[3]) for r in ROOMS})
R=lambda v:[round(float(x),3) for x in v]
campgear=[((0,-3,0),5),((-6,-3,-1),4),((6,-3,-1),4),((-4,-3,5),3.5),((2.6,-3,-2),3)]
for room,num in dict(camp=6,pebble=8,nook=4,amber=8,grotto=6,star=9).items():
    J["lanterns"]+=[dict(p=R(p),n=R(q)) for p,q in pick(room,num,"high",4.5)]
for room,o in dict(pebble=dict(copper=8,amber=2),nook=dict(copper=4,amber=3),amber=dict(amber=9,copper=4,frost=4),grotto=dict(frost=9,amber=3,opal=4),star=dict(opal=8,star=7,frost=3)).items():
    for t,num in o.items(): J["ores"]+=[dict(t=t,p=R(p),n=R(q)) for p,q in pick(room,num,"wall",1.7)]
for room,num in dict(camp=4,pebble=14,nook=8,amber=5,grotto=5,star=4).items():
    for p,q in pick(room,num,"floor",1.5,campgear if room=="camp" else ()):
        J["stones"].append(dict(t="geode" if rng.random()<.16 else("smooth" if rng.random()<.45 else "pebble"),p=R(p)))
for p,q in pick("grotto",20,"floor",1.9): J["shrooms"].append(dict(p=R(p),s=round(float(rng.uniform(.6,2.4)),2)))
for p,q in pick("nook",4,"floor",1.4): J["shrooms"].append(dict(p=R(p),s=round(float(rng.uniform(.35,.7)),2)))
for p,q in pick("star",16,"roof",2.0)+pick("amber",7,"roof",2.5): J["crystals"].append(dict(p=R(p),n=R(q),s=round(float(rng.uniform(.6,1.6)),2),c="star" if p[1]<-50 else "amber"))
# --- baked light ---
L=[((0,9,1.5),(1.0,.95,.82),22,3.2)]
for l in J["lanterns"]: L.append((np.array(l["p"])+np.array(l["n"])*.45,(1.,.74,.44),13,2.3))
for s in J["shrooms"]: L.append((np.array(s["p"])+[0,s["s"]*.9,0],(.25,.95,.85),4+3.5*s["s"],1.1))
for c in J["crystals"]: L.append((np.array(c["p"])+np.array(c["n"])*.8,(1.,.5,.85) if c["c"]=="star" else (1.,.62,.2),9,1.5))
GEM=dict(copper=(1,.5,.3),amber=(1,.68,.15),frost=(.45,.8,1),opal=(.55,1,.72),star=(1,.55,.9))
for o in J["ores"]: L.append((np.array(o["p"])+np.array(o["n"])*.6,GEM[o["t"]],3.2,.4))
Q=A.reshape(-1,3); QN=np.repeat(n,3,0); lit=np.zeros_like(Q)
for p,c,r,s in L:
    p=np.array(p,float); d=p-Q; dist=np.linalg.norm(d,axis=1); i=np.flatnonzero(dist<r)
    if not len(i): continue
    di=dist[i][:,None]; lam=np.clip((QN[i]*d[i]/np.maximum(di,.05)).sum(1)*.65+.35,0,1)
    st=Q[i]+QN[i]*.35; vis=np.zeros(len(i))
    for t in np.linspace(0,.94,12): vis=np.maximum(vis,samp(f,st+(p-st)*t))
    sh=np.clip(1-vis/.35,0.06,1)
    lit[i]+=(lam*sh*(1-di[:,0]/r)**2*s)[:,None]*np.array(c)
ao=np.clip(.35+.65*(-samp(f,Q+QN*1.1)/1.0),.3,1)
amb=(w@np.array([(.34,.30,.27),(.32,.32,.27),(.31,.32,.29),(.33,.26,.23),(.24,.36,.42),(.36,.29,.46)])).repeat(3,0)
lit=(lit+amb)*ao[:,None]
mx=np.maximum(lit.max(1,keepdims=True),1e-6); lit*=1.6*(1-np.exp(-mx/1.6))/mx   # soft limit so nothing burns out
# --- write ---
cols=np.clip(col,0,1).repeat(3,0)
key=np.floor((cen-LO)/16).astype(int); key=key[:,0]*10000+key[:,1]*100+key[:,2]
heads=[]; blob=[]
for kk in np.unique(key):
    m=np.repeat(key==kk,3); heads.append(int(m.sum())); blob.append(np.concatenate([Q[m],QN[m],cols[m],lit[m]],1).astype("<f4").tobytes())
os.makedirs(OUT,exist_ok=True); open(f"{OUT}/.gdignore","w").close()
open(f"{OUT}/cave.bin","wb").write(b"".join(blob)); json.dump(heads,open(f"{OUT}/cave_chunks.json","w")); json.dump(J,open(f"{ROOT}/cave/props.json","w"))
if len(sys.argv)>1: np.savez_compressed(sys.argv[1],f=f.astype(np.float16),lo=LO,v=V)
print("chunks",len(heads),{k:len(v) for k,v in J.items()})
# connectivity: is every room reachable for a body of radius .3?
from scipy.ndimage import label
lab,_=label(f<-.3); g=lambda c: lab[tuple(np.round((np.array(c)-LO)/V).astype(int))]
print("connected:",{r[0]:bool(g(r[1])==g((0,0,0)) and g(r[1])>0) for r in ROOMS})
