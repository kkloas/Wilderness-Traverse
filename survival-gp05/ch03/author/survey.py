"""Chapter 03: route and torsion survey. Build offline, no runtime Python."""
from pathlib import Path
import json, math
import numpy as np
out = Path(__file__).resolve().parents[1] / 'env'
origin=np.array([490.,-510.]); basel=221.66
frame=np.array([[2.,1.],[1.,-2.]])/math.sqrt(5)
tower=np.array([687.,-905.])
mark=(tower-origin)@frame
u,v=mark
print('M local',mark)
A=(-58,89); B=(-148,149); C=(-243,247); D=(-295,344); E=(-194,309); F=(-76,366); G=mark+[-7,-6.5]; H=mark+[6.9,6.2]
def survey(points,length,k,shift,verbose=True):
    data=np.array(points,float)
    hh=np.linspace(0,1,121,endpoint=False)[:,None]
    def curve(n):
        r=data.copy()
        r[k]+=np.array(shift)*n
        d=np.diff(r,axis=0); dd=np.linalg.norm(d,axis=1)
        t=d/dd[:,None]; t=np.vstack((t[0],(t[1:]+t[:-1])*.5,t[-1]))
        knots=[(2*hh**3-3*hh**2+1)*r[i]+(hh**3-2*hh**2+hh)*dd[i]*t[i]+(-2*hh**3+3*hh**2)*r[i+1]+(hh**3-hh**2)*dd[i]*t[i+1] for i in range(len(d))]
        p=np.vstack(knots+[r[-1]])
        s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
        return p,s
    lo=0;hi=100
    for _ in range(24):
        mid=(lo+hi)/2; p,s=curve(mid)
        if s[-1]>length:hi=mid
        else:lo=mid
    if verbose:print('Arc',round(s[-1],2), 'offset',round(mid,1),'curve control',data[k]+np.array(shift)*mid)
    return np.stack([np.interp(np.arange(length+1),s,col) for col in p.T],axis=-1)
a=survey([(0,0),(0,15),(0,19),(-20,42),(-46,64),A],120,4,(-1,-.5))
# Swing around the exposed tooth, cross the saddle and climb the next rib.
# Solve each leg to its original chainage so the two junctions stay fixed.
b=survey([A,(-66,110),(-84,125),(-102,128),(-121,132),(-138,145),B],120,2,(0,1))
c=survey([B,(-162,160),(-189,165),(-206,180),(-229,194),(-234,218),C],160,4,(-1,-.3))
# Round the split tors in plan, keeping the chainage and approach to both
# forks. The chord absorbs the length taken up by the short opposing bends.
def shoulder(path, first, last, turns):
    src=path[first:last+1]
    t=np.linspace(0.,1.,len(src))[:,None]
    chord=src[0]+t*(src[-1]-src[0])
    gap=src-chord
    along=np.arange(first,last+1)
    weight=np.sin(np.pi*t)**2
    off=sum(move*np.exp(-((along-at)/width)**2) for at,width,move in turns)
    side=np.gradient(src,axis=0)
    side=side[:,::-1]*[1.,-1.]/np.linalg.norm(side,axis=1)[:,None]
    lo,hi=0.,1.7
    for _ in range(28):
        gain=(lo+hi)*.5
        curve=src+weight*((gain-1.)*gap+side*off[:,None])
        arc=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(curve,axis=0),axis=1))]
        if arc[-1]>last-first:hi=gain
        else:lo=gain
    assert abs(arc[-1]-(last-first))<.01
    path[first:last+1]=np.column_stack([np.interp(along-first,arc,col) for col in curve.T])

shoulder(b,13,113,[(41,7,1.62),(56,6,-1.6),(71,7,1.64),(85,5,-1.68)])
shoulder(c,8,98,[(28,6,-1.35),(40,6,1.43),(55,5,-1.21),(68,6,1.69),(78,5,-1.9)])
lee=survey([B,(-129,183),(-141,214),(-193,235),C],205,2,(1,.7))
# Leave the pass on a diagonal before curling into the lee. Rejoin at
# metre 80, preserving the existing lower hollow and return climb.
splay=lee[0]+np.array([(2.8,-5.2),(13.,-12.7),(32.,-26.),(46.,-40.)])@frame
lee[:81]=survey([lee[0],*splay,lee[74],lee[80]],80,2,(1.,0.))
d=survey([C,(-265,282),(-288,317),(-303,337),D],135,2,(-1,-.55))
e=survey([D,(-262,333),(-235,315),(-211,309),E],120,2,(-.2,-1))
f=survey([E,(-149,325),(-98,357),F],135,1,(0,-1))
g=survey([F,(-52,383),(-24,408),G],110,2,(1,-.6))
h=survey([G,mark+[-3.15,0.7],mark+[1.2,3.5],H],20,1,(-.5,1))
main=np.vstack((a,b[1:],c[1:],d[1:],e[1:],f[1:],g[1:],h[1:]))
pre=np.stack([np.zeros(26),np.arange(-26,0)],axis=-1)
main=np.vstack([pre,main])
for label,p,s in [('upper',main,np.arange(-26,921)),('lee',lee,np.arange(206))]:
    print(label, [(int(i),tuple(map(int,np.round(p[j])))) for j,i in enumerate(s) if i%20==0])

main[:39,0]=0;main[:39,1]=np.arange(-26,13)
def profile(s,g):
    y=np.interp(s,*zip(*g))
    for k in range(2):y[1:-1]=.25*(y[:-2]+y[2:]+2*y[1:-1])
    return y
