"""Chapter 01 valley and adjoining forest slopes. Requires NumPy and the local N33 E107 GLO-30 cache."""
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "ch01/env"


def smooth(a, b, value):
    t = np.clip((value-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def surface(x, z):
    # Map the path origin to the eastern bank of a continuous Qinling valley.
    # Keep the same rotation, scale and datum all the way to the outer skyline.
    dem = np.load(ROOT.parent / ".work/dem.npy", mmap_mode="r")
    if dem.shape != (3600, 3600):
        raise ValueError("Expected N33 E107, one arcsecond, north up")
    angle = np.radians(9.19)
    c, s = np.cos(angle), np.sin(angle)
    col = 1830.+6.37*(c*x-s*(z-95.))/25.68
    row = 535.+6.37*(s*x+c*(z-95.))/30.82
    i, j = np.floor(col).astype(int), np.floor(row).astype(int)
    if i.min()<0 or j.min()<0 or i.max()>=3599 or j.max()>=3599:
        raise ValueError("Foot of the ridge lies beyond the source tile")
    u, v = col-i, row-j
    a = (1.-u)*dem[j,i]+u*dem[j,i+1]
    b = (1.-u)*dem[j+1,i]+u*dem[j+1,i+1]
    y = ((1.-v)*a+v*b-dem[535,1830])*(1.24/6.37)

    # Align broad benches with the log hollow, the glade and the upper
    # switchback. Each correction extends across the slope, not along the path.
    for px, pz, rx, rz, gain in [
            (12., 54., 32., 36., -6.), (15., -34., 19., 32., -3.),
            (22., -99., 27., 39., 6.5), (72., -107., 25., 37., -9.),
            (94., -50., 25., 29., 10.), (161., 42., 34., 28., 9.),
            (191., 23., 31., 23., 6.), (219., -41., 39., 37., -6.)]:
        y += gain*np.exp(-((x-px)/rx)**2-((z-pz)/rz)**2)

    # The wide alluvial floor narrows upstream. Incise only its inner bend,
    # keeping the left spur and the much steeper right bank asymmetrical.
    channel = np.interp(z, [-134.,-76.,-47.,-19.,5.,37.,69.,109.,149.],
                        [7.,-8.,-22.,-36.,-27.,-20.,-31.,-46.,-54.])
    reach = smooth(-124.,-24.,z)*(1.-smooth(114.,186.,z))
    y -= reach*13.4*np.exp(-((x-channel)/(11.+smooth(-50.,85.,z)*9.))**2)
    # Projecting beds along the right shoulder, with a break for the sign.
    edge = x-1.35*np.sin(z*.139)+.62*np.sin(z*.41)
    lip = np.exp(-((edge-6.8)/6.1)**2)*smooth(1.,6.,edge)
    lip *= smooth(21.,40.,z)*(1.-smooth(91.,118.,z))*smooth(2.8,11.,abs(z-52.))
    y += lip*(3.15+.7*np.sin(edge*.92+z*.43)+.55*np.sin(edge*.34-z*.83))
    y += 4.75*np.exp(-((x-2.)/7.8)**2-((z-75.)/12.5)**2)
    return y


def bake():
    for name, nx, nz, step, margin in [
            ("foothills",296,263,1.5,0), ("hills",322,309,6.,105)]:
        j, i = np.mgrid[:nz,:nx]
        heights = surface(-90.+step*(i-margin),-229.+step*(j-margin))
        # Keep the outer northern hills below the main divide. The join
        # and the entire walking grid are below this transition.
        if margin:
            heights -= 12.*smooth(194.,262.,heights)
        assert np.isfinite(heights).all()
        heights.astype("<f4").tofile(OUT/(name+".bin"))
        print(name, nx, nz, "limits", heights.min(), heights.max())


if __name__ == "__main__":
    bake()
