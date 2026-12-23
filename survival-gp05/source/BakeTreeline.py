"""Bake chapter 02 in place with Python 3, NumPy and the N33 E107 GLO-30 tile."""
from hashlib import sha256
from pathlib import Path
import re

import numpy as np


def smooth(lo, hi, value):
    t = np.clip((value-lo)/(hi-lo), 0., 1.)
    return t*t*(3.-2.*t)


def survey(dem, x, z):
    # A diagonal swath from the mixed forest to the upper meadow.
    # Register the spur above the sheltered fork to source column 1806, row 267.
    c, s = np.cos(np.pi/6)*10.3, np.sin(np.pi/6)*10.3
    col = 1806.+(c*(x-340.)-s*(z+304.))/25.68
    row = 267.+(s*(x-340.)+c*(z+304.))/30.82
    i, j = np.floor(col).astype(int), np.floor(row).astype(int)
    if i.min()<0 or j.min()<0 or i.max()>=3599 or j.max()>=3599:
        raise ValueError("Treeline survey outside N33 E107")
    a, b = col-i, row-j
    top = dem[j,i]*(1.-a)+dem[j,i+1]*a
    bottom = dem[j+1,i]*(1.-a)+dem[j+1,i+1]*a
    return (top*(1.-b)+bottom*b-1480.)/7.9