s=np.arange(-26,921)
grades=[(-26,-1.17),(14,.63),(50,3.6),(100,7.4),(115,8.9),(120,9),(131,8.25),(147,4.9),(163,-.73),(171,-1.24),(181,-4.9),(192,-8.28),(201,-9.3),(217,-15.32),(232,-19.85),(240,-20.5),(250,-19.74),(264,-15.1),(273,-13.61),(285,-9.45),(297,-7.92),(309,-3.57),(319,-2.71),(342,4.92),(356,6.15),(385,10.9),(400,12),(424,13.5),(468,19),(522,28.4),(535,29),(553,27.4),(625,13.2),(655,11),(666,12.7),(691,21.8),(700,23.4),(740,24.8),(760,25.8),(790,37),(810,41.8),(841,46.1),(885,57.6),(900,59),(920,59)]
y=profile(s,grades)
l=profile(np.arange(206),[(0,-20.5),(16,-20.9),(53,-22),(75,-20.8),(100,-15),(140,-5),(174,5.6),(205,12)])
l[0],l[-1]=y[266],y[426]
X0,Z0=208,-1060
NX,NZ=641,673
z,x=np.mgrid[Z0:Z0+NZ,X0:X0+NX]
X=(x-490)*frame[0,0]+(z+510)*frame[1,0]
Z=(x-490)*frame[0,1]+(z+510)*frame[1,1]
def trail(path,ys):
    r=np.full(x.shape,105.**2)
    h=np.zeros_like(r); p=np.zeros_like(r)
    kp=np.r_[np.arange(0,len(ys)-1,3),len(ys)-1]
    for i,j in zip(kp,kp[1:]):
        a,b=path[i],path[j]
        az,ax=np.round((origin+a@frame-[X0,Z0])[::-1]).astype(int)
        reg=np.s_[max(0,az-109):az+110,max(0,ax-109):ax+110]
        diff=b-a; dx,dz=X[reg]-a[0],Z[reg]-a[1]
        t=np.clip((dx*diff[0]+dz*diff[1])/np.dot(diff,diff),0,1)
        r2=(dx-diff[0]*t)**2+(dz-diff[1]*t)**2
        ok=r2<r[reg]
        r[reg][ok]=r2[ok]; h[reg][ok]=(ys[i]+(ys[j]-ys[i])*t[ok]);p[reg][ok]=i+(j-i)*t[ok]
    return np.sqrt(r),h,p
dist,h,pt=trail(main,y); pt-=26
leg,lh,lp=trail(lee,l)
rng=np.random.default_rng(31911)
def smooth(a,b,q):
    t=np.clip((q-a)/(b-a),0.,1.);return t*t*(3-2*t)
def ellipse(u,v,sx,sy,theta=0):
    A,B=X-u,Z-v
    c,d=math.cos(theta),math.sin(theta)
    return ((A*c+B*d)/sx)**2+((-A*d+B*c)/sy)**2
def wave(w):
    xx=(x-X0)/w;zz=(z-Z0)/w
    a=xx.astype(int);b=zz.astype(int);ax=smooth(0,1,xx-a);bz=smooth(0,1,zz-b)
    m=rng.uniform(-1,1,(int(zz.max())+2,int(xx.max())+2))
    return ((1-ax)*m[b,a]+ax*m[b,a+1])*(1-bz)+((1-ax)*m[b+1,a]+ax*m[b+1,a+1])*bz
def between(p,a,b,k):return smooth(a-k,a,p)*smooth(b+k,b,p)
r=np.minimum(dist,leg)
nr=wave(14); fr=wave(5); gr=wave(2)
rough=nr*1.9+fr*.78+gr*.26
n=wave(50)*5.3+wave(27)*4.2+rough
large=wave(88)*12+wave(61)*9+n
m=between(pt,696,763,16)
base=-77+.037*Z+large*1.3
for gain,params in [(45,(-121,170,126,90)),(97,(-197,263,196,52,.03)),(42,(-207,173,85,18,.38)),(22,(-234,181,19,39,.33)),(40,(-108,278,89,32,.25)),(34,(-62,217,12,48,-.43)),(71,(-40,183,30,112,.34)),(92,(-12,71,67,87,.39)),(45,(6,118,24,35)),(102,(-301,309,51,82,-.29)),(49,(-180,366,89,36,-.1)),(108,(-29,438,74,38,.49)),(46,(-46,367,142,42,.54)),(34,(-180,201,43,9,.31)),(40,(-151,247,58,18,-.07)),(36,(-113,228,19,43,.36)),(100,(-404,75,72,135,.76)),(125,(148,351,73,102,-.38)),(86,(-307,514,120,43,-.47)),(85,(190,71,74,94,.2))]:
    base+=gain*np.exp(-ellipse(*params))
blend=smooth(-6,6,dist-leg)
line=h*(1-blend)+lh*blend
width=18+between(pt,-20,115,20)*41+between(pt,403,445,30)*11+between(pt,683,749,25)*14+between(pt,894,925,15)*17
width=np.where(leg<dist-1,11,width)
limit=np.maximum(r-2.2,0)
fac=(.26+.60*smooth(4,34,limit))*(1-.55*m)+.06*nr
hi=line+limit*fac
lo=line-limit*(fac+.12)
hill=line+.18*n-smooth(1,width,r)*np.minimum(width*.15,8)
shelf=smooth(2,width,r)
height=np.clip(hill*(1-shelf)+base*shelf,lo,hi)+.4*rough*smooth(.5,10,r)
height=height*(1-smooth(55,92,r))+base*smooth(55,92,r)
q=smooth(1.25,5,r)
core=np.where(dist<leg,h,lh)+.012*gr+.033*fr+.08*nr*smooth(1.,3.,r)
height=core*(1-q)+height*q
flat=m*smooth(22,13,dist)
height=height*(1-flat)+(h+.115*rough*smooth(.5,5,r)-.47*np.sin(r*.253)**2+.04*gr)*flat
height=np.maximum(height,(16.38-((X-1)/9)**2-((Z-108)/11)**2+.11*rough))
def crest(cx,cz,hh,rx,rz,theta):
    global height
    val=hh-ellipse(cx,cz,rx,rz,theta)*3.5+rough*.57
    height=np.maximum(height,np.minimum(val,line+np.maximum(0,r-3.4)*1.12))
