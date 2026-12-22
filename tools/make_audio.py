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
S=16; T=t(S); x=sum(a*np.sin(2*np.pi*round(f*S)/S*T+p)*(1+.4*np.sin(2*np.pi*k/S*T+p)) for f,a,p,k in((55,.5,0,1),(82.4,.35,1,2),(110,.2,2,3),(164.8,.1,4,2)))
for k in range(9):
    i=int(R.uniform(.5,S-1)*SR); q=ping(.35,[(R.uniform(900,1700),.22)],18)
    for e,g in((0,1),(.19,.4),(.37,.17)): j=i+int(e*SR); m=max(0,min(len(q),len(x)-j)); x[j:j+m]+=q[:m]*g
save("cave",x,.5)
