"""Bake the linked 04/05 terrain with Python 3 and NumPy. X east, Z south, 1 m grid."""
import json
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "ch04"
OUT.mkdir(exist_ok=True)
ORIGIN = np.array([696., -907.])
# Named junctions are shared by the grade, plan view and travel graph.
NODES = {
    "start": (0, 0, 3697), "saddle": (110, -16, 3600),
    "teeth": (352, -110, 3650), "scree": (356, 86, 3430),
    "upper": (635, -94, 3580), "lower": (635, 100, 3370),
    "shoulder": (819, -111, 3610), "sill": (823, 115, 3410),
    "view": (1045, -30, 3550), "peak": (1258, -100, 3740),
    "station": (1085, 228, 3320),
    "spur": (377, -169, 3582), "inlet": (868, 66, 3390)
}
# Centreline bends and intermediate pass heights. Scale lateral deflections only.
LEGS = [
    ("start", "saddle", "common", 120, [(24, -2, 3676), (62, -28, 3625), (86, -15, 3611)]),
    ("saddle", "teeth", "high", 280, [(155, -57, 3620), (214, -58, 3595), (277, -115, 3643), (315, -96, 3625)]),
    ("teeth", "upper", "high", 330, [(392, -116, 3596), (447, -72, 3640), (496, -97, 3565), (551, -136, 3632), (602, -127, 3568)]),
    ("saddle", "scree", "low", 350, [(140, 38, 3545), (200, 26, 3515), (223, 81, 3450), (277, 116, 3410), (318, 74, 3460)]),
    ("scree", "lower", "low", 430, [(409, 133, 3370), (453, 81, 3430), (495, 142, 3375), (552, 65, 3420), (593, 105, 3390)]),
    ("teeth", "scree", "cross", 210, [(369, -60, 3570), (340, 5, 3508), (357, 47, 3458)]),
    ("upper", "shoulder", "high", 200, [(700, -122, 3600), (756, -94, 3590)]),
    ("lower", "sill", "low", 220, [(690, 129, 3380), (743, 87, 3376), (782, 96, 3381)]),
    ("shoulder", "sill", "cross", 240, [(792, -53, 3565), (808, -5, 3470), (790, 48, 3416)]),
    ("shoulder", "view", "high", 270, [(875, -141, 3621), (945, -134, 3605), (997, -102, 3590)]),
    ("sill", "view", "low", 390, [(853, 91, 3398), (928, 116, 3420), (1010, 88, 3458), (1053, 47, 3512), (1028, 14, 3504)]),
    ("view", "peak", "common", 250, [(1108, -39, 3620), (1167, -99, 3665), (1210, -76, 3660)]),
    ("sill", "station", "exit", 310, [(884, 169, 3360), (968, 159, 3358), (1020, 214, 3327)]),
    # Both are out-and-back. The spur is surveyed but has no marked trail on the map.
    ("teeth", "spur", "spur", 65, [(363, -127, 3631), (369, -155, 3587)]),
    ("sill", "inlet", "water", 71, [(824, 98, 3402), (844, 80, 3397), (858, 75, 3393)])
]


def line(a, b, length, bends):
    raw = np.array([NODES[a], *bends, NODES[b]], dtype=float)
    xy = raw[:, :2]
    axis = xy[-1] - xy[0]
    base = xy[0] + np.outer((xy - xy[0]) @ axis / (axis @ axis), axis)
    lo, hi = 0., 5.
    for _ in range(32):
        scale = (lo + hi) / 2
        turn = base + (xy - base) * scale
        # Round the corners inside each leg, never across a junction.
        m = turn[1:-1]
        t = np.linspace(0., 1., 5)[None, :, None]
        curve = (m[:,None,:]+.23*((1.-t)**2*(turn[:-2]-m)[:,None,:]+t*t*(turn[2:]-m)[:,None,:]))
        p = np.vstack([xy[0],curve.reshape(-1,2),xy[-1]])
        if np.linalg.norm(np.diff(p, axis=0), axis=1).sum() < length:
            lo = scale
        else:
            hi = scale
    chain = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    control = np.r_[0.,chain[3:-1:5],chain[-1]]
    return np.column_stack((p, (np.interp(chain,control,raw[:, 2]) - 1480) / 7.9))