crest(-66,208,17,24,7,.37)
crest(-95,238,21,27,7,.61)
crest(-126,255,24,24,6,.37)
crest(-151,264,23,30,6,.23)
crest(-182,267,21,18,6,.14)
crest(-193,214,4,17,6,.26)
crest(-252,250,17,5,13,-.41)
tm=np.hypot(X-u,Z-v)
height=height*(1-smooth(13,6,tm))+(59+.027*fr)*smooth(13,6,tm)
gate=smooth(14,12,np.abs(Z))*smooth(10,8,abs(X))
height=height*(1-gate)+.045*Z*gate

# Trim the outer shoulders against measured natural sight planes. This is baked geology,
# not a per-player occlusion rule. Both hands of the fork can be walked in reverse.
height=np.minimum(height,line+2.5+np.maximum(0,r-3.0)*.56+rough*smooth(4,13,r))
height=height*(1-smooth(62,88,r))+np.minimum(height,21+.45*large)*smooth(62,88,r)
def notch(i,goal,width):
    global height
    P=main[i+26]; target=mark-P
    t=np.clip(((X-P[0])*target[0]+(Z-P[1])*target[1])/np.dot(target,target),0,1)
    d=np.hypot(X-P[0]-target[0]*t,Z-P[1]-target[1]*t)
    ceiling=y[i+26]+.59+(goal-y[i+26])*t+rough*.29+2.6*(d/width)**2
    height=np.minimum(height,np.maximum(line*smooth(5,2,r)-90*smooth(2,5,r),ceiling))
for i in [-6,0,22,47,67,90,105,120,135,150]:notch(i,57,16)
for i in [321,330,341,353]:notch(i,55,10)
for i in [397,401,417]:notch(i,55,11)
for i in [533,569,640,677,692,700,714,739,752,774,792,823,845,869,884]:notch(i,55,14)
def blur(u,k):
    for _ in range(k):
        u=(u*4+np.roll(u,1,0)+np.roll(u,-1,0)+np.roll(u,1,1)+np.roll(u,-1,1))/8
    return u
height+=(blur(height,20)-height)*smooth(1.6,8,r)
height=np.maximum(height,(15.14-((X-1)/12)**2-((Z-108)/14)**2+.09*rough))
height=height*(1-flat)+(h+.105*rough*smooth(.5,5,r)-.29*np.sin(r*.18)**2+.04*gr)*flat
height=height*(1-smooth(13,7,tm))+(59+.027*fr)*smooth(13,7,tm)
height=height*(1-gate)+.045*Z*gate

# Weathered slopes cut by gulleys. Keep all rock-angle changes off the playable line.
trim=smooth(3.,14.,r)*(1.-smooth(8.,0.,tm))*(1.-gate)*(1.-flat)
height+=trim*(1.24*rough+.074*n+.55*wave(7)-.43*np.abs(rough))
for _ in range(39):
    # Limit shoulders to a continuous physical slope; avoid abrupt nearest-span seams.
    near=np.minimum(np.minimum(np.roll(height,1,0),np.roll(height,-1,0)),np.minimum(np.roll(height,1,1),np.roll(height,-1,1)))
    height=np.minimum(height,near+1.41+nr*.22)
height+=(blur(height,5)-height)*trim
height+=trim*(fr*.14+gr*.11)
# Clip only the near convex shoulder, keeping the eastern gully and western branch intact.
ceiling=.55+.132*Z+.0053*X**2+.035*rough
height=height+(np.minimum(height,ceiling)-height)*smooth(10.,43.,Z)*smooth(215.,175.,Z)*smooth(2.,12.,r)
# The eastern lip cannot inherit the low facet of the gully at the trail switch.
# A shelf with a 2.7m tread radius rebuilds local grade including both shoulders.
bank=between(pt,762.,921.,7.)*smooth(5.,2.70,dist)
ledge=h+.012*gr+.033*fr+.08*nr*smooth(1.,3.,dist)
height+=(ledge-height)*bank
height=height*(1.-smooth(16.,10.,tm))+(59.+.027*fr)*smooth(16.,10.,tm)
for _ in range(12):
    high=np.maximum(np.maximum(np.roll(height,1,0),np.roll(height,-1,0)),np.maximum(np.roll(height,1,1),np.roll(height,-1,1)))
    height+=np.maximum(0.,high-1.16-height)*between(pt,762.,921.,10.)*smooth(15.,6.,dist)
stone=np.clip(.17+.17*nr+.09*fr+.12*wave(36)+.51*between(pt,554,650,19)+.61*between(pt,765,906,34)+.31*blend+.42*smooth(17,2,tm),0,1)
ss=np.clip(r/8.,0,1)

# Round 1 (0-535m) local geological edits in world coordinates (matching Ridge.gd shift).
main_w = main @ frame + origin
lee_w = lee @ frame + origin
tw408 = main_w[409+26] - main_w[407+26]
tw408 /= np.linalg.norm(tw408)
lookout_w = main_w[408+26] + np.array([-tw408[1], tw408[0]]) * (-7.5)
d_look = np.hypot(x - lookout_w[0], z - lookout_w[1])
look_h = y[408+26] + 3.8
terrace_w = smooth(7.8, 3.6, d_look)
height = height * (1.0 - terrace_w) + (look_h + 0.02 * fr) * terrace_w
spur_a = main_w[406+26]
spur_diff = lookout_w - spur_a
spur_t = np.clip(((x - spur_a[0]) * spur_diff[0] + (z - spur_a[1]) * spur_diff[1]) / np.dot(spur_diff, spur_diff), 0.0, 1.0)
d_ramp = np.hypot(x - (spur_a[0] + spur_diff[0] * spur_t), z - (spur_a[1] + spur_diff[1] * spur_t))
ramp_w = smooth(5.5, 2.4, d_ramp) * (1.0 - terrace_w)
ramp_h = y[406+26] + (look_h - y[406+26]) * smooth(0.0, 1.0, spur_t) + 0.02 * gr
height = height * (1.0 - ramp_w) + ramp_h * ramp_w
ss = np.minimum(ss, np.clip(d_ramp / 8.0, 0.0, 1.0))
stone = np.clip(stone + 0.35 * smooth(2.5, 4.2, d_look) * smooth(7.5, 4.8, d_look), 0.0, 1.0)

