"""Bake chapter 06 with Python 3, NumPy and .work/dem.npy. Controls are east, north and simulated metres."""
import json
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "ch06"
ORIGIN = np.array([1954., -1007.])
X0, Z0, NX, NZ = 1750, -1837, 961, 997

# Only the first two points depend on the finished summit, including its uneven floor.
NODES = {
    "peak": (0., 0., 3740), "gate": (3.2, -6., 3740), "sky": (118, 0, 3510),
    "fork": (215, 135, 3150), "slabs": (229, 253, 2865), "woods": (365, 242, 2840),
    "join": (322, 337, 2600), "birch": (445, 444, 2280), "valley": (559, 648, 1700)
}
# Rounded plan bends. Split and join only at the named nodes. The first
# approach is visible through the gate before leaving chapter 05.
LEGS = [
    ("peak", "gate", "common", []),
    ("gate", "sky", "common", [(12, -22), (30, -33), (58, -32), (75, -44.4846), (99, -30)]),
    ("sky", "fork", "common", [(145, 13), (148, 46), (195.0261, 65), (177, 90), (205, 112)]),
    ("fork", "slabs", "high", [(193, 161), (197, 184), (232.1503, 206), (216, 230)]),
    ("slabs", "join", "high", [(266, 270), (266, 311.0878), (304, 314)]),
    ("fork", "woods", "low", [(256, 147), (269, 177), (303, 193), (338, 173.4711), (367, 194)]),
    # Approach the saddle from the south. A west-facing entry forces a
    # U-turn as soon as the front wheel reaches the shared eastbound tread.
    ("woods", "join", "low", [(403, 262), (427.5697, 295), (394, 315), (355, 305), (325, 313)]),
    ("join", "birch", "common", [(331, 348), (353, 352), (366, 386.687), (407, 380), (420, 411)]),
    ("birch", "valley", "common", [(454, 475), (497, 495), (544, 531), (577, 551),
        (585.7712, 572), (559, 580), (559, 598), (567, 617), (559, 636)])
]