def bake(root):
    # The unmodified terrain provides the fixed ledges, the hut collar and
    # the far ridge. Never take last run's baked output as the next input.
    archive = root.parent / "chapter02-art-v1/env/treeline.bin"
    raw = archive.read_bytes()
    if sha256(raw).hexdigest() != "24e28bbadca9dacb66cf98665973d3bac525e57fe7ac1357aa34235537c756cd":
        raise ValueError("Expected original chapter 02 height field")
    base = np.frombuffer(raw, "<f4").reshape(661,480).astype(float)
    dem = np.load(root.parent / ".work/dem.npy", mmap_mode="r")
    if dem.shape != (3600,3600):
        raise ValueError("Expected the 1 arcsecond N33 E107 tile")
    z, x = np.mgrid[-1030:-39:1.5,105:825:1.5]

    def radius(cx, cz):
        return np.hypot(x-cx, z-cz)

    def edge(a, b):
        dx, dz = b[0]-a[0], b[1]-a[1]
        t = np.clip(((x-a[0])*dx+(z-a[1])*dz)/(dx*dx+dz*dz), 0., 1.)
        return radius(a[0]+dx*t, a[1]+dz*t)

    # Read the same two paths the player and contour map use.
    source = (root / "ch02/Treeline.gd").read_text(encoding="utf-8")
    dist = np.full_like(base, np.inf)
    for key in ["PATH","FORK"]:
        rows = source.split("const "+key+" := [",1)[1].split("]",1)[0]
        line = [np.fromstring(row, sep=",")[[0,2]] for row in re.findall(r"Vector3\(([^)]+)\)",rows)]
        if len(line)<2:
            raise ValueError("Missing walking line "+key)
        for a, b in zip(line,line[1:]):
            dist = np.minimum(dist,edge(a,b))

    slope = survey(dem,x,z)
    # Calibrate broad basins and shoulders to the fictional altitude scale.
    # The correction varies over tens of metres, independently of road width.
    anchors = [(282,-138,118,78),(321,-206,140,65),(363,-264,158,48),
               (282,-284,146,66),(259,-343,161,71),(310,-419,180,56),
               (335,-307,171,46),(385,-298,133,42),(368,-386,185,67),
               (419,-350,187,52),(446,-404,204,53),(485,-490,221,68)]
    correction = np.zeros_like(base)
    total = np.full_like(base,.16)
    for px,pz,alt,span in anchors:
        weight = np.exp(-.94*(radius(px,pz)/span)**2)
        correction += weight*(alt-survey(dem,px,pz))
        total += weight
    slope += correction/total
    # The windward shoulder breaks below the higher meadow, then opens
    # gradually towards the head of the dry gully.
    slope -= 10.*np.exp(-((x-323.-.33*(z+312.))/46.)**2-((z+318.)/64.)**2)
    # Retain small-scale breaks in the original granite but remove the
    # isolated dome between the lookout and the two fork arms.
    dz, dx = np.gradient(slope,1.5)
    rock = smooth(.27,.83,np.hypot(dx,dz))
    texture = base-.25*(np.roll(base,2,0)+np.roll(base,-2,0)+np.roll(base,2,1)+np.roll(base,-2,1))
    slope += (.57+rock)*np.clip(texture,-.71,.71)

    weight = smooth(53.,81.,radius(273,-94))*smooth(24.,53.,radius(490,-510))
    weight *= smooth(-670.,-501.,z)*(1.-smooth(-132.,-59.,z))
    weight *= smooth(105.,167.,x)*(1.-smooth(578.,728.,x))
    weight *= 1.-smooth(-52.,0.,((x-490.)-2.*(z+510.))/np.sqrt(5.))
    weight *= smooth(4.5,15.,dist)
    # Footings, stone steps, crossing animals, descent and the two sight lines.
    weight *= smooth(13.,31.,radius(419,-350))*smooth(14.,32.,radius(272,-300))
    weight *= smooth(10.,22.,radius(312,-418))*smooth(18.,34.,radius(363,-264))
    weight *= smooth(16.,32.,edge((304,-176),(335,-219)))
    weight *= smooth(17.,35.,edge((369,-271),(392,-303)))
    weight *= smooth(6.,19.,edge((363,-264),(419,-350)))
    weight *= smooth(4.,11.,edge((278,-277),(312,-418)))
    weight *= smooth(8.,18.,edge((388,-371),(411,-373)))

    # Keep every sampled cell in the seeded stand's original height class,
    # including the three adjacent vertices used by triangular interpolation.
    # Only this lower stand has fixed trunk colliders sized by ground height.
    def minimum(grid):
        rows = np.minimum(np.minimum(grid,np.roll(grid,-1,0)),np.roll(grid,1,0))
        return np.minimum(np.minimum(rows,np.roll(rows,-1,1)),np.roll(rows,1,1))
    low, high = minimum(base), -minimum(-base)
    room = np.minimum(np.maximum(low-26.,26.-high),np.maximum(low-164.,164.-high))
    safe = smooth(0.,17.,room)*smooth(28.5,53.,dist)
    safe = np.maximum(safe,smooth(164.,171.,low))
    # Fade out the trunk constraint on the open side of the stand boundary.
    margin = (1.-smooth(442.,490.,x))*smooth(128.,173.,x)
    blend = np.maximum(smooth(-333.,-303.5,z),1.-smooth(222.5,254.,x))*margin
    weight *= 1.-blend*(1.-safe)
    limit = np.minimum(51.,1.02*np.maximum(.1,dist-3.))
    limit = np.minimum(limit,.95*np.maximum(.001,room)+51.*(1.-blend))
    height = base+weight*limit*np.tanh((slope-base)/limit)
    # Preserve exposed beds, but soften sharp lips between source and
    # control surfaces. Respect the height class of every protected tree.
    for _ in range(19):
        avg = .25*(np.roll(height,1,0)+np.roll(height,-1,0)+np.roll(height,1,1)+np.roll(height,-1,1))
        height += np.clip(.78*(avg-height),-.96,.96)*np.minimum(1.,6.*weight)
        height = np.clip(height,base-limit,base+limit)
    # Split the opposing faces into tributaries. Scree from the upper
    # heads meets above the floor of the dry channel. Leave the wall under
    # the witness tree and the two traversable terraces in their old beds.
    cut = np.zeros_like(height)
    faces = [((402,-353),(391,-325)),((388,-355),(393,-333)),
             ((433,-350),(408,-313)),((452,-344),(418,-309)),
             ((447,-329),(438,-290)),((456,-356),(486,-286)),
             ((324,-298),(360,-326)),((330,-322),(362,-324)),
             ((322,-375),(367,-332)),((329,-344),(365,-334)),
             ((352,-454),(328,-430)),((371,-456),(356,-422))]
    for a,b in faces:
        length = np.hypot(a[0]-b[0],a[1]-b[1])
        dx,dz = (b[0]-a[0])/length,(b[1]-a[1])/length
        run = dx*(x-a[0])+dz*(z-a[1])
        side = dx*(z-a[1])-dz*(x-a[0])
        side += 1.4*np.sin(run*.19+a[0])+.45*np.sin(run*.51+a[1])
        width = 1.35+3.2*smooth(2.,length,run)
        influence = smooth(-4.,6.,run)*(1.-smooth(length-6.,length+5.,run))
        depth = 2.1+2.8*smooth(0.,.85,rock)
        cut = np.maximum(cut,influence*depth*np.exp(-np.square(side/width)))
    # Break the old eastern pyramid behind the treeline into overlapping
    # shoulders. The distant crest beyond the pass remains fixed.
    back = smooth(515.,590.,x)*(1.-smooth(712.,809.,x))
    back *= smooth(-571.,-491.,z)*(1.-smooth(-414.,-351.,z))
    back *= 1.-smooth(-29.,0.,((x-490.)-2.*(z+510.))/np.sqrt(5.))
    height -= back*(7.3+20.*np.exp(-np.square((x-663.-.37*(z+474.))/24.)))
    dz,dx = np.gradient(height,1.5)
    steep = smooth(.12,.85,np.hypot(dx,dz))
    rng = np.random.default_rng(3071)
    layers = np.zeros_like(height)
    for span,depth in [(3.,.71),(7.,1.83),(14.,2.31)]:
        coarse = rng.normal(0.,depth,(int(661/span)+2,int(480/span)+2))
        j,i = np.indices(height.shape)/span
        a,b = smooth(0.,1.,i%1.),smooth(0.,1.,j%1.)
        j,i = j.astype(int),i.astype(int)
        layers += ((1.-a)*coarse[j,i]+a*coarse[j,i+1])*(1.-b)+((1.-a)*coarse[j+1,i]+a*coarse[j+1,i+1])*b
    height += (steep*(.67*layers+.68*texture.clip(-.61,.61))-cut)*weight
    return np.clip(height,base-limit,base+limit).astype("<f4")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    result = bake(root)
    result.tofile(root / "ch02/env/treeline.bin")
