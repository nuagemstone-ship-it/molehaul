"""Builds the whole cave world. Edit the lists below, then run:
     python tools/cavegen.py
     godot --headless --path <project> --script res://tools/bake.gd
Needs: numpy, scipy, fast_simplification

The caves are one smooth distance field, turned into big clean facets. Every facet gets ONE tone of light,
so the cel shading always follows the shapes."""
import numpy as np, json, sys, os
from scipy.ndimage import gaussian_filter, map_coordinates, label
import fast_simplification
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f"{ROOT}/tools/raw"
rng = np.random.default_rng(23)
V = 0.5
LO = np.array([-64., -84., -103.]); HI = np.array([71., 17., 19.])
N = np.ceil((HI-LO)/V).astype(int)
# name, centre, radii, floor, four rock colours (light, mid, dark, grey), ground colour, second ground colour
ROOMS = [
 ("camp",   (0,0,0),       (13,8,13),   -3.0, [(.80,.47,.25),(.62,.34,.20),(.42,.20,.16),(.52,.44,.42)], (.78,.56,.32),(.62,.40,.24)),
 ("hollow", (0,-4,-31),    (13,8,12),   -8.0, [(.74,.50,.26),(.56,.38,.22),(.38,.22,.15),(.48,.44,.38)], (.42,.54,.22),(.56,.42,.24)),
 ("lake",   (36,-11,-44),  (20,12,17),  -21., [(.50,.62,.62),(.34,.50,.54),(.22,.32,.42),(.62,.58,.50)], (.76,.70,.48),(.40,.56,.42)),
 ("grotto", (-33,-16,-46), (17,11,15),  -25., [(.30,.50,.52),(.22,.38,.46),(.16,.24,.38),(.36,.42,.44)], (.22,.52,.38),(.18,.38,.36)),
 ("crystal",(1,-37,-72),   (16,17,15),  -51., [(.58,.46,.72),(.42,.34,.62),(.27,.22,.46),(.48,.46,.58)], (.52,.44,.66),(.36,.36,.56)),
 ("deep",   (0,-68,-32),   (21,12,17),  -77., [(.62,.30,.34),(.44,.22,.34),(.26,.16,.32),(.40,.36,.46)], (.48,.34,.44),(.60,.42,.30)),
 ("falls",  (61,-12.5,-44),(5.5,4.5,5.5),-15.6,[(.46,.66,.66),(.32,.50,.56),(.22,.34,.44),(.60,.58,.52)], (.74,.70,.50),(.40,.56,.42)),   # secret: behind the waterfall
 ("loft",   (-15,8.5,6),   (5,3.5,5),    6.2, [(.84,.52,.28),(.66,.38,.22),(.44,.22,.17),(.54,.46,.42)], (.80,.58,.34),(.64,.42,.26)),   # secret: above camp
 ("ice",    (52,-29,-84),  (15,10.5,13),-38., [(.70,.86,.97),(.48,.67,.88),(.31,.45,.72),(.62,.70,.82)], (.88,.95,1.0),(.62,.79,.93)),
 ("forge",  (-42,-52,-64), (15,11,13),  -61., [(.50,.29,.28),(.36,.21,.25),(.24,.14,.21),(.45,.36,.38)], (.42,.27,.28),(.62,.31,.20)),
 ("vault",  (25,-60,-26),  (5.5,4.5,5.5),-63.5,[(.70,.52,.30),(.52,.34,.36),(.32,.20,.34),(.46,.40,.46)], (.66,.48,.34),(.48,.34,.40)),  # secret: up a wall in the deep
]
CEILING_ORES = False     # set to True to let ore hang from roofs as well
UNDERWATER_ORES = False  # ... or sit on the bottom of the lake
TUNNELS = [   # start, end, radius, colours of
 ((0,-1.0,-10),(0,-5.2,-21),2.2,"camp"),
 ((10,-5.5,-34),(20,-10,-40),2.4,"hollow"),
 ((-10,-5.5,-33),(-21,-14,-41),2.3,"grotto"),
 ((31,-12.6,-58),(12,-31,-68),2.3,"lake"),
 ((-30,-22,-58),(-11,-33,-69),2.3,"grotto"),
 ((4,-48,-62),(3,-63,-44),2.7,"crystal"),
 ((-6,-6,-37),(-6,-62,-37),2.4,"deep"),          # the long drop
 ((46,-13.5,-57),(50,-24,-73),2.4,"ice"),((40,-33,-82),(15,-40,-76),2.3,"crystal"),
 ((-37,-21.5,-56),(-44,-33,-66),2.4,"grotto"),((-44,-33,-66),(-41,-46,-62),2.4,"forge"),((-33,-57.5,-58),(-16,-66.5,-41),2.4,"forge"),
 ((50,-13,-44),(60,-13,-44),1.7,"falls"),
 ((-9,2.0,7),(-14,7.6,6),1.5,"loft"),
 ((18,-66,-29),(24,-61,-27),1.4,"vault"),
 
 ((38,-3,-42),(38,2.5,-42),3.0,"lake"),
 ((13,-6,-24),(16,-3,-14),1.5,"hollow"),((16,-3,-14),(9,0.5,-4),1.5,"camp"),   # winding back way to camp
]
POOLS = [  # name, centre, radii, water level, area
 ("camp",(8.6,-3.0,7.0),(3.0,1.6,2.8),-3.32),("grotto",(-40,-25,-49),(6.5,3,6),-25.5),("deep",(10,-77,-26),(6.5,3.6,5.5),-77.5),("hollow",(7.5,-8,-24.5),(3.2,1.6,2.6),-8.35),
 ("lava",(-47,-61,-67),(6.2,3.4,5.2),-61.6),("lava",(-36,-61,-59.5),(3.2,2.2,2.8),-61.5)]