tw452 = main_w[453+26] - main_w[451+26]
tw452 /= np.linalg.norm(tw452)
camp_w = main_w[452+26] + np.array([-tw452[1], tw452[0]]) * 2.5
d_camp = np.hypot(x - camp_w[0], z - camp_w[1])
pad_w = smooth(7.5, 3.8, d_camp)
height = height * (1.0 - pad_w) + (y[452+26] + 0.015 * gr) * pad_w

c1_scree = (between(pt, 274, 292, 4) + between(pt, 346, 364, 4)) * smooth(7.5, 2.5, dist) * (1.0 - blend)
stone = np.clip(stone + 0.58 * c1_scree, 0.0, 1.0)
c2_calm = between(lp, 50, 160, 12) * smooth(6.5, 2.0, leg) * blend
stone = np.clip(stone * (1.0 - 0.62 * c2_calm), 0.0, 1.0)

# A broad, wind-scoured back slope behind the ruined stand (04-03).
# Preserve the 14 m handoff and the surveyed approach, including their masks.
east, north = X-u, Z-v
bench = np.hypot((east+3.)/64., (north-31.)/33.)
rim = smooth(14., 24., tm) * smooth(2.8, 8., dist) * (1.-smooth(.78, 1.94, bench))
crest_y = 59. + .043*north - .0007*east**2 + .18*n + .22*rough
crest_y -= 8.*np.maximum(0.,bench-.68)**2
height += rim*np.maximum(0., crest_y-height)
vein = abs(north-10.-.47*east-.014*east**2-1.36*nr)
turf = np.clip(.14+.095*fr+.13*nr+.61*smooth(4.4,1.,vein),0.,1.)
stone += rim*(turf-stone)

# Tilted, overlapping granite benches on the far shoulders. Each pair of
# survey anchors gives world X, Z and the elevation along the fractured lip.
# Keep both paths, the handoffs and the lower lookouts at surveyed heights.
margin = smooth(18.,30.,r)*smooth(35.,61.,tm)
bedrock = height.copy()
for a,b,breadth in [
        ((287,-883,236),(335,-891,255),33.),
        ((323,-888,254),(379,-865,256),32.),
        ((319,-872,232),(361,-848,239),19.),
        ((476,-826,245),(540,-809,253),31.),
        ((525,-814,254),(595,-787,247),34.),
        ((501,-714,238),(560,-696,244),30.),
        ((483,-647,229),(544,-617,238),24.),
        ((480,-594,225),(537,-570,236),27.)]:
    dx,dz = b[0]-a[0],b[1]-a[1]
    length = np.hypot(dx,dz)
    along = ((x-a[0])*dx+(z-a[1])*dz)/length
    side = ((z-a[1])*dx-(x-a[0])*dz)/length
    end = np.maximum(-along,along-length)
    weight = margin*(1.-smooth(.37,1.,np.maximum(abs(side),end*1.75)/breadth))
    lip = side-3.7*nr-1.3*fr
    cap = a[2]+(b[2]-a[2])*np.clip(along/length,0.,1.)-basel
    cap -= abs(lip)*.22+.72*np.maximum(0.,lip-3.2)
    cap += 2.5*nr+1.2*fr+.38*gr-2.8*smooth(1.,3.1,lip+fr)
    bedrock += weight*(cap-bedrock)
height += 13.*np.tanh((bedrock-height)/13.)

# Grade a broad grass bench into a broken lip. Both route centrelines,
# the turn onto the lookback terrace and the split rock stay on the survey.
meadow = between(pt,60.,98.,21.)*smooth(2.7,6.,r)*(1.-smooth(8.,16.,dist))
original = height.copy()
height += meadow*(h-.043*dist+.24*rough-height)
height += (blur(height-original,28)-(height-original))*smooth(7.,16.,r)

# Continental divide, 120-400 m. Reorient a continuous saddle and both
# drainages from the 1 arcsec Copernicus GLO-30 N33 E107 tile. The float32
# cache is a pixel-for-pixel copy of .work/Qinling.tif, north at row zero.
tile = np.load(Path(__file__).resolve().parents[3]/'.work'/'dem.npy',mmap_mode='r')
assert tile.shape == (3600,3600)
def relief_at(along,across):
    # One game metre covers six source metres. Bring the shallowest part
    # of the pass onto the fork while retaining the sloping western face.
    bend = 15.*np.exp(-(along/35.)**2)+6.*np.exp(-((along-83.)/25.)**2)
    row = 311.-(across+bend)*6./30.82
    col = 2225.-along*6./25.68
    j,i = np.floor(row).astype(int),np.floor(col).astype(int)
    a,b = row-j,col-i
    upper = tile[j,i]*(1.-b)+tile[j,i+1]*b
    lower = tile[j+1,i]*(1.-b)+tile[j+1,i+1]*b
    return ((1.-a)*upper+a*lower-tile[311,2225])*.182

# Apply a slowly varying height correction across the whole mountainside.
# This preserves the two fixed junctions without extruding the winding trail.
def saddle_axes(px,pz):
    dx,dz = px-main_w[266,0],pz-main_w[266,1]
    return -.57*dx-.82*dz,.82*dx-.57*dz
along,across = saddle_axes(x,z)
section = slice(26+120,26+401)
axis,offset = saddle_axes(*main_w[section].T)
assert np.all(np.diff(axis)>0)
kernel = np.hanning(23)
datum = np.convolve(np.pad(y[section]-relief_at(axis,offset),11,mode='edge'),
                    kernel/kernel.sum(),mode='valid')
