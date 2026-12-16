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
b=survey([A,(-65,109),(-84,130),(-125,138),B],120,2,(0,1))
c=survey([B,(-193,169),(-228,198),(-237,223),C],160,2,(-1,-.3))
lee=survey([B,(-129,183),(-141,214),(-193,235),C],205,2,(1,.7))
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
grades=[(-26,-1.17),(14,.63),(50,3.6),(100,7.4),(115,8.9),(120,9),(131,8.25),(150,3.8),(187,-6.4),(226,-14.9),(240,-16),(253,-15.1),(320,-1.1),(347,4.6),(385,10.9),(400,12),(424,13.5),(468,19),(522,28.4),(535,29),(553,27.4),(625,13.2),(655,11),(666,12.7),(691,21.8),(700,23.4),(740,24.8),(760,25.8),(790,37),(810,41.8),(841,46.1),(885,57.6),(900,59),(920,59)]
y=profile(s,grades)
l=profile(np.arange(206),[(0,-16),(16,-17.4),(53,-22),(75,-20.8),(100,-15),(140,-5),(174,5.6),(205,12)])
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

# The outer side of the sunny shoulder falls sooner than the sheltered bank.
# Take the signed cross section from the same survey as the walk and the map.
idx = np.clip(np.rint(pt+26).astype(int), 1, len(main_w)-2)
direction = main_w[idx+1] - main_w[idx-1]
side = ((z-main_w[idx,1])*direction[:,:,0] - (x-main_w[idx,0])*direction[:,:,1]) / np.maximum(.01, np.linalg.norm(direction,axis=2))
cross = between(pt,263,293,12) + .79*between(pt,136,177,14)
cross *= (1.-smooth(8.,22.,dist)) * smooth(.78,4.,r) * (1.-blend)
slope = side * np.where(side<0.,.73,.44) + .27*fr + .12*gr
height += cross * (h+slope-height)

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