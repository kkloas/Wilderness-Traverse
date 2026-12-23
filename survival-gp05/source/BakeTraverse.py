"""Bake the linked 04/05 terrain with Python 3, NumPy and .work/dem.npy (Copernicus N33 E107). X east, Z south, 1 m grid."""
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
    ("saddle", "teeth", "high", 280, [(154, -57, 3658), (212, -67, 3536), (270, -114, 3681), (315, -96, 3625)]),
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


def terrain_sampler():
    # Copernicus GLO-30, N33 E107. Read the verified float cache of Qinling.tif.
    dem = np.load(ROOT.parent / ".work/dem.npy", mmap_mode="r")
    if dem.shape != (3600, 3600):
        raise ValueError("Expected 1 arcsecond N33 E107 surface")

    def survey(column, row):
        i, j = np.floor(column).astype(int), np.floor(row).astype(int)
        if i.min()<0 or j.min()<0 or i.max()>=3599 or j.max()>=3599:
            raise ValueError("Survey extends beyond the N33 E107 tile")
        u, v = column-i, row-j
        return ((1.-u)*dem[j,i]+u*dem[j,i+1])*(1.-v) + ((1.-u)*dem[j+1,i]+u*dem[j+1,i+1])*v

    return survey


def pass_relief(survey, x, z, dist, grade, height, granite, grain, ribs):
    # Ground control at the west shoulder, saddle and east shoulder. The
    # crest is free to pass either side of the trail between control points.
    axis = np.interp(x, [85,142,181,211,248,270,328,360], [-29,-51,-69,-71,-110,-114,-98,-108])
    away = z-axis
    column = 2223.+.414*(x-211.)-.115*away
    row = 308.+away*.281 + .75*smooth(238.,276.,x)
    hill = 261.8+(survey(column,row)-3300.)/7.9
    # Open up the foot of the south face above the lower path. On the north
    # side the second watershed is seen across the intervening stream bed.
    apron = smooth(6.,53.,away)
    hill += apron*.56*np.maximum(0.,260.-hill)
    divide = z+199.+.21*(x-250.)+4.6*ribs
    wall = 274.+(survey(2221.+.43*(x-260.)-.08*divide,307.+.273*divide)-3300.)/5.7
    wall -= .24*np.maximum(0.,189.-x)+.19*np.maximum(0.,x-295.)
    northern = smooth(25.,83.,-away)*smooth(-123.,-168.,z)
    hill += (wall-hill)*northern
    # Projecting bedrock by the upper switch breaks the lip. The tread skirts
    # the backs of these outcrops, then crosses the divide above the hollow.
    nose = smooth(210.,242.,x)*(1.-smooth(259.,273.,x))
    hill += nose*(1.-smooth(1.,19.,abs(away+3.+2.1*ribs)))*(6.8+1.9*ribs)

    # Residual relief below the DEM spacing. Fractures cut obliquely through
    # the granite, exposing short outcrops separated by strips of finer debris.
    dz, dx = np.gradient(hill)
    slope = np.hypot(dx,dz)
    concave = np.gradient(dx, axis=1)+np.gradient(dz, axis=0)
    fracture = x+.44*z+2.7*ribs+.28*grain
    cross = z-.22*x
    bed = noise(fracture-167.,cross*.48,5.7,411)
    fault = noise(fracture-167.,cross*.24,14.,217)
    cleft = 1.-smooth(.012,.24,abs(fault+.18*bed))
    crag = smooth(.26,.91,slope+.19*bed-.26*concave)
    hill += (.53+.96*crag)*(.21*grain+.48*bed+.74*abs(bed)-1.39*cleft)
    hill += crag*(smooth(-.16,.03,bed+.12*grain)-.5)*1.45
    # Weak joints release narrow slabs. Only the headwalls carry long cuts.
    seam = abs(noise(fracture-126.,.27*cross,6.4,109)+.21*bed)
    rib = 1.-smooth(.03,.37,seam)
    hill += (northern+.65*nose)*(1.01*grain+2.24*fault+1.84*bed-3.35*rib)
    # Knock off single-cell spikes where a small joint crosses the steep
    # face, while retaining larger bedding steps and the surveyed crest.
    neighbours = (hill[1:-1,:-2]+hill[1:-1,2:]+hill[:-2,1:-1]+hill[2:,1:-1])*.25
    excess = neighbours-hill[1:-1,1:-1]
    hill[1:-1,1:-1] += .72*excess*smooth(.46,2.,abs(excess))
    # Blend to the existing survey outside this basin, respecting the spur
    # and both junctions. Limit the cut to a footpath and its broken verge.
    area = smooth(98.,155.,x)*(1.-smooth(298.,342.,x))
    area *= smooth(-295.,-216.,z)*(1.-smooth(-48.,15.,z))
    area *= smooth(15.,42.,np.hypot(x-110.,z+16.))
    area *= smooth(14.,29.,np.hypot(x-352.,z+110.))
    # The neighbouring stone river samples rock coverage before advancing
    # its original random sequence. Preserve its whole western margin.
    area *= 1.-smooth(275.,304.,x)*smooth(-98.,-64.,z)
    delta = hill-grade
    bank = np.maximum(0.,dist-1.24)*(.57+.47*crag+.14*bed)
    cut = grade+np.clip(delta,-bank,bank)
    hill += (cut-hill)*(1.-smooth(5.,16.,dist))
    height += area*smooth(1.25,2.95,dist)*(hill-height)
    # A continuous weathered surface at the head, narrow debris tongues in
    # the hollows, islands of turf on the more stable shoulders.
    rubble = smooth(.12,.66,.35*crag+.43*cleft+.42*concave+.16*grain+.26*bed+.29*ribs)
    stone = np.clip(.17+.64*crag+.61*rubble+.11*bed,0.,1.)
    granite += area*(stone-granite)