LAKE = ("lake",-16.2)
ax=[LO[i]+np.arange(N[i])*V for i in range(3)]
X,Y,Z=[a.astype(np.float32) for a in np.meshgrid(*ax,indexing="ij")]
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def noise(s,seed):
    n=gaussian_filter(np.random.default_rng(seed).standard_normal(N).astype(np.float32),s/V,mode="wrap",truncate=3); return n/n.std()
def box(c,r):   # index window, so small shapes stay fast
    a=np.clip(np.floor((np.array(c)-r-LO)/V).astype(int),0,N-1); b=np.clip(np.ceil((np.array(c)+r-LO)/V).astype(int)+1,1,N); return tuple(slice(i,j) for i,j in zip(a,b))
def seg(a,b,P):
    a=np.array(a,float); d=np.array(b,float)-a; t=np.clip(((P[0]-a[0])*d[0]+(P[1]-a[1])*d[1]+(P[2]-a[2])*d[2])/(d@d),0,1)
    return np.sqrt((P[0]-a[0]-t*d[0])**2+(P[1]-a[1]-t*d[1])**2+(P[2]-a[2]-t*d[2])**2),t
big,mid=noise(2.6,1),noise(1.3,2); small=0*mid[:1,:1,:1]
f=np.full(N,1e3,np.float32); W={}
layer=np.abs(((Y+big*.7)/1.5)%1-.5)*2   # soft rock layers, good to grab
for name,c,r,fl,*_ in ROOMS:
    d=(np.sqrt(((X-c[0])/r[0])**2+((Y-c[1])/r[1])**2+((Z-c[2])/r[2])**2)-1)*min(r)
    W[name]=np.maximum(d,0)
    k=.4 if name=="camp" else 1.
    d=d+big*.95*(.7 if name=="camp" else 1)+mid*.42+(layer-.5)*.50
    f=smin(f,np.maximum(d,(fl+k*(big*.15+mid*.03))-Y).astype(np.float32),.9)
for a,b,r,name in TUNNELS:
    d,_=seg(a,b,(X,Y,Z)); d=d-r+big*.30+mid*.16+(layer-.5)*.26
    W[name]=np.minimum(W[name],np.maximum(d,0)); f=smin(f,d.astype(np.float32),.9)
del layer
for n_,c,r,lv in POOLS:
    w=box(c,max(r)+1.5); P=(X[w],Y[w],Z[w])
    d=(np.sqrt(sum(((p-q)/s)**2 for p,q,s in zip(P,c,r)))-1)*min(r)+mid[w]*.12
    f[w]=smin(f[w],np.maximum(d,P[1]-(c[1]+.9)),.4)
samp=lambda F,P: map_coordinates(F,((np.atleast_2d(P)-LO)/V).T,order=1,mode="nearest")
def march(p,d,mx=40):
    p=np.array(p,float); d=np.array(d,float); d/=np.linalg.norm(d); t=np.arange(0,mx,.15); s=samp(f,p+t[:,None]*d); i=np.flatnonzero(s>0)
    return p+d*(t[i[0]] if len(i) else mx)
def solid(a,b,r0,r1,wob=.22):   # tapered rock from a to b
    c=(np.array(a)+np.array(b))/2; w=box(c,np.linalg.norm(np.array(b)-np.array(a))/2+max(r0,r1)+1); d,t=seg(a,b,(X[w],Y[w],Z[w]))
    f[w]=np.maximum(f[w],-(d-(r0+(r1-r0)*t)+mid[w]*wob))
# stalagmites, stalactites, columns and boulders
R_={r[0]:r for r in ROOMS}
def spot(name,k=.8):
    c,r=R_[name][1],R_[name][2]; a=rng.uniform(0,2*np.pi); q=np.sqrt(rng.uniform(.08,1))*k; return np.array([c[0]+np.cos(a)*r[0]*q,c[1],c[2]+np.sin(a)*r[2]*q])
keep=[((0,-3,0),7.5),((8.6,-3,7),4.5),((-7,-3,-1),4.5),((-7,-3,5),4.5),((7,-3,-1),4.5),((3,-3,8),4.5),((-3,-3,8),4.5),((0,-6,-20),3),((0,-3,-10),4),((-6,-7,-37),4.5),((4,-48,-62),4),((3,-62,-44),4),((38,0,-42),3.5),((50,-13,-44),4),((18,-66,-29),3.5),((-9,2,7),3),((9,0,-4),3),((13,-6,-24),3),((7.5,-8,-24.5),4),((46,-13,-57),4),((50,-24,-73),4),((40,-33,-82),4),((-37,-21,-56),4),((-41,-46,-62),4),((-33,-57,-58),4),((-47,-61,-67),6),((-36,-61,-59),4)]
clear=lambda p,r: all(np.hypot(p[0]-k[0][0],p[2]-k[0][2])>k[1]+r for k in keep)
feat=dict(camp=(3,9,0,0),hollow=(5,10,2,4),lake=(0,16,6,3),grotto=(5,12,2,5),crystal=(7,14,2,5),deep=(8,16,4,7),ice=(6,0,3,4),forge=(6,8,3,6))
for name,(up,down,cols,rocks) in feat.items():
    for kind,num in (("up",up),("down",down),("col",cols),("rock",rocks)):
        done=0
        for _ in range(num*8):
            if done>=num: break
            p=spot(name,.95 if kind=="down" else .85); r=rng.uniform(.45,1.05)
            if kind!="down" and not clear(p,r+.5): continue
            if name=="camp" and kind=="down" and np.hypot(p[0],p[2]-2.5)<4: continue
            g=march(p,(0,-1,0)); t=march(p,(0,1,0)); h=t[1]-g[1]
            if h<4 or t[1]>12: continue
            lean=rng.normal(0,.35,3)*[1,0,1]
            if kind=="up": solid(g-[0,.6,0],g+[0,rng.uniform(1.4,min(5,h*.45)),0]+lean,r*1.25,.14)
            elif kind=="down": solid(t+[0,.6,0],t-[0,rng.uniform(1.2,min(4.5,h*.36)),0]+lean,r*.95,.10)
            elif kind=="col": solid(g-[0,.6,0],t+[0,.6,0]+lean*2,r*1.9,r*1.3,.4)
            else:
                b=g+rng.normal(0,.8,3)*[1,0,1]; solid(g+[0,.2,0],b+[0,rng.uniform(.4,1.3),0],r*1.5,r*1.1,.45)
            done+=1
