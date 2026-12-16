"""Render 25 lived-in Chinese outdoor / Qinling-Ao-Tai items in the exact Art05 orthographic Cycles style."""
from pathlib import Path
from math import sin, cos, pi
exec(Path(__file__).with_name("outfit.py").read_text(encoding="utf-8").split("for name,c,c2 in")[0])

# 1. hotpot: matte-red square self-heating hotpot box, charcoal lid, steam vent tab & HOT text
box(R, (0, 0, -.06), (1.76, 1.54, .88), .14)
box(D, (0, 0, .44), (1.84, 1.62, .22), .08)
box(Y, (0, -.78, .02), (1.28, .04, .42), .03)
box(D, (0, -.805, .02), (.92, .03, .30), .02)
word(W, (0, -.83, .02), 'HOT', .22)
rod(O, (.52, -.46, .55), (.52, -.46, .62), .14, .14)
box(S, (-.45, -.42, .56), (.32, .12, .05), .01)
render('hotpot', .38, .44)

# 2. instant_noodles: crimson-amber noodle pouch with wave stripe & NOODLE text
box('a92f1e', (0, 0, 0), (1.68, .46, 1.98), .16)
box(Y, (0, -.12, -.12), (1.70, .26, .62), .06)
box(D, (0, -.255, .28), (1.32, .02, .36), .03)
word(W, (0, -.27, .28), 'NOODLE', .16)
cord(R, [(-.64, -.26, -.12), (-.32, -.26, -.02), (0, -.26, -.18), (.32, -.26, -.02), (.64, -.26, -.12)], .035)
for i in range(6):
    box(D, (-.65 + i * .26, -.02, .96), (.16, .48, .08), .01)
render('instant_noodles', .34, .38)

# 3. freeze_dried_rice: olive/tan foil stand-up retort pouch with zip line & RICE text
box(G, (0, 0, -.04), (1.58, .44, 1.96), .15)
box(T, (0, -.10, -.14), (1.60, .28, 1.06), .08)
box(D, (0, -.245, .14), (1.06, .02, .34), .03)
word(W, (0, -.26, .14), 'RICE', .22)
word(D, (0, -.255, -.28), 'DEHYDRATED', .078)
box(D, (0, -.02, .72), (1.48, .08, .08), .02)
box(W, (0, -.22, -.88), (1.36, .18, .12), .03)
render('freeze_dried_rice', .34, .40)

# 4. water_filter: dark-blue & charcoal cylindrical squeeze filter straw with silicone cap & collar
rod(D, (0, 0, -1.02), (0, 0, -.74), .24, .36)
rod(B, (0, 0, -.74), (0, 0, .62), .36, .36)
rod(D, (0, 0, .62), (0, 0, .86), .38, .28)
rod(W, (0, 0, .86), (0, 0, 1.08), .14, .12)
box(O, (0, -.37, .68), (.18, .08, .16), .02)
box(D, (0, -.365, -.05), (.44, .03, .54), .03)
word(W, (0, -.39, -.05), 'FILTER', .11)
for i in range(5):
    box(D, (-.24 + i * .12, -.365, -.52), (.04, .03, .22), .01)
render('water_filter', .32, .34)

# 5. snickers: dark chocolate bar wrapper with blue/red stripe & CHOC text
box('33221c', (0, 0, 0), (2.06, .54, .92), .14)
box(B, (0, -.15, 0), (2.08, .28, .48), .05)
box(R, (0, -.27, 0), (1.84, .04, .42), .03)
box(W, (0, -.29, 0), (1.42, .02, .28), .02)
word(B, (0, -.31, 0), 'CHOC', .20)
for side in [-1, 1]:
    box(D, (side * 1.02, 0, 0), (.12, .56, .96), .02)
render('snickers', .34, .38)

