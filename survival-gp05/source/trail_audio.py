"""Offline score and foley for GP03. Run from project root with a path to FFmpeg."""
import sys, wave, subprocess
from pathlib import Path
import numpy as np
from scipy import signal
rng = np.random.default_rng(7581)
out = Path("sound")
out.mkdir(exist_ok=True)
S = 24000
def clock(sec):
    return np.arange(int(sec*S)) / S
def layer(t, low, high):
    x = rng.standard_normal(len(t))
    x = signal.sosfilt(signal.butter(2,[low,high],btype="bandpass",fs=S,output="sos"),x)
    return x / max(.0001,x.std())
def save(path, x):
    with wave.open(str(path),"w") as f:
        f.setparams((1 if x.ndim==1 else x.shape[1],2,S,0,"NONE",""))
        f.writeframes(np.round(x.clip(-1,1)*32765).astype("<i2").tobytes())
def env(t,a,d):
    return (1-np.exp(-t/a))*np.exp(-t/d)
def unit(x):
    return x/max(abs(x).max(),.001)
def foley():
    for surface in ["path","leaf","stone","slush","tap","tip","breath"]:
        for i in range(4):
            t = clock(.35)
            if surface=="breath":
                t=clock(1.02)
                x=(layer(t,380,710)+.31*layer(t,1050,1800)+.1*layer(t,2500,3800))*np.sin(np.pi*t/t[-1])**2*(1-.37*t)
                x*=1+.05*np.cos(23*t)+.03*np.sin(57*t)
            else:
                tap=surface in ("tap","tip")
                hard=surface in ("stone","tip")
                grass=surface=="leaf"
                wet=surface=="slush"
                body=layer(t,105 if tap else 52,415 if tap else 168)
                x=body*env(t,.004,.026 if tap else .046)
                x+=layer(t,210,620)*env(t,.002,.038)*(.48 if hard else .29)
                q=np.maximum(0,t-rng.uniform(.045,.077))
                if not tap:
                    x+=layer(t,96,320)*env(q,.008,.048)*.52
                for j in range(2 if tap else (24 if grass else 13)):
                    start=rng.uniform(0,.037 if tap else .16)
                    q=np.maximum(0,t-start)
                    base=rng.uniform(670,2400)
                    amp=.14 if grass or wet else .22
                    x+=layer(t,base*.53,base*1.6)*env(q,.001,rng.uniform(.004,.026))*amp
                    if hard:
                        x+=np.sin(2*np.pi*q*rng.uniform(900,2950))*env(q,.0006,.009)*rng.uniform(.07,.23)
                    if wet:
                        x+=np.sin(2*np.pi*(q*base*.24+6400*q*q))*env(q,.001,.013)*.12
                if grass or wet:
                    x+=layer(t,500,3600)*env(t,.047,.084)*.47
                if tap:
                    x+=layer(t,710,2100)*env(t,.0004,.008)*.78
                    x+=np.sin(t*np.pi*rng.uniform(1320,1560))*env(t,.001,.014)*.36
                x[-320:]*=np.linspace(1,0,320)
            save(out/f"{surface}{i}.wav",unit(x)*.80)
if "canon" not in sys.argv:foley()
S=32000