# hand-placed stepping stones and shelves
for c,r,h in [((26,-21,-42),1.7,6.0),((31,-21,-36),1.5,6.6),((37,-21,-34),1.8,6.2),((43,-21,-38),1.4,7.2),((44,-21,-47),1.9,6.1),((33,-21,-51),1.6,6.7),((36,-21,-43),2.6,5.9)]:
    solid(np.array(c)-[0,1,0],np.array(c)+[0,h-.4,0],r*1.35,r,.3)
for c,r in [((-9.5,-1.6,6.5),1.5),((-10.4,.2,8.2),1.3),((14,-67.5,-30),1.4),((-10,-42,-76),2.2),((10,-44,-79),2.0),((9,-37,-66),1.8),((-8,-33,-64),1.7),((-1,-30,-83),2.2)]:
    solid(np.array(c)-[1.2,.2,0],np.array(c)+[1.2,0,0],r*.8,r*.8,.35)
FALLS=[]
def fall(start,d,rise,out,lv,wide):
    d=np.array(d,float); d/=np.linalg.norm(d); w_=march(start,d); top=w_-d*out+[0,rise,0]; FALLS.append(dict(p=[round(float(x),3) for x in top],b=lv,w=wide,d=[round(float(-x),3) for x in d]))
def carve_falls():
  for q in FALLS:
    top=np.array(q['p']); d=-np.array(q['d']); lv,wide=q['b'],q['w']; k=np.arange(0,top[1]-lv+.4,.45)
    for y in k:   # clear space in front, leave rock behind
        c=np.array([top[0],top[1]-y,top[2]])-d*(.8+.5*np.sqrt(y/max(k[-1],1))); r=wide*.58+.6; w=box(c,r+1); dd=np.sqrt((X[w]-c[0])**2+(Y[w]-c[1])**2+(Z[w]-c[2])**2)-r; f[w]=smin(f[w],dd.astype(np.float32),.3)
fall((40,-6,-44),(1,0,0),1.0,.3,LAKE[1],3.4); fall((5,-.9,4.2),(1,0,.75),.7,.1,POOLS[0][3],1.0); fall((-36,-19.5,-48),(-1,0,-.3),1.4,.15,POOLS[1][3],1.7)
# climbing: rock bridges high across the caves, and shelves up the walls
def across(name,y,ang,r):
    c=np.array(R_[name][1],float); c[1]=y; d=np.array([np.cos(ang),0,np.sin(ang)]); a=march(c,d); b=march(c,-d); solid(a+d*.6,(a+b)/2+[0,.9,0],r*1.25,r,.35); solid((a+b)/2+[0,.9,0],b-d*.6,r,r*1.25,.35)
for a in [("hollow",-1.0,2.4,.62),("lake",-8.5,.55,.85),("lake",-5.0,2.0,.7),("grotto",-14.5,.4,.75),("crystal",-44,.7,.85),("crystal",-35.5,2.3,.8),("crystal",-28,1.2,.7),("deep",-69,.35,.9),("deep",-64.5,2.1,.75),("ice",-27.5,.9,.8),("ice",-32,2.3,.85),("forge",-51,.5,.85),("forge",-55.5,2.0,.85)]: across(*a)
for name,num,lo,hi in [("camp",5,-.6,3.2),("hollow",8,-5.6,0),("lake",11,-14,-4),("grotto",8,-22,-11),("crystal",14,-48,-26),("deep",11,-74,-62),("ice",8,-35,-24),("forge",9,-58,-46)]:
    for i in range(num):
        c=np.array(R_[name][1],float); c[1]=lo+(hi-lo)*(i+.5)/num; a=2.4*i+rng.uniform(-.3,.3); w_=march(c,(np.cos(a),0,np.sin(a)))
        if not clear(w_,0) and name!="camp": continue
        t=np.array([-np.sin(a),0,np.cos(a)]); solid(w_-t*1.1,w_+t*1.1,.62,.5,.2)
