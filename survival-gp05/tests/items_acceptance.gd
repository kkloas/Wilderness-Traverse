extends SceneTree

const Core = preload("res://survival/Core.gd")
const Outfit = preload("res://characters/Outfit.gd")
const Pace = preload("res://survival/Pace.gd")
var failures := 0

func verify(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("ITEM FAIL: " + label)

func _initialize() -> void:
	# 1. Catalog & Gaiters slot & price balance invariants
	var c := Core.new()
	c.begin(12, "balanced", "clear")
	verify(c.catalog.size() == 78 and c.catalog.has("wild_track") and c.inventory.get("phone")==1, "catalog has 77 items and a fixed phone, got " + str(c.catalog.size()))
	verify(Outfit.cut({"outer": "fake_shell"}) == Outfit.Cut.SHELL, "fake_shell uses shell cut")
	verify(int(c.catalog.water.price) < int(c.catalog.cola.price) and int(c.catalog.cola.price) < int(c.catalog.maidong.price) and int(c.catalog.maidong.price) < int(c.catalog.pocari.price) and int(c.catalog.pocari.price) < int(c.catalog.redbull.price), "drink prices scale logically")
	verify(int(c.catalog.fleece.price) < int(c.catalog.shell.price) and int(c.catalog.shell.price) < int(c.catalog.down.price), "apparel prices scale fleece < shell < down")
	verify(float(c.catalog.blanket.effects.rest_heat) < float(c.catalog.pad.effects.rest_heat), "pad beats emergency blanket rest warmth")
	verify(int(c.catalog.glucose.price) < int(c.catalog.energy_gel.price) and int(c.catalog.snickers.price) < int(c.catalog.bar.price) and int(c.catalog.bar.price) < int(c.catalog.biscuit.price), "food prices scale cleanly")
	verify(c.buy("gaiters") and c.equipped.get("leg", "") == "gaiters", "gaiters auto-equip in leg slot")
	verify(c.equip("gaiters") and not c.equipped.has("leg"), "gaiters unequip cleanly")
	verify(c.equip("gaiters") and c.equipped.get("leg", "") == "gaiters", "gaiters re-equip")

	# 2. energy_gel: +14 E, +24 stam, -6 fatigue, -4 hyd, unlocks sprint_locked
	var gel := Core.new(); gel.begin(12, "balanced", "clear")
	gel.buy("energy_gel")
	gel.state.energy = 50.; gel.state.hydration = 70.; gel.state.stamina = 15.; gel.state.fatigue = 20.; gel.state.sprint_locked = true
	verify(gel.use("energy_gel"), "use energy_gel")
	verify(is_equal_approx(float(gel.state.energy), 64.), "gel +14 energy")
	verify(is_equal_approx(float(gel.state.hydration), 66.), "gel -4 hydration")
	verify(is_equal_approx(float(gel.state.fatigue), 14.), "gel -6 fatigue")
	verify(is_equal_approx(float(gel.state.stamina), 39.), "gel +24 stamina")
	verify(not bool(gel.state.sprint_locked), "gel unlocks sprint_locked")

	# 3. jerky: +34 E, -3 hyd, 240s satiety cuts energy burn ~25%
	var j1 := Core.new(); j1.begin(12, "balanced", "clear")
	var j2 := Core.new(); j2.begin(12, "balanced", "clear")
	j1.buy("jerky"); j1.state.energy = 50.; j1.state.hydration = 70.
	verify(j1.use("jerky"), "use jerky")
	verify(is_equal_approx(float(j1.state.energy), 84.) and is_equal_approx(float(j1.state.hydration), 67.), "jerky +34E -3H")
	j1.state.energy = 80.; j2.state.energy = 80.
	for _i in 120:
		j1.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
		j2.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
	var j1_spent: float = 80. - float(j1.state.energy)
	var j2_spent: float = 80. - float(j2.state.energy)
	verify(j1_spent < j2_spent * 0.80, "jerky satiety reduces energy burn by ~25% (" + str(j1_spent) + " vs " + str(j2_spent) + ")")

	# 4. thermos: +24 hyd, +0.6 temp (cap 37.2), -10 fatigue, -15 stress
	var th := Core.new(); th.begin(12, "balanced", "clear")
	th.buy("thermos")
	th.state.hydration = 50.; th.state.temperature = 35.8; th.state.fatigue = 25.; th.state.stress = 40.
	verify(th.use("thermos"), "use thermos")
	verify(is_equal_approx(float(th.state.hydration), 74.), "thermos +24 hydration")
	verify(is_equal_approx(float(th.state.temperature), 36.4), "thermos +0.6 temp")
	verify(is_equal_approx(float(th.state.fatigue), 15.) and is_equal_approx(float(th.state.stress), 25.), "thermos -10 fatigue -15 stress")

	# 5. electrolyte: +12 hyd, -14 fatigue, 180s faster HR recovery & +35% stamina recovery
	var e1 := Core.new(); e1.begin(12, "balanced", "clear")
	var e2 := Core.new(); e2.begin(12, "balanced", "clear")
	e1.buy("electrolyte"); e1.state.hydration = 60.; e1.state.fatigue = 20.
	verify(e1.use("electrolyte"), "use electrolyte")
	verify(is_equal_approx(float(e1.state.hydration), 72.) and is_equal_approx(float(e1.state.fatigue), 6.), "electrolyte +12H -14F")
	e1.state.fatigue = 0.; e1.state.stamina = 40.; e1.state.hr = 165.
	e2.state.fatigue = 0.; e2.state.stamina = 40.; e2.state.hr = 165.
	for _i in 20:
		e1.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
		e2.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
	verify(float(e1.state.hr) < float(e2.state.hr) - 5., "electrolyte accelerates HR recovery")
	verify(float(e1.state.stamina) > float(e2.state.stamina) + 1., "electrolyte accelerates stamina recovery")

	# 6. painkiller: halves injury speed penalty & lowers fatigue rate without healing HP/injury
	var p1 := Core.new(); p1.begin(12, "balanced", "clear")
	var p2 := Core.new(); p2.begin(12, "balanced", "clear")
	p1.buy("painkiller"); p1.state.injury = 2; p1.state.hp = 82.; p2.state.injury = 2; p2.state.hp = 82.
	verify(p1.use("painkiller"), "use painkiller")
	verify(int(p1.state.injury) == 2 and is_equal_approx(float(p1.state.hp), 82.), "painkiller does not heal injury/HP")
	verify(p1.speed("walk") > p2.speed("walk") * 1.12, "painkiller halves injury speed penalty")
	for _i in 60:
		p1.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
		p2.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
	verify(float(p1.state.fatigue) < float(p2.state.fatigue) * 0.88, "painkiller reduces fatigue buildup")

	# 7. warmer: +0.75 insulation & zero cold battery drain
	var w1 := Core.new(); w1.begin(12, "balanced", "front"); w1.state.elapsed = 140.
	var w2 := Core.new(); w2.begin(12, "balanced", "front"); w2.state.elapsed = 140.
	w1.buy("warmer"); verify(w1.use("warmer"), "use warmer")
	for _i in 120:
		w1.tick(.5, {"terrain":"trail","wind_multiplier":1.35}, {"mode":"idle","displaced":false})
		w2.tick(.5, {"terrain":"trail","wind_multiplier":1.35}, {"mode":"idle","displaced":false})
	verify(float(w1.state.temperature) > float(w2.state.temperature), "warmer slows cold cooling")
	verify(float(w1.state.battery) > float(w2.state.battery), "warmer eliminates cold battery drain")

	# 8. knee_brace: steep slope stamina/fatigue relief + fast run stability (0.85)
	var k1 := Core.new(); k1.begin(12, "balanced", "clear"); k1.buy("knee_brace")
	var k2 := Core.new(); k2.begin(12, "balanced", "clear")
	for _i in 40:
		k1.tick(.5, {"terrain":"scree","slope":0.8}, {"mode":"fast","displaced":true})
		k2.tick(.5, {"terrain":"scree","slope":0.8}, {"mode":"fast","displaced":true})
	verify(float(k1.state.fatigue) < float(k2.state.fatigue), "knee_brace reduces steep fatigue")
	verify(float(k1.state.risk) < float(k2.state.risk), "knee_brace reduces run slip risk")

	# 9. crampons: snow/wet_rock speed boost & 50% slip reduction
	var cr1 := Core.new(); cr1.begin(12, "balanced", "clear"); cr1.buy("crampons")
	var cr2 := Core.new(); cr2.begin(12, "balanced", "clear")
	verify(cr1.speed("walk", {"terrain":"snow"}) > cr2.speed("walk", {"terrain":"snow"}) * 1.15, "crampons boost snow speed")
	for _i in 40:
		cr1.tick(.5, {"terrain":"wet_rock","slope":0.4}, {"mode":"walk","displaced":true})
		cr2.tick(.5, {"terrain":"wet_rock","slope":0.4}, {"mode":"walk","displaced":true})
	verify(float(cr1.state.risk) < float(cr2.state.risk) * 0.5, "crampons cut wet_rock slip risk")

	# 10. gaiters: cuts rain wetness by 35% & scree/snow risk by 18%
	var g1 := Core.new(); g1.begin(12, "balanced", "front"); g1.state.elapsed = 330.; g1.buy("gaiters")
	var g2 := Core.new(); g2.begin(12, "balanced", "front"); g2.state.elapsed = 330.
	for _i in 60:
		g1.tick(.5, {"terrain":"scree","slope":0.3}, {"mode":"walk","displaced":true})
		g2.tick(.5, {"terrain":"scree","slope":0.3}, {"mode":"walk","displaced":true})
	verify(float(g1.state.wetness) < float(g2.state.wetness) * 0.72, "gaiters cut wetness buildup by ~35%")
	verify(float(g1.state.risk) < float(g2.state.risk), "gaiters reduce scree slip risk")

	# 11. hotpot + lnt_bag: warmth/energy/stress + trash retention + LNT finish bonus
	var hp := Core.new(); hp.begin(12, "balanced", "clear")
	hp.buy("hotpot"); hp.buy("lnt_bag")
	var base_w := hp.weight()
	hp.state.energy = 30.; hp.state.hydration = 50.; hp.state.temperature = 35.8; hp.state.fatigue = 30.; hp.state.stress = 50.
	verify(hp.use("hotpot", {"wind_multiplier":0.4,"shelter":true}), "use hotpot")
	verify(is_equal_approx(float(hp.state.energy), 85.) and is_equal_approx(float(hp.state.hydration), 64.), "hotpot +55E +14H")
	verify(is_equal_approx(float(hp.state.temperature), 36.65) and is_equal_approx(float(hp.state.stress), 15.), "hotpot +0.85 temp -35 stress")
	verify(is_equal_approx(float(hp.state.trash_kg), 0.18) and int(hp.state.lnt_count) == 1, "lnt_bag keeps hotpot trash")
	verify(absf(hp.weight() - (base_w - 0.55 + 0.18)) < 0.001, "weight swaps meal for trash")
	var hp_rep := hp.finish("success")
	verify(int(hp_rep.get("lnt_count", 0)) == 1, "finish report carries lnt_count")

	# 12. instant_noodles & freeze_dried_rice: with thermos vs cold/dry
	var nm := Core.new(); nm.begin(12, "balanced", "clear")
	nm.buy("instant_noodles"); nm.buy("instant_noodles"); nm.buy("thermos")
	nm.state.energy = 20.; nm.state.hydration = 50.; nm.state.temperature = 36.0
	verify(nm.use("instant_noodles"), "noodles with thermos")
	verify(is_equal_approx(float(nm.state.energy), 62.) and is_equal_approx(float(nm.state.hydration), 62.) and is_equal_approx(float(nm.state.temperature), 36.55), "noodles hot soak")
	nm.inventory.erase("thermos")
	nm.state.energy = 20.; nm.state.hydration = 50.
	verify(nm.use("instant_noodles"), "noodles dry crunch")
	verify(is_equal_approx(float(nm.state.energy), 48.) and is_equal_approx(float(nm.state.hydration), 42.), "noodles dry -8H")

	var fr := Core.new(); fr.begin(12, "balanced", "clear")
	fr.buy("freeze_dried_rice"); fr.buy("thermos")
	fr.state.energy = 30.; fr.state.temperature = 36.0
	verify(fr.use("freeze_dried_rice"), "rice with thermos")
	verify(is_equal_approx(float(fr.state.energy), 76.) and is_equal_approx(float(fr.state.temperature), 36.45), "rice hot soak")

	# 13. water_filter: blocked on dry ridge, works in shelter or rain, has cooldown
	var wf := Core.new(); wf.begin(12, "balanced", "clear")
	wf.buy("water_filter"); wf.state.hydration = 40.
	verify(not wf.use("water_filter", {"shelter":false,"can_pitch_tent":false}), "water_filter blocked on dry ridge")
	verify(wf.use("water_filter", {"shelter":true}), "water_filter works in shelter")
	verify(is_equal_approx(float(wf.state.hydration), 68.) and wf.inventory.has("water_filter"), "water_filter +28H and kept")
	verify(not wf.use("water_filter", {"shelter":true}), "water_filter enforces cooldown")

	# 14. snickers (freeze < 2C vs warmer), trail_mix (never freezes), zhacai, egg_sausage, naan
	var sn := Core.new(); sn.begin(12, "balanced", "clear")
	sn.plan = [[0., "snow"], [9999., "snow"]]
	sn.buy("snickers"); sn.buy("snickers"); sn.buy("warmer"); sn.buy("trail_mix")
	sn.state.energy = 30.
	verify(sn.use("snickers"), "frozen snickers works at reduced power")
	verify(is_equal_approx(float(sn.state.energy), 50.), "frozen snickers +20E")
	verify(sn.use("warmer") and sn.use("snickers"), "warmer unfreezes snickers")
	verify(is_equal_approx(float(sn.state.energy), 76.), "warmed snickers +26E")
	sn.state.energy = 30.
	verify(sn.use("trail_mix") and is_equal_approx(float(sn.state.energy), 56.), "trail_mix immune to cold +26E")

	var zc := Core.new(); zc.begin(12, "balanced", "clear")
	zc.buy("zhacai"); zc.buy("naan"); zc.buy("egg_sausage")
	zc.state.hydration = 70.; zc.state.fatigue = 20.; zc.state.stress = 30.
	verify(zc.use("zhacai") and is_equal_approx(float(zc.state.hydration), 64.) and float(zc.state.buffs.electrolyte) >= 149., "zhacai salt + electrolyte - hyd")
	zc.state.energy = 20.; zc.state.hydration = 70.
	verify(zc.use("naan") and is_equal_approx(float(zc.state.energy), 64.) and is_equal_approx(float(zc.state.hydration), 58.), "naan +44E -12H")
	zc.state.energy = 40.
	verify(zc.use("egg_sausage") and is_equal_approx(float(zc.state.energy), 66.), "egg_sausage +26E")

	# 15. cherry_tomatoes crushed on slip
	var ct := Core.new(); ct.begin(12, "balanced", "clear")
	ct.buy("cherry_tomatoes")
	ct.state.risk = 99.8
	for _i in 4: ct.tick(.5, {"terrain":"wet_rock","slope":0.8}, {"mode":"fast","displaced":true})
	verify(int(ct.state.injury) >= 1 and not ct.inventory.has("cherry_tomatoes"), "cherry_tomatoes crushed on slip")

	# 16. pocari, cola (chill < 4C), redbull (stamina + HR spike + hydration burn)
	var dr := Core.new(); dr.begin(12, "balanced", "clear")
	dr.plan = [[0., "fog"], [9999., "fog"]]
	dr.buy("cola"); dr.buy("pocari")
	dr.state.temperature = 36.5; dr.state.hydration = 40.; dr.state.stress = 50.
	verify(dr.use("cola") and is_equal_approx(float(dr.state.temperature), 36.35) and is_equal_approx(float(dr.state.stress), 26.), "cola -24 stress & -0.15C chill")
	verify(dr.use("pocari") and float(dr.state.hydration) >= 93. and float(dr.state.buffs.electrolyte) >= 179., "pocari +36H + electrolyte")

	var rb1 := Core.new(); rb1.begin(12, "balanced", "clear")
	var rb2 := Core.new(); rb2.begin(12, "balanced", "clear")
	rb1.buy("redbull"); rb1.state.stamina = 15.; rb1.state.sprint_locked = true
	verify(rb1.use("redbull") and is_equal_approx(float(rb1.state.stamina), 47.) and not bool(rb1.state.sprint_locked), "redbull +32 stamina unlocks sprint")
	rb1.state.hydration = 80.; rb2.state.hydration = 80.
	for _i in 40:
		rb1.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
		rb2.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
	verify(float(rb1.state.hr) > float(rb2.state.hr) + 5. and float(rb1.state.hydration) < float(rb2.state.hydration), "redbull boosts HR and hydration burn")

	# 17. glucose, baiyao_spray, bandage_kit, altitude_med
	var md := Core.new(); md.begin(12, "balanced", "clear")
	md.buy("glucose"); md.buy("baiyao_spray"); md.buy("bandage_kit")
	md.state.stamina = 18.; md.state.sprint_locked = true
	verify(md.use("glucose") and is_equal_approx(float(md.state.stamina), 40.) and not bool(md.state.sprint_locked), "glucose +22 stam unlocks sprint")
	md.state.injury = 2; md.state.hp = 80.; md.state.risk = 60.
	verify(md.use("bandage_kit") and int(md.state.injury) == 2 and is_equal_approx(float(md.state.hp), 88.), "bandage_kit does not cure grade-2 injury")
	verify(md.use("baiyao_spray") and int(md.state.injury) == 2 and float(md.state.risk) <= 26. and md.state.buffs.painkiller>0., "spray relieves symptoms only")
	md.state.injury=1
	md.buy("bandage_kit")
	verify(md.use("bandage_kit") and int(md.state.injury) == 1, "bandage supports, sprain persists")

	var al1 := Core.new(); al1.begin(12, "balanced", "clear"); al1.buy("altitude_med"); al1.use("altitude_med")
	var al2 := Core.new(); al2.begin(12, "balanced", "clear")
	for _i in 40:
		al1.tick(.5, {"terrain":"trail","slope":0.6}, {"mode":"walk","displaced":true})
		al2.tick(.5, {"terrain":"trail","slope":0.6}, {"mode":"walk","displaced":true})
	verify(float(al1.state.hr) < float(al2.state.hr) - 4., "altitude_med reduces HR load")

	# 18. disposable_poncho shreds in high wind; hiking_poncho resists rain
	var dp := Core.new(); dp.begin(12, "balanced", "clear")
	dp.plan = [[0., "wind"], [9999., "wind"]]
	dp.buy("disposable_poncho")
	for _i in 8: dp.tick(.5, {"terrain":"trail","wind_multiplier":1.0}, {"mode":"walk","displaced":true})
	verify(not dp.inventory.has("disposable_poncho"), "disposable_poncho shredded by >=9m/s wind")

	var hp_rain := Core.new(); hp_rain.begin(12, "balanced", "clear")
	hp_rain.plan = [[0., "rain"], [9999., "rain"]]
	hp_rain.buy("hiking_poncho"); hp_rain.buy("lnt_bag")
	var no_poncho := Core.new(); no_poncho.begin(12, "balanced", "clear")
	no_poncho.plan = [[0., "rain"], [9999., "rain"]]
	for _i in 40:
		hp_rain.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
		no_poncho.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
	verify(float(hp_rain.state.wetness) < float(no_poncho.state.wetness) * 0.25, "hiking_poncho blocks rain wetness")
	verify(float(hp_rain.state.battery) > float(no_poncho.state.battery), "lnt_bag prevents rain battery drain")

	# 19. wool_socks, buff_gaiter, sunglasses, blister_plaster, foot_warmer
	var ws := Core.new(); ws.begin(12, "balanced", "clear"); ws.buy("wool_socks")
	ws.state.wetness = 0.6; ws.state.temperature = 35.8
	verify(ws.use("wool_socks") and is_equal_approx(float(ws.state.wetness), 0.25) and is_equal_approx(float(ws.state.temperature), 36.15), "wool_socks dry -0.35 & warm +0.35")

	var sg1 := Core.new(); sg1.begin(12, "balanced", "clear"); sg1.buy("sunglasses"); sg1.buy("buff_gaiter")
	var sg2 := Core.new(); sg2.begin(12, "balanced", "clear")
	sg1.state.temperature = 35.8; sg2.state.temperature = 35.8; sg1.state.stress = 22.; sg2.state.stress = 22.
	for _i in 60:
		sg1.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
		sg2.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
	verify(float(sg1.state.fatigue) < float(sg2.state.fatigue) and float(sg1.state.stress) < float(sg2.state.stress), "sunglasses cut sunny fatigue & stress")
	verify(float(sg1.state.temperature) > float(sg2.state.temperature), "buff_gaiter adds warmth/wind protection")

	var bp1 := Core.new(); bp1.begin(12, "balanced", "clear"); bp1.buy("blister_plaster"); bp1.use("blister_plaster")
	var bp2 := Core.new(); bp2.begin(12, "balanced", "clear")
	for _i in 40:
		bp1.tick(.5, {"terrain":"scree","slope":0.3}, {"mode":"walk","displaced":true})
		bp2.tick(.5, {"terrain":"scree","slope":0.3}, {"mode":"walk","displaced":true})
	verify(float(bp1.state.risk) < float(bp2.state.risk) and float(bp1.state.stamina) > float(bp2.state.stamina), "blister_plaster protects feet on scree")

	var fw1 := Core.new(); fw1.begin(12, "balanced", "clear"); fw1.buy("foot_warmer"); fw1.use("foot_warmer")
	var fw2 := Core.new(); fw2.begin(12, "balanced", "clear")
	fw1.state.wetness = 0.8; fw2.state.wetness = 0.8; fw1.state.temperature = 36.0; fw2.state.temperature = 36.0
	for _i in 60:
		fw1.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
		fw2.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
	verify(float(fw1.state.temperature) > float(fw2.state.temperature), "foot_warmer shields wet cooling")

	# 20. 18 new lived-in items & GP05 system hooks
	# cold_med (hot boost via stove_kit) & fever_patch & huoxiang
	var il := Core.new(); il.begin(12, "balanced", "clear")
	il.buy("cold_med"); il.buy("stove_kit")
	il.state.cold_load = 75.; il.state.illness = 1
	verify(il.use("cold_med", {"shelter":true}) and float(il.state.cold_load) < 10. and int(il.state.illness) == 0, "cold_med + stove clears mild cold")
	il.buy("fever_patch")
	il.state.cold_load = 125.; il.state.illness = 2
	verify(il.use("fever_patch") and int(il.state.illness) == 1 and float(il.state.buffs.fever) > 290., "fever_patch steps fever down & grants fever buff")
	il.buy("huoxiang")
	il.state.cold_load = 60.; il.state.illness = 1; il.state.dizzy = 35.; il._sync_altitude()
	verify(il.use("huoxiang") and float(il.state.cold_load) < 40. and float(il.state.dizzy) < 25., "huoxiang eases cold + dizzy")

	# oxygen_can & fengyoujing
	var ox := Core.new(); ox.begin(12, "balanced", "clear")
	ox.buy("oxygen_can"); ox.buy("fengyoujing")
	ox.state.dizzy = 76.; ox._sync_altitude(); ox.state.hr = 155.; ox.state.stamina = 40.
	verify(ox.use("oxygen_can") and float(ox.state.dizzy) < 35. and int(ox.state.altitude_stage) <= 1 and float(ox.state.hr) < 140., "oxygen_can drops high altitude dizzy & HR")
	verify(ox.use("fengyoujing") and float(ox.state.dizzy) < 20. and int(ox.state.altitude_stage) == 0, "fengyoujing relieves mild dizzy")

	# splint fracture fix (enables rising below NO_SUPPORT & accelerates rest recovery)
	var sp := Core.new(); sp.begin(12, "balanced", "clear"); sp.buy("splint")
	verify(not sp.use("splint"), "splint blocked when uninjured")
	sp.wound("leg_l", 4)
	sp.state.damage["leg_l"] = 45.
	sp._support()
	verify(not bool(sp.state.fixed) and not sp.can_rise(), "grade-4 fracture prevents rising before splint")
	verify(sp.use("splint") and bool(sp.state.fixed) and float(sp.state.wrap) >= 599. and sp.can_rise(), "splint fixes fracture and enables rising")

	# beanie, gloves, sit_pad, stove_kit, pack_cover, whistle
	var gr := Core.new(); gr.begin(12, "balanced", "clear")
	gr.buy("beanie"); gr.buy("gloves"); gr.buy("sit_pad"); gr.buy("stove_kit"); gr.buy("pack_cover"); gr.buy("whistle")
	verify(gr.equipped.get("head", "") == "beanie" and gr.equipped.get("hands", "") == "gloves", "beanie and gloves auto-equip")
	verify(gr.inventory.has("whistle") and float(gr.catalog.whistle.effects.rescue_boost) > 0.2, "whistle ready for rescue ETA boost")
	gr.buy("cherry_tomatoes")
	gr.state.risk = 99.8
	for _i in 4: gr.tick(.5, {"terrain":"wet_rock","slope":0.8}, {"mode":"fast","displaced":true})
	verify(int(gr.state.injury) >= 1 and gr.inventory.has("cherry_tomatoes"), "pack_cover shields cherry_tomatoes from slip crush")

	# maidong, instant_coffee, seaweed_soup, latiao, white_rabbit, laoganma
	var fd := Core.new(); fd.begin(12, "balanced", "clear")
	fd.buy("maidong"); fd.buy("instant_coffee"); fd.buy("seaweed_soup"); fd.buy("latiao"); fd.buy("white_rabbit"); fd.buy("laoganma"); fd.buy("stove_kit"); fd.buy("naan")
	fd.state.hydration = 50.; fd.state.energy = 20.; fd.state.temperature = 35.8; fd.state.stress = 60.; fd.state.stamina = 40.
	verify(fd.use("maidong") and is_equal_approx(float(fd.state.hydration), 82.), "maidong +32H")
	verify(fd.use("seaweed_soup", {"shelter":true}) and float(fd.state.temperature) > 36.1, "seaweed_soup with stove warms +0.4C")
	verify(fd.use("instant_coffee", {"shelter":true}) and float(fd.state.buffs.caffeine) >= 119., "instant_coffee grants caffeine + warmth")
	var str_before: float = float(fd.state.stress)
	verify(fd.use("latiao") and float(fd.state.stress) <= str_before - 25., "latiao drops stress strongly")
	var en_before: float = float(fd.state.energy)
	verify(fd.use("white_rabbit") and is_equal_approx(float(fd.state.energy), en_before + 16.), "white_rabbit +16E")
	var temp_before_naan: float = float(fd.state.temperature)
	verify(fd.use("naan") and float(fd.state.temperature) >= temp_before_naan + 0.19, "laoganma auto-seasons naan +0.2C")

	# 21. Module 1 gag items & interactions
	# fake_shell: dry OK, breaks through after 40s rain -> soaked event + extra sweat wetness
	var fs1 := Core.new(); fs1.begin(12, "balanced", "front"); fs1.state.elapsed = 330.; fs1.buy("fake_shell")
	for _i in 84: fs1.tick(.5, {"terrain":"trail"}, {"mode":"walk","displaced":true})
	verify(bool(fs1.state.fake_shell_soaked), "fake_shell soaks after 40s rain")

	# cut_toothbrush + camp_chair + pseudo_ul badge
	var ul := Core.new(); ul.begin(12, "light", "clear"); ul.buy("cut_toothbrush"); ul.buy("camp_chair"); ul.buy("tent"); ul.buy("watermelon"); ul.buy("watermelon"); ul.buy("watermelon"); ul.buy("watermelon")
	ul.state.stress = 20.
	ul.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
	verify(float(ul.state.stress) < 16.5, "cut_toothbrush lowers opening stress by 4")
	var ul_res: Dictionary = ul.finish("success")
	verify(bool(ul_res.get("pseudo_ul", false)), "cut_toothbrush + heavy kit flags pseudo_ul")

	# toothpaste: blocked when food exists or energy >= 15, allowed in starving emergency for 3 squeezes
	var tp := Core.new(); tp.begin(12, "balanced", "clear"); tp.buy("toothpaste"); tp.buy("biscuit")
	tp.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
	tp.state.energy = 10.
	verify(not tp.use("toothpaste"), "toothpaste blocked when energy food exists")
	tp.discard("biscuit")
	verify(int(tp.state.dropped_biscuits) == 1, "discarding biscuit tracks dropped_biscuits")
	tp.state.energy = 20.
	verify(not tp.use("toothpaste"), "toothpaste blocked when energy >= 15")
	tp.state.energy = 10.; tp.state.dizzy = 30.; tp.state.stress = 40.; tp.state.hydration = 50.
	verify(tp.use("toothpaste") and is_equal_approx(float(tp.state.energy), 22.) and is_equal_approx(float(tp.state.dizzy), 20.) and int(tp.state.toothpaste_left) == 2 and tp.inventory.has("toothpaste"), "toothpaste 1st squeeze works & leaves 2")
	tp.state.energy = 8.; verify(tp.use("toothpaste") and int(tp.state.toothpaste_left) == 1, "toothpaste 2nd squeeze leaves 1")
	tp.state.energy = 8.; verify(tp.use("toothpaste") and not tp.inventory.has("toothpaste"), "toothpaste consumes tube on 3rd squeeze")

	# biscuit regret prompt when energy < 12 after discarding
	tp.state.energy = 11.
	tp.tick(.5, {"terrain":"trail"}, {"mode":"idle","displaced":false})
	verify(bool(tp.state.biscuit_regret_shown), "discarded biscuit triggers regret when starving")

	# cheap_power_bank: +25% warm, frozen <2C without warmer, +18% <2C with warmer
	var pb1 := Core.new(); pb1.begin(12, "balanced", "clear"); pb1.buy("cheap_power_bank")
	pb1.state.battery = 40.
	verify(pb1.use("cheap_power_bank") and is_equal_approx(float(pb1.state.battery), 65.), "cheap_power_bank +25% in mild air")
	var pb2 := Core.new(); pb2.begin(12, "balanced", "clear"); pb2.choose_season(2, ""); pb2.state.elapsed = 200.; pb2.buy("cheap_power_bank")
	pb2.state.battery = 40.
	verify(not pb2.use("cheap_power_bank"), "cheap_power_bank freezes below 2C without warmer")
	pb2.buy("warmer"); pb2.use("warmer")
	verify(pb2.use("cheap_power_bank") and is_equal_approx(float(pb2.state.battery), 58.), "cheap_power_bank squeezes +18% with warmer")

	# pocket_camera: landmark photo -28 stress once per landmark
	var cam := Core.new(); cam.begin(12, "balanced", "clear"); cam.buy("pocket_camera")
	cam.state.stress = 60.
	verify(not cam.use("pocket_camera"), "pocket_camera requires photo landmark")
	verify(cam.use("pocket_camera", {"photo_landmark_id":"edge","photo_landmark_name":"风口"}) and is_equal_approx(float(cam.state.stress), 32.), "pocket_camera landmark photo drops stress -28")
	verify(not cam.use("pocket_camera", {"photo_landmark_id":"edge","photo_landmark_name":"风口"}), "pocket_camera blocks duplicate photo")
	verify(int(cam.finish("success").get("photo_count", 0)) == 1, "photo_count recorded in finish")

	# lnt_bag emergency plastic wrap
	var lnt := Core.new(); lnt.begin(12, "balanced", "clear"); lnt.buy("lnt_bag"); lnt.buy("shell")
	lnt.state.wetness = 0.1
	verify(not lnt.use("lnt_bag"), "lnt_bag blocks emergency wear when dry with outer")
	lnt.state.wetness = 0.65
	verify(lnt.use("lnt_bag") and not lnt.inventory.has("lnt_bag") and float(lnt.state.buffs.plastic_wrap) >= 179., "lnt_bag grants 180s plastic_wrap buff when soaked")

	# folding_umbrella snaps in >=7 m/s wind; watermelon smashes on fall; camp_chair boosts rest recovery
	var umb := Core.new(); umb.begin(12, "balanced", "front"); umb.state.elapsed = 140.; umb.buy("folding_umbrella")
	for _i in 6: umb.tick(.5, {"terrain":"trail","wind_multiplier":1.0}, {"mode":"walk","displaced":true})
	verify(not umb.inventory.has("folding_umbrella"), "folding_umbrella flips and breaks in >=7 m/s wind")

	var wm := Core.new(); wm.begin(12, "balanced", "clear"); wm.buy("watermelon")
	wm.state.risk = 99.8; wm.state.wetness = 0.0
	for _i in 4: wm.tick(.5, {"terrain":"wet_rock","slope":0.8}, {"mode":"fast","displaced":true})
	verify(not wm.inventory.has("watermelon") and float(wm.state.wetness) >= 0.17, "watermelon smashes on slip and wets hiker")

	var ch1 := Core.new(); ch1.begin(12, "balanced", "clear"); ch1.buy("camp_chair")
	var ch2 := Core.new(); ch2.begin(12, "balanced", "clear")
	ch1.state.stamina = 30.; ch2.state.stamina = 30.; ch1.state.stress = 12.; ch2.state.stress = 12.; ch1.state.fatigue = 40.; ch2.state.fatigue = 40.
	for _i in 20:
		ch1.tick(.5, {"terrain":"trail"}, {"mode":"idle","resting":true,"displaced":false})
		ch2.tick(.5, {"terrain":"trail"}, {"mode":"idle","resting":true,"displaced":false})
	verify(float(ch1.state.stamina) > float(ch2.state.stamina) and float(ch1.state.stress) < float(ch2.state.stress), "camp_chair accelerates rest recovery and cuts stress")

	# 22. Linear sprint acceleration, higher top speed, spring water & mushroom trip relief
	var pace := Pace.new()
	pace.shift(true)
	pace.advance(pace.TAP + pace.BUILD * 0.5, true, true)
	verify(absf(pace.blend - 0.5) < 0.02, "sprint blend scales linearly at midpoint")
	pace.advance(pace.BUILD * 0.5, true, true)
	verify(is_equal_approx(pace.blend, 1.0), "sprint blend reaches 1.0 cleanly")
	var runner := Core.new(); runner.begin(12, "balanced", "clear")
	verify(runner.speed("fast") > 5.0 and runner.speed("jog") < 3.4, "higher top sprint speed with unchanged jog")
	var swf := Core.new(); swf.begin(12, "balanced", "clear"); swf.buy("water_filter")
	swf.state.hydration = 40.; swf.state.stress = 20.
	verify(swf.use("water_filter", {"spring_source":true}) and is_equal_approx(float(swf.state.hydration), 74.) and is_equal_approx(float(swf.state.stress), 14.), "spring water filter +34H -6 stress")
	var hx := Core.new(); hx.begin(12, "balanced", "clear"); hx.buy("huoxiang")
	hx.state.buffs["shroom_trip"] = 30.; hx.state.buffs["stomach_upset"] = 60.
	verify(hx.use("huoxiang") and float(hx.state.buffs.shroom_trip) == 0. and float(hx.state.buffs.stomach_upset) == 0., "huoxiang clears mushroom trip & stomach upset")

	# IntroCall asset & male/female routing checks
	var intro_script := preload("res://survival/IntroCall.gd")
	var intro_wavs := [
		"balanced_1.wav", "balanced_2.wav", "heavy_1.wav", "heavy_2.wav",
		"light_1.wav", "light_2.wav", "nimble_1.wav", "nimble_2.wav",
		"m_roast_bike.wav", "m_roast_budget.wav", "m_roast_light_coat.wav", "m_roast_winter.wav", "m_roast_ok.wav",
		"f_roast_bike.wav", "f_roast_budget.wav", "f_roast_light_coat.wav", "f_roast_winter.wav", "f_roast_ok.wav",
		"reply_m.wav", "reply_f.wav",
		"phone_ring.wav", "phone_answer.wav", "phone_drop.wav",
	]
	for wname:String in intro_wavs:
		verify(FileAccess.file_exists("res://sound/intro/" + wname), "intro audio exists: " + wname)

	var stub_core_m := Core.new(); stub_core_m.begin(12, "balanced", "clear")
	stub_core_m.buy("shell"); stub_core_m.buy("water")
	var stub := IntroSimStub.new(stub_core_m)
	var ic := intro_script.new(stub)
	ic.start(true)
	verify(ic.state == ic.State.RINGING and ic.beats.size() == 4, "intro_call starts ringing with 4 beats")
	verify(ic.beats[0].wav == "balanced_1.wav" and ic.beats[1].wav == "m_roast_ok.wav" and ic.beats[2].wav == "reply_m.wav" and ic.beats[3].wav == "balanced_2.wav", "balanced male call routing ok")
	ic.answer()
	verify(ic.state == ic.State.ACTIVE and ic.beat == 0, "answer enters ACTIVE at beat 0")
	stub.progress = 45.0
	ic.tick(0.05)
	verify(ic.state == ic.State.DROPPED, "crossing boundary drops signal")

	# Heavy + bike roast
	var stub_core_b := Core.new(); stub_core_b.begin(12, "heavy", "clear")
	stub_core_b.buy("bike"); stub_core_b.buy("shell")
	stub.character = "heavy"; stub.core = stub_core_b; stub.progress = 0.0
	ic.start(true)
	verify(ic.beats[0].wav == "heavy_1.wav" and ic.beats[1].wav == "m_roast_bike.wav" and ic.beats[2].wav == "reply_m.wav", "heavy bike call routing ok")

	# Light + missing wind/warm coat
	var stub_core_l := Core.new(); stub_core_l.begin(12, "light", "clear")
	stub_core_l.buy("water"); stub_core_l.buy("biscuit")
	stub.character = "light"; stub.core = stub_core_l
	ic.start(true)
	verify(ic.beats[0].wav == "light_1.wav" and ic.beats[1].wav == "m_roast_light_coat.wav" and ic.beats[2].wav == "reply_m.wav", "light missing-coat routing ok")

	# Nimble female + fake_shell budget roast -> f_roast_budget + reply_f
	var stub_core_f := Core.new(); stub_core_f.begin(12, "nimble", "clear")
	stub_core_f.buy("fake_shell"); stub_core_f.buy("water")
	stub.character = "nimble"; stub.core = stub_core_f
	ic.start(true)
	verify(ic.beats[0].wav == "nimble_1.wav" and ic.beats[1].wav == "f_roast_budget.wav" and ic.beats[2].wav == "reply_f.wav" and ic.beats[3].wav == "nimble_2.wav", "nimble female fake_shell routing ok")

	# Nimble female + shell + winter -> f_roast_winter + reply_f
	var stub_core_fw := Core.new(); stub_core_fw.begin(12, "nimble", "snow")
	stub_core_fw.buy("shell"); stub_core_fw.buy("down")
	stub.core = stub_core_fw; stub.trail = {"season": 2}
	ic.start(true)
	verify(ic.beats[1].wav == "f_roast_winter.wav" and ic.beats[2].wav == "reply_f.wav", "nimble female winter routing ok")
	ic.hangup()
	verify(ic.state == ic.State.DONE, "hangup transitions to DONE")

	print("ITEMS ACCEPTANCE catalog=", c.catalog.size(), " failures=", failures)
	quit(1 if failures else 0)

class IntroSimStub extends RefCounted:
	var character := "balanced"
	var chapter_id := 1
	var arrived := false
	var progress := 0.0
	var qaa := false
	var overlay := ""
	var shot_dir := ""
	var r1_shots_dir := ""
	var item_shots_dir := ""
	var core:Variant
	var trail := {"season": 0}
	var radio := {"raised": false}
	var bike:Variant = null
	var hints:Array[String] = []
	func _init(c:Variant) -> void: core = c
	func busy() -> bool: return false
	func hint(msg:String) -> void: hints.append(msg)