def render(name,tempo,bars,meter,style,chords,melodies,sequence):
    beat=60/tempo
    track=np.zeros((round(S*(beat*bars*meter+6)),2))
    def note(pos,key,dur,level,voice="felt",pan=0):
        if key is None:return
        start=max(0,int(S*(.23+pos*beat+.017*np.sin(.77*pos)+rng.normal(0,.007))))
        f=440*2**((key-69)/12)
        d=dur*beat
        t=clock(d+(2.7 if voice!="strings" else 1.3))
        p=t*2*np.pi*f
        if voice=="strings":
            y=0.
            for off in [-.004,0,.0036]:
                z=p*(1+off)+.18*np.sin(31*t+off*700)
                y=y+np.sin(z)+.25*np.sin(2*z+.2)+.115*np.sin(3*z)
            y*=.31*(1-np.exp(-t/.46))*np.exp(-np.maximum(t-d,0)*4.5)
        else:
            guitar=voice=="nylon"
            decay=(1.4 if guitar else 2.35)*(220/f)**.33
            attack=.003 if guitar else .009
            partials=[1,.53,.23,.096,.16,.058,.026] if guitar else [1,.43,.16,.095,.074,.031,.012]
            y=np.zeros_like(t)
            for k,a in enumerate(partials,1):
                z=p*k*(1+.000051*k*k)
                y+=a*np.exp(-t*(1+.38*k)/decay)*(.66*np.sin(z)+.34*np.sin(z*1.0016))
            y+=layer(t,350,2400)*np.exp(-t*37)*(.024 if guitar else .011)
            y*=(1-np.exp(-t/attack))*np.exp(-np.maximum(0,t-d)*3.9)
        y*=level*rng.uniform(.91,1.08)
        y[-500:]*=np.linspace(1,0,500)
        stop=min(len(track),start+len(t))
        track[start:stop]+=y[:stop-start,None]*np.array([1.-pan,1.+pan])
    for bar in range(bars):
        if style=="canon":
            # D major ground bass, three voices entering one ground apart.
            m=bar*2
            last=bar==bars-1
            bass,*voicing=chords[bar%8]
            note(m,bass,2 if not last else 4,.42,"felt",-.20)
            note(m+.02,voicing[0],1.83,.19,"nylon",-.29)
            note(m+.53,voicing[1],1.38,.16,"nylon",-.09)
            note(m+1,voicing[2],1.33,.21,"nylon",.05)
            if last:
                for i,n in enumerate([62,66,69,74]):note(m+.033*i,n,4,.24,"felt",.05*i)
                continue
            for voice in range(3):
                theme=bar//8-1-voice
                if theme<0 or theme>=len(melodies):continue
                line=melodies[theme][bar%8]
                for idx,n in enumerate(line):
                    onset=m+idx*2/len(line)+voice*.026
                    a=[.41,.265,.175][voice]*(.8 if idx else 1)
                    note(onset,n-(12 if voice==2 else 0),2.1/len(line),a,["felt","nylon","strings"][voice],[.27,-.22,.11][voice])
            continue
        j=bar%8
        verse=sequence[bar//8]
        part=melodies[verse][j]
        bass,*ch=chords[verse%len(chords)][j]
        m=bar*meter
        end=bar==bars-1
        dynamic=.71+.23*np.sin(np.pi*(bar+.5)/bars)+.06*np.sin(bar*.64)
        if end:dynamic*=.82
        note(m,bass,2.7,.48*dynamic,style,-.21)
        if bar>=7 and not end and (bar//8)%3!=0:
            for key in [bass+12,ch[1]]:
                note(m,key,meter-.24,.115*dynamic,"strings",.15)
        if meter==3:
            for q in [1,2] if not end else [.05]:
                for i,key in enumerate(ch):
                    note(m+q+i*.028,key,1.1 if not end else 3,.18*dynamic,style,-.14+i*.09)
        else:
            figure=[0,1,2,1,3,2,1] if verse!=2 else [2,1,0,2,1,3,2]
            for i,k in enumerate(figure[:3] if end else figure):
                if bar%4==3 and i>4:break
                note(m+.5+i*.5,ch[k],1.64,(.24 if i%2 else .19)*dynamic,style,-.22+.12*k)
        for i,(offset,key,length) in enumerate(part):
            note(m+offset,key,length,dynamic*(.51 if i==0 else .415),"felt",.21)
            if verse==2 and i==0:note(m+offset+.033,key-12,length,.14,"felt",.05)
    for side in range(2):
        t=clock(2.9)
        impulse=rng.normal(size=len(t))*np.exp(-3.12*t)*(1-np.exp(-t*15))
        impulse=signal.sosfilt(signal.butter(2,5200,fs=S,output="sos"),impulse)
        impulse*=.41/np.linalg.norm(impulse)
        for delay,a in [(.036,.10),(.071,.074),(.16,.064),(.28,.061)]:impulse[int((delay+.008*side)*S)]+=a
        track[:,side]+=signal.oaconvolve(track[:,side],impulse)[:len(track)]
    track[-S*4:]*=np.linspace(1,0,S*4)[:,None]
    temp=Path("../.work")/(name+".wav")
    save(temp,np.tanh(track*(.118/track.std()))*.89)
    subprocess.run([sys.argv[1],"-loglevel","error","-y","-i",temp,"-c:a","libvorbis","-q:a","2",out/(name+".ogg")],check=True)
    temp.unlink()
    print(name,len(track)/S,flush=True)

# Chord voicings, then three eight-bar melodic sections.
D=[38,50,57,66,69]; A=[45,52,57,61,64]; B=[35,54,59,62,66]
G=[43,50,55,59,62]; E=[40,52,55,59,64]; F=[42,49,57,61,66]
def tune(lines):
    return [[(float(t),int(k),float(d)) for t,k,d in zip(*[iter(bar.split())]*3)] for bar in lines.split("|")]
a=tune("0 69 1.5 1.5 66 1 3 64 .7|0 62 2 2.5 64 .5 3 66 .9|0 69 1 1 71 1 2 74 1.7|.5 73 1 2 69 1.6|0 67 1.5 1.5 66 .5 2 64 1|.5 62 1 2 66 1.7|0 64 1 1 62 1 2 61 1.6|0 62 3.4")
b=tune("0 66 2 2 69 .5 2.5 71 1|0 74 1 1 73 1 2 71 1.5|0 69 2.4 3 66 .7|0 64 3|0 67 1 1 71 1.6 3 69 .8|0 66 1 1 69 2|0 71 1 1 69 .5 1.5 67 .5 2 64 1.7|0 61 2.5 3 64 .75")
c=tune("0 74 1 1.5 78 1.5 3 76 .8|0 73 1 1 71 1 2 69 1.8|0 71 2 2 74 1.5|0 69 2.5 3 66 .75|0 67 1.5 1.5 69 .5 2 71 1.8|0 74 1 1 71 .8 2 69 1.6|0 67 .8 1 66 .8 2 64 1.7|0 62 3")
if "canon" not in sys.argv:render("switchbacks",81,40,4,"nylon",[[D,B,G,A,E,D,A,D],[B,G,D,A,E,F,G,A]],[a,b,c],[0,1,2,1,0])
C=[36,48,55,60,64]; Am=[33,48,52,57,60]; Dm=[38,50,53,57,62]
G7=[43,50,53,59,62]; Fa=[41,48,53,57,60]; Em=[40,47,52,55,59]
a=tune("0 76 1.5 1.5 74 .5 2 72 .8|0 71 1 1 67 1.8|0 69 1 1 72 .5 1.5 76 .5 2 81 1|0 79 2.6|0 77 1 1 76 1 2 74 1|0 72 1.5 1.5 67 .5 2 64 1|0 65 .8 1 69 .8 2 71 .8|0 72 2.8")
b=tune("0 69 1 1 72 1 2 76 .9|0 79 1.5 1.5 76 .5 2 74 .9|0 77 1 1 74 .9 2 69 .9|0 71 2 2 67 .9|0 72 1 1 76 .5 1.5 79 .5 2 83 .8|0 81 1 1 76 1 2 72 .8|0 74 1.5 1.5 72 .5 2 69 .8|0 71 2.5")
c=tune("0 79 1 1 76 .9 2 72 .9|0 74 1 1 71 1 2 67 .9|0 69 1.5 1.5 71 .5 2 72 .9|0 76 2.5|0 77 .9 1 81 1 2 84 .9|0 83 .5 .5 81 .5 1 79 1 2 76 .9|0 74 1 1 71 .9 2 67 .9|0 72 2.8")
if "canon" not in sys.argv:render("valley_waltz",91,48,3,"felt",[[C,G7,Am,Em,Fa,C,G7,C],[Am,Em,Dm,G7,C,Am,Dm,G7]],[a,b,c],[0,1,2,1,2,0])

themes=[
 [[78],[76],[74],[73],[71],[69],[71],[73]],
 [[74],[73],[71],[69],[67],[66],[67],[64]],
 [[62,66],[69,67],[66,62],[66,64],[62,59],[62,69],[67,71],[69,67]],
 [[66,62],[64,73],[74,78],[81,69],[71,67],[69,66],[62,67],[64,69]],
 [[74,73,74,62],[61,69,64,66],[62,74,73,71],[73,78,81,83],[79,78,76,79],[78,76,74,73],[71,69,67,66],[64,67,66,64]],
 [[66,69],[73,76],[74,78],[73,69],[67,71],[69,66],[67,62],[64,73]],
 [[74],[76],[78],[81],[79],[78],[76],[73]],
]
render("canon",78,81,2,"canon",[D,A,B,F,G,D,G,A],themes,[])