# 6. zhacai: bright-red & gold-accented crisp pickle foil sachet with SALT label
box(R, (0, 0, 0), (1.52, .36, 1.88), .14)
box(Y, (0, -.10, -.12), (1.54, .20, .86), .06)
box(D, (0, -.21, .14), (.98, .02, .34), .03)
word(W, (0, -.225, .14), 'SALT', .21)
word(D, (0, -.215, -.24), 'ZHACAI', .105)
box(O, (0, -.19, .74), (1.42, .05, .12), .02)
render('zhacai', .34, .40)

# 7. egg_sausage: braised brown egg paired beside red-cased ham sausage with silver clips
rod('6d422a', (-.46, 0, -.42), (-.46, 0, .54), .46, .34)
box('d8c9a8', (-.46, -.36, .08), (.34, .18, .46), .12)
rod('c2382b', (.44, 0, -.92), (.44, 0, .86), .27, .27)
for z in [-.94, .88]:
    rod(S, (.44, 0, z), (.44, 0, z + .10), .12, .12)
box(Y, (.44, -.27, -.02), (.32, .03, .58), .02)
word(D, (.44, -.295, -.02), 'HAM', .12)
render('egg_sausage', .34, .36)

# 8. trail_mix: kraft-tan pouch with amber window showing nuts/berries & MIX text
box(T, (0, 0, 0), (1.62, .44, 1.96), .16)
box('7b5333', (0, -.14, -.16), (1.16, .20, .84), .08)
for px, py, pz, col in [(-.26, -.22, -.22, 'c49862'), (.18, -.22, -.30, '6a262c'), (.02, -.22, .02, 'b4834b'), (-.22, -.22, .10, '5b2c2a'), (.28, -.22, -.04, 'd0a367')]:
    rod(col, (px, py, pz - .06), (px, py, pz + .08), .11, .09)
box(D, (0, -.235, .52), (.92, .02, .32), .03)
word(W, (0, -.25, .52), 'MIX', .22)
box(D, (0, -.02, .78), (1.52, .08, .08), .02)
render('trail_mix', .34, .40)

# 9. naan: golden-baked round flatbread with toasted rim & stamped center pattern
rod('c98a3b', (0, -.12, 0), (0, .12, 0), 1.06, 1.06)
rod('e3b05f', (0, -.16, 0), (0, .06, 0), .78, .78)
for a in range(8):
    th = a * pi / 4
    rod('8b5524', (.42 * cos(th), -.18, .42 * sin(th)), (.42 * cos(th), -.10, .42 * sin(th)), .07, .07)
for a in range(5):
    th = a * 2 * pi / 5
    rod('8b5524', (.20 * cos(th), -.18, .20 * sin(th)), (.20 * cos(th), -.10, .20 * sin(th)), .055, .055)
render('naan', .32, .34)

# 10. cherry_tomatoes: open vented punnet tray heaped with glossy red cherry tomatoes & green stems
box('d6ded8', (0, 0, -.32), (1.72, 1.18, .72), .12)
box('b0bfb6', (0, -.58, -.32), (.92, .04, .32), .03)
word(R, (0, -.605, -.32), 'FRESH', .14)
for tx, ty, tz in [(-.46, -.20, .14), (0, -.26, .20), (.46, -.18, .12), (-.26, .18, .28), (.26, .16, .26), (0, .06, .42)]:
    rod(R, (tx, ty, tz - .22), (tx, ty, tz + .22), .27, .25)
    rod(G, (tx, ty, tz + .20), (tx, ty, tz + .33), .055, .03)
render('cherry_tomatoes', .38, .44)

# 11. pocari: sky-blue & crisp-white 500ml sports bottle with blue screw cap & ION stripe
rod('2b7bbf', (0, 0, -1.04), (0, 0, .44), .48, .46)
rod('2b7bbf', (0, 0, .44), (0, 0, .82), .46, .21)
rod(W, (0, 0, -.46), (0, 0, .28), .49, .49)
rod('1f5d96', (0, 0, .82), (0, 0, 1.08), .24, .24)
box('2b7bbf', (0, -.49, -.10), (.62, .04, .30), .03)
word(W, (0, -.515, -.10), 'ION', .19)
render('pocari', .30, .34)

