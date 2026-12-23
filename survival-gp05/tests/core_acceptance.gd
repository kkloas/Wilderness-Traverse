extends SceneTree
const Core = preload("res://survival/Core.gd")
var failures := 0
func verify(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		push_error(label)
func _initialize() -> void:
	var min_s := 9999.
	var max_s := 0.
	var clear := 0
	var worst := 100.
	var openings := {}
	var first_snacks := {}
	for i: int in range(100):
		var c := Core.new()
		c.begin(i,"balanced")
		for id: String in ["shell","fleece","poles","water","water","bar","bar","paper_map"]: verify(c.buy(id),"preset buys:"+id)
		var f: Dictionary=c.forecast()
		openings[f.front]=int(openings.get(f.front,0))+1
		var real := 0.
		while float(c.state.distance)<920. and real<1200. and c.outcome=="":
			var progress: float=c.state.distance
			var env := {"terrain":"scree" if (progress>365. and progress<405.) else "trail","slope":.35 if progress>560. and progress<730. else .08,"wind_multiplier":.34 if progress>225. and progress<380. else 1.}
			var v: float=c.speed("walk",env)
			if c.state.energy<43.: c.use("bar")
			if c.state.hydration<45.: c.use("water")
			c.tick(.5,env,{"mode":"walk","distance":v*.5,"navigation":int(real)%12==0})
			real+=.5
		if c.outcome=="" and c.state.distance>=920.:
			clear+=1
			min_s=minf(min_s,real);max_s=maxf(max_s,real)
		worst=minf(worst,float(c.state.hp))
		verify(c.state.hp>=0. and c.state.stamina>=0. and c.state.battery>=0.,"bounds "+str(i))
		var previous := c.inventory.duplicate()
		var found := c.search_camp("forest_hut")
		verify(found.size()==2 and found.get("water")==1,"first hut water "+str(i))
		for id in found:
			if id!="water":
				verify(id in ["biscuit","bar","snickers","trail_mix"] and found[id]==1,"one packaged snack")
				first_snacks[id]=true
			previous[id]=int(previous.get(id,0))+1
		verify(c.search_camp("forest_hut").is_empty() and c.inventory==previous,"first hut only once")
	verify(clear>=90,"standard viability")
	verify(openings.size()==4,"weather diversity")
	verify(first_snacks.size()>1,"first hut snack variety")
	var a := Core.new()
	var b := Core.new()
	a.begin(12); b.begin(12)
	verify(a.forecast()==b.forecast(),"seed repeat")
	verify(a.search_camp("test")==b.search_camp("test"),"loot repeat")
	verify(a.search_camp("test").is_empty(),"loot once")
	verify(a.search_camp("forest_hut")==b.search_camp("forest_hut"),"seeded first hut")
	a.loot_seed=88
	verify(a.loot_rng("litter:lee").seed!=b.loot_rng("litter:lee").seed and a.forecast()==b.forecast(),"loot seed independent of weather")
	verify(a.buy("water"),"water buy")
	var starting_weight: float=a.weight()
	verify(a.use("water") and absf(a.weight()-starting_weight+.5)<.001,"water consumes weight")
	a.begin(12);b.begin(12)
	var env := {"terrain":"wet_rock","slope":.6}
	for i: int in range(600):
		a.tick(.5,env,{"mode":"fast"})
		for j: int in range(5):b.tick(.1,env,{"mode":"fast"})
	verify(is_equal_approx(a.state.temperature,b.state.temperature) and a.state.injury==b.state.injury,"fixed step invariant")
	verify(a.state.injury>0,"danger triggers injury")
	a.state.risk=maxf(25.,float(a.state.risk))
	var risk: float=a.state.risk
	a.tick(30.,env,{"mode":"careful"})
	verify(a.state.risk<risk,"careful reduces risk")
	a.begin(32)
	a.buy("power_bank")
	a.state.battery=14.
	verify(a.use("power_bank") and not a.use("power_bank"),"single reserve charge")
	a.state.hp=1.;a.state.temperature=33.
	a.tick(20.,{},{"mode":"idle"})
	verify(a.outcome=="failed","failure result")
	b.begin(32)
	verify(b.finish("evacuated").outcome=="evacuated","evacuation result")
	print("CORE 100 seeded route sims clear=",clear," seconds=",min_s,"..",max_s," worst_hp=",worst," weather=",openings," failures=",failures)
	quit(1 if failures else 0)