def smooth(a, b, t):
    t = np.clip((t-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def field(x, n, scale, seed):
    # Hash a whole lattice per octave. The same seed is independent of array bounds.
    table = np.random.default_rng(seed).uniform(-1., 1., (512, 512)).astype("f4")
    x, n = x/scale, n/scale
    i, j = np.floor(x).astype("i4"), np.floor(n).astype("i4")
    u, v = smooth(0., 1., x-i), smooth(0., 1., n-j)
    return (((1.-u)*table[j, i]+u*table[j, i+1])*(1.-v)
            + ((1.-u)*table[j+1, i]+u*table[j+1, i+1])*v).astype("f4")


def path(a, b, bends):
    # Ease each hairpin with a quadratic arc, keeping branch mouths at their surveyed points.
    raw = np.array([NODES[a][:2], *bends, NODES[b][:2]], dtype=float)
    points = [raw[0]]
    turns = []
    for prev, p, nxt in zip(raw, raw[1:], raw[2:]):
        left, right = prev-p, nxt-p
        left *= min(.36, 14./np.linalg.norm(left))
        right *= min(.36, 14./np.linalg.norm(right))
        angle = 1.+left@right/(np.linalg.norm(left)*np.linalg.norm(right))
        turns.append((len(points)+3, angle))
        for t in np.linspace(0., 1., 7):
            points.append(p+(1.-t)**2*left+t*t*right)
    points.append(raw[-1])
    xy = np.round(points, 4)
    chain = np.r_[0., np.cumsum(np.linalg.norm(np.diff(xy, axis=0), axis=1))]
    length = chain[-1]
    # Settle the bicycle before a turn or a junction. Integrate the remaining
    # descent over the straights instead of interpolating a steep chord across a bend.
    s = np.linspace(0., length, int(np.ceil(length*4.))+1)
    rate = (.43+.57*smooth(1., 11., s))*(.43+.57*smooth(1., 11., length-s))
    for i, angle in turns:
        rate *= 1.-.27*min(1., angle)*np.exp(-((s-chain[i])/5.5)**2)
    if b == "valley":
        # The path follows the bank before crossing it, then bends past
        # the orchard. Measure the culvert station on the actual polyline.
        span = np.interp(NODES[b][1]-60., xy[:, 1], chain)
        rate *= .15+.85*smooth(31., 41., length-s)
        rate *= .15+.85*smooth(3., 8., abs(s-span))
    fall = np.r_[0., np.cumsum((rate[:-1]+rate[1:])*.5)]
    # Add grade breaks on existing straight spans. Leave QA waypoints at
    # least two metres apart so the rider can pass them without a dead stop.
    extra = [4., length-4.] if bends else []
    if b == "valley":
        extra.extend([span-5., span+5., length-36.])
    cuts = [k for k in extra if np.min(abs(chain-k))>2.]
    if cuts:
        dense = np.sort(np.r_[chain, cuts])
        xy = np.column_stack([np.interp(dense, chain, c) for c in xy.T])
        chain = dense
    alt = NODES[a][2]+(NODES[b][2]-NODES[a][2])*np.interp(chain, s, fall)/fall[-1]
    return np.column_stack([xy, (alt-1480.)/7.9])


def sample(grid, x, z):
    # Same diagonal as Ridge.gd and HeightMapShape3D.
    i, j = np.floor(x).astype(int), np.floor(z).astype(int)
    u, v = x-i, z-j
    a, b, c, d = grid[j, i], grid[j, i+1], grid[j+1, i], grid[j+1, i+1]
    return np.where(u+v < 1., a+(b-a)*u+(c-a)*v, d+(c-d)*(1.-u)+(b-d)*(1.-v))


def benches(x, n):
    # Blend neighbouring grades at turns. Only nearby segments affect the tread.
    dist = np.full_like(x, 80.)
    grade = np.zeros_like(x)
    weights = np.zeros_like(x)
    shelter = np.zeros_like(x)
    edges = []
    for a, b, kind, bends in LEGS:
        route = path(a, b, bends)
        edges.append([a, b, kind, np.round(route[:, :2]*[1., -1.]+ORIGIN, 4).tolist()])
        for p, q in zip(route, route[1:]):
            indices = (np.array([p[:2], q[:2]])*[1., -1.]+ORIGIN-[X0, Z0]).astype(int)
            i, j = indices.min(axis=0)-54
            k, l = indices.max(axis=0)+55
            sl = np.s_[j:l, i:k]
            u, v = x[sl]-p[0], n[sl]-p[1]
            dx, dn, dy = q-p
            t = np.clip((u*dx+v*dn)/(dx*dx+dn*dn), 0., 1.)
            d = np.hypot(u-t*dx, v-t*dn)
            w = (1.-smooth(32., 52., d))/(1.3+d*d)**1.83
            dist[sl] = np.minimum(dist[sl], d)
            grade[sl] += (p[2]+dy*t)*w
            weights[sl] += w
            shelter[sl] += w*{"high": .19, "low": .93, "common": .5}[kind]
    grade /= np.maximum(weights, 1e-13)
    shelter = np.where(weights > 0., shelter/np.maximum(weights, 1e-13), .5)
    return edges, dist, grade, shelter


def outlet(terrain, x, n, dist, grade, mass, rib, joint):
    # A small grass saddle at the confluence falls into a V-shaped side valley.
    # Retain a wooded rim on the right and the broken rock wall on the left.
    jx, jn, alt = NODES["join"]
    vx, vn, end = NODES["valley"]
    top, bottom = (alt-1480.)/7.9, (end-1480.)/7.9
    eye = np.array([430.-jx, vn-jn])
    length = np.linalg.norm(eye)
    dx, dn = eye/length
    forward, side = (x-jx)*dx+(n-jn)*dn, (x-jx)*dn-(n-jn)*dx
    grass = np.hypot(side/29., forward/20.)
    pad = top-.16*forward-.012*side+.16*joint
    terrain += (1.-smooth(.46, 1.45, grass))*smooth(2., 8., dist)*(pad-terrain)
    axis = side+smooth(15., 90., forward)*(9.*np.sin(.026*forward)+4.*rib)
    span = np.clip(forward/length, 0., 1.)
    # The valley widens into a narrow floodplain just below the road bend.
    # Keep both shoulders of the bend visible from an eye on the turf lip.
    plain = smooth(145., 284., forward)*(1.-smooth(24., 56., abs(side)))
    base = top+(bottom-top)*span-24.*np.sin(np.pi*span)-6.*plain
    slope = .58*np.hypot(axis, 2.)+smooth(3., 32., abs(axis))*(2.2*joint+3.8*rib)
    folds = side+.47*forward+9.*mass
    slope += smooth(13., 43., abs(side))*(6.*np.sin(.119*folds)+4.*mass)
    slope *= 1.-.93*plain
    width = 31.+84.*smooth(0., 206., forward)
    mask = (1.-smooth(.37, 1., abs(side)/width))*smooth(1., 8., forward)
    mask *= (1.-smooth(length-15., length+59., forward))*smooth(2.4, 8.+12.*smooth(20., 50., abs(side)), dist)
    terrain += mask*(base+slope-terrain)
    lip = smooth(1.8, 4.7, dist)*(1.-smooth(5., 14., abs(side)))*(1.-smooth(8., 15., forward))
    terrain += lip*smooth(1., 3., forward)*np.minimum(0., top-.32*forward-terrain)
    # Beyond the terminal gate a lateral road runs west behind a spur. Its
    # surface is cut into the same mesh under the distant bend and the crossing.
    road = vn-32.*smooth(0., 82., 430.-x)+66.*smooth(0., 93., 348.-x)
    delta = n-road
    road_y = bottom+.023*np.maximum(vx-x-31., 0.)+.012*np.maximum(x-vx-18., 0.)
    bench = road_y+.013*abs(delta)+.045*np.maximum(0., delta-7.)
    bench += smooth(7., 45., abs(delta))*(.82*rib+.43*joint+.95*mass)
    extent = smooth(198., 254., x)*(1.-smooth(680., 738., x))
    fields = smooth(437., 520., x)*(1.-smooth(633., 692., x))
    width = 37.+fields*(34.+97.*smooth(-17., 11., delta))+smooth(0., 31., delta)*(1.-fields)*48.
    lock = 1.-smooth(.27, 1., abs(delta)/width)
    lock *= extent*smooth(2., 14., dist)
    terrain += lock*(bench-terrain)
    # Smooth the two road shoulders near the final marker, preserving the
    # last few metres of grade up to the actual crossing.
    crossing = (1.-smooth(2.65, 11., abs(delta)))*extent
    terrain += crossing*smooth(1.5, 6., dist)*(road_y-terrain)
    # The culvert spans the stream. Water and stones remain cosmetic, with
    # an unbroken driveable strip across the centre. Flow is towards the west.
    u, v = x-vx, n-(vn-60.)
    creek = v+(.36*u+1.1*np.sin(.29*u))*smooth(3., 22., u)-.068*u*smooth(5., 15., -u)
    bed = grade[int(ORIGIN[1]-vn+60.-Z0), int(ORIGIN[0]+vx-X0)]-.90+.026*u
    bed += .19*u*smooth(5., 26., u)
    face = bed+.16*np.abs(creek)+smooth(.92, 3.7, abs(creek))*.83
    stream = smooth(2.1, 3.5, abs(u))*(1.-smooth(43., 57., u))*smooth(-38., -21., u)
    stream *= (1.-smooth(1.67, 7., abs(creek)))*smooth(1.8, 3.4, dist)
    terrain += stream*(face-terrain)
    # Cut two sight windows across the spurs. Constrain only rock away from
    # the riding line, retaining the fork and the distinct grades of each route.
    # At the second fir bend the rider already faces the granite shoulder.
    notch = (374.5, 310.)
    lookout = 1480.+7.9*sample(terrain, ORIGIN[0]+notch[0]-X0, ORIGIN[1]-notch[1]-Z0)
    for start, target, radius in [(NODES["slabs"], "join", 17.), (NODES["woods"], "slabs", 17.),
                                  ((*notch, lookout), "slabs", 23.)]:
        sx, sn, a = start
        ex, en, b = NODES[target]
        dx, dn = ex-sx, en-sn
        length = np.hypot(dx, dn)
        s = ((x-sx)*dx+(n-sn)*dn)/length
        tangent = ((x-sx)*dn-(n-sn)*dx)/length
        fall = (a+(b-a)*np.clip(s/length, 0., 1.)-1480.)/7.9
        cleft = smooth(0., 23., np.minimum(s, length-s))
        cap = fall-cleft*(4.+1.12*rib)+.09*abs(tangent)
        blend = (1.-smooth(.34, 1., abs(tangent)/radius))*smooth(2., 7., dist)
        terrain += blend*smooth(-2., 2., np.minimum(s, length-s))*np.minimum(0., cap-terrain)
    return abs(delta), extent


def north_face(terrain, x, n, dist, bank, road, extent, shelter, grit):
    # One continuous Copernicus GLO-30 N33 E107 swath from the summit
    # (column 2754, row 162) down the northwest flank to the valley (2508,75).
    # Rotate and compress the swath to fit the fictional descent and its two arms.
    dem = np.load(ROOT.parent / ".work/dem.npy", mmap_mode="r")
    if dem.shape != (3600, 3600):
        raise ValueError("Expected 1 arcsecond N33 E107 surface")
    col = 2754.-.164*x-.238*n
    row = 162.-.185*x+.025*n
    i, j = np.floor(col).astype(int), np.floor(row).astype(int)
    u, v = col-i, row-j
    elev = (dem[j,i]*(1.-u)+dem[j,i+1]*u)*(1.-v) + (dem[j+1,i]*(1.-u)+dem[j+1,i+1]*u)*v
    surface = (elev-1480.)/7.9

    # Limit the broad elevation correction separately. Preserve the measured
    # relief of the intervening spurs and gullies at scales below the valley width.
    delta = surface-terrain
    broad = delta
    for axis in (0, 1, 0, 1):
        pad = [(0, 0), (0, 0)]
        pad[axis] = (25, 24)
        sums = np.cumsum(np.pad(broad, pad, mode="edge"), axis=axis, dtype=float)
        broad = (sums[49:]-sums[:-49] if axis == 0 else sums[:,49:]-sums[:,:-49])/49.
    change = .83*(delta-broad)+24.*np.tanh(broad/36.)
    # Small breaks in exposed rock run obliquely down the steepest faces.
    dz, dx = np.gradient(surface)
    cliff = smooth(.29, .88, np.hypot(dx, dz))*smooth(108., 222., terrain)
    joints = field(x+.42*n+1.14*grit, .43*n-.14*x, 5.6, 5311)
    change += .23*grit+cliff*(1.05*joints+.53*grit-1.41*(1.-smooth(.06, .31, abs(joints))))

    # Descent.canopy uses nearest shelter and interpolated terrain. Keep every
    # triangle inside its original forest regime so the seeded trunk positions
    # and roadside collision proxies do not change when an outer spur moves.
    wx, wz = x+ORIGIN[0], ORIGIN[1]-n
    limit = 226.+24.*shelter/255.+8.5*(np.sin(.073*wx+.028*wz)+.63*np.cos(.122*wz-.04*wx))
    def minimum(grid):
        windows = np.lib.stride_tricks.sliding_window_view(np.pad(grid, 1, mode="edge"), (3, 3))
        return windows.min(axis=(-2, -1))
    bare = minimum(terrain)+minimum(-limit)-6.5
    forest = minimum(limit)+minimum(-terrain)-29.5
    room = np.maximum(0., np.maximum(bare, forest))
    # Retain small outcrops on the exposed side of the treeline. The maximum
    # of smooth(0,14,r)/r is 1.125/14, so the shift stays below room.
    amplitude = np.minimum(28., 5.+.46*room)
    change = smooth(0., 14., room)*amplitude*np.tanh(change/amplitude)

    # Protect the shared courtyard and all of the chapter 05 preview strip,
    # the road, stream and farm buildings, and the descending dry channel.
    weight = smooth(105., 146., np.hypot(x, n))*smooth(0., 39., np.maximum(abs(x-42.)-124., n-24.))
    weight *= smooth(9., 53., dist)*smooth(7., 62., abs(bank))
    weight *= 1.-extent*(1.-smooth(17., 76., road))
    weight *= smooth(1., 1.64, np.hypot((x-559.)/90., (n-656.)/128.))
    # Keep the notch from the fir bend to the slabs, the two branch
    # sight lines and the view down to both shoulders of the road bend.
    for a, b in [(NODES["slabs"], NODES["join"]), (NODES["woods"], NODES["slabs"]),
                 ((374.5, 310.), NODES["slabs"]), (NODES["join"], (419., 648.))]:
        dx, dn = b[0]-a[0], b[1]-a[1]
        t = np.clip(((x-a[0])*dx+(n-a[1])*dn)/(dx*dx+dn*dn), 0., 1.)
        width = 9.+29.*t if a == NODES["join"] else 13.
        gap = np.hypot(x-a[0]-t*dx, n-a[1]-t*dn)
        weight *= smooth(width, width+27., gap)
    terrain += weight*change


def bake():
    previous = ROOT / "ch04"
    info = json.loads((previous / "lines.json").read_text(encoding="utf-8"))
    shape = (info["nz"], info["nx"])
    count = int(np.prod(shape))
    old = np.fromfile(previous / "relief.bin", "<f4", count).reshape(shape)
    masks = np.fromfile(previous / "relief.bin", "u1", count*4, offset=4*count).reshape(4, *shape)
    for key in ("peak", "gate"):
        east, north, _ = NODES[key]
        y = sample(old, ORIGIN[0]+east-info["x0"], ORIGIN[1]-north-info["z0"])
        NODES[key] = (east, north, 1480.+7.9*y)

    z, x = np.mgrid[Z0:Z0+NZ, X0:X0+NX].astype("f4")
    x -= ORIGIN[0]
    n = ORIGIN[1]-z
    along, cross = (x+n)*.70710678, (x-n)*.70710678
    mass = field(along, cross, 84., 5301)
    rib = field(along+.41*cross+8.*mass, cross, 32., 5302)
    joint = field(along+5.*rib, cross-.47*along, 11., 5303)
    grit = field(x, n, 4., 5304)
    # The high shoulder hooks east before turning north. Short rock ribs separate
    # the open western spur from the long, sheltered eastern switchbacks.
    spine = np.interp(along, [-200, 0, 45, 84, 247, 341, 466, 629, 853],
                      [-130, 6, 86, 83, 56, -17, -11, 1, -63])
    axial = np.interp(along, [-200, 0, 83, 136, 247, 341, 466, 629, 810, 853, 1060],
                      [222, 286, 258, 246, 213, 177, 144, 101, 39, 28, 8])
    crown = cross-spine-8.*mass-3.*rib
    ledge = smooth(65., 108., along)*(1.-smooth(345., 470., along))
    cut = np.maximum(0., -crown-12.-3.*joint)
    plateau = axial-.095*abs(crown)-.20*cut*ledge
    plateau -= (4.7*smooth(0., 5., cut)+3.9*smooth(28., 32., cut))*ledge
    plateau += 11.*mass+4.3*rib+1.7*joint+.49*grit
    plateau -= 21.*smooth(64., 150., abs(crown))*(1.-smooth(230., 460., along))
    # A second spine above the wooded fork casts a scalloped shadow into the ravine.
    flank = cross-106.-12.*np.sin(.031*along)-9.*rib
    plateau += 28.*np.exp(-(flank/55.)**2)*smooth(232., 355., along)*(1.-smooth(447., 552., along))
    # Dry ravine between the descending bench and an opposite wall. The channel
    # floor drops continuously towards the north-east, independent of rock noise.
    centre = -125.+16.*np.sin(.023*along)-54.*smooth(520., 792., along)
    bank = cross-centre
    floor = np.interp(along, [-200, 0, 195, 370, 512, 708, 834, 1080],
                      [240, 223, 161, 110, 76, 40, 18, 7])
    wall = .41*(np.hypot(bank, 4.)-4.)+.19*np.maximum(0., -bank-7.)
    wall += smooth(2., 42., abs(bank))*(10.*mass+4.*rib+1.3*joint+.36*grit)
    west = smooth(0., 128., -bank)
    opposite = np.minimum(floor, 133.)+36.+63.*np.sin(.006*along+.4)**2+23.*mass+8.*rib+3.*joint
    opposite -= .15*np.maximum(0., -bank-265.)
    plateau += west*(opposite-plateau)
    weight = (1.-smooth(14., 111., abs(bank)))*smooth(-55., 180., along)
    terrain = plateau+weight*(floor+wall-plateau)
    # Preserve an uneven silhouette off both sides of the valley.
    east = smooth(125., 302., cross)
    eastern = np.interp(along, [-180, 0, 190, 340, 555, 850], [161, 181, 174, 154, 116, 69])
    terrain += east*(eastern+16.+39.*np.sin(.008*along+.005*cross)**2+27.*mass+7.*rib+2.*joint-terrain)
    terrain += (1.-smooth(-205., -23., along))*(217.+35.*mass+12.*rib+3.*joint-terrain)
    # Keep the shoulder below the summit even where different ridges overlap.
    cap = 280.-19.*smooth(40., 380., abs(cross))+2.3*mass+1.8*rib
    terrain = cap-np.logaddexp(0., (cap-terrain)*.18)/.18

    edges, dist, grade, shelter = benches(x, n)
    # Separate visual track width from the collision bench. Rock aprons and
    # weathered ground remain visible between bends, including in the alternate fork.
    margin = smooth(1.53+.14*grit, 30.+4.*rib, dist)
    # Keep the final road shoulder from raising the bed of the neighbouring ravine.
    margin += (1.-margin)*(1.-smooth(3., 18., abs(bank)))*smooth(5., 15., dist)
    off = smooth(.95, 6., dist)
    texture = off*(.53*joint+.22*grit)+.046*np.sin(.56*x+.82*n)*smooth(.24, 2.6, dist)
    terrain = grade+margin*(terrain-grade)+texture*smooth(2., 8., abs(bank))
    road, extent = outlet(terrain, x, n, dist, grade, mass, rib, joint)
    alpine = smooth(133., 260., terrain)
    granite = np.clip(.18+.54*alpine+.22*joint+.16*rib+.08*grit+.24*ledge*smooth(3., 12., cut), 0., 1.)
    # A long granite tongue interrupts the fir belt on the short western branch.
    sx, sn, _ = NODES["slabs"]
    fan = 1.-smooth(10., 44., np.hypot(x-sx-.22*(n-sn)+5.*joint, .51*(n-sn)))
    granite = np.maximum(granite, fan*(.74+.12*rib+.08*grit))
    # Thin, gently tilted sheets continue under the wheels. Their raised
    # faces, fractured edges and wear are part of the solid 1 m terrain.
    fx, fn, _ = NODES["fork"]
    left = .763*(n-fn)-.646*(x-fx)
    across = .646*(n-fn)+.763*(x-fx)
    tongue = smooth(.5, 4., left)*(1.-smooth(29., 56., left))
    tongue *= 1.-smooth(3., 10., abs(across+1.2*rib))
    apron = np.hypot((x-sx)*.86, (n-sn)*.68)
    sheets = np.maximum(tongue, 1.-smooth(28., 46., apron+4.*rib))
    strike = .59*x-.81*n+1.2*joint
    seam = np.abs(np.sin(.72*strike))
    terrain += sheets*(.055*seam+.021*grit-.024)
    granite = np.maximum(granite, sheets*(.82+.05*joint+.022*grit))
    cover = .26+.53*(1.-alpine)+.1*mass+.08*rib
    shelter = np.clip(cover+(shelter-.5)*(1.-smooth(8., 51., dist)), 0., 1.)
    wear = dist+(.62+.94*alpine)*smooth(-.65, .8, joint+.5*grit)
    wear = np.minimum(wear, dist+.16+.96*smooth(28., 65., np.hypot(x-fx, n-fn)))
    for px, pn, _ in NODES.values():
        wear = np.minimum(wear, dist+8.*smooth(4., 11., np.hypot(x-px, n-pn)))
    wear = np.minimum(8., wear*(1.-.26*smooth(754., 850., along)))
    wear = np.minimum(wear, np.maximum(0., road-1.82)+8.*(1.-extent))
    # Use the exact rock platform, the western approach and all four mask bytes
    # at the handoff. Ease out faster on the new trail than on the old cliff.
    radius = np.hypot(x, n)
    shared = radius < 105.
    i = (x[shared]+ORIGIN[0]-info["x0"]).astype(int)
    j = (z[shared]-info["z0"]).astype(int)
    free = smooth(2.7, 28., dist[shared])
    old_side = smooth(-24., 28., n[shared]-x[shared])
    cliff = 1.-smooth(13., 42.+63.*old_side, radius[shared])
    keep = (1.-free)*(1.-smooth(8., 9.6, radius[shared]))+free*cliff
    terrain[shared] += keep*(old[j, i]-terrain[shared])
    attrs = np.stack((wear/8., granite, shelter, np.zeros_like(x)))
    attrs[:, shared] += keep*(masks[:, j, i]/255.-attrs[:, shared])
    terrain = terrain.astype("<f4")
    attrs = np.rint(attrs*255.).astype("u1")
    north_face(terrain, x, n, dist, bank, road, extent, attrs[2], grit)
    exact = radius[shared] <= 8.
    assert np.array_equal(terrain[shared][exact], old[j[exact], i[exact]])
    assert np.array_equal(attrs[:, shared][:, exact], masks[:, j[exact], i[exact]])
    verify(terrain, edges)
    data = {"x0": X0, "z0": Z0, "nx": NX, "nz": NZ, "lake_y": 0., "edges": edges}
    OUT.mkdir(exist_ok=True)
    with (OUT / "relief.bin").open("wb") as out:
        terrain.tofile(out)
        attrs.tofile(out)
    (OUT / "lines.json").write_bytes((json.dumps(data, indent=2)+"\n").encode("utf-8"))
    print("Bake", terrain.shape, "shared vertices", int(exact.sum()))


def verify(terrain, edges):
    assert np.all(np.isfinite(terrain))
    lengths = {"common": 0., "high": 0., "low": 0.}
    for a, b, kind, pts in edges:
        xy = np.array(pts)-[X0, Z0]
        distances = np.r_[0., np.cumsum(np.linalg.norm(np.diff(xy, axis=0), axis=1))]
        length = distances[-1]
        lengths[kind] += length
        s = np.linspace(0., length, int(np.ceil(length/.2))+1)
        x, z = (np.interp(s, distances, axis) for axis in xy.T)
        y = sample(terrain, x, z)
        dx = sample(terrain, x+.65, z)-sample(terrain, x-.65, z)
        dz = sample(terrain, x, z+.65)-sample(terrain, x, z-.65)
        slope = np.hypot(dx, dz)/1.3
        print(a, b, round(length, 2), "alt", round(1480.+7.9*y[-1], 2),
              "grade", round(slope.max(), 4), "at", round(s[slope.argmax()], 2))
        assert slope.max() < .58
    assert abs(lengths["common"]+lengths["high"]-1100.) < .01
    assert abs(lengths["low"]-lengths["high"]-150.) < .01
    print("Lengths", lengths)


if __name__ == "__main__":
    bake()