carve_falls()
f=gaussian_filter(f,.75)                      # no crumbs, no needle points, no cracks too thin to get out of
lab,_=label(f>=0); big_=np.bincount(lab.ravel())[1:].argmax()+1; loose_=(f>=0)&(lab!=big_); print("floating rock removed:",int(loose_.sum()),"cells")
from scipy.ndimage import binary_dilation
f[binary_dilation(loose_,iterations=1)&(lab!=big_)]=-.35; f=gaussian_filter(f,.35); f0=f
f[[0,-1]]=1;f[:,[0,-1]]=1;f[:,:,[0,-1]]=1
# --- surface nets ---
ins=f<0; C=[ins[i:N[0]-1+i,j:N[1]-1+j,k:N[2]-1+k] for i in(0,1) for j in(0,1) for k in(0,1)]
cnt=sum(c.astype(np.int8) for c in C); act=(cnt>0)&(cnt<8); ids=np.full(act.shape,-1); ids[act]=np.arange(act.sum()); cells=np.argwhere(act)
P=np.zeros((len(cells),3)); cn=np.zeros(len(cells)); cor=[(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]
for a in cor:
    for b in cor:
        if sum(b)-sum(a)==1 and all(y>=x for x,y in zip(a,b)):
            fa=f[tuple((cells+a).T)]; fb=f[tuple((cells+b).T)]; m=(fa<0)!=(fb<0); t=np.where(m,fa/np.where(m,fa-fb,1),0)
            P[m]+=(np.array(a)+t[:,None]*(np.array(b)-np.array(a)))[m]; cn[m]+=1
P=LO+(cells+P/cn[:,None]+rng.uniform(-.10,.10,P.shape))*V
T=[]
for d in range(3):
    s=[slice(None)]*3; e=[slice(None)]*3; s[d]=slice(0,-1); e[d]=slice(1,None)
    ch=np.argwhere(ins[tuple(s)]!=ins[tuple(e)]); u,v=[(1,2),(2,0),(0,1)][d]
    ch=ch[(ch[:,u]>0)&(ch[:,v]>0)&(ch[:,u]<N[u]-1)&(ch[:,v]<N[v]-1)]; eu=np.eye(3,dtype=int)[u]; ev=np.eye(3,dtype=int)[v]
    q=np.stack([ids[tuple(p.T)] for p in(ch-eu-ev,ch-ev,ch,ch-eu)],1); air=ins[tuple(ch.T)]; q[air]=q[air][:,::-1]
    def nn(a,b,c): m=np.cross(P[q[:,b]]-P[q[:,a]],P[q[:,c]]-P[q[:,a]]); return m/np.maximum(np.linalg.norm(m,axis=1),1e-9)[:,None]
    alt=(nn(1,2,3)*nn(1,3,0)).sum(1)>(nn(0,1,2)*nn(0,2,3)).sum(1)+1e-6
    T+=[q[~alt][:,[0,1,2]],q[~alt][:,[0,2,3]],q[alt][:,[1,2,3]],q[alt][:,[1,3,0]]]
T=np.concatenate(T); A=P[T]; n=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); ln=np.linalg.norm(n,axis=1); ok=ln>1e-6
T,A,n=T[ok],A[ok],n[ok]/ln[ok][:,None]
if np.mean(samp(f,A.mean(1)+n*.3)<0)<.5: n=-n; A=A[:,::-1]; T=T[:,::-1]
# drop rock nobody can ever see (sealed pockets)
lab,_=label(f<0); home=lab[tuple(np.round((np.zeros(3)-LO)/V).astype(int))]; cen=A.mean(1)
o=lab[tuple(np.clip(np.round((cen+n*.55-LO)/V).astype(int),0,N-1).T)]==home
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
gr=coo_matrix((np.ones(len(T)*2),(np.r_[T[:,0],T[:,1]],np.r_[T[:,1],T[:,2]])),shape=(len(P),len(P))); _,comp=connected_components(gr,False); ct=comp[T[:,0]]
share=np.bincount(ct,o,comp.max()+1)/np.maximum(np.bincount(ct,minlength=comp.max()+1),1); o=share[ct]>.3
T=T[o]; u_,T=np.unique(T,return_inverse=True); T=T.reshape(-1,3); P=P[u_]; print("before clean-up",len(T),"triangles")
want=int(os.environ.get("TRIS","150000")); P,T=fast_simplification.simplify(P.astype(np.float32),T.astype(np.int32),target_count=want,agg=4); P=P.astype(float)
key_=np.round(P/.02).astype(int); _,fi,inv=np.unique(key_,axis=0,return_index=True,return_inverse=True); P=P[fi]; T=inv.reshape(-1)[T]; T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])]
def facets():
    A=P[T]; n=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); ln=np.linalg.norm(n,axis=1); return A,n/np.maximum(ln,1e-9)[:,None],ln