# 12. cola: ruby-red 330ml soda can with brushed silver rims & white wave band
rod(S, (0, 0, -.84), (0, 0, -.74), .46, .52)
rod(R, (0, 0, -.74), (0, 0, .74), .52, .52)
rod(S, (0, 0, .74), (0, 0, .86), .52, .45)
box(W, (0, -.52, -.04), (.74, .04, .34), .03)
word(R, (0, -.545, -.04), 'COLA', .18)
cord(W, [(-.46, -.52, .26), (-.15, -.52, .34), (.15, -.52, .18), (.46, -.52, .26)], .03)
render('cola', .32, .34)

# 13. redbull: slim metallic blue-and-silver energy can with gold rim & red tab
rod(S, (0, 0, -.96), (0, 0, -.86), .36, .42)
rod(B, (0, 0, -.86), (0, 0, .84), .42, .42)
rod(S, (0, 0, -.20), (0, 0, .54), .43, .43)
rod(Y, (0, 0, .84), (0, 0, .94), .42, .36)
box(R, (0, -.43, .14), (.54, .03, .28), .03)
word(W, (0, -.45, .14), 'BULL', .15)
render('redbull', .30, .32)

# 14. glucose: pair of amber-gold oral glucose ampoule vials with snap caps & GLU label
for side in [-1, 1]:
    cx = side * .44
    rod('d98727', (cx, 0, -.88), (cx, 0, .42), .28, .28)
    rod(W, (cx, 0, .42), (cx, 0, .72), .29, .24)
    rod(O, (cx, 0, .72), (cx, 0, .94), .22, .20)
    box(W, (cx, -.28, -.16), (.42, .03, .56), .02)
    word(D, (cx, -.30, -.16), 'GLU', .13)
render('glucose', .32, .34)

# 15. baiyao_spray: white & crimson aerosol bottle with nozzle cap & SPRAY badge
rod(W, (0, 0, -.94), (0, 0, .54), .44, .44)
rod(R, (0, 0, -.48), (0, 0, .28), .45, .45)
rod(W, (0, 0, .54), (0, 0, .96), .42, .36)
box(D, (0, -.45, -.10), (.64, .03, .34), .03)
word(W, (0, -.47, -.10), 'SPRAY', .145)
box(R, (.20, -.36, .82), (.16, .14, .16), .02)
render('baiyao_spray', .32, .34)

# 16. bandage_kit: rolled beige elastic crepe bandage beside crossed band-aids & red cross badge
rod(T, (-.42, 0, -.68), (-.42, 0, .68), .48, .48)
rod(D, (-.42, 0, -.70), (-.42, 0, .70), .18, .18)
box(W, (.52, -.04, 0), (.78, .22, 1.44), .12)
box(T, (.52, -.16, -.10), (.52, .04, 1.06), .06)
box(R, (.52, -.185, .28), (.42, .03, .14), .01)
box(R, (.52, -.185, .28), (.14, .03, .42), .01)
render('bandage_kit', .36, .40)

# 17. altitude_med: alpine-blue & white medicine carton with mountain peak badge & ALT text
box(B, (0, 0, 0), (1.76, .52, 1.48), .14)
box(W, (0, -.16, -.08), (1.78, .24, .82), .06)
badge(-.46, -.28, .26)
box(R, (.36, -.28, .26), (.66, .03, .30), .03)
word(W, (.36, -.30, .26), 'ALT', .18)
word(D, (0, -.29, -.26), 'PLATEAU', .11)
render('altitude_med', .36, .40)

# 18. disposable_poncho: thin folded translucent sky-blue plastic poncho packet
box('7cb8cf', (0, 0, 0), (1.56, .22, 1.92), .10)
box('a9d7ea', (0, -.11, .16), (1.36, .06, 1.24), .06)
box(W, (0, -.15, -.18), (.92, .03, .32), .03)
word(B, (0, -.17, -.18), 'RAIN', .18)
for z in [-.62, .56]:
    box('5b95ad', (0, -.12, z), (1.42, .04, .08), .01)
render('disposable_poncho', .34, .40)