face = relief_at(along+1.2*nr+.47*fr,across+.82*nr+.55*fr)
face += np.interp(along,axis,datum)

# Follow the natural fall line. Fractures leave short ledges above the
# apron, and the finer stones collect below convex ribs in widening fans.
dz,dx = np.gradient(face)
steep = np.hypot(dx,dz)
apron = smooth(5.,62.,-across)
strike = along-.39*across+.34*face+1.84*nr+.62*fr
fracture = abs(np.sin(.087*strike)+.51*np.sin(.211*strike+.88*nr)+.24*fr)
chute = 1.-smooth(.04,.29+.46*apron,fracture)
lip = smooth(.21,.61,steep+.26*nr-.22*apron)
cut = smooth(1.,17.,r)*chute*(1.1+2.3*apron)
face += (.32+.74*lip)*(1.25*nr+.62*fr+.24*gr)-cut
face += lip*(1.-apron)*np.clip(4.*fr+nr,-.87,.87)
talus = np.clip(.11+.36*lip+.44*chute+.22*apron+.18*fr+.13*gr,0.,1.)

# Rejoin the original shoulder at the high bend so it still opens onto
# the survey rig. Leave both handoffs and the lee fork at their old grade.
patch = smooth(-133.,-84.,along)*(1.-smooth(72.,95.,along+.20*across))
patch *= smooth(-121.,-67.,across)*(1.-smooth(19.,59.,across))
patch *= smooth(4.,23.,leg)*smooth(8.,19.,d_look)*smooth(9.,21.,d_camp)
edge = np.maximum(.1,dist-1.48+.24*fr)
face += (1.-smooth(3.5,8.,dist))*(h+edge*np.tanh((face-h)/edge)-face)
patch *= smooth(1.96,4.05,r)
height += patch*(face-height)
stone += patch*(talus-stone)

# A stepped western wall behind the climb. Its oblique fractures broaden
# into scree chutes running down the exposed face toward the valley.
axis = -z+.19*(x-338.)
along = [716,742,766,783,802,814,831,850,858,873,891,913,932]
spine = np.interp(axis,along,[368,353,344,341,330,320,327,320,322,313,319,327,332])
top = np.interp(axis,along,[174,198,221,238,248,236,246,258,252,266,260,250,247])
flank = x-spine+2.6*nr+.75*fr
joint = abs(axis-.31*flank+3.2*nr+.7*fr-830.)
split = np.minimum.reduce([joint,abs(joint-24.),abs(joint-55.)])
chute = 1.-smooth(.6,3.2+.12*abs(flank),split)
wall = top-.86*abs(flank)+.24*flank+1.36*rough
wall -= 4.3*smooth(2.,5.,flank+1.8*fr)+chute*(3.+.19*abs(flank))
band = between(axis,756.,893.,36.)*(1.-smooth(13.,61.,abs(flank)))*smooth(6.,26.,r)
band *= smooth(9.,19.,d_look)*smooth(10.,20.,d_camp)
height += band*30.*np.tanh((wall-basel-height)/30.)
stone = np.maximum(stone,band*np.clip(.62+.39*chute+.21*nr+.1*fr,0.,1.))

# On the return view a pair of granite summits rises behind the long
# grass shoulder. Keep the central notch open from the arrival gate.
ridge = Z+.29*X
knots = [56,88,118,143,158,169,181,196,205,217,237,259,288,307]
spine = np.interp(ridge,knots,[38,42,35,39,41,46,48,52,51,55,45,39,41,54])
top = np.interp(ridge,knots,[206,225,247,261,267,258,263,251,254,249,260,277,259,215])
flank = X-spine+1.93*nr+.66*fr
joint = ridge-.45*flank+2.1*nr+.48*fr
split = np.minimum.reduce([abs(joint-j) for j in [137.,172.,201.,230.,248.,279.]])
chute = 1.-smooth(.7,3.1+.16*abs(flank),split)
wall = top-.88*abs(flank)+.18*flank+1.47*rough
wall -= 4.8*smooth(1.,4.,-flank+1.4*fr)+chute*(3.7+.13*abs(flank))
band = between(ridge,117.,276.,51.)*smooth(9.,34.,X)*(1.-smooth(22.,74.,abs(flank)))
height += blur(band*(wall-basel-height),5)
stone = np.maximum(stone,band*np.clip(.55+.52*chute+.26*fr+.15*nr,0.,1.))

# Outside the saddle use three measured slopes from the same GLO-30 tile.
# Fit each swath to a whole shoulder, including the ground across the bend,
# so a winding path can traverse a hillside without making its own ridge.
def shoulder_dem(section, row, col, azimuth, span, relief, datum):
    centre = main_w[section+26]
    angle = math.radians(azimuth)
    c,s = math.cos(angle),math.sin(angle)
    dx,dz = x-centre[0],z-centre[1]
    xx = col+(c*dx-s*dz)*span/25.68
    zz = row+(s*dx+c*dz)*span/30.82
    i,j = np.floor(xx).astype(int),np.floor(zz).astype(int)
    fx,fz = xx-i,zz-j
    a = tile[j,i]*(1.-fx)+tile[j,i+1]*fx
    b = tile[j+1,i]*(1.-fx)+tile[j+1,i+1]*fx
    return y[section+26]+((a*(1.-fz)+b*fz)-datum)*relief/span