def eastern_slopes(survey, x, z, dist, height, granite, r, lake_y, ribs, scree):
    # The broad shoulder east of the teeth drains into several side gullies.
    # Register three changes of bearing, not the individual zigzags of the trail.
    col = 2411.+.182*(x-446.)+.036*(z+104.)
    knots = [2380,2409,2427,2445,2457,2469,2484,2505]
    row = np.interp(col,knots,[292,296,298,282,270,236,234,243])
    across = z+np.interp(x,[346,451,527,611,702,828],[111,91,114,129,97,118])
    sample = survey(col,row+.203*across)
    # Retain the relative height of neighbouring spurs and the long descent
    # from the granite divide to the sheltered lower traverse.
    datum = np.interp(col,knots,[3210,3505,3488,3402,3315,3263,3220,3228])
    ridge = 270.+(sample-datum)*.158
    ridge -= 10.*smooth(25.,205.,across)
    ridge += 7.*smooth(80.,165.,-across)

    # Rotate a continuous bowl below the real Taibai crest. Map the deep
    # recess onto the east wall, leaving a low outlet towards the stone sill.
    u,v = x-916.,z-23.
    bowl = survey(2740.-.172*v+.034*u,144.+.149*u+.026*v)
    cirque = lake_y+(bowl-3418.)*.157
    outlet = smooth(33.,117.,v)*(1.-smooth(31.,135.,abs(u)))
    cirque -= 33.*outlet
    cirque += smooth(118.,255.,u)*(265.-.056*v-cirque)*.52
    cirque = np.maximum(cirque,lake_y+1.95+smooth(1.15,1.92,r)*6.-smooth(1.9,3.2,r)*58.)
    basin = smooth(711.,850.,x)
    target = ridge + basin*(cirque-ridge)

    # Fluted rock faces terminate in talus. Only the short-wavelength
    # fractures are synthetic. Their scale and exposure follow the source slope.
    dz, dx = np.gradient(target)
    steep = np.hypot(dx,dz)
    hollow = np.gradient(dx,axis=1)+np.gradient(dz,axis=0)
    strike = x-790.+.43*z+2.38*ribs+.72*scree
    cut = noise(strike,.39*z,12.8,4523)
    chip = noise(.6*strike,.52*z,2.5,3191)
    joint = 1.-smooth(.015,.28,abs(cut+.14*chip))
    ledge = smooth(.19,.73,steep-.15*hollow+.13*scree)
    target += (1.01+1.62*ledge)*(.62*chip+.64*scree-1.45*joint)
    target += ledge*(1.38*abs(cut)+.62*chip-1.64*smooth(.17,.34,cut))

    # Register the playable survey without carrying the flat road out to
    # the crest. Leave the approach to the false spur and the slab RNG intact.
    mask = smooth(384.,465.,x)*(1.-smooth(1177.,1258.,x))
    mask *= smooth(-307.,-204.,z)*(1.-smooth(202.,315.,z))
    mask *= smooth(12.,38.,np.hypot(x-377.,z+169.))
    mask *= smooth(105.,151.,np.hypot(x-1258.,z+100.))
    mask *= smooth(89.,128.,np.hypot(x-1085.,z-228.))
    mask *= smooth(0.,31.,np.maximum(abs(x-912.)-78.,abs(z+128.)-68.))
    # Shoreline cells, the drinking point and the upper viewing cone retain
    # the original survey. The low trail must stay behind the sill.
    # The last nonzero bank byte falls at r = 1 + 126.5 / 1228.
    mask *= smooth(1.13,1.48,r)
    window = smooth(785.,819.,x)*(1.-smooth(913.,978.,x))
    window *= smooth(-136.,-112.,z)*(1.-smooth(-36.,8.,z))
    mask *= 1.-window
    mask *= 1.-smooth(613.,677.,x)*(1.-smooth(807.,858.,x))*smooth(14.,55.,z)*(1.-smooth(93.,127.,z))
    mask *= smooth(2.6,7.9,dist)
    allowance = np.minimum(48.,.84*np.maximum(0.,dist-2.3))
    delta = allowance*np.tanh((target-height)/np.maximum(.01,allowance))
    height += mask*delta
    stone = np.clip(.16+.69*ledge+.42*joint+.27*hollow+.23*scree+.15*chip,0.,1.)
    # The existing slab spawner consumes the exact rock coverage at the
    # western edge of the dense field before drawing its next random number.
    granite += mask*smooth(421.,450.,x)*(stone-granite)