A,n,ln=facets(); T=T[ln>2e-4]; A,n,ln=facets(); cen=A.mean(1)
bad=(samp(f,cen+n*.25)>0)&(samp(f,cen-n*.25)<0); T[bad]=T[bad][:,::-1]; A,n,ln=facets(); cen=A.mean(1)   # folded faces look the right way
print("triangles",len(A),"facing air",round(float(np.mean(samp(f,cen+n*.3)<0)),4),"mean size %.2f m2"%(ln.mean()/2))
vn=np.zeros_like(P); [np.add.at(vn,T[:,i],n) for i in range(3)]; vn/=np.maximum(np.linalg.norm(vn,axis=1),1e-9)[:,None]
# --- rock colours: four tones mixed by noise and layers, ground on flat parts ---
names=[r[0] for r in ROOMS]; w=np.stack([1/(samp(W[k],cen)+.4)**3 for k in names],1); w/=w.sum(1,keepdims=True); own=w.argmax(1)
tones=np.array([r[4] for r in ROOMS]); n1,n2=samp(big,cen),samp(mid,cen); n3=rng.normal(0,1,len(cen))
lay=np.sin(cen[:,1]*2.1+n1*1.3)+.5*np.sin(cen[:,1]*4.7+n2)
mixw=np.stack([np.clip(.55+.5*n2+.35*lay,.02,None),np.full(len(cen),.9),np.clip(.35-.55*n2+.3*n3,.02,None),np.clip(.55*n1-.35,.0,None)*1.6],1); mixw=mixw**1.6; mixw/=mixw.sum(1,keepdims=True)
rock=np.einsum("ir,rtc,it->ic",w,tones,mixw)
g1=w@np.array([r[5] for r in ROOMS]); g2=w@np.array([r[6] for r in ROOMS]); gm=np.clip(.5+.9*n2,0,1)[:,None]; ground=g1*gm+g2*(1-gm)
flat=np.clip((n[:,1]-.42)/.3,0,1); moss=np.clip(n2*.9+n1*.5-.55+(n[:,1]-.1)*.9,0,1)*(w@np.array([.15,.9,.6,1.,.1,.1,.7,.1,.75,.35,.1]))
k=np.maximum(flat,moss*.85)[:,None]; mossc=w@np.array([(.46,.52,.24),(.38,.54,.20),(.34,.56,.36),(.16,.54,.40),(.4,.4,.6),(.4,.36,.36),(.34,.58,.36),(.5,.5,.26),(.92,.97,1.),(.66,.30,.18),(.5,.4,.36)])
col=rock*(1-k)+(ground*(1-moss[:,None]*.7)+mossc*moss[:,None]*.7)*k; col*=1+rng.normal(0,.035,(len(col),1)); soft=k[:,0]
# --- props ---
taken=[]
far=lambda p,d: all(np.linalg.norm(p-q)>d for q in taken)
def slope(p,e=.6): g=np.array([samp(f,p+e*np.eye(3)[i])[0]-samp(f,p-e*np.eye(3)[i])[0] for i in range(3)]); return -g/max(np.linalg.norm(g),1e-6)
def sits(p,q,r):   # is there rock all around the foot of it?
    t=np.cross(q,[0,1,0] if abs(q[1])<.9 else [1,0,0]); t/=np.linalg.norm(t); b=np.cross(q,t); v=samp(f,np.array([p+r*(np.cos(a)*t+np.sin(a)*b) for a in np.arange(8)*np.pi/4])); return v.min()>-.20 and v.max()<.45
DROPS=[((-6,-37),-60,-4,4.2),((-7,-41),-34,-30,3.),((4,-58),-60,-44,3.8),((-44,-66),-45,-30,3.6)]   # (x, z), from y, to y, radius
def clear_of_trouble(p):
    for (x,z),lo,hi,r in DROPS:
        if lo<p[1]<hi and np.hypot(p[0]-x,p[2]-z)<r: return False
    for a,b,r,_ in TUNNELS:   # not in the mouth of a tunnel
        for e in (a,b):
            if np.linalg.norm(p-np.array(e,float))<r+.7: return False
    if np.hypot(p[0]-36,p[2]+44)<21 and LAKE[1]-6<p[1]<LAKE[1]+.45: return False
    return all(np.hypot(p[0]-c[0],p[2]-c[2])>max(r)+.6 or abs(p[1]-lv)>3 or p[1]>lv+1.2 for _,c,r,lv in POOLS)
def ledge(p,q):   # is there ground within reach to stand on, in front of it?
    for d in (.7,1.0,1.4):
        g=p+q*d; t=np.arange(0,2.3,.15); v=samp(f,g-t[:,None]*np.array([0,1,0])); i=np.flatnonzero(v>0)
        if samp(f,g)[0]<-.25 and len(i) and t[i[0]]>.35: return True
    return False
def pick(room,num,kind,gap,avoid=(),lift=.7,foot=0.,ore=False):
    o=names.index(room); fl=ROOMS[o][3]; h=cen[:,1]-(LAKE[1] if room=="lake" else fl); r=ROOMS[o][2]
    inr=(own==o)&((((cen-np.array(ROOMS[o][1]))/np.array(r))**2).sum(1)<1.5)
    m=inr&{"floor":(n[:,1]>.88)&(h>-1),"low":(n[:,1]>.88)&(h>-1)&(h<2.2),"wall":(np.abs(n[:,1])<.6)&(h<1.7)&(h>.3),"climb":(np.abs(n[:,1])<.6)&(h>2.5)&(h<22),"shelf":(n[:,1]>-.30)&(n[:,1]<.97)&(h>2.2)&(h<16),"high":(np.abs(n[:,1])<.6)&(h<4.6)&(h>2.0),"roof":n[:,1]<-.6,"under":(n[:,1]>-.2)&(h<-1.5)}[kind]
    out=[]
    for i in rng.permutation(np.flatnonzero(m)):
        p=cen[i]
        if any(np.linalg.norm(p-np.array(a[0]))<a[1] for a in avoid) or not far(p,gap) or samp(f,p+n[i]*lift)[0]>-.3: continue
        q=slope(p) if foot else n[i]
        if foot and (q@n[i]<.80 or not sits(p,q,foot)): continue
        if ore and (not clear_of_trouble(p) or (q[1]<-.30 and not CEILING_ORES) or not ledge(p,q)): continue
        taken.append(p); out.append((p,q))
        if len(out)==num: break
    if len(out)<num: print("only",len(out),"of",num,room,kind)
    return out
Rd=lambda v:[round(float(x),3) for x in v]
J=dict(ores=[],stones=[],lanterns=[],icicles=[],basalt=[],shrooms=[],crystals=[],plants=[],signs=[],falls=[],rooms={r[0]:dict(c=r[1],r=r[2],floor=r[3]) for r in ROOMS},water=[])
gear=[((0,-3,1),7.0),((-6.5,-3,-2),4.5),((6.5,-3,-2),4.5),((-7,-3,5),4.5),((8.6,-3,7),4),((0,-3,-9),3.5),((2,-3,7),4)]
for room,num in dict(camp=9,hollow=8,lake=9,grotto=5,crystal=8,deep=11,ice=7,forge=6,falls=2,loft=2,vault=2).items(): J["lanterns"]+=[dict(p=Rd(p),n=Rd(q)) for p,q in pick(room,num,"high",3.6 if num<3 else 5,foot=.2)]
SEC=("falls","loft","vault"); BIGSHARE=.58
def ores(room,kind,o,gap):
    for t,num in o.items():
        for p,q in pick(room,num,kind,gap,gear if room=="camp" else (),foot=.34,ore=kind!="under"): J["ores"].append(dict(t=t,p=Rd(p),n=Rd(q),b=int(room in SEC or rng.random()<BIGSHARE)))