# Centre chainage, source row and column, rotation, horizontal compression,
# vertical gain relative to that compression, and source elevation datum.
grass = shoulder_dem(70,182.67,1807.09,312.88,6.46,1.165,3482.96)
turn = shoulder_dem(532,231.76,2468.54,306.08,8.09,1.355,3260.51)
climb = shoulder_dem(768,262.97,2306.23,93.86,5.64,.937,3246.53)
entry = between(x,432.,533.,39.)*between(-z,544.,599.,26.)
entry *= smooth(26.,43.,np.hypot(x-origin[0],z-origin[1]))
entry *= smooth(-2.,-15.,X)*(1.-smooth(474.,486.,x)*smooth(559.,580.,-z))
upper = between(x,317.,682.,49.)*between(-z,855.,992.,53.)
upper *= smooth(847.,880.,-z+.17*np.maximum(0.,x-439.))
# Preserve the raised lip on the inside of the turn. It screens the rig
# until the outer shoulder opens up and the tread turns back east.
upper *= smooth(1.,1.7,np.hypot((x-385.)/27.,(z+904.)/37.))
upper *= 1.-smooth(573.,624.,x)*smooth(934.,979.,-z)
swath = entry+upper
# Keep the accepted saddle footprint and lee route, including the edges of
# the previous blend. Preserve the lookout, camp, transfer and approach.
u0,v0 = saddle_axes(x,z)
keep = smooth(-148.,-133.,u0)*smooth(110.,95.,u0+.20*v0)
keep *= smooth(-136.,-121.,v0)*smooth(74.,59.,v0)
swath *= (1.-keep)*smooth(24.,50.,tm)*smooth(21.,39.,leg)
swath *= smooth(12.,27.,d_look)*smooth(10.,21.,d_camp)
tangent = main_w[719+26]-main_w[717+26]
shelter = main_w[718+26]+2.5*np.array([-tangent[1],tangent[0]])/np.linalg.norm(tangent)
swath *= smooth(4.,10.,np.hypot(x-shelter[0],z-shelter[1]))
swath *= smooth(3.2,9.5,r)
blend = smooth(411.,481.,x+.17*(z+875.))
# Calculate derivatives on the source surfaces before clipping their
# visible extent. The gap between the two windows contains the old saddle.
slope = np.where(z>-710.,grass,turn+(climb-turn)*blend)

# Align the broad datum over each bench. The correction varies over tens
# of metres, leaving the surveyed gullies and breaks in slope in place.
offsets = np.zeros_like(height)
weights = np.zeros_like(height)
for k in [24,50,75,430,461,487,514,537,561,588,614,641,665,692,731,752,778,807,844,865]:
    px,pz = main_w[k+26]
    i,j = np.rint([px-X0,pz-Z0]).astype(int)
    area = np.s_[j-58:j+59,i-58:i+59]
    w = np.maximum(0.,1.-((x[area]-px)**2+(z[area]-pz)**2)/58.**2)**5
    offsets[area] += w*(y[k+26]-slope[j,i])
    weights[area] += w
slope += offsets/(weights+.16)
slope -= (z>-710.)*smooth(-64.,-24.,X)*(3.1+.7*nr)

# Keep the highest beds exposed. Finer material fans out in hollows
# below the lip according to the measured gradient and local curvature.
dz,dx = np.gradient(slope)
grade = np.hypot(dx,dz)
hollow = blur(slope,28)-slope
lip = smooth(.20,.65,grade-.37*hollow+.15*nr)
channel = smooth(.04,.56,hollow+.18*fr)*smooth(.11,.34,grade)
joint = fr+.57*nr+.31*gr
slope += (.17+.8*lip)*(.93*nr+.61*fr+.23*gr)
slope -= (1.9+.46*nr)*channel+.96*lip*smooth(.06,.37,joint)
deposit = np.clip(.08+.63*lip+.73*channel+.17*nr+.16*fr+.06*gr,0.,1.)
# Retain the narrow ledge and avoid a hard crease against the old grid.
room = np.minimum(23.,.83*np.maximum(.1,r-2.))
change = swath*room*np.tanh((slope-height)/room)
# The shallow saddle leading east from the meadow lets the top of the
# tower appear above the grass. Keep that skyline clear of new hummocks.
change -= np.maximum(0.,change)*(z>-710.)*smooth(-64.,-39.,X)
height += change
stone += swath*(deposit-stone)

# Keep a spur under the last turn. From the cloud lip it masks the feet
# of the tripod. Walking round its end releases the crossbar, then the base.
spur = np.hypot((x-668.8)/8., (z+890.6+.52*(x-668.8))/6.5)
height += (1.-smooth(.07,1.,spur))*smooth(1.97,3.48,r)*(.86+.11*fr)

# West of the wind gap the main divide drops away into a hanging basin.
# Work in the axes of the DEM, not the normals of the switchbacks. A trace
# on the opposite spur provides a second horizon seen below the two cairns.
u0,ac=saddle_axes(x,z)
along,across=saddle_axes(*main_w[146:427].T)
outward=-ac-np.interp(u0,along,-across)
crest_y=np.interp(u0,along,y[146:427])
belt=between(u0,-61.,80.,38.)
fall=np.maximum(0.,outward-2.65)
# The compressed GLO-30 profile controls folds. Narrow debris tongues
# widen below the joint sets and separate the grassy ribs.
channel=u0+.31*fall+4.3*np.sin(fall*.049+u0*.019)+1.55*nr+.54*fr
flow=np.minimum.reduce([abs(channel-k)/width for k,width in
                         [(-48,4.5),(-17,2.6),(13,3.4),(26,1.9),(45,5.8),(78,3.4),(99,6.3)]])
fan=(1.-smooth(.23,1.12+.018*fall,flow))*smooth(2.,16.,fall)
crease=smooth(6.,35.,fall)*(3.3*fan+1.27*nr+.56*fr)
pitch=.79+.087*np.cos(.085*u0+.04*fall)+.08*np.sin(.194*u0+.076*fall)
cliff=crest_y-pitch*fall-crease+.34*rough
# Keep most of the original slope relief beyond the first rock band.
cliff+=.27*(height-cliff)*smooth(8.,44.,fall)
cliff-=2.15*smooth(7.,11.,fall+2.3*nr)
edge=between(u0,-65.,84.,35.)*smooth(2.1,6.3,outward)*(1.-smooth(71.,123.,outward))
edge*=smooth(1.93,3.35,r)
height+=edge*(cliff-height)
debris=np.clip(.105+.14*nr+.16*fr+.09*gr+.83*fan+.36*smooth(.78,.87,pitch),0.,1.)
stone+=edge*(debris-stone)