def cirque_spurs(x, z, dist, height, granite, r, lake_y, ribs, chips):
    # Off-route northern headwall. Inherit the broad DEM slope, carry the
    # exposed ribs down to the water, and leave the western lip open.
    u, v = x-916., z-23.
    north = -v+.17*u
    mask = smooth(33.,65.,north)*(1.-smooth(87.,134.,north))
    mask *= smooth(-83.,-36.,u)*(1.-smooth(60.,98.,u))
    mask *= smooth(1.13,1.53,r)*smooth(9.,32.,dist)
    # A long shoulder, a broken prow and a lower saddle. Fractures splay
    # out at the foot, leaving narrow grass benches between the runs.
    run = u+.38*v+2.6*ribs+.73*chips
    ledge = north-79.+.34*run+3.8*ribs+1.1*chips
    peak = np.interp(run,[-97,-62,-42,-18,-8,9,31,66], [6,16,33,23,29,19,27,9])
    groove = np.minimum(abs(run+28.), abs(run-2.-.13*ledge))
    flank = 1.-smooth(1.,6.+.07*np.maximum(0.,-ledge),groove)
    cut = 1.-smooth(.35,2.7,abs(run+49.+.12*ledge))
    tooth = .9*chips+1.6*ribs-2.7*cut-6.1*flank
    shelf = peak-.27*abs(ledge)+tooth+3.*smooth(-8.,-4.,ledge)
    delta = np.maximum(0.,lake_y+shelf-height)
    height += mask*delta
    granite += mask*(np.clip(.72+.22*chips+.14*ribs-.45*flank,.08,.99)-granite)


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

    # At riding height west of the upper pass, a lone dome hid the plateau.
    # Continue its cap as a slanting bed with a broken lip above the cirque.
    u, v = x-744., z+69.
    shoulder = (1.-smooth(.40,1.,np.hypot(u/52.,v/49.)))*smooth(18.,28.,dist)
    seam = u-.37*v+1.6*ribs+.53*scree
    bench = 276.-.083*abs(v+4.)-.15*abs(seam)+.36*gullies+.44*rock
    bench -= 3.7*smooth(6.,11.,-seam)+2.5*smooth(16.,19.,-seam)
    height += shoulder*(bench-height)

    granite_blade = np.zeros_like(height)
    # Long, asymmetric rock walls behind the traverse and the lake. The lip
    # is broken along strike and the chutes flare on the way down. Keep the
    # shore, survey stations, cairns and the shared descent approach intact.
    wall_mask = relief*smooth(105.,135.,np.hypot(x-1258.,z+100.))
    wall_mask *= smooth(89.,125.,np.hypot(x-1085.,z-228.))
    def headwall(along, across, sections):
        steps, axes, tops = zip(*sections)
        depth = across-np.interp(along,steps,axes)+3.7*ribs+1.55*scree
        end = np.maximum(steps[0]-along,along-steps[-1])
        weight = wall_mask*(1.-smooth(23.,88.,np.maximum(abs(depth),end*1.3)))
        run = along+.39*depth+2.8*joints+1.3*scree
        joint = abs(noise(run,depth*.18,14.,6431))
        channel = 1.-smooth(.03,.26+.003*abs(depth),joint)
        peak = np.interp(along,steps,tops)+.82*gullies+1.4*rock
        peak -= .43*abs(depth)+.39*np.maximum(depth,0.)+6.*smooth(2.,8.,depth)
        peak -= channel*(2.+.23*abs(depth))+3.4*smooth(10.,15.,depth+3.1*rock)
        lift = np.maximum(0.,peak-height)
        height[:] += weight*lift
        np.maximum(granite_blade,weight*smooth(1.,9.,lift)*(.84+.16*channel),out=granite_blade)

    headwall(x,z,[(965,-144,265),(1024,-155,306),(1041,-151,300),(1057,-132,286),
                  (1083,-122,307),(1118,-112,293),(1161,-138,254)])
    headwall(z,-x,[(-52,-1186,259),(11,-1180,280),(46,-1156,309),(61,-1140,291),
                   (82,-1147,300),(124,-1134,273),(149,-1077,246)])

    # Two rills run across the windward slope. The tread is left as a
    # stone ford. Their incised sections resume below it in the fir grove.
    # World coordinates also used by TraverseRocks for the broken stone lips.
    px, pz = x+ORIGIN[0], z+ORIGIN[1]
    u = pz+1042.
    slide = px-.52*u-1.22*np.sin(.22*u)
    channel = np.minimum(abs(slide-1281.),abs(slide-1307.))
    fan = (1.-smooth(12.,27.,abs(u)))*smooth(2.1,5.8,dist)
    cut = (1.-smooth(.24,3.1,channel))*(.94+.27*scree)
    height += fan*(.31*(1.-smooth(.45,1.,abs(channel-4.)))-cut)

    # Lower pass. A broken shoulder stands above a rock tongue reaching
    # the edge of the grassy inside bend. Its flanks descend at different
    # angles. Keep the low entry's view of the lake obstructed by the lip.
    u, v = px-1353., pz+818.
    fold = u+.49*v+2.15*np.sin(.16*v)+.47*ribs
    lip = v+9.-.21*u+1.7*joints+.45*rock
    crest = 259.-.13*abs(fold)+1.28*gullies+.8*rock
    crest += 5.2*(1.-smooth(3.,15.,abs(fold+15.)))
    crest -= .24*abs(lip)+.38*np.maximum(0.,lip)
    crest -= 4.8*smooth(-4.,-1.,lip)+3.7*smooth(3.,6.,lip)
    chute = 1.-smooth(1.5,6.4,abs(fold))
    crest -= (2.9+1.6*scree)*chute
    bank = (1.-smooth(.39,1.,np.hypot((u-7.)/69.,(v+13.)/46.)))*smooth(2.45,12.,dist)
    height += bank*(crest-height)
    gravel = bank*chute

    # The high back wall faces both the overlook and the water stop.
    # Fractures radiate from the east shore. Shoulders of two ribs throw
    # the intervening gully into shade, leaving the southern outlet open.
    theta = np.arctan2((pz+884.)/54., (px-1612.)/73.)
    arc = smooth(-1.64,-1.22,theta)*(1.-smooth(.18,.68,theta))
    rock_wall = arc*smooth(1.06,1.23,r)*(1.-smooth(1.34,1.78,r))*smooth(3.8,12.,dist)
    crack = theta+.37+.092*scree+.041*teeth
    facets = 1.-smooth(.036,.29,abs(crack+.44))
    facets += .87*(1.-smooth(.025,.22,abs(crack-.19)))
    rim_line = lake_y+28.+17.*facets+1.48*gullies
    rim_line -= 6.7*smooth(1.31,1.45,r+.04*rock)
    height += rock_wall*np.maximum(0.,rim_line-height)
    mouth = 1.-smooth(.3,1.,np.hypot((px-1657.)/43.,(pz+811.)/51.))
    height += mouth*smooth(1.06,1.32,r)*off*np.minimum(0.,lake_y+2.55+.5*rock-height)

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
    granite = np.maximum(granite,shoulder*(.77+.16*smooth(.01,.62,abs(rock))))
    granite = np.maximum(granite,granite_blade)
    granite = np.maximum(granite,np.maximum(rock_wall,np.maximum(gravel,fan*np.minimum(cut,1.))*.92))
    # Fragment tracks in stony sections, keep readable traces at the junctions.
    path = np.minimum(8,dist+smooth(-.65,.75,rock)*1.75)
    # Leave all other chapters, the low trail and the two seam buffers intact.
    west = np.s_[-298-z0:-z0+18, 95-x0:346-x0]
    wx, wz = x[west], z[west]
    chips = noise(wx-190.+.36*wz,wz*.78,2.6,713)+.54*noise(wx-190.,wz,1.48,719)
    survey = terrain_sampler()
    pass_relief(survey, wx, wz, dist[west], grade[west], height[west], granite[west], chips, ribs[west])
    east = np.s_[-310-z0:318-z0, 381-x0:1261-x0]
    eastern_slopes(survey, x[east], z[east], dist[east], height[east], granite[east],
                   r[east], lake_y, ribs[east], scree[east])
    bowl = np.s_[-138-z0:24-z0, 822-x0:1024-x0]
    cirque_spurs(x[bowl], z[bowl], dist[bowl], height[bowl], granite[bowl],
                 r[bowl], lake_y, ribs[bowl], scree[bowl])
    # Set the two off-trail shoulders back below the summit. Move each
    # rocky crown with its flanks so that channels survive at the top.
    west_drop = 20.*(1.-smooth(32.,107.,np.hypot(x-208.,z+190.)))
    # The eastern fade ends before the 105 m patch read by BakeDescent.
    east_drop = 10.*(1.-smooth(51.,120.,np.hypot(x-1040.,z+18.)))
    height -= (west_drop+east_drop)*smooth(9.,28.,dist)*smooth(1.12,1.36,r)
    crossing = smooth(120.,151.,x)*(1.-smooth(275.,307.,x))*(1.-smooth(2.,6.,high_dist))
    path -= crossing*(.72+.19*scree)*(path-dist)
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
    sx, sz, summit = NODES["peak"]
    assert height[np.hypot(x-sx,z-sz)>8.].max() < (summit-1480.)/7.9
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