O=dict(camp=dict(copper=4),hollow=dict(copper=12,iron=6),lake=dict(iron=5,frost=6,copper=4),grotto=dict(amber=11,iron=4,opal=3),crystal=dict(frost=6,opal=5,gold=4,ruby=3),deep=dict(gold=9,opal=4,star=7,ruby=3),ice=dict(frost=11,opal=4,iron=2),forge=dict(ruby=11,moon=7,gold=4),falls=dict(gold=2,opal=2),loft=dict(amber=2,gold=1),vault=dict(star=3,moon=2))
for room,o in O.items(): ores(room,"wall",o,1.3 if room in SEC else 1.9)
# ledges further up, for climbers
for room,o in (("crystal",dict(frost=4,opal=4,gold=3,ruby=2)),("deep",dict(star=2,gold=3)),("grotto",dict(amber=4)),("lake",dict(frost=2,gold=2)),("ice",dict(frost=3,opal=2)),("forge",dict(moon=2,ruby=2))): ores(room,"shelf",o,2)
if UNDERWATER_ORES: ores("lake","under",dict(frost=2,gold=2),2)
if CEILING_ORES: [ores(room,"roof",o,2) for room,o in (("crystal",dict(frost=3,opal=3)),("deep",dict(star=2)))]
for room,num in dict(camp=5,hollow=16,lake=6,grotto=8,crystal=5,deep=6,ice=5,forge=4,falls=3,loft=4,vault=2).items():
    for p,q in pick(room,num,"floor",1.1,gear if room=="camp" else ()): J["stones"].append(dict(t="geode" if rng.random()<(.8 if room in SEC else .15) else("smooth" if rng.random()<.45 else "pebble"),p=Rd(p)))
for p,q in pick("grotto",9,"floor",3.0,[((-40,-25,-49),6)]): J["shrooms"].append(dict(p=Rd(p),s=round(float(rng.uniform(2.6,5.2)),2),k=int(rng.integers(3))))
for room,num,a,b in(("grotto",34,.35,1.3),("hollow",7,.3,.6),("falls",4,.3,.7),("lake",5,.3,.7)):
    for p,q in pick(room,num,"floor",.7): J["shrooms"].append(dict(p=Rd(p),s=round(float(rng.uniform(a,b)),2),k=int(rng.integers(3))))
for kind,num,a,b in(("roof",26,.7,1.9),): J["icicles"]+=[dict(p=Rd(p),s=round(float(rng.uniform(a,b)),2)) for p,q in pick("ice",num,kind,1.3)]
for room,num,a,b in(("forge",15,.8,2.1),("deep",5,.7,1.3)): J["basalt"]+=[dict(p=Rd(p),s=round(float(rng.uniform(a,b)),2)) for p,q in pick(room,num,"low",2.4)]
for room,kind,num,a,b,c in(("ice","floor",9,.8,2.0,"frost"),("ice","climb",7,.6,1.3,"frost"),("crystal","roof",16,.9,2.2,None),("crystal","floor",12,.9,2.6,None),("crystal","climb",14,.7,1.7,None),("deep","roof",12,.6,1.5,"star"),("lake","roof",7,.7,1.4,"frost"),("vault","roof",3,.4,.8,"star"),("falls","roof",3,.4,.8,"frost")):
    for p,q in pick(room,num,kind,1.8,keep[:0]): J["crystals"].append(dict(p=Rd(p),n=Rd(q),s=round(float(rng.uniform(a,b)),2),c=c or str(rng.choice(["frost","opal","star","violet"]))))
for room,num,kinds in(("hollow",64,(0,0,1,1,2,3)),("lake",52,(0,0,1,2,3)),("grotto",84,(0,1,1,2,2,3)),("camp",20,(0,1,3,3)),("falls",14,(0,1,2)),("crystal",16,(3,)),("deep",22,(3,)),("ice",14,(3,)),("forge",20,(3,)),("loft",5,(0,2)),("vault",4,(3,))):
    for p,q in pick(room,num,"floor",.42,gear if room=="camp" else (),.4): J["plants"].append(dict(p=Rd(p),n=Rd(q),s=round(float(rng.uniform(.6,1.4)),2),k=int(rng.choice(kinds)),r=room))
# ropes and vines to climb: from the roof down to just above the ground
J["ropes"]=[]
for name,num in dict(camp=1,hollow=5,lake=7,grotto=5,crystal=8,deep=7,ice=5,forge=4).items():
    done=0
    for _ in range(300):
        if done==num: break
        p=spot(name,.8); t=march(p,(0,1,0)); g=march(p,(0,-1,0)); g[1]=max(g[1],LAKE[1]) if name=="lake" else g[1]; h=t[1]-g[1]
        if h<5.5 or t[1]>12 or not far(g,2.5) or (name=="camp" and np.hypot(p[0],p[2])<5): continue
        if name=="lake" and h>15: continue
        taken.append(g); J["ropes"].append(dict(t=Rd(t+[0,.3,0]),h=round(float(h-rng.uniform(.5,1.3)),2),v=int(name in("grotto","hollow","lake")))); done+=1