# An asymmetric crest on the windward side, with grass between fractured
# teeth. The lee trail and the view from the lookout keep their own levels.
caps=np.zeros_like(r)
for station,size,width,side in [(158,2.4,6.1,4.1),(181,2.05,4.2,4.3),(193,1.2,3.7,3.6),
        (204,2.61,5.2,5.7),(218,1.67,3.6,4.2),(260,2.35,6.3,4.4),
        (271,3.4,5.1,5.6),(293,2.67,4.2,4.3),(312,3.68,6.8,6.),(325,2.24,4.8,4.7)]:
    joint=u0-along[station-120]+.27*outward+fr*.53
    caps=np.maximum(caps,size*np.exp(-(joint/width)**2-((outward+side)/4.2)**2))
weight=belt*between(outward,-7.,1.7,7.)*smooth(2.,5.,leg)*smooth(1.87,3.55,dist)
shoulder_y=crest_y+.16*rough+caps-.19*np.maximum(0.,-outward-4.)
height+=weight*(shoulder_y-height)
stone+=weight*(np.clip(.12+.29*caps+.18*fr+.08*nr,.015,.92)-stone)

# A short, weathered platform at the pass gives way directly to scree.
shelf=(1.-smooth(4.6,10.6,abs(u0)))*(1.-smooth(7.1,15.,-ac))*smooth(1.88,3.1,-ac)
ramp=np.maximum(0.,-ac-3.65)
platform=y[266]+.03*rough-.23*ramp-.059*ramp*ramp
height+=shelf*(platform-height)
stone+=shelf*(np.clip(.42+.35*nr+.24*fr,0.,1.)-stone)

# A high buttress behind the ridge and its flank descending obliquely
# into the valley. The two small incised fans leave room for the treeline.
south=z+787.
rib=313.-.36*south+6.*np.sin(.058*south)+1.81*nr+.59*fr
over=x-rib
top=30.-.47*south+4.5*np.cos(.122*south)+2.1*nr
slots=abs(np.sin(.091*south-.033*over+.15*nr)+.35*np.sin(.24*south-.15*over))
fans=1.-smooth(.12,.35+.008*abs(over),slots)
slope=top-(.61+.055*nr)*abs(over)+.08*over+1.24*rough
slope-=(.8+.14*abs(over))*fans+4.2*smooth(3.,6.,over+nr*2.)
wall=between(south,-36.,113.,63.)*smooth(12.,43.,r)*smooth(210.,242.,x)
wall*=1.-smooth(43.,107.,abs(over))
wall*=1.-smooth(339.,368.,x)
rise=np.maximum(0.,slope-height)*wall
height+=rise
talus=np.clip(.12+.58*fans+.16*fr+.09*gr+.42*(1.-smooth(1.,13.,abs(over))),.04,.98)
stone+=smooth(0.,9.,rise)*(talus-stone)
# At the headwall wind scours individual joints. Lower tongues run diagonally
# over the folded spur, leaving room between them for grass and stunted fir.
flank=smooth(3.2,18.,r)*between(south,-37.,100.,63.)*between(x,244.,381.,31.)
face_weight=wall*smooth(24.5,36.,r)
strike=south-.68*over+2.7*nr+1.28*fr+3.2*np.sin(.076*over+.043*south)
rivets=np.minimum.reduce([abs(strike-a)/w for a,w in [(-36.,3.),(-6.,6.1),(17.,2.7),(39.,5.6),(79.,3.4)]])
fan=1.-smooth(.18,1.2+.008*abs(over),rivets)
stone+=flank*(np.clip(.064+.82*fan+.1*fr+.18*nr+.074*gr+(.24+.32*fans)*(1.-smooth(1.,14.,abs(over))),0.,1.)-stone)
height-=flank*(1.-face_weight)*fan*smooth(1.,20.,over)*(1.86+1.32*nr)

# The west face seen across the cairns. Offset buttresses break the crest,
# with a short scarp on the valley side and longer backs towards the divide.
# Stay clear of the route and its seeded verge scatter on both branches.
fault=over+1.27*fr+.47*gr
bed=south-.39*over+1.82*nr+.72*fr
crags=np.zeros_like(height)
for toe,center,span,lift in [(8.,-45.,14.,9.),(16.,-19.,8.,6.),
        (9.,-6.,15.,12.),(26.,11.,6.,6.),(12.,39.,10.,9.),
        (5.,55.,6.,4.),(17.,78.,12.,7.),(8.,90.,5.,4.)]:
    cross=np.abs(bed-center)/span
    lip=toe-fault-4.8*cross
    crags=np.maximum(crags,lift*np.clip(1.-cross**1.35,0.,1.)*
                     smooth(-2.,2.,lip)*(1.-smooth(4.,23.,lip)))

# Each chute has its own head, fall line and runout. Two tributaries
# converge on the large fan, while the southern one dies in the forest.
deposits=np.zeros_like(height)
scour=np.zeros_like(height)
for head,start,end,drift,width in [(-38.,5.,58.,24.,5.),(-22.,16.,49.,19.,3.),
        (6.,3.,54.,32.,6.),(26.,-1.,66.,23.,9.),(44.,14.,81.,54.,6.8),
        (61.,4.,37.,15.,3.),(93.,1.,45.,25.,5.)]:
    t=np.clip((over-start)/(end-start),0.,1.)
    gap=south-head-drift*t*(1.32-.32*t)+2.35*nr+1.06*fr+.32*gr
    spread=width*(.28+1.37*t)
    tongue=(1.-smooth(.52,1.21,abs(gap)/spread))*between(over,start,end,7.)
    tongue*=1.-smooth(.66,1.25,t+.21*nr+.18*fr)
    deposits=np.maximum(deposits,tongue)
    scour=np.maximum(scour,tongue*(1.-t))