# 19. hiking_poncho: structured olive-green hooded rain poncho with front pocket flap & amber drawcord
box(G, (0, 0, -.08), (1.82, .44, 1.88), .18)
box('33413c', (0, -.06, .92), (.92, .52, .68), .26)
box(D, (0, -.24, .22), (1.16, .10, .38), .05)
cord(O, [(-.26, -.28, .66), (0, -.28, .50), (.26, -.28, .66)], .035)
box(Y, (0, -.30, .42), (.12, .04, .18), .02)
badge(.48, -.23, -.24)
render('hiking_poncho', .34, .36)

# 20. wool_socks: pair of L-shaped ribbed charcoal & amber merino wool hiking socks
for side, ox in [(-1, -.46), (1, .42)]:
    box(D, (ox, 0, .34), (.54, .32, 1.16), .14)
    box(O, (ox, 0, .86), (.56, .34, .22), .06)
    box(D, (ox + side * .26, 0, -.24), (.96, .32, .48), .16)
    box(O, (ox + side * .58, 0, -.24), (.40, .33, .49), .16)
    for k in range(3):
        box(G, (ox, -.16, .24 + k * .20), (.48, .03, .08), .02)
render('wool_socks', .34, .40)

# 21. buff_gaiter: seamless tubular slate-olive & terracotta neck gaiter cylinder
rod(G, (0, 0, -.76), (0, 0, .76), .64, .62)
rod('b95425', (0, 0, -.44), (0, 0, .28), .65, .64)
rod(D, (0, 0, .64), (0, 0, .78), .63, .61)
rod(D, (0, 0, -.78), (0, 0, -.64), .65, .64)
cord(W, [(-.52, -.38, -.16), (-.18, -.62, .04), (.18, -.62, -.12), (.52, -.38, .06)], .03)
render('buff_gaiter', .34, .36)

# 22. sunglasses: wrap-around matte-black sport sunglasses with dark amber-tinted lenses
box(D, (0, -.12, .08), (1.88, .20, .54), .08)
for side in [-1, 1]:
    box(O, (side * .48, -.22, .06), (.68, .08, .42), .08)
    box(D, (side * .92, .44, .08), (.12, 1.12, .16), .04)
box(D, (0, -.20, .14), (.24, .12, .14), .04)
render('sunglasses', .36, .42)

# 23. lnt_bag: rolled forest-green & translucent LNT zip-lock pack with orange zip slider
box(G, (0, 0, 0), (1.46, .34, 1.84), .14)
box('7ca58e', (0, -.14, -.12), (1.36, .12, 1.24), .06)
box(O, (0, -.16, .66), (1.44, .12, .16), .04)
box(W, (0, -.21, -.10), (.86, .03, .34), .03)
word(D, (0, -.23, -.10), 'LNT', .21)
render('lnt_bag', .34, .40)

# 24. blister_plaster: hydrocolloid oval gel foot pad next to compact ivory FOOT tin
box(W, (-.34, 0, -.04), (1.16, .38, 1.48), .14)
box(O, (-.34, -.18, -.28), (.94, .06, .34), .03)
box(D, (-.34, -.20, .14), (.82, .03, .30), .03)
word(W, (-.34, -.22, .14), 'FOOT', .15)
rod(T, (.58, -.06, -.10), (.58, .12, -.10), .52, .52)
rod('e5d2a7', (.58, -.09, -.10), (.58, .08, -.10), .28, .28)
render('blister_plaster', .36, .40)

# 25. foot_warmer: pair of footprint-shaped cream & amber thermal insole warmers
for side in [-1, 1]:
    cx = side * .48
    rod(W, (cx, -.08, .22), (cx, .08, .22), .38, .38)
    rod(W, (cx, -.08, -.48), (cx, .08, -.48), .29, .29)
    box(W, (cx, 0, -.14), (.54, .16, .74), .08)
    box(O, (cx, -.09, .18), (.44, .03, .56), .06)
    word(W, (cx, -.11, .18), 'WARM', .10)
render('foot_warmer', .34, .40)

print("OUTFIT LIFE RENDERED 25 ICONS")
