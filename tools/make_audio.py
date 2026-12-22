"""Synthesises every sound effect. Usage: python make_audio.py ../audio"""
import numpy as np, wave, sys
SR=32000; O=sys.argv[1]; R=np.random.default_rng(3)
t=lambda s: np.arange(int(SR*s))/SR
def lp(x,a):
    y=np.empty_like(x); s=0.
    for i,v in enumerate(x): s+=a*(v-s); y[i]=s
    return y
def save(n,x,g=.8):
    x=x/np.abs(x).max()*g; k=int(SR*.004); x[-k:]*=np.linspace(1,0,k)
    w=wave.open(f"{O}/{n}.wav","wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype("<i2").tobytes()); w.close()
nz=lambda s: R.standard_normal(int(SR*s))
def ping(s,fs,d): T=t(s); return sum(a*np.sin(2*np.pi*f*T)*np.exp(-T*d*(1+i*.4)) for i,(f,a) in enumerate(fs))
T=t(.12); save("tap",lp(nz(.12),.10)*np.exp(-T*50)*3+np.sin(2*np.pi*95*T)*np.exp(-T*38),.55)
T=t(.13); save("grab",lp(nz(.13),.25)*np.exp(-T*42)+.5*np.sin(2*np.pi*(150-300*T)*T)*np.exp(-T*30),.5)
T=t(.28); save("chip",ping(.28,[(1240,.7),(1985,.5),(3170,.3)],20)+lp(nz(.28),.5)*np.exp(-T*48)*.9)
T=t(.2); save("tink",ping(.2,[(2100,.5),(3390,.3)],30)+lp(nz(.2),.3)*np.exp(-T*60)*.6,.45)
T=t(.6); b=lp(nz(.6),.3)*np.exp(-T*9)
for d,f in((0,880),(.05,1175),(.1,1568),(.16,2093)): i=int(d*SR); q=ping(.6-d,[(f,.35)],9); b[i:i+len(q)]+=q
save("break",b)
T=t(.16); save("pocket",np.sin(2*np.pi*(320*T+1500*T*T))*np.exp(-T*18),.5)
def seq(ns,g,s,d):
    x=np.zeros(int(SR*(g*len(ns)+s)))
    for i,f in enumerate(ns): q=ping(s,[(f,.6),(f*2,.2),(f*3.01,.1)],d); k=int(i*g*SR); x[k:k+len(q)]+=q
    return x
save("coin",seq([1319,1760,2217],.06,.4,10),.6); save("buy",seq([523,659,784,1047],.09,.6,6),.6); save("no",seq([233,196],.1,.2,14),.5)
T=t(.06); save("click",lp(nz(.06),.4)*np.exp(-T*90)+np.sin(2*np.pi*600*T)*np.exp(-T*80),.45)
T=t(.7); save("whoosh",lp(nz(.7),.12)*np.sin(np.pi*T/.7)**2,.5)

# ore materials
T=t(.3); save("chip_metal",ping(.3,[(520,.7),(1310,.5),(2230,.35),(3700,.2)],13)+lp(nz(.3),.5)*np.exp(-T*55)*.8)
T=t(.4); save("chip_crystal",ping(.4,[(1870,.6),(2810,.45),(4210,.3)],9)+lp(nz(.4),.6)*np.exp(-T*70)*.5,.7)
T=t(.25); save("chip_soft",ping(.25,[(410,.6),(690,.4)],24)+lp(nz(.25),.28)*np.exp(-T*36)*1.3)
# selling, pouch, water, people
T=t(.5); save("sell",ping(.5,[(988,.5),(1976,.25),(2964,.12)],7)+np.concatenate([np.zeros(int(.05*SR)),ping(.45,[(1480,.4),(2960,.15)],8)]),.6)
def grains(s,k,lo,hi,d):
    x=np.zeros(int(s*SR))
    for _ in range(k): i=int(R.uniform(0,s-.06)*SR); q=ping(.06,[(R.uniform(lo,hi),R.uniform(.2,.8))],d); x[i:i+len(q)]+=q
    return x
save("rattle",grains(.16,5,700,1900,60)+lp(nz(.16),.2)*np.exp(-t(.16)*30)*.3,.45)
T=t(.35); save("leather",lp(nz(.35),.10)*np.sin(np.pi*T/.35)*(1+.6*np.sin(2*np.pi*23*T)),.5)
T=t(.8); save("splash",(lp(nz(.8),.35)*np.exp(-T*7)+.6*lp(nz(.8),.08)*np.exp(-T*4)*3)*np.minimum(1,T*60),.7)
T=t(.5); save("paddle",lp(nz(.5),.12)*np.sin(np.pi*T/.5)**1.5,.4)
T=t(.22); save("clap",lp(nz(.22),.6)*np.exp(-T*45)+.4*np.sin(2*np.pi*230*T)*np.exp(-T*40),.8)
def squeak(fs):
    out=[]
    for f0,f1,s in fs: T=t(s); f=np.linspace(f0,f1,len(T)); p=2*np.pi*np.cumsum(f*(1+.02*np.sin(2*np.pi*22*T)))/SR; out.append((np.sin(p)+.35*np.sin(2*p)+.15*np.sin(3*p))*np.sin(np.pi*T/s)**.6)
    return np.concatenate(out)
save("mole_hi",squeak([(520,760,.10),(690,610,.13)]),.4); save("mole_happy",squeak([(560,820,.08),(720,980,.08),(900,1180,.12)]),.4)
# loops
def loop(x,fade=.6):   # crossfade the ends so it repeats cleanly
    k=int(fade*SR); r=np.linspace(0,1,k); y=x[:-k].copy(); y[:k]=y[:k]*np.sqrt(r)+x[-k:]*np.sqrt(1-r); return y
def wsave(n,x,g): x=x/np.abs(x).max()*g; w=wave.open(f"{O}/{n}.wav","wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype("<i2").tobytes()); w.close()
S=6; T=t(S); wsave("loop_fall",loop(lp(nz(S),.35)*.5+lp(nz(S),.07)*2.2*(1+.2*np.sin(2*np.pi*.7*T))),.6)
S=7; T=t(S); x=lp(nz(S),.05)*(1.2+.5*np.sin(2*np.pi*3*T))
for _ in range(70): i=int(R.uniform(0,S-.1)*SR); k=int(R.uniform(.004,.03)*SR); x[i:i+k]+=lp(R.standard_normal(k),.7)*R.uniform(.5,2)*np.exp(-np.arange(k)/k*5)
wsave("loop_fire",loop(x),.55)
def pad(S,ns,drips=0,bells=(),wind=.0,lap=0.):
    T=t(S); x=sum(a*np.sin(2*np.pi*round(f*S)/S*T+p)*(1+.45*np.sin(2*np.pi*k/S*T+p)) for f,a,p,k in ns)
    if wind: x=x+lp(lp(nz(S),.03),.03)*wind*30
    if lap: x=x+lp(nz(S),.06)*lap*8*np.clip(np.sin(2*np.pi*round(.33*S)/S*T),0,1)**2
    for _ in range(drips):
        i=int(R.uniform(.5,S-1.4)*SR); q=ping(.3,[(R.uniform(850,1750),.2)],20)
        for e,g in((0,1),(.17,.45),(.34,.22),(.52,.1)): j=i+int(e*SR); m=max(0,min(len(q),len(x)-j)); x[j:j+m]+=q[:m]*g
    for f in bells:
        i=int(R.uniform(.3,S-2.6)*SR); q=ping(2.2,[(f,.13),(f*2.01,.05)],2.2)*np.minimum(1,t(2.2)*25); x[i:i+len(q)]+=q
    return x
P=np.pi
wsave("amb_camp",pad(16,[(110,.3,0,1),(164.8,.22,1,2),(220,.13,2,3),(277.2,.08,4,2)],5,(),.25),.4)
wsave("amb_lake",pad(18,[(98,.3,0,1),(146.8,.22,1,3),(196,.12,2,2)],16,(784,988),.15,.22),.42)
wsave("amb_shroom",pad(18,[(130.8,.25,0,2),(196,.2,1,1),(293.7,.1,2,3)],6,(1047,1319,1568,1175,784,1760),.1),.4)
wsave("amb_crystal",pad(18,[(146.8,.22,0,1),(220,.18,1,2),(329.6,.10,2,3)],4,(1760,2217,2637,1976,2960,1480,2349),.08),.36)
wsave("amb_deep",pad(18,[(73.4,.4,0,1),(110,.3,1,2),(164.8,.12,2,3)],7,(587,440),.3),.42)