def smooth(a, b, v):
    t = np.clip((v-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def noise(x,z,scale,seed):
    rng = np.random.default_rng(seed)
    samples = rng.uniform(-1,1,(256,256))
    i,j = np.floor(x/scale).astype(int),np.floor(z/scale).astype(int)
    u,v = smooth(0,1,x/scale-i),smooth(0,1,z/scale-j)
    return ((1-u)*samples[j,i]+u*samples[j,i+1])*(1-v) + ((1-u)*samples[j+1,i]+u*samples[j+1,i+1])*v


def bake():
    x0, z0 = -160, -348
    z, x = np.mgrid[z0:389, x0:1425].astype(float)
    # Divide, downhill rock tongues, secondary drainage and the high eastern shoulder.
    crest = np.interp(x, [0, 110, 352, 635, 819, 945, 1045, 1258], [0,-16,-110,-94,-111,-134,-30,-100])
    crest += 17*np.sin(x*.037) + 9*np.cos(x*.069)
    flank = z - crest
    mass = noise(x,z,74,8231)
    ribs = noise(x+.24*z+mass*31,z-.18*x,35,725)
    scree = noise(x+11*ribs,z+13*mass,12,1182)
    rock = 1.4*ribs + .72*scree + .46*noise(x,z,6,2374)
    high = np.interp(x, [0,110,352,635,819,1045,1258,1424], [280,268,276,266,271,262,286,245])
    height = high - abs(flank)*np.where(flank > 0,.185,.39)
    height += 21*mass + 12*ribs + 3*scree + 1.25*rock
    height += 15*np.exp(-((flank-180)/68)**2) - 17*np.exp(-((flank-103)/34)**2)
    height -= 32*smooth(238,360,abs(z)) + 33*smooth(40,156,-x)
    # Steep cirque back wall borders a broad, shallow approach to the shoulder.
    flat = np.exp(-((x-918)/152)**4-((z+118)/62)**4)
    height = height*(1-flat) + (269 + rock*1.9)*flat
    height += 32*np.exp(-((x-932)/119)**2-((z+65)/28)**2)
    height += 19*np.exp(-((x-1016)/27)**2-((z-2)/68)**2)
    # Broken ribs on the east headwall, with lobes of debris thinning downslope.
    wall = np.exp(-((x-1022-7*ribs)/37)**2-((z-4)/102)**4)
    joints = noise(x+z*.23, z*.48, 14, 2011)
    # Taper only the height of the wall. Footing uses the original granite field.
    wall_relief = wall*smooth(-113.,-51.,z)
    height += wall_relief*(14+13*joints+6*rock)
    apron = np.exp(-((x-922)/96)**4-((z-106-12*ribs)/46)**2)
    height += apron*(6*ribs+3*rock)
    # The low traverse crosses two lobes of one rock stream. The head is narrow.
    talus = np.exp(-((x-357-.22*z+12*ribs)/(19+smooth(-90,100,z)*38))**2)
    talus *= smooth(-112,-48,z)*(1-smooth(117,190,z))
    # The route surface is a local bench cut into the macro terrain.
    dist = np.full_like(x, 500.)
    high_dist = np.full_like(x, 500.)
    crossfall = np.zeros_like(x)
    sums = np.zeros_like(x)
    weights = np.zeros_like(x)
    shade = np.zeros_like(x)
    edges = []
    for a,b,kind,length,bends in LEGS:
        path = line(a,b,length,bends)
        edges.append([a,b,kind,np.round(path[:,:2]+ORIGIN,4).tolist()])
        for p,q in zip(path, path[1:]):
            (i,j),(k,l) = np.floor(np.array([np.minimum(p,q),np.maximum(p,q)])[:,:2]-[x0,z0]).astype(int)
            sl = np.s_[j-52:l+53,i-52:k+53]
            u,v = x[sl]-p[0], z[sl]-p[1]
            dx,dz,dy = q-p
            t = np.clip((u*dx+v*dz)/(dx*dx+dz*dz),0,1)
            d = np.hypot(u-dx*t,v-dz*t)
            # North edge of the high traverse falls away. Inside the turn
            # the rock bank rises instead of a second graded shoulder.
            if kind == "high" and b in ("teeth","upper"):
                side = np.copysign(d, v*dx-u*dz)
                crossfall[sl] = np.where(d<high_dist[sl],side,crossfall[sl])
                high_dist[sl] = np.minimum(high_dist[sl],d)
            dist[sl] = np.minimum(dist[sl],d)
            w = (1.-smooth(22,50,d))/(.8+d*d)**1.65
            sums[sl] += (p[2]+dy*t)*w
            weights[sl] += w
            shade[sl] += w*({"low":1., "exit":.82, "high":.12, "spur":.16, "water":.77}.get(kind,.53))
    w = np.maximum(weights,1e-12)
    shelter = np.where(weights>0, shade/w, .5)
    grade = sums/w
    # Vary the width of each bench without creating an invisible safe centreline.
    d = smooth(1.05+.24*ribs, np.maximum(19.,32+6*rock), dist)
    height = grade + (height-grade)*d
    height += (.08*rock+.067*np.cos(x*.87+z*.36))*smooth(.12,2.3,dist)
    # Taper the cut before bends, junctions and the return spur. Do not
    # change the grade at the centre, or flatten the open eastern plateau.
    shoulder = smooth(119,153,x)*(1-smooth(197,216,x))
    shoulder += smooth(397,425,x)*(1-smooth(526,554,x))
    # Keep a separate distance to the upper path so the cut cannot leak
    # across the divide into a lower switchback with the same X coordinate.
    shoulder *= smooth(.95,4.5,dist)*(1.-smooth(11.,31.,high_dist))
    shoulder *= 1.-smooth(0.,6.,high_dist-dist)
    face = crossfall*np.where(crossfall<0.,.76,.48)+.58*ribs+.25*scree
    height += shoulder * (grade+face-height)
    # Carry narrow spurs of the back wall into the upper beach, keeping
    # the water mask and the approach to the filter site unchanged.
    height += wall_relief*smooth(4.,18.,dist)*(4.7*joints+2.4*ribs)
    height += flat*.67*rock*smooth(2.,10.,dist)
    # Widen the last few metres to a turning shelf. Continue the stone rib
    # downhill beyond the shelf without creating a through route.
    sx,sz,alt = NODES["spur"]
    end = np.hypot(x-sx,z-sz)
    bench = 1.-smooth(4.8,14.,end)
    height += bench*((alt-1480.)/7.9+.06*rock-height)
    # Lake at simulated 3388 m. Solid apron rises between lower entrance and water.
    lake_y = (3388.-1480.)/7.9
    r = np.hypot((x-916)/73,(z-23)/54) + .034*rock
    shore = lake_y + 7*(r-1)
    lip = smooth(1.16,1.6,r)
    height = np.maximum(height, lake_y+1.9)*(1.-smooth(1.55,2.03,r)) + height*smooth(1.55,2.03,r)
    height = height*lip + shore*(1.-lip)
    height += smooth(1.,1.09,r)*(1.-smooth(1.25,1.72,r))*smooth(3.,12.,dist)*(.85*scree+.72*rock)
    height += 9*np.exp(-((x-816)/14)**2-((z-85)/27)**2)*smooth(4,13,dist)
    # Notch the west rim below the high viewpoint. Leave the east wall as a backdrop.
    radius = np.hypot(x-819,z+111)
    aperture = smooth(.08,.4,(z+111)/np.maximum(1,radius)) * smooth(812,822,x)
    aperture *= smooth(2,6,dist)
    aperture *= (1-smooth(955,997,x))*(1-smooth(30,70,z))
    sight = lake_y+np.maximum(1.2,28.1-radius*.245)
    height += aperture*(np.minimum(sight,height)-height)
    # Roll over the windward grass and break the lee faces into granite ribs.
    # Work outside the tread. The approach, branches and height samples on
    # the trail retain their authored grade.
    off = smooth(2.3, 9., dist)
    def shoulder_profile(u, v, length, breadth, target):
        weight = 1.-smooth(.44, 1., np.hypot(u/length, v/breadth))
        height[:] += weight * off * (target-height)

    # Low meadow folds continue on the open side of the marker. Avoid a
    # circular bowl where the two approach benches diverge.
    u, v = x-160, z-33
    shoulder_profile(u, v, 94., 72., 261.-.078*u-.156*v+1.4*ribs+.92*rock)
    u, v = x-139, z+35+.71*(x-139)
    shoulder_profile(u, v, 82., 87., 269.+.054*u-.23*abs(v)+.74*rock
                     - .34*np.maximum(-v-15,0)+.54*joints)
    u, v = x-546, z+128+.23*(x-546)+6.*mass
    shoulder_profile(u, v, 118., 88., 272.+3.*np.cos(u*.052)-.30*abs(v)
                     - .51*np.maximum(-v-11,0)+1.25*rock+.83*joints)
    # Broad, convex debris mantle. Preserve the two separate traverses.
    u, v = x-356-.24*z, z-29
    shoulder_profile(u, v, 117., 123., 254.-.114*v-.12*abs(u)
                     +2.1*ribs+1.13*scree+.48*rock)
    # A shallow roll at the far edge of the heath keeps the skyline low.
    u, v = x-909, z+130
    shoulder_profile(u, v, 109., 58., 269.+1.53*np.cos(.068*u)+.7*rock-.073*abs(v))
    # A low, broken rim on the east instead of a spike over the plateau.
    # Keep the water and the beach as baked, and leave higher ground on
    # the south face of the cirque.
    u, v = x-1014, z+19
    rim_weight = (1.-smooth(.46,1.,np.hypot(u/94.,v/159.)))*off*smooth(1.04,1.27,r)
    rim_top = 273. + 3.2*ribs + 1.35*scree + 2.4*mass + 2.*np.sin(u*.089)
    height += rim_weight*(np.minimum(height,rim_top)-height)
    # Bedrock under the masonry, a steep north face and a broken ramp to the west.
    sx, sz, alt = NODES["peak"]
    u, v = x-sx, z-sz
    radius = np.hypot(u, v)
    top = (alt-1480.)/7.9
    ledge = np.maximum(0., np.hypot(u*.9,v)-7.+.57*rock)
    exposure = smooth(-.85,.35,(u*.68-v)/np.maximum(radius,1.))
    precipice = top - ledge*(.35+1.31*exposure) + smooth(0.,12.,ledge)*(3.*joints+1.4*rock)
    height += (1.-smooth(35.,108.,radius))*off*(np.minimum(height,precipice)-height)
    height += (1.-smooth(7.,12.,radius))*(top+.049*rock-height)*smooth(.9,2.7,dist)
    # Last opening in the trees beyond the station.
    sx, sz, alt = NODES["station"]
    u, v = x-sx+15, z-sz
    shoulder_profile(u, v-32, 65., 78., (alt-1480.)/7.9-.21*v+.74*rock+.015*u)
    # In the long view from the saddle the south-facing spurs form one
    # receding divide. Continue the ribs down the slope through the rounded
    # high points of the underlying noise field.
    distant = smooth(18.,43.,dist)*smooth(29.,64.,np.hypot(x+9,z-2))
    south = 148. + 15.*np.sin(.021*x) + 13.*mass + .066*x
    run = x + .49*z + 5.*ribs
    channels = noise(run,z*.47,22,830)
    teeth = noise(run*.91+1.7*scree,z*.66,8,513)
    gullies = 4.4*channels + 1.85*teeth + .69*rock
    skyline = 243. + .038*x - .26*abs(z-south) + 5.7*mass + gullies
    south_face = smooth(83.,129.,z)*(1.-smooth(203.,301.,z))
    south_face *= smooth(-113.,49.,x)*(1.-smooth(382.,520.,x))
    height += distant*south_face*(skyline-height)
    # The west shoulder runs down obliquely from the old frame. Keep the
    # stone tops broken but lower the detached cones behind the timber.
    shoulder = 277. - .16*np.hypot(x+7.,1.2*z-9.) + 3.6*mass + .78*gullies
    apron_w = (1.-smooth(71.,153.,np.hypot(x-18.,z+8.)))*distant
    height += apron_w*(shoulder-height)
    # A narrow fold behind the station fades into the wooded shoulder.
    station_fold = np.hypot((x-1015.)/39.,(z-87.)/42.)
    cap = 257. - .13*(z-87.) + .57*gullies
    fold = smooth(18.,25.,dist)*(1.-smooth(.34,1.,station_fold))*smooth(1.44,1.68,r)
    height += fold*np.minimum(0.,cap-height)
    # Eroded strata beyond the basin. A long tilted crest crosses several
    # spurs, with a shallow crown and a steep fractured face below its lip.
    # Leave both trails, the water, the shared saddle and the station intact.
    relief = distant*smooth(1.51,1.84,r)*smooth(28.,63.,np.hypot(x-1085.,z-228.))
    relief *= smooth(36.,65.,np.hypot(x-1258.,z+100.))
    # Preserve all slope samples and outlying rock bases in the cairn field.
    relief *= smooth(0.,28.,np.maximum(abs(x-912.)-78.,abs(z+128.)-68.))
    prior = height.copy()
    exposure = np.zeros_like(height)

    def divide(along, across, knots, width):
        steps, spine, tops = zip(*knots)
        depth = across - np.interp(along,steps,spine) - 3.6*ribs - 1.6*scree
        end = np.maximum(steps[0]-along,along-steps[-1])
        mask = 1.-smooth(.38,1.,np.maximum(abs(depth),1.18*end)/width)
        slab = np.interp(along,steps,tops) - .16*abs(depth)
        slab -= .48*np.maximum(0.,depth-4.) + 3.2*smooth(2.,5.,depth+2.1*joints)
        slab += 1.9*channels + .95*teeth + .51*scree
        height[:] += mask*(slab-height)
        np.maximum(exposure,mask,out=exposure)

    # View across the unwooded saddle and back from the stone tongue.
    divide(x,-z,[(46,-142,242),(126,-154,246),(152,-166,251),(211,-155,248),
                 (269,-173,253),(295,-171,252),(327,-150,260),(396,-151,257),
                 (465,-144,261),(528,-175,254)],56.)
    divide(z,x,[(-125,27,236),(-82,16,249),(-30,31,258),(30,42,265),
                (74,45,262),(123,38,249)],44.)
    divide(z,x,[(25,83,259),(64,86,254),(99,93,251),(140,110,244)],32.)
    # The far side of the western cirque continues through the cloud gaps.
    divide(x,z,[(194,-207,227),(287,-192,240),(349,-198,235),(417,-189,247),
                (496,-197,245),(568,-201,251),(641,-184,243),(710,-170,241)],53.)
    # Split ridges along the heath, then a long shoulder above the forest.
    divide(x,z,[(694,-185,237),(773,-167,251),(864,-178,248),(967,-195,247),
                (1038,-186,251),(1101,-194,243),(1169,-190,254),(1222,-171,252)],43.)
    divide(x,-z,[(775,-187,234),(854,-163,240),(907,-152,239),(972,-142,249),
                 (1017,-148,246),(1070,-151,253),(1118,-142,248),(1163,-133,244)],57.)
    divide(x,z,[(1064,46,267),(1153,31,272),(1183,24,269),(1244,26,277),
                (1314,47,273),(1366,35,266)],47.)
    # Shelter part of each ledge and expose cross-cutting fractures. Bound
    # the change even at the end of overlapping spurs.
    joint = abs(noise(x-.37*z+4.*ribs,z*.43,12.,1019))
    eroded = 1.31*teeth + .67*rock - 2.7*joint + .74*scree
    height[:] = prior + relief*13.*np.tanh((height-prior+exposure*eroded)/13.)

    # Preserve the full third-chapter trigger footprint, rig footings and approach.
    old = ROOT / "ch03/env"
    desc = json.loads((old / "lines.json").read_text(encoding="utf-8"))
    n = desc["nx"]*desc["nz"]
    source = np.fromfile(old / "relief.bin", "<f4", n).reshape(desc["nz"],desc["nx"])
    masks = np.fromfile(old / "relief.bin", "u1", 2*n, offset=4*n).reshape(2,*source.shape)
    oi = np.clip((z+ORIGIN[1]-desc["z0"]).astype(int),0,desc["nz"]-1)
    oj = np.clip((x+ORIGIN[0]-desc["x0"]).astype(int),0,desc["nx"]-1)
    join = 1.-smooth(14,24,np.hypot(x+9,z-2))
    height += (source[oi,oj]-height)*join
    granite = np.clip(.64 + .25*rock + .16*mass-flat*.43,0,1)
    rib = np.exp(-((x-352+.43*(z+110)+2*ribs)/7)**2)*smooth(111,135,-z)*(1-smooth(169,207,-z))
    rim = 1.-smooth(1.,1.18,r)
    granite = np.clip(granite+.82*talus+.57*wall+.37*apron+.68*rib+.49*rim,0,1)
    # Fragment tracks in stony sections, keep readable traces at the junctions.
    path = np.minimum(8,dist+smooth(-.65,.75,rock)*1.75)
    for px,pz,_ in NODES.values():
        path = np.minimum(path,dist+smooth(4,10,np.hypot(x-px,z-pz))*8)
    path = np.minimum(8, path+2.4*(1.-smooth(2,14,end)))
    path = path*(1.-join)+masks[0,oi,oj]*(8/255)*join
    granite = granite*(1.-join)+masks[1,oi,oj]/255*join
    # Water and ground share one elevation for collision, map and render. Water
    # has a separate bank constraint for walking, with no free supply trigger.
    lake = (r < 1.) & (join == 0.)
    height[lake] = lake_y
    # Signed bank mask: dry 0..127, water 128..255. A narrow linear band on
    # either side of the threshold makes the shoreline continuous between grid points.
    inner = np.interp(1.-r, [0.,.035,.33], [128.,171.,255.])
    depth = np.where(lake, inner, np.clip(127.-(r-1.)*1228.,0.,127.))/255.
    with (OUT / "relief.bin").open("wb") as out:
        height.astype("<f4").tofile(out)
        for channel in (path/8,granite,shelter,depth):
            np.rint(channel*255).astype("u1").tofile(out)
    data = {"x0":x0+int(ORIGIN[0]),"z0":z0+int(ORIGIN[1]),"nx":x.shape[1],"nz":x.shape[0],"lake_y":lake_y,"edges":edges}
    (OUT / "lines.json").write_text(json.dumps(data,indent=2)+"\n",encoding="utf-8")
    print("Bake",x.shape,"water cells", lake.sum())
    for a,b,kind,pts in edges:
        path = np.array(pts)-ORIGIN
        length = np.linalg.norm(np.diff(path,axis=0),axis=1).sum()
        print(a,b,round(length,2),path.round().astype(int).tolist())


if __name__ == "__main__":
    bake()