ledge=crags*(.93+.14*fr+.08*gr)
height+=face_weight*(ledge-3.2*scour+.58*fr+.27*gr)
debris=np.maximum(.9*deposits,.81*smooth(.5,3.7,ledge))
stone+=face_weight*(np.clip(.07+debris+.11*fr+.14*nr+.13*gr,0.,1.)-stone)


# The shoulder above the approach ends in a broken spur. Its oblique ribs
# stand clear of the opening sightline to the weather rig.
back=z+633.
strike=x-(452.+.35*back+1.78*nr+.83*fr)
ridge=np.interp(back,[-45.,-34.,-29.,-20.,-6.,1.,9.,16.,22.,32.,41.],
                [-12.,-3.,5.,6.,16.,15.,21.,19.,22.,11.,-5.])
crown=ridge-.72*abs(strike)+.15*strike
slots=strike-.43*back+2.4*nr+.51*fr
joints=np.minimum.reduce([abs(slots-a)/w for a,w in [(-21.,5.),(-11.,2.),(3.,2.7),(14.,3.2)]])
split=1.-smooth(.11,1.43,joints)
tor=crown-3.*split+1.16*rough
room=np.maximum(.01,r-2.25)*.89
gain=room*np.tanh(np.maximum(0.,tor-height)/room)*smooth(2.5,8.,r)
gain*=between(back,-27.,30.,18.)*between(strike,-23.,25.,17.)
height+=gain
stone+=smooth(.4,6.,gain)*(np.clip(.32+.43*split+.17*fr+.32*nr,0.,.96)-stone)

def emit():
    with open(out/'relief.bin','wb') as fh:
        fh.write((height+basel).astype('<f4').tobytes())
        fh.write((ss*255).round().astype(np.uint8).tobytes())
        fh.write((stone*255).round().astype(np.uint8).tobytes())
    data=dict(nx=NX,nz=NZ,x0=X0,z0=Z0,main=(main@frame+origin).round(4).tolist(),lee=(lee@frame+origin).round(4).tolist())
    (out/'lines.json').write_text(json.dumps(data,separators=(',',':')))
def sample(path):
    w=(path@frame+origin-[X0,Z0]).round().astype(int)
    return height[w[:,1],w[:,0]]
def check(path,offset,ids):
    for i in ids:
        p=path[i+offset]; start=sample(p[None,:])[0]+1.65
        t=np.linspace(.01,.98,310); xy=p+(mark-p)*t[:,None]
        shadow=(sample(xy)-start)/t+start
        peak=shadow.argmax()
        print(i, 'target required', round(shadow[peak],1), 'blocker',np.round(xy[peak],1))
check(main,26,[0,60,105,120,133,160,195,230,240,275,309,327,340,350,372,398,400,440,495,580,680,700,718,739,770,790,855,888])
check(lee,0,[10,28,55,80,115,135,155,175,194])
emit()

def _gy_world(px, pz):
    dx, dz = px - X0, pz - Z0
    c = int(np.clip(math.floor(dx), 0, NX - 2))
    r_i = int(np.clip(math.floor(dz), 0, NZ - 2))
    fx, fz = dx - c, dz - r_i
    h_loc = height[r_i, c] + (height[r_i, c + 1] - height[r_i, c]) * fx + (height[r_i + 1, c] - height[r_i, c]) * fz if fx + fz < 1.0 else height[r_i + 1, c + 1] + (height[r_i + 1, c] - height[r_i + 1, c + 1]) * (1.0 - fx) + (height[r_i, c + 1] - height[r_i + 1, c + 1]) * (1.0 - fz)
    return float(h_loc + basel)

def _slope_deg(p):
    y0 = _gy_world(p[0], p[1])
    dm = max(abs(_gy_world(p[0]+1, p[1])-y0), abs(_gy_world(p[0]-1, p[1])-y0), abs(_gy_world(p[0], p[1]+1)-y0), abs(_gy_world(p[0], p[1]-1)-y0))
    return math.degrees(math.atan(dm))

def _los_block(p1, h1, p2, h2, steps=140):
    ts = np.linspace(0.02, 0.98, steps)
    mb = -999.0
    for t_v in ts:
        p = p1 * (1.0 - t_v) + p2 * t_v
        diff = _gy_world(p[0], p[1]) - (h1 * (1.0 - t_v) + h2 * t_v)
        if diff > mb: mb = diff
    return mb

print('R1_CHECK lookout_w=', np.round(lookout_w, 2), 'y=', round(_gy_world(*lookout_w), 2), 'slope_deg=', round(_slope_deg(lookout_w), 2))
print('R1_CHECK camp_w=', np.round(camp_w, 2), 'y=', round(_gy_world(*camp_w), 2), 'slope_deg=', round(_slope_deg(camp_w), 2))
eye_y = _gy_world(*lookout_w) + 1.65
c1_los = {i: round(_los_block(lookout_w, eye_y, main_w[i+26], _gy_world(*main_w[i+26]) + 0.6), 2) for i in [310, 340, 370, 390]}
c2_los = {i: round(_los_block(lookout_w, eye_y, lee_w[i], _gy_world(*lee_w[i]) + 0.6), 2) for i in [100, 140, 170, 195]}
m_los = round(_los_block(lookout_w, eye_y, tower, _gy_world(*tower) + 5.5), 2)
print('R1_LOS C1=', c1_los, 'C2=', c2_los, 'M=', m_los)
c1_scree_m = sum(1 for i in range(240, 400) if stone[int(round(main_w[i+26, 1]-Z0)), int(round(main_w[i+26, 0]-X0))] > 0.66)
c2_scree_m = sum(1 for i in range(55, 155) if stone[int(round(lee_w[i, 1]-Z0)), int(round(lee_w[i, 0]-X0))] > 0.66)
print('R1_SCREE C1_gt0.66=', c1_scree_m, 'm | C2_calm_gt0.66=', c2_scree_m, 'm')
