"""Render 9 additional Qinling / Ao-Tai items in the exact Art05 orthographic Cycles style."""
from pathlib import Path
exec(Path(__file__).with_name("outfit.py").read_text(encoding="utf-8").split("for name,c,c2 in")[0])

# 1. energy_gel: compact charcoal+amber tapered squeeze pouch with twist nozzle & GEL text
box(D,(0,0,-.12),(1.16,.36,1.52),.14)
box(O,(0,-.04,-.06),(1.08,.38,1.18),.11)
box(D,(0,-.24,.10),(.76,.02,.32),.03)
word(W,(0,-.255,.10),'GEL',.24)
word(D,(0,-.24,-.28),'QINLING',.085)
rod(D,(0,0,.64),(0,0,.92),.20,.14)
rod(O,(0,0,.92),(0,0,1.06),.11,.08)
box(D,(0,0,1.10),(.42,.10,.12),.03)
render('energy_gel',.34,.42)

# 2. jerky: olive/tan resealable trail pouch with dark red-brown band & JERKY text
box(T,(0,0,0),(1.56,.42,1.98),.15)
box('632c24',(0,-.11,.02),(1.58,.24,.88),.08)
box(D,(0,-.22,.08),(1.14,.02,.36),.03)
word(W,(0,-.23,.08),'JERKY',.22)
word(W,(0,-.235,-.24),'PROTEIN',.085)
box(D,(0,-.02,.76),(1.48,.09,.08),.02)
for i in range(4):box(G,(-.64+i*.42,-.21,.64),(.26,.02,.04))
render('jerky',.36,.42)

# 3. thermos: brushed metallic vacuum flask with dark grip sleeve, amber ring, cup-lid & HOT text
for z,r,t,h,c in [(-1.05,.49,.49,.12,D),(-.93,.485,.49,.28,S),(-.65,.50,.50,.72,D),(.07,.49,.49,.46,S),(.53,.49,.39,.18,S),(.71,.39,.39,.08,O),(.79,.46,.47,.38,S),(.82,.47,.47,.06,D)]:
    rod(c,(0,0,z),(0,0,z+h),r,t)
box(D,(0,-.49,-.28),(.66,.04,.24),.03)
word(W,(0,-.51,-.28),'HOT',.16)
cord(D,[(.36,0,.48),(.62,0,.22),(.62,0,-.32),(.45,0,-.56)],.042)
render('thermos',.30,.32)

# 4. electrolyte: slim teal electrolyte tube with white cap & +ION text
rod('3a8492',(0,0,-.95),(0,0,.78),.31,.31)
rod(D,(0,0,-1.04),(0,0,-.95),.32,.32)
rod(W,(0,0,.78),(0,0,1.04),.34,.33)
rod(O,(0,0,.74),(0,0,.79),.33,.33)
box(D,(0,-.30,-.08),(.42,.04,.58),.03)
word(W,(0,-.325,-.08),'+ION',.155)
for i in range(4):box(S,(-.16+i*.105,-.31,.91),(.03,.02,.15))
render('electrolyte',.32,.30)

# 5. painkiller: compact matte ivory medical tin with red stripe, dark clasp & MED text
box(W,(0,0,0),(1.88,.48,1.26),.16)
box(R,(0,-.12,-.28),(1.90,.28,.22),.04)
box(D,(0,0,.61),(1.66,.52,.11),.04)
box(D,(0,-.24,.56),(.48,.09,.18),.03)
box(R,(0,-.245,.15),(.58,.02,.28),.03)
word(W,(0,-.258,.15),'MED',.17)
badge(-.62,-.24,.18)
render('painkiller',.38,.44)

# 6. warmer: soft rounded off-white & amber thermal pad pack with HEAT text & mountain badge
box(W,(0,0,0),(1.68,.38,1.92),.20)
box(O,(0,-.08,-.14),(1.42,.26,1.16),.12)
box(D,(0,-.21,.10),(1.02,.02,.32),.03)
word(W,(0,-.225,.10),'HEAT',.21)
word(D,(0,-.225,-.36),'4H  WARM',.095)
badge(0,-.20,.64)
render('warmer',.36,.40)

# 7. knee_brace: contoured charcoal/olive neoprene knee brace with metallic side stays & amber velcro straps
rod(D,(0,0,-.88),(0,0,.88),.56,.64)
rod(G,(0,0,-.34),(0,0,.36),.58,.62)
box('232829',(0,-.57,.02),(.44,.11,.46),.08)
cord(O,[(-.58,-.12,.02),(0,-.62,.02),(.58,-.12,.02)],.055)
for z in [-.64,.62]:
    rod(O,(0,0,z),(0,0,z+.16),.62 if z>0 else .58,.63 if z>0 else .58)
    box(D,(0,-.61,z+.08),(.52,.07,.17),.03)
for side in [-1,1]:
    box(S,(side*.61,0,0),(.08,.18,1.42),.02)
    rod(D,(side*.64,0,0),(side*.66,0,0),.12,.12)
render('knee_brace',.34,.36)

# 8. crampons: dark steel traction frame with downward spikes & orange elastomer harness
for side in [-1,1]:
    box(D,(side*.38,0,0),(.22,.10,1.76),.03)
for z in [-.68,-.18,.32,.74]:
    box(D,(0,0,z),(1.08,.10,.18),.03)
for x in [-.42,.42]:
    for z in [-.72,-.22,.28,.72]:
        rod(S,(x,0,z),(x,0,z-.28),.07,.012)
cord(O,[(-.52,.12,-.78),(-.64,.16,0),(-.48,.22,.82),(.48,.22,.82),(.64,.16,0),(.52,.12,-.78)],.075)
cord(O,[(-.54,.08,.15),(0,.34,.38),(.54,.08,.15)],.065)
render('crampons',.44,.52)

# 9. gaiters: pair of tapered olive/charcoal waterproof leg gaiters with front strip, open cuff, amber drawcord & stirrup
for side in [-1,1]:
    cx=side*.68
    rod(G,(cx,0,-.82),(cx,0,.86),.42,.36)
    rod(D,(cx,0,-.84),(cx,0,-.34),.44,.43)
    rod(D,(cx,0,.84),(cx,0,.868),.30,.30)
    box(D,(cx,-.40,.02),(.16,.07,1.62),.02)
    cord(O,[(cx+.35*cos(j*pi/18),.35*sin(j*pi/18),.87) for j in range(37)],.04)
    cord(D,[(cx-.38,0,-.84),(cx-.38,0,-1.12),(cx+.38,0,-1.12),(cx+.38,0,-.84)],.042)
    box(S,(cx,-.44,-.76),(.10,.03,.12),.01)
render('gaiters',.30,.32)
print("OUTFIT EXT RENDERED 9 ICONS")
