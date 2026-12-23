extends SceneTree

const Core = preload("res://survival/Core.gd")
const LIGHT_KIT := ["shell","fleece","poles","bar","bar","water","water","paper_map","headlamp","blanket","first_aid"]
const RUSH_KIT := ["shell","poles","bar","bar","water","water"]

var failures := 0
var nx := 0
var nz := 0
var x0 := 0.
var z0 := 0.
var rel := PackedFloat32Array()
var attr := PackedByteArray()
var upper := PackedVector2Array()
var lee := PackedVector2Array()

func verify(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R1 FAIL: " + label)

func _load_terrain() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ch03/env/lines.json"))
	nx = int(data.nx); nz = int(data.nz); x0 = float(data.x0); z0 = float(data.z0)
	for p: Array in data.main: upper.append(Vector2(float(p[0]), float(p[1])))
	for p: Array in data.lee: lee.append(Vector2(float(p[0]), float(p[1])))
	var f := FileAccess.open("res://ch03/env/relief.bin", FileAccess.READ)
	rel = f.get_buffer(nx * nz * 4).to_float32_array()
	attr = f.get_buffer(nx * nz * 2)

func _gy(p: Vector2) -> float:
	var dx := p.x - x0; var dz := p.y - z0
	var col := clampi(floori(dx), 0, nx - 2); var row := clampi(floori(dz), 0, nz - 2)
	var fx := clampf(dx - col, 0., 1.); var fz := clampf(dz - row, 0., 1.)
	var i := col + row * nx
	if fx + fz < 1.: return rel[i] + (rel[i + 1] - rel[i]) * fx + (rel[i + nx] - rel[i]) * fz
	return rel[i + nx + 1] + (rel[i + nx] - rel[i + nx + 1]) * (1. - fx) + (rel[i + 1] - rel[i + nx + 1]) * (1. - fz)

func _granite(p: Vector2) -> float:
	var dx := p.x - x0; var dz := p.y - z0
	var idx := clampi(roundi(dx), 0, nx - 1) + clampi(roundi(dz), 0, nz - 1) * nx
	return float(attr[idx + nx * nz]) / 255.

func _setup_kit(c: Core, wx_mode: String = "", kit: Array = LIGHT_KIT) -> void:
	c.begin(12, "balanced", wx_mode)
	for id: String in kit:
		verify(c.buy(id), "buy " + id)

func _run_100m(mode: String) -> Dictionary:
	var c := Core.new()
	_setup_kit(c, "clear")
	var env := {"terrain":"trail","slope":0.,"wind_multiplier":0.72}
	var dist := 0.
	var t := 0.
	while dist < 100. and t < 300.:
		var v := c.speed(mode, env)
		dist += v * .5
		c.tick(.5, env, {"mode":mode,"distance":v * .5,"displaced":true})
		t += .5
	return {"t":t,"dist":dist,"hr":c.state.hr,"stam_used":100. - float(c.state.stamina),"e_used":85. - float(c.state.energy),"h_used":85. - float(c.state.hydration)}

func _test_part_a() -> void:
	var w := _run_100m("walk")
	var f := _run_100m("fast")
	print("100m WALK: ", w)
	print("100m FAST: ", f)
	verify(absf(float(w.t) - 59.1) < 1.5, "100m walk time ~59.1s got " + str(w.t))
	verify(float(w.hr) > 118. and float(w.hr) < 128., "100m walk steady HR ~123 got " + str(w.hr))
	verify(float(w.stam_used) > 3.5 and float(w.stam_used) < 5.0, "100m walk stamina ~4.1 got " + str(w.stam_used))
	verify(absf(float(f.t)-24.2)<1.2, "100m running time with poles stowed")
	verify(float(f.e_used)>float(w.e_used) and float(f.h_used)>float(w.h_used),"running costs more per metre than walking")
	verify(float(f.hr) > 164. and float(f.hr) < 174., "100m fast HR ~169 got " + str(f.hr))
	verify(float(f.stam_used) >= 9.0 and float(f.stam_used) <= 13.0, "100m fast stamina over 24s 9..13 got " + str(f.stam_used))
	verify(float(f.e_used) >= 8.2 and float(f.e_used) <= 10.8, "100m fast energy 8.2..10.8 got " + str(f.e_used))
	verify(float(f.h_used) >= 6.2 and float(f.h_used) <= 8.5, "100m fast hydration 6.2..8.5 got " + str(f.h_used))

	# Burst sprint: walk 16s -> fast 20s -> walk 20s
	var b := Core.new(); _setup_kit(b, "clear")
	var env := {"terrain":"trail","slope":0.,"wind_multiplier":0.72}
	for _i in 32: b.tick(.5, env, {"mode":"walk","distance":b.speed("walk", env) * .5,"displaced":true})
	var stam_before_burst: float = b.state.stamina
	var dist_burst := 0.
	var strained_at := -1.
	for step_i in 40:
		var v := b.speed("fast", env)
		dist_burst += v * .5
		b.tick(.5, env, {"mode":"fast","distance":v * .5,"displaced":true})
		if strained_at < 0. and bool(b.state.exertion_strained):
			strained_at = (step_i + 1) * .5
	var burst_stam: float = stam_before_burst - float(b.state.stamina)
	print("20s BURST: dist=", dist_burst, "m strained_at=", strained_at, "s stam_cost=", burst_stam, " peak_hr=", b.state.hr)
	verify(strained_at >= 5.5 and strained_at <= 9.5, "burst reaches strained ~7s got " + str(strained_at))
	verify(dist_burst >= 70. and dist_burst <= 72., "20s burst dist ~71m got " + str(dist_burst))
	verify(burst_stam >= 8. and burst_stam <= 12., "20s burst stamina ~9-10 got " + str(burst_stam))
	for _i in 60: b.tick(.5, env, {"mode":"walk","distance":b.speed("walk", env) * .5,"displaced":true})
	verify(not bool(b.state.exertion_strained) and float(b.state.hr) < 135., "HR recovers below 135 after returning to walk")

	# Uphill slope + fatigue HR cap at 180
	var u := Core.new(); _setup_kit(u, "clear")
	u.state.fatigue = 80.
	for _i in 60: u.tick(.5, {"terrain":"trail","slope":1.0,"wind_multiplier":0.72}, {"mode":"fast","displaced":true})
	verify(float(u.state.hr) <= 180.0 and float(u.state.hr) > 170., "uphill+fatigue HR capped at 180 got " + str(u.state.hr))
	verify(is_equal_approx(float(u.state.hp), 100.), "HR never damages HP")

	# Wall-push: no sprint drain AND no idle recovery
	var wp := Core.new(); _setup_kit(wp, "clear")
	wp.state.stamina = 60.; wp.state.fatigue = 10.; wp.state.hr = 155.; wp.state.exertion_strained = true
	for _i in 20: wp.tick(.5, env, {"mode":"fast","displaced":false,"pushing":true})
	verify(is_equal_approx(float(wp.state.stamina), 60.) and is_equal_approx(float(wp.state.fatigue), 10.), "wall-push gives 0 sprint drain and 0 idle recovery")
	verify(float(wp.state.hr) < 155., "wall-push drops HR since no movement")

	# Tap-sprint does not reset HR
	var tp := Core.new(); _setup_kit(tp, "clear")
	for cyc in 6:
		for _i in 4: tp.tick(.5, env, {"mode":"fast","displaced":true})
		for _i in 2: tp.tick(.5, env, {"mode":"walk","displaced":true})
	verify(float(tp.state.hr) > 135., "tap-sprint keeps HR elevated > 135 got " + str(tp.state.hr))

	# Auto-downshift lock <20, remains locked at 25, unlocks at >=30
	var lk := Core.new(); _setup_kit(lk, "clear")
	lk.state.stamina = 19.
	lk.tick(.5, env, {"mode":"fast","displaced":true})
	verify(bool(lk.state.sprint_locked), "stamina < 20 locks sprint")
	lk.state.stamina = 25.
	lk.tick(.5, env, {"mode":"idle","displaced":false})
	verify(lk.movement_mode("fast") == "walk" and bool(lk.state.sprint_locked), "stays locked at 25 stamina")
	lk.state.stamina = 30.
	lk.tick(.5, env, {"mode":"idle","displaced":false})
	verify(not bool(lk.state.sprint_locked) and lk.movement_mode("fast") == "fast", "unlocks at 30 stamina")

	# 452m shelter tent pitch under wind weather (12 * 0.25 = 3.0 < 10.0)
	var sh := Core.new(); sh.begin(12, "balanced", "front")
	sh.buy("tent"); sh.state.elapsed = 130.
	verify(sh.can_pitch({"can_pitch_tent":true,"wind_multiplier":0.25}), "can pitch tent at 452m shelter in wind")

	# Low energy/hydration slows recovery
	var rec_hi := Core.new(); _setup_kit(rec_hi, "clear"); rec_hi.state.stamina = 40.
	var rec_lo := Core.new(); _setup_kit(rec_lo, "clear"); rec_lo.state.stamina = 40.; rec_lo.state.energy = 15.; rec_lo.state.hydration = 15.
	for _i in 10:
		rec_hi.tick(.5, env, {"mode":"idle","displaced":false,"resting":false})
		rec_lo.tick(.5, env, {"mode":"idle","displaced":false,"resting":false})
	verify(float(rec_lo.state.stamina) < float(rec_hi.state.stamina), "low energy/hydration slows stamina recovery")

	# Fixed step invariant 0.5s vs 5 x 0.1s
	var s1 := Core.new(); _setup_kit(s1, "clear")
	var s2 := Core.new(); _setup_kit(s2, "clear")
	var rough := {"terrain":"scree","slope":0.3}
	for _i in 60:
		s1.tick(.5, rough, {"mode":"fast","displaced":true})
		for _j in 5: s2.tick(.1, rough, {"mode":"fast","displaced":true})
	verify(is_equal_approx(float(s1.state.hr), float(s2.state.hr)) and is_equal_approx(float(s1.state.stamina), float(s2.state.stamina)) and bool(s1.state.exertion_strained) == bool(s2.state.exertion_strained), "fixed step invariant for HR/stamina")

func _build_path(use_lee: bool) -> Array:
	var pts: Array = []
	for i in range(0, 241): pts.append({"p": upper[i + 26], "s": float(i), "lee": false})
	if use_lee:
		for i in range(1, 205): pts.append({"p": lee[i], "s": 240. + float(i) / 205. * 160., "lee": true})
	else:
		for i in range(241, 400): pts.append({"p": upper[i + 26], "s": float(i), "lee": false})
	for i in range(400, 536): pts.append({"p": upper[i + 26], "s": float(i), "lee": false})
	return pts

func _sim_0_535(use_lee: bool, wx_mode: String, pace_mode: String, kit: Array = LIGHT_KIT) -> Dictionary:
	var c := Core.new()
	_setup_kit(c, wx_mode, kit)
	var pts := _build_path(use_lee)
	var idx := 0
	var pos: Vector2 = pts[0].p
	var t := 0.
	var min_temp := 37.
	var peak_hr := 72.
	var min_stam := 100.
	var max_risk := 0.
	var wind_hi_s := 0.
	var scree_m := 0.
	var burst_left := 0.
	var burst_used := false
	while idx < pts.size() - 1 and t < 1800. and c.outcome == "":
		var cur: Dictionary = pts[idx]
		var nxt: Dictionary = pts[idx + 1]
		var s: float = cur.s
		var on_lee: bool = cur.lee
		var p_next: Vector2 = nxt.p
		var seg := pos.distance_to(p_next)
		var slope := clampf((_gy(p_next) - _gy(pos)) / maxf(.1, seg), 0., 1.)
		var g := _granite(pos)
		var kind := "scree" if g > .66 else "trail"
		var wx := c.weather()
		if kind == "scree" and float(wx.get("rain", 0.)) > .4: kind = "wet_rock"
		var wind_mul := .72
		if on_lee: wind_mul = .36
		elif s >= 245. and s < 395.: wind_mul = 1.35 if ((s >= 272. and s <= 294.) or (s >= 344. and s <= 366.)) else 1.23
		elif s >= 395. and s < 465.: wind_mul = .41
		var env := {"terrain":kind,"slope":slope,"wind_multiplier":wind_mul,"visibility":float(wx.visibility)}
		var req := pace_mode
		if pace_mode == "burst":
			if not burst_used and (str(wx.get("warning", "")) != "" or s >= 260.):
				burst_used = true; burst_left = 20.
			if burst_left > 0.:
				req = "fast"; burst_left -= .5
			else:
				req = "walk"
		var eff_mode := c.movement_mode(req)
		var spd := c.speed(eff_mode, env)
		var step_m := spd * .5
		if kind in ["scree", "wet_rock"]: scree_m += step_m
		if float(wx.wind) * wind_mul >= 6.: wind_hi_s += .5
		c.tick(.5, env, {"mode":eff_mode,"distance":step_m,"displaced":true})
		min_temp = minf(min_temp, float(c.state.temperature))
		peak_hr = maxf(peak_hr, float(c.state.hr))
		min_stam = minf(min_stam, float(c.state.stamina))
		max_risk = maxf(max_risk, float(c.state.risk))
		var rem := step_m
		while rem > 0. and idx < pts.size() - 1:
			var d := pos.distance_to(pts[idx + 1].p)
			if rem >= d:
				rem -= d; idx += 1; pos = pts[idx].p
			else:
				pos = pos.lerp(pts[idx + 1].p, rem / maxf(.001, d)); rem = 0.
		t += .5
	return {"route":"C2_lee" if use_lee else "C1_up ","wx":wx_mode,"pace":pace_mode,"time_s":t,"dist_m":roundf(c.state.distance),"min_temp":snappedf(min_temp,.01),"wind_hi_s":wind_hi_s,"peak_hr":roundi(peak_hr),"min_stam":roundi(min_stam),"e_left":roundi(c.state.energy),"h_left":roundi(c.state.hydration),"max_risk":roundi(max_risk),"scree_m":roundi(scree_m),"inj":int(c.state.injury)}

func _test_part_b() -> void:
	_load_terrain()
	print("\n--- 0-535m REAL-TERRAIN DUAL-ROUTE BENCHMARK (Steady Kit 4.85kg: shell+fleece+poles) ---")
	var res := {}
	for wx in ["clear", "front"]:
		for use_lee in [false, true]:
			for pace in ["walk", "burst", "fast"]:
				var r := _sim_0_535(use_lee, wx, pace, LIGHT_KIT)
				res[wx + ":" + ("lee" if use_lee else "up") + ":" + pace] = r
				print(r.wx, " | ", r.route, " | ", r.pace, " | t=", r.time_s, "s | dist=", r.dist_m, "m | minT=", r.min_temp, " | hiWind=", r.wind_hi_s, "s | pkHR=", r.peak_hr, " | minStam=", r.min_stam, " | E=", r.e_left, " H=", r.h_left, " | scree=", r.scree_m, "m risk=", r.max_risk, " inj=", r.inj)

	var cw_up: Dictionary = res["clear:up:walk"]
	var cw_lee: Dictionary = res["clear:lee:walk"]
	var cf_up: Dictionary = res["clear:up:fast"]
	var cf_lee: Dictionary = res["clear:lee:fast"]
	verify(float(cw_up.time_s) < float(cw_lee.time_s), "clear+walk: C1 faster than C2")
	verify(int(cw_up.scree_m) >= 25 and int(cw_lee.scree_m) <= 5, "clear+walk: C1 crosses >=25m scree while C2 <=5m")
	verify(int(cf_up.max_risk) > int(cf_lee.max_risk), "clear+fast: C1 accumulates higher slip risk than C2 when running lifts poles")

	var fw_up: Dictionary = res["front:up:walk"]
	var fw_lee: Dictionary = res["front:lee:walk"]
	verify(float(fw_lee.wind_hi_s) < float(fw_up.wind_hi_s) * .5, "front+walk: C2 has <50% strong wind duration vs C1")

	var fb_up: Dictionary = res["front:up:burst"]
	var ff_up: Dictionary = res["front:up:fast"]
	verify(float(fb_up.time_s) < float(fw_up.time_s) and int(fb_up.min_stam) > 50, "front+burst saves time over walk without exhausting stamina")
	verify(int(ff_up.min_stam) < int(fb_up.min_stam) and int(ff_up.e_left) < int(fb_up.e_left), "continuous fast drains much more stamina/energy than burst")

	print("\n--- 0-535m REAL-TERRAIN DUAL-ROUTE BENCHMARK (Light Rush Kit 3.85kg: shell+poles, no fleece) ---")
	var rush := {}
	for use_lee in [false, true]:
		for pace in ["walk", "burst", "fast"]:
			var r := _sim_0_535(use_lee, "front", pace, RUSH_KIT)
			rush[("lee" if use_lee else "up") + ":" + pace] = r
			print(r.wx, " | ", r.route, " | ", r.pace, " | t=", r.time_s, "s | dist=", r.dist_m, "m | minT=", r.min_temp, " | hiWind=", r.wind_hi_s, "s | pkHR=", r.peak_hr, " | minStam=", r.min_stam, " | E=", r.e_left, " H=", r.h_left, " | scree=", r.scree_m, "m risk=", r.max_risk, " inj=", r.inj)
	verify(float(rush["lee:walk"].min_temp) > float(rush["up:walk"].min_temp), "rush front+walk: C2 finishes warmer than C1")
	verify(float(rush["lee:walk"].wind_hi_s) < float(rush["up:walk"].wind_hi_s) * .5, "rush front+walk: C2 has <50% strong wind duration vs C1")

func _initialize() -> void:
	_test_part_a()
	_test_part_b()
	print("ROUND1 ACCEPTANCE failures=", failures)
	quit(1 if failures else 0)