J["ropes"].append(dict(t=Rd(march((-11.5,4,6.4),(0,1,0))+[0,.3,0]),h=round(float(march((-11.5,4,6.4),(0,1,0))[1]-march((-11.5,4,6.4),(0,-1,0))[1]-.6),2),v=0))
# waterfalls: found where the wall really is
for q in FALLS:
    top=np.array(q["p"],float); d=-np.array(q["d"],float); t=np.arange(0,4,.1); v=samp(f,top+t[:,None]*d); i=np.flatnonzero(v>.05); q["k"]=round(float(t[i[0]]+.5 if len(i) else 1.5),2)
J["falls"]=FALLS
# --- water surfaces: grid with real depth and distance to shore ---
wb=[]
for nm,lv,c,r in [(LAKE[0],LAKE[1],R_["lake"][1],21)]+[(a,d,b,max(c)+1.2) for a,b,c,d in POOLS]:
    st=.8 if r>10 else .4; gx=np.arange(c[0]-r,c[0]+r,st); gz=np.arange(c[2]-r,c[2]+r,st); G=np.stack(np.meshgrid(gx,gz,indexing="ij"),-1); Q=np.concatenate([G[...,:1],np.full(G.shape[:2]+(1,),lv),G[...,1:]],-1).reshape(-1,3)
    s=samp(f,Q).reshape(G.shape[:2]); dep=np.zeros(s.shape); al=s<0
    for t in np.arange(.2,7,.2): al&=(samp(f,Q-[0,t,0]).reshape(s.shape)<0); dep[al]=t
    q=[]
    for i in range(len(gx)-1):
        for j in range(len(gz)-1):
            if min(s[i,j],s[i+1,j],s[i,j+1],s[i+1,j+1])<.1:
                for a,b in((0,0),(1,0),(1,1),(0,0),(1,1),(0,1)): q+=[gx[i+a],lv,gz[j+b],dep[i+a,j+b],max(0,-s[i+a,j+b])]
    wb.append(np.array(q,"<f4").tobytes()); J["water"].append(dict(name=nm,lava=int(nm=="lava"),y=lv,c=Rd(c),r=float(r),n=len(q)//5,x0=round(float(gx[0]),3),z0=round(float(gz[0]),3),st=st,nx=len(gx),nz=len(gz),d=[round(float(v),1) for v in dep.ravel()]))
# --- baked light with real shadows ---
roof=lambda x,y,z: march((x,y,z),(0,1,0)); SUNC=roof(0,0,2.5); BLUE=roof(38,-2,-42); J["suns"]=[dict(p=Rd(SUNC),c="gold"),dict(p=Rd(BLUE),c="frost")]
L=[(BLUE-[0,2.2,0],(.80,.95,1.),34,5.0),(SUNC-[0,3.2,0],(1.,.92,.76),21,3.1)]
for l in J["lanterns"]: L.append((np.array(l["p"])+np.array(l["n"])*.5,(1.,.70,.38),12.5,2.4))
L.append(((3.2,-2.2,5.4),(1.,.62,.28),11,2.4))    # campfire
for s in J["shrooms"]: L.append((np.array(s["p"])+[0,s["s"]*.8,0],[(.25,1.,.85),(.35,.75,1.),(.75,.5,1.)][s["k"]],2.6+2.2*s["s"],.55+.18*s["s"]))
GEM=dict(gold=(1,.8,.3),amber=(1,.65,.15),frost=(.45,.8,1),opal=(.5,1,.6),ruby=(1,.35,.3),star=(.66,.4,1),moon=(.95,.9,1),violet=(.72,.5,1.)); CRY=dict(GEM,star=(1,.5,.88))
for c in J["crystals"]: L.append((np.array(c["p"])+np.array(c["n"])*(.5+.5*c["s"]),CRY[c["c"]],4+3.2*c["s"],.8+.35*c["s"]))
for o in J["ores"]:
    if o["t"] in GEM: L.append((np.array(o["p"])+np.array(o["n"])*.6,GEM[o["t"]],2.4,.22))
for x,z in((26,-40),(36,-36),(45,-46),(33,-52),(38,-45)): L.append(((x,-15,z),(.25,.85,.95),12,.9))
L+=[((-40,-24.3,-49),(.2,.9,1.),9,.9),((10,-76.4,-26),(.3,1.,.7),10,1.0),((8.6,-2.6,7),(.4,.85,1.),5,.5)]
L+=[((52,-27,-84),(.62,.84,1.),17,1.7),((60,-33,-80),(.55,.80,1.),12,1.1),((44,-33,-88),(.60,.85,1.),12,1.1)]
L+=[((-47,-60.2,-67),(1.,.42,.12),17,3.2),((-50,-60.4,-64),(1.,.46,.14),10,1.5),((-44,-60.4,-70),(1.,.46,.14),10,1.5),((-36,-60.3,-59.5),(1.,.42,.12),12,2.2)]
from scipy.spatial import cKDTree
def light(P_,N_=None,off=.35):   # N_ None: light from everywhere, for plants and other props
    lit=np.zeros_like(P_); tree=cKDTree(P_)
    for p,c,r,s in L:
        p=np.array(p,float); i=np.array(tree.query_ball_point(p,r))
        if not len(i): continue
        d=p-P_[i]; di=np.linalg.norm(d,axis=1)[:,None]; lam=np.clip((N_[i]*d/np.maximum(di,.05)).sum(1)*.75+.25,0,1) if N_ is not None else np.full(len(i),.62); st=P_[i]+(FN[i]*off if N_ is not None else 0); vis=np.zeros(len(i))
        for t in np.linspace(0,.94,14): vis=np.maximum(vis,samp(f,st+(p-st)*t))
        lit[i]+=(lam*np.clip(1-vis/.35,0.05,1)*(1-di[:,0]/r)**2*s)[:,None]*np.array(c)
    return lit
squash=lambda lit: (lambda mx: lit*1.75*(1-np.exp(-mx/1.75))/mx)(np.maximum(lit.max(1,keepdims=True),1e-6))
AMB=np.array([(.52,.44,.40),(.48,.48,.40),(.40,.54,.60),(.34,.52,.56),(.52,.47,.68),(.68,.52,.62),(.42,.56,.58),(.54,.46,.40),(.55,.66,.86),(.74,.46,.42),(.58,.48,.50)])
Q=(A*.6+cen[:,None]*.4).reshape(-1,3); FN=n.repeat(3,0); QN=n.repeat(3,0)*.72+vn[T].reshape(-1,3)*.38; QN/=np.linalg.norm(QN,axis=1)[:,None]
lit=light(Q,QN); ao=np.ones(len(Q))
for t,k_ in((.45,.35),(1.1,.4),(2.4,.35)): ao*=1-k_*np.clip(1+samp(f,Q+FN*t)/(t*.8),0,1)
lit=((lit+(w@AMB).repeat(3,0))*ao[:,None]).reshape(-1,3,3).mean(1); lit=squash(lit)
# neighbours share some of their light, so tones form calm patches instead of a flicker
E2=np.sort(np.concatenate([T[:,[1,2]],T[:,[2,0]],T[:,[0,1]]]),1); fa_=np.tile(np.arange(len(T)),3); o_=np.lexsort((E2[:,1],E2[:,0])); same_=(E2[o_][1:]==E2[o_][:-1]).all(1); pa,pb=fa_[o_][:-1][same_],fa_[o_][1:][same_]
for _ in range(2):
    acc=lit.copy(); cnt_=np.ones(len(T)); np.add.at(acc,pa,lit[pb]); np.add.at(acc,pb,lit[pa]); np.add.at(cnt_,pa,1); np.add.at(cnt_,pb,1); lit=.45*lit+.55*acc/cnt_[:,None]
# one tone per facet: seven steps, shadows lean blue
v_=lit.max(1); LV=np.array([.17,.27,.40,.56,.76,1.0,1.30]); q=LV[np.abs(np.log(np.maximum(v_,.02))[:,None]-np.log(LV)).argmin(1)]; tone=(.8*q+.2*v_)*1.04; tint=lit/np.maximum(v_,1e-6)[:,None]
sh=np.clip((v_-.25)/.5,0,1)[:,None]; sh=sh*sh*(3-2*sh); shade=np.array([.76,.78,1.10])*(1-sh)+sh; col=np.clip(col,0,1); emi=col*tint*tone[:,None]*shade
for k in("shrooms","crystals","plants","icicles","basalt"):
    if J[k]:
        p=np.array([q["p"] for q in J[k]],float)+[0,.35 if k!="icicles" else -.6,0]; wz=np.stack([1/(samp(W[r],p)+.4)**3 for r in names],1); wz/=wz.sum(1,keepdims=True); l=squash(light(p)+wz@AMB)
        for q,c in zip(J[k],l): q["l"]=[round(float(x),2) for x in c]
C3=lambda a: a.repeat(3,0); Q=A.reshape(-1,3)
key=np.floor((cen-LO)/16).astype(int); ks=key[:,0]*10000+key[:,1]*100+key[:,2]; heads=[]; blob=[]
for kk in np.unique(ks):
    g_=ks==kk; in_=np.bincount(own[g_],minlength=len(names)); in_=[names[i] for i in np.flatnonzero(in_>max(6,.02*in_.sum()))]; m=np.repeat(g_,3); lo_=LO+key[g_][0]*16; heads.append([int(m.sum())]+[round(float(x),1) for x in lo_]+[in_]); blob.append(np.concatenate([Q[m],C3(n)[m],np.sqrt(C3(col)[m]),C3(soft)[m][:,None],C3(emi)[m]],1).astype("<f4").tobytes())
os.makedirs(OUT,exist_ok=True); open(f"{OUT}/.gdignore","w").close()
open(f"{OUT}/cave.bin","wb").write(b"".join(blob)); json.dump(heads,open(f"{OUT}/cave_chunks.json","w")); open(f"{OUT}/water.bin","wb").write(b"".join(wb)); json.dump(J,open(f"{ROOT}/cave/props.json","w"))
if len(sys.argv)>1: np.savez_compressed(sys.argv[1],f=f.astype(np.float16),lo=LO,v=V)
print("chunks",len(heads),{k:len(v) for k,v in J.items()})
lab,_=label(f<-.32); g=lambda c: lab[tuple(np.round((np.array(c)-LO)/V).astype(int))]
print("connected:",{r[0]:any(g(np.array(r[1])+[0,o,0])==g((0,0,0)) for o in(0,2,-2,4)) for r in ROOMS})
# --- brush texture for everything: R = soft brush patches, G = smaller strokes, B = grain ---
S=256; r2=np.random.default_rng(5)
gn=lambda s: (lambda z:(z-np.percentile(z,1))/(np.percentile(z,99)-np.percentile(z,1)))(gaussian_filter(r2.standard_normal((S,S)),s,mode="wrap"))
post=lambda z,k: (np.floor(np.clip(z,0,.999)*k)+np.clip((np.clip(z,0,.999)*k%1-.42)/.16,0,1))/k
RR=post(.75*gn((16,24))+.25*gn((5,9)),5); GG=post(gn((3.2,9)),4); BB=gn((.8,2.2))
np.stack([RR,GG,BB],-1).clip(0,1).__mul__(255).astype(np.uint8).tofile(f"{OUT}/paint.rgb")
