extends RefCounted

const Hikers=preload("res://survival/Hikers.gd")

# Long passage keeps real-time heartbeat, short effects and sprint thresholds.
var expedition:=false
var catalog: Dictionary = {}
var inventory: Dictionary = {}
var pole_count := 0
var season:=-1
var mountain:=preload("res://survival/MountainFront.gd").new()
var sprint_seconds:=0.
var tilt:=0
var falls:=0
var saves:=0
var fall_time:=-50.
var frost:=0.
var elevation_ref:=INF
var recent_gain:=0.
var fatal_reason:=""
const BEDDING:=["pad","sleeping_bag","blanket","sit_pad"]
const PARTS:={"head":"头部","chest":"胸腹","arm_l":"左臂","arm_r":"右臂","leg_l":"左腿","leg_r":"右腿","ankle_l":"左踝","ankle_r":"右踝"}
const NO_SUPPORT:=50.
const TRAUMA:=["无伤","擦伤","扭伤","重度扭伤","骨折"]

func altitude(y:float,reset:=false)->void:
	# Vertical scale of the compressed game route. Never use it for geolocation.
	var height:=1480.+y*7.9
	state.altitude=height
	if reset or is_inf(elevation_ref):elevation_ref=height
	var gain:=height-elevation_ref
	if absf(gain)>1.4:
		elevation_ref=height
		state.ascent+=maxf(0.,gain)
		recent_gain=clampf(recent_gain+gain,0.,220.)

# Keep wound codes for existing equipment, gait and reports. Damage changes continuously.
func _grade(part:String)->void:
	var amount:=float(state.damage[part])
	if amount<10.:
		state.damage.erase(part)
		state.wounds.erase(part)
		state.trend.erase(part)
		_event("recovered:"+part)
	elif state.wounds.get(part,0)!=4:
		state.wounds[part]=3 if amount>=NO_SUPPORT else (2 if amount>=25. else 1)

func trauma_label(part:String)->String:
	var level:=int(state.wounds.get(part,0))
	if level==4:return TRAUMA[4]
	if level==1 and part.begins_with("ankle"):return "轻微不适"
	return TRAUMA[level]

func _support()->void:
	state.injury=0
	for key:String in state.wounds:
		if not (key.begins_with("ankle") or key.begins_with("leg")):continue
		var value:=float(state.damage[key])
		var broken:bool=state.wounds[key]==4
		state.injury=maxi(state.injury,3 if broken or value>=NO_SUPPORT else (2 if value>=25. else 1))
		# Never auto-stand when recovery crosses the load-bearing threshold.
		if value>=NO_SUPPORT or (broken and not state.fixed):state.down=true

func wound(part:String,level:int)->void:
	var value:=float([0.,18.,40.,62.,92.][level])
	if level==4:
		state.wounds[part]=4
		state.fixed=false
	state.damage[part]=minf(100.,maxf(value,float(state.damage.get(part,0.))+value*.45))
	state.trend[part]=0
	_grade(part)
	_support()
	_event("wound:"+part+":"+str(level))

func can_rise()->bool:
	if state.hp<=0. or state.stamina<8.:return false
	for part:String in state.damage:
		if part.begins_with("leg") or part.begins_with("ankle"):
			if state.damage[part]>=NO_SUPPORT or (state.wounds[part]==4 and not state.fixed):return false
	return true

func _recover(dt:float,moving:bool,running:bool,resting:bool,tent:bool,descent:float)->void:
	if not state.damage.is_empty():
		var resting_body:bool=not moving and (resting or state.down)
		var care:float=(1. if state.spray>0. else 0.)+(3. if state.wrap>0. else 0.)
		for part:String in state.damage.keys():
			var old:=float(state.damage[part])
			var leg:=part.begins_with("ankle") or part.begins_with("leg")
			var broken:bool=state.wounds[part]==4
			var change:=0.
			if resting_body:
				change=1.+care+(1.5 if tent else 0.)
				if broken and state.fixed:change=maxf(change,4.)
			elif moving and leg and not state.down:
				if running:change=-6.
				elif descent>.26:change=-3. if load_ratio()>.55 else -1.
			elif not leg and not moving:change=.5
			var floor_value:=0.
			if broken:floor_value=42. if state.fixed else NO_SUPPORT
			state.damage[part]=clampf(old-change*dt/60.,floor_value,100.)
			state.trend[part]=signf(float(state.damage[part])-old)
			_grade(part)
		_support()
	state.spray=maxf(0.,state.spray-dt)
	state.wrap=maxf(0.,state.wrap-dt)

func impact(speed:float,drop:float,collision:bool,side:float,uncontrolled:=0.)->void:
	var force:=maxf(speed*(1. if collision else .79),sqrt(maxf(0.,drop)*14.))
	# A slope runout is not free fall. Only count height lost without control.
	force=maxf(force,sqrt(10.*uncontrolled))
	if force<3.1:return
	var suffix:="_l" if side<0. else "_r"
	var severity:=4 if force>=9.45 else 3 if force>=7.4 else 2 if force>=5. else 1
	var part:=("leg" if severity==4 else ("arm" if severity==1 else "ankle"))+suffix
	falls+=1
	fall_time=state.elapsed
	tilt=0
	state.risk=12.
	wound(part,severity)
	if collision and force>=6.5:wound("chest",1)
	if force>10.5:wound("head",1)
	state.hp=maxf(0.,state.hp-[0.,4.,12.,22.,38.][severity])
	state.stamina=maxf(0.,state.stamina-8.-force)
	state.last_use_note="I 查看身体" if season==2 else PARTS[part]+" "+trauma_label(part)+"  /  I 查看伤情"
	_check_fragile_on_fall()
	var tumble:=uncontrolled>=11. or (collision and speed>=10.5 and uncontrolled>=4.)
	if tumble or force>=15.2 or drop>=11. or state.hp<=0.:
		state.hp=0.
		fatal_reason="高速撞击" if collision else ("连续翻滚" if tumble else "高处坠落")
		_event("fatal_fall")

func altitude_load(dt:float,rest:bool,running:bool)->void:
	recent_gain=maxf(0.,recent_gain-dt*(2.7 if rest else 1.15))
	var exposure:=smoothstep(2220.,3650.,state.altitude)
	var stress:float=11.+recent_gain*.19+state.fatigue*.25+maxf(0.,state.hr-119.)*.37
	stress+=minf(12.,state.ascent*.006)+(14. if running else 0.)
	if state.buffs.altitude>0.:stress*=.8
	var target:=clampf(exposure*stress*(.38 if rest else 1.),0.,100.)
	if state.wounds.has("head"):target=minf(100.,target+18.)
	state.dizzy=move_toward(state.dizzy,target,dt*(1.9 if rest else 1.1))
	# Head trauma can cause dizziness without altitude symptoms.
	var burden:=minf(state.dizzy,exposure*stress)
	state.altitude_stage=3 if burden>=74. else (2 if burden>=50. else (1 if burden>=28. else 0))

func illness_step(dt:float,air:float,rest:bool,sheltered:bool)->void:
	# Fictional exposure meter. Recovery needs sustained warmth and dry layers.
	var wet:=smoothstep(.15,.65,state.wetness)
	var chill:=maxf(smoothstep(0.,1.4,36.8-state.temperature),smoothstep(0.,10.,6.-air)*.65)
	var exposure:=wet*chill
	var previous:int=state.illness
	if exposure>.08 and not sheltered:
		state.cold_load=minf(160.,state.cold_load+dt*exposure)
	elif sheltered or (wet<.12 and state.temperature>=36.3):
		state.cold_load=maxf(0.,state.cold_load-dt*(1.15 if rest else .23))
	if state.cold_load>=120.:state.illness=2
	elif state.cold_load>=55. and previous==0:state.illness=1
	elif state.cold_load<85. and previous==2:state.illness=1
	elif state.cold_load<15.:state.illness=0
	if previous!=state.illness:
		_event(["recovered","cold","fever"][state.illness])
		state.last_use_note=["身体已恢复","感冒 / 换干衣, 找背风处休整","发热 / 留意饮水和体力恢复"][state.illness]

func condition_text()->String:
	var names:=PackedStringArray()
	if state.altitude_stage>0:names.append(["","轻度高反","中度高反","重度高反"][state.altitude_stage])
	if state.illness>0:names.append(["","感冒","发热"][state.illness])
	return " / ".join(names)

var equipped: Dictionary = {}
var state: Dictionary = {}
var budget := 1000
var seed_value := 1
var persona: Array = [70.,3.,4.,4.]
var camps: Dictionary = {}
var plan: Array = []
var log_events: Array = []
var accumulator := 0.
var initial_load := 0.
var lowest_temp := 37.
var departed := false
var battery_backup_used := false
var cheap_backup_used := false
var carrying_bike:=false
var outcome := ""
var profiles := Hikers.STATS
const WEAR_SLOTS := ["outer","mid","insulation","leg","face","eyes","head","hands"]
const BUFF_KEYS := ["satiety","electrolyte","painkiller","warmer","caffeine","altitude","blister","foot_warmer","fever","plastic_wrap"]
const WX := {
	"clear":{"temperature":7.,"wind":2.,"rain":0.,"visibility":180.},
	"overcast":{"temperature":4.,"wind":4.,"rain":0.,"visibility":120.},
	"fog":{"temperature":2.,"wind":3.,"rain":0.,"visibility":12.},
	"wind":{"temperature":2.,"wind":12.,"rain":0.,"visibility":100.},
	"rain":{"temperature":0.,"wind":6.,"rain":1.,"visibility":50.},
	"snow":{"temperature":-3.,"wind":8.,"rain":.6,"visibility":25.}}
const GROUND := {"trail":[1.,1.,.1],"grass":[.95,1.05,.18],"scree":[.75,1.3,.65],"boulder":[.55,1.5,.92],"wet_rock":[.65,1.35,.82],"snow":[.7,1.4,.62]}

func cycle_poles() -> bool:
	if not inventory.has("poles"): return false
	pole_count = (pole_count+1)%3
	return true

func begin(seed: int, character: String = "balanced", weather_override: String = "") -> void:
	pole_count = 0
	mountain.configure(seed,-1)
	season=-1;sprint_seconds=0.;tilt=0;falls=0;saves=0;fall_time=-50.;frost=0.
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://survival/Data.json"))
	assert(parsed is Dictionary, "Missing survival catalog")
	catalog = parsed
	persona = profiles.get(character, profiles.balanced)
	seed_value = seed
	budget = 1000
	inventory.clear()
	equipped.clear()
	camps.clear()
	log_events.clear()
	accumulator = 0.
	departed = false
	lowest_temp = 37.
	initial_load = 0.
	battery_backup_used = false
	cheap_backup_used = false
	carrying_bike=false
	outcome = ""
	state = {"hp":100., "stamina":100., "temperature":37., "energy":85., "hydration":85., "fatigue":0., "wetness":0., "stress":0., "injury":0, "risk":0., "battery":100., "elapsed":0., "world_minutes":660., "distance":0., "night":false, "hr":72., "hr_trend":0, "exertion_strained":false, "sprint_locked":false, "trash_kg":0., "lnt_count":0, "filter_cd":0., "poncho_wind_t":0., "fake_shell_rain_t":0., "fake_shell_soaked":false, "umbrella_wind_t":0., "toothpaste_left":0, "dropped_biscuits":0, "biscuit_regret_shown":false, "photos":{}, "last_use_note":"", "buffs":{"satiety":0., "electrolyte":0., "painkiller":0., "warmer":0., "caffeine":0., "altitude":0., "blister":0., "foot_warmer":0., "fever":0., "plastic_wrap":0.}}
	state.merge({"bedding":{},"wounds":{},"damage":{},"trend":{},"down":false,"spray":0.,"wrap":0.,"fixed":false,"ascent":0.,"altitude":1480.,"dizzy":0.,"altitude_stage":0,"cold_load":0.,"illness":0})
	elevation_ref=INF;recent_gain=0.;fatal_reason=""
	if weather_override == "clear":
		plan = [[0., "clear"], [9999., "clear"], [19999., "clear"]]
	elif weather_override == "front":
		plan = [[0., "overcast"], [120., "wind"], [320., "rain"]]
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var first := "clear" if rng.randf()<.45 else "overcast"
		var choices := ["fog","wind","rain","snow"]
		var front: String = choices[rng.randi_range(0, choices.size()-1)]
		plan = [[0.,first],[rng.randf_range(260.,460.),front],[rng.randf_range(670.,800.),"overcast"]]

func set_route(full:bool, weather_override:String)->void:
	expedition=full
	if not full:return
	state.world_minutes=480.
	if weather_override.is_empty():
		var front:String=plan[1][1]
		plan=[[0.,plan[0][1]],[plan[1][0]*1.8,front],[plan[2][0]*1.55,"overcast"],[1450.,front],[1740.,"overcast"]]

func choose_season(index:int,override_weather:String="")->void:
	season=clampi(index,0,2)
	mountain.configure(seed_value,season if override_weather.is_empty() else -1)
	if override_weather!="":return
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var scale:=rng.randf_range(.89,1.08)*(1. if expedition else .43)
	var fronts:Array=[
		[[0,"clear"],[198,"overcast"],[292,"rain"],[404,"clear"],[792,"fog"],[877,"overcast"],[1128,"wind"],[1205,"clear"]],
		[[0,"overcast"],[149,"fog"],[271,"rain"],[410,"clear"],[610,"wind"],[819,"overcast"],[935,"rain"],[1130,"fog"],[1305,"wind"],[1500,"overcast"]],
		[[0,"overcast"],[78,"wind"],[174,"snow"],[368,"fog"],[468,"overcast"],[539,"snow"],[735,"wind"],[842,"fog"],[1010,"snow"],[1179,"wind"],[1280,"overcast"],[1375,"snow"]]]
	plan=[]
	for row in fronts[season]:plan.append([float(row[0])*scale,row[1]])

func fall(hard:bool)->void:
	falls+=1
	fall_time=state.elapsed
	state.hp=maxf(0.,state.hp-(12. if hard else 5.))
	state.stamina=maxf(0.,state.stamina-9.)
	var side:="_l" if tilt<0 or (tilt==0 and falls%2==1) else "_r"
	if state.hp<=0.:fatal_reason="跌倒后伤重"
	if hard:wound("ankle"+side,mini(3,2+int(state.injury)))
	else:wound("arm"+side,1)
	state.risk=16.
	tilt=0
	_event("sprain" if hard else "slip")
	state.last_use_note="I 查看身体" if season==2 else ("摔倒扭伤  /  护理后休息可加快恢复" if hard else "滑倒擦伤  /  放慢速度再起步")
	_check_fragile_on_fall()

func _check_fragile_on_fall() -> void:
	if inventory.has("cherry_tomatoes") and not inventory.has("pack_cover"):
		drop("cherry_tomatoes")
		_event("tomato_crushed")
		if str(state.get("last_use_note","")).is_empty():
			state["last_use_note"] = "滑倒时把背包里的圣女果压烂了"
	if inventory.has("watermelon"):
		drop("watermelon")
		state.wetness = clampf(float(state.wetness) + 0.18, 0., 1.)
		_event("watermelon_smashed")
		state["last_use_note"] = "摔跤把包里的西瓜摔稀碎，流了一身西瓜汁！"

func balance_step(dt:float,mode:String,env:Dictionary,ground:float,rain:float,wind:float,stab:float)->void:
	if state.down:
		state.risk=0.
		tilt=0
		return
	var sprint:=mode=="fast"
	var jogging:=mode=="jog"
	var riding:=mode=="ride"
	var careful:=mode=="careful"
	var moving:=mode!="idle"
	var down:=float(env.get("downhill",0.))
	var slope:=float(env.get("slope",0.))
	var wet:=maxf(rain,float(state.wetness)*.6)
	var rough:=ground+float(env.get("loose",0.))
	var strain:=smoothstep(12.,40.,sprint_seconds)+smoothstep(149.,176.,state.hr)*.45
	var footing:=rough*(.61+.8*wet)+down*(1.25+wet*1.25)
	# Foot placement matters on broken ground. Wind and riding use their own rules.
	if not riding:footing*=1.-.30*(float(persona[3])-4.)*smoothstep(.24,.65,rough)
	var hazard:=footing+minf(.58,wind*.029)+wet*.17
	hazard+=state.dizzy*.0038+.38*maxf(0.,load_ratio()-.42)+.22*state.fatigue/100.+.1*state.injury
	if sprint:hazard=hazard*1.34+.62*strain+slope*.77
	elif jogging:hazard=hazard*1.12+slope*.26+float(env.get("run_blend",0.))*.28
	elif riding:
		var v:=float(env.get("bike_speed",0.))
		var turn:=absf(float(env.get("steer",0.)))
		var uphill:=smoothstep(.16,.53,slope)*(1.-smoothstep(1.25,3.65,v))
		var downhill:=smoothstep(.08,.60,down)*smoothstep(2.1,7.2,v)
		hazard=hazard*.43+v*v*(.006+rough*.058+wet*.02+turn*(.014+.012*wet)+down*.028)+rough*.61
		hazard+=uphill*(2.3-.98*float(env.get("strokes",0.)))+1.45*downhill
		if v<.6:hazard*=.25
	elif mode=="carry":hazard+=.17
	hazard*=stab*[.86,1.,1.14][season]
	if careful:hazard*=.38
	var old:float=state.risk
	var delta:=clampf((hazard-.74)*13.,-12.,19.)
	if not moving:delta=-38.
	elif bool(env.get("gully",false)) and not riding:
		# A traverse or pause regains balance. Straight steep steps build risk even crouched.
		if careful and env.get("crouch",false):
			delta=clampf((down-.60)*24.+wet*4.5+1.2*state.injury,-14.,12.)
		else:delta=clampf((down-.24)*46.+wet*8.,-8.,32.)
	elif careful:delta=minf(delta,-24.)
	elif riding:
		var v:=float(env.get("bike_speed",0.))
		var steady:=float(env.get("steady",0.))
		var counter:=bool(env.get("countersteer",false))
		if v<.6:delta=-38.
		elif steady>.1:delta=-36.-24.*steady
		elif bool(env.get("brake",false)):delta=-24.
		else:
			delta=clampf((hazard-.74)*19.,-16.,44.)
			if tilt!=0 and int(env.get("counter",0))*tilt>0:delta=minf(delta+12.,48.)
		if tilt!=0 and counter:delta=minf(delta,-40.)
	elif jogging:
		if tilt!=0 and hazard<1.10:delta=minf(delta,-9.)
	elif not sprint:
		if tilt!=0:delta=minf(-14.,delta)
		elif down>.48 and wet>.48 and hazard>1.65:delta=minf(6.,delta)
		else:delta=minf(delta,(44.-old)*1.5)
	if not riding and tilt!=0 and int(env.get("counter",0))*tilt<0:delta-=34.
	if float(state.elapsed)-fall_time<3.:delta=minf(delta,0.)
	state.risk=clampf(old+dt*delta,0.,100.)
	if state.risk>=(38. if riding else 53.) and tilt==0:
		tilt=1 if sin(seed_value+state.distance*.23)>0. else -1
		_event("unstable_footing")
	elif tilt!=0 and state.risk<(21. if riding else 32.):
		tilt=0
		saves+=1
	if state.risk>=100. and riding:
		impact(maxf(3.2,float(env.get("bike_speed",0.))*1.17),0.,true,float(tilt))
	elif state.risk>=100.:fall(down>.21 or rough>.49 or wet>.55 or state.stamina<41. or falls%2==1)

func buy(id: String) -> bool:
	if departed or not catalog.has(id): return false
	var item: Dictionary = catalog[id]
	if budget < int(item.price) or (not item.stackable and inventory.has(id)) or inventory.get(id,0)>=8: return false
	budget -= int(item.price)
	inventory[id] = int(inventory.get(id,0))+1
	if item.category in WEAR_SLOTS: equip(id)
	return true

func sell(id: String) -> bool:
	if departed or not drop(id): return false
	budget += int(catalog[id].price)
	return true

func equip(id: String) -> bool:
	if not inventory.has(id): return false
	var slot: String = catalog[id].category
	if slot not in WEAR_SLOTS: return false
	if equipped.get(slot,"")==id: equipped.erase(slot)
	else: equipped[slot]=id
	return true

func discard(id: String) -> bool:
	if not drop(id): return false
	if id == "biscuit" and departed:
		state["dropped_biscuits"] = int(state.get("dropped_biscuits", 0)) + 1
	return true

func drop(id: String) -> bool:
	if not inventory.has(id): return false
	inventory[id] = int(inventory[id])-1
	if inventory[id] <= 0:
		inventory.erase(id)
		state.bedding.erase(id)
		if id=="poles": pole_count=0
		var slot: String = catalog[id].category
		if equipped.get(slot,"")==id: equipped.erase(slot)
	return true

func _apply_buffs(e: Dictionary) -> void:
	var buffs: Dictionary = state.get("buffs",{})
	for k: String in BUFF_KEYS:
		var ek := k + "_sec"
		if e.has(ek): buffs[k] = maxf(float(buffs.get(k,0.)), float(e[ek]))
	state["buffs"] = buffs

func _pack_trash(e: Dictionary) -> void:
	if e.has("trash_kg") and inventory.has("lnt_bag"):
		state["trash_kg"] = float(state.get("trash_kg",0.)) + float(e.trash_kg)
		state["lnt_count"] = int(state.get("lnt_count",0)) + 1

func _has_hot_water(env: Dictionary = {}) -> bool:
	if inventory.has("thermos"): return true
	if inventory.has("stove_kit"):
		var wind := float(weather().wind) * float(env.get("wind_multiplier",1.))
		return bool(env.get("shelter",false)) or bool(env.get("can_pitch_tent",false)) or wind < 7.0
	return false

func _sync_illness() -> void:
	var prev: int = int(state.illness)
	if float(state.cold_load) < 15.: state.illness = 0
	elif float(state.cold_load) < 85. and prev == 2: state.illness = 1
	elif float(state.cold_load) >= 55. and prev == 0: state.illness = 1

func _sync_altitude() -> void:
	var d := float(state.dizzy)
	state.altitude_stage = 3 if d >= 74. else (2 if d >= 50. else (1 if d >= 28. else 0))

func use(id: String, env: Dictionary = {}) -> bool:
	if not inventory.has(id) or outcome!="": return false
	state["last_use_note"] = ""
	var raw_e: Dictionary = catalog[id].effects
	var e: Dictionary = raw_e.duplicate()
	var wx := weather()
	var air := float(wx.temperature) - (2. if bool(state.night) else 0.)
	var buffs: Dictionary = state.get("buffs",{})
	var has_hot := _has_hot_water(env)
	var via_stove := (not inventory.has("thermos")) and inventory.has("stove_kit") and has_hot
	if e.has("filter_water"):
		if float(state.get("filter_cd",0.)) > 0.:
			state["last_use_note"] = "滤水器冷却中"
			return false
		var lake_source := bool(env.get("lake_source",false))
		var has_water_src: bool = lake_source or float(wx.rain) > 0.1 or str(wx.id) == "snow" or bool(env.get("shelter",false)) or bool(env.get("can_pitch_tent",false))
		if not has_water_src:
			state["last_use_note"] = "干脊无水源，请在背风岩/营地或雨雪时使用"
			return false
		state.hydration = clampf(float(state.hydration)+28., 0., 100.)
		state["filter_cd"] = 45.
		state["last_use_note"] = "已过滤湖水, 补充水分" if lake_source else "已过滤山间水源补充水分"
		_event("use:water_filter")
		return true
	if e.has("noodle_hot"):
		if has_hot:
			e["energy"] = 42.; e["hydration"] = 12.; e.erase("hydration_cost"); e["warm_instant"] = 0.55; e["fatigue_relief"] = 12.; e["stress_relief"] = 20.
			state["last_use_note"] = "用高山炉头烧水煮开了红烧牛肉面，热汤驱寒" if via_stove else "用保温杯热水泡开了红烧牛肉面，热汤驱寒"
		elif bool(env.get("shelter",false)) and inventory.has("water"):
			e["energy"] = 36.; e["hydration"] = 6.; e.erase("hydration_cost"); e["warm_instant"] = 0.25; e["fatigue_relief"] = 8.; e["stress_relief"] = 12.
			state["last_use_note"] = "在背风处用冷水泡开方便面"
		else:
			state["last_use_note"] = "没热水，干啃了一包方便面（略口渴）"
	elif e.has("rice_hot"):
		if has_hot:
			e["energy"] = 46.; e["warm_instant"] = 0.45; e["fatigue_relief"] = 10.; e["stress_relief"] = 15.; e["satiety_sec"] = 240.
			state["last_use_note"] = "用高山炉头热水焖熟了冻干饭，扎实顶饿" if via_stove else "用保温杯热水焖熟了冻干饭，扎实顶饿"
		else:
			e["energy"] = 34.; e["hydration_cost"] = 10.; e["satiety_sec"] = 180.
			state["last_use_note"] = "无热水冷泡冻干饭，口感偏硬但抗饿"
	elif e.has("soup_hot"):
		if has_hot:
			state["last_use_note"] = "用炉头煮了碗热紫菜蛋花汤，暖胃又解渴" if via_stove else "热腾腾的紫菜蛋花汤下肚，瞬间暖胃"
		else:
			e["hydration"] = 10.; e["energy"] = 6.; e.erase("warm_instant"); e["stress_relief"] = 6.
			state["last_use_note"] = "无热水冲不开，勉强喝了口冷水汤"
	elif e.has("coffee_hot"):
		if has_hot:
			e["warm_instant"] = 0.25; e["stress_relief"] = 10.
			state["last_use_note"] = "现烧热水冲开黑咖啡，精神一振" if via_stove else "冲了一杯热黑咖啡，精神一振"
		else:
			e["stamina_boost"] = 16.; e["fatigue_relief"] = 8.; e["hydration_cost"] = 4.
			state["last_use_note"] = "冷水冲服黑咖啡，苦涩提神"
	elif e.has("freeze_temp"):
		if air < float(e.freeze_temp) and float(buffs.get("warmer",0.)) <= 0.:
			e["energy"] = 20.; e["stamina_boost"] = 4.; e["stress_relief"] = 4.
			state["last_use_note"] = "低温下士力架冻得像砖头，费劲才咬开"
		elif air < float(e.freeze_temp):
			state["last_use_note"] = "贴身暖宝宝把士力架捂软了，能量满满"
	elif e.has("wind_cool_meal"):
		var local_w := float(wx.wind) * float(env.get("wind_multiplier",1.))
		if local_w >= 8.0 and not bool(env.get("shelter",false)):
			e["warm_instant"] = 0.55
			state["last_use_note"] = "大风里吃自热小火锅，热气散得稍快但依旧解馋"
		else:
			state["last_use_note"] = "热腾腾的自热小火锅下肚，整个人活过来了"
	if id in ["instant_noodles","freeze_dried_rice","naan","biscuit"] and inventory.has("laoganma"):
		e["warm_instant"] = float(e.get("warm_instant",0.)) + 0.2
		e["stress_relief"] = float(e.get("stress_relief",0.)) + 10.
		if not str(state.get("last_use_note","")).is_empty():
			state["last_use_note"] = str(state["last_use_note"]) + "（拌了老干妈更香暖）"
	if e.has("splint_fix"):
		if state.wounds.is_empty() and int(state.injury) == 0:
			state["last_use_note"] = "目前无骨折或扭伤，无需使用夹板"
			return false
		state.fixed = true
		state.wrap = maxf(float(state.wrap), 600.)
		state.hp = minf(100., float(state.hp) + 6.)
		_support()
		if e.has("stress_relief"):
			state.stress = maxf(0., float(state.stress) - float(e.stress_relief))
		state["last_use_note"] = "铝制夹板稳固固定伤处，休整恢复显著加快"
		_pack_trash(e)
	elif e.has("oxygen_dizzy"):
		state.dizzy = maxf(0., float(state.dizzy) - float(e.oxygen_dizzy))
		_sync_altitude()
		state.hr = maxf(68., float(state.hr) - 18.)
		if e.has("stamina_boost"):
			state.stamina = clampf(float(state.stamina) + float(e.stamina_boost), 0., 100. - float(state.fatigue)*.45)
		_apply_buffs(e)
		_pack_trash(e)
		state["last_use_note"] = "深吸便携氧气，高反头晕明显缓解"
	elif e.has("cold_relief") or e.has("fever_relief") or e.has("dizzy_relief"):
		if e.has("cold_relief"):
			var cold_mul := 1.5 if (bool(e.get("hot_boost_med",false)) and has_hot) else 1.0
			state.cold_load = maxf(0., float(state.cold_load) - float(e.cold_relief) * cold_mul)
		if e.has("fever_relief"):
			state.cold_load = maxf(0., float(state.cold_load) - float(e.fever_relief))
		_sync_illness()
		if e.has("dizzy_relief"):
			state.dizzy = maxf(0., float(state.dizzy) - float(e.dizzy_relief))
			_sync_altitude()
		if e.has("fatigue_relief"):
			state.fatigue = maxf(0., float(state.fatigue) - float(e.fatigue_relief))
		if e.has("warm_instant") and float(state.temperature) < 37.2:
			state.temperature = minf(37.2, float(state.temperature) + float(e.warm_instant))
		if e.has("stress_relief"):
			state.stress = maxf(0., float(state.stress) - float(e.stress_relief))
		_apply_buffs(e)
		_pack_trash(e)
		if e.has("fever_relief"):
			state["last_use_note"] = "贴上退热贴，高热不适明显缓解"
		elif bool(e.get("hot_boost_med",false)) and has_hot:
			state["last_use_note"] = "热水冲服999感冒灵，浑身发汗轻松许多"
		elif id == "fengyoujing":
			state["last_use_note"] = "太阳穴抹上风油精，凉意上头瞬间清醒"
	elif e.has("sprain_spray"):
		state.spray=300.
		if int(state.injury) > 0:
			state["last_use_note"] = "喷雾已使用, 休息可加快恢复"
		else:
			state["last_use_note"] = "喷涂云南白药舒缓肌肉酸痛"
		state.risk = maxf(0., float(state.risk)-float(e.get("risk_relief",0.)))
		state.stress = maxf(0., float(state.stress)-float(e.get("stress_relief",0.)))
		_apply_buffs(e)
		_pack_trash(e)
	elif e.has("light_heal"):
		if state.wounds.is_empty() and int(state.injury) == 0 and float(state.hp) >= 100. and float(buffs.get("blister",0.)) > 120.: return false
		state.hp = minf(100., float(state.hp)+8.)
		state.wrap=300.
		state.fixed=true
		if int(state.injury) == 1:
			state["last_use_note"] = "已包扎, 休息可加快恢复"
		elif int(state.injury) >= 2:
			state["last_use_note"] = "已临时固定, 请休息"
		else:
			state["last_use_note"] = "弹力绷带固定踝关节，降低滑倒磨泡风险"
		_apply_buffs(e)
		_pack_trash(e)
	elif e.has("energy") or e.has("hydration") or e.has("stamina_boost") or e.has("warm_instant") or e.has("satiety_sec") or e.has("electrolyte_sec") or e.has("painkiller_sec") or e.has("warmer_sec") or e.has("caffeine_sec") or e.has("altitude_sec") or e.has("blister_sec") or e.has("foot_warmer_sec") or e.has("dry_wetness"):
		if e.has("energy"): state.energy=clampf(float(state.energy)+float(e.energy),0.,100.)
		if e.has("hydration") or e.has("hydration_cost"):
			state.hydration=clampf(float(state.hydration)+float(e.get("hydration",0.))-float(e.get("hydration_cost",0.)),0.,100.)
		if e.has("fatigue_relief"):
			state.fatigue=maxf(0.,float(state.fatigue)-float(e.fatigue_relief))
		if e.has("stamina_boost"):
			state.stamina=clampf(float(state.stamina)+float(e.stamina_boost),0.,100.-float(state.fatigue)*.45)
		if bool(e.get("unlock_sprint",false)):
			state.sprint_locked=false
		if e.has("warm_instant") and float(state.temperature)<37.2:
			state.temperature=minf(37.2,float(state.temperature)+float(e.warm_instant))
		if e.has("cold_chill") and air < 4.0:
			state.temperature=maxf(34.0,float(state.temperature)-float(e.cold_chill))
			state["last_use_note"] = "冰可乐一口回魂，但寒风里略微凉胃"
		if e.has("dry_wetness"):
			state.wetness=maxf(0.,float(state.wetness)-float(e.dry_wetness))
			state["last_use_note"] = "换上干燥美利奴羊毛袜，双脚瞬间回暖"
		if e.has("stress_relief"):
			state.stress=maxf(0.,float(state.stress)-float(e.stress_relief))
		if id == "watermelon":
			state["last_use_note"] = "咔嚓啃完半个山顶冰西瓜，汁水横流爽飞了"
		_apply_buffs(e)
		_pack_trash(e)
	elif e.has("emergency_paste"):
		var has_food := false
		for k: String in inventory:
			if k == "toothpaste": continue
			if float(catalog[k].effects.get("energy", 0.)) > 0.:
				has_food = true
				break
		if has_food or float(state.energy) >= 15.:
			state["last_use_note"] = "现在还不至于吃牙膏"
			return false
		state.energy = clampf(float(state.energy) + 12., 0., 100.)
		state.dizzy = maxf(0., float(state.dizzy) - 10.)
		_sync_altitude()
		state.stress = maxf(0., float(state.stress) - 8.)
		state.hydration = clampf(float(state.hydration) - 4., 0., 100.)
		var left: int = int(state.get("toothpaste_left", 0))
		if left <= 0: left = int(e.emergency_paste)
		left -= 1
		if left <= 0:
			state["toothpaste_left"] = 0
			drop(id)
			state["last_use_note"] = "挤完最后一口薄荷牙膏续命（余 0 口）"
		else:
			state["toothpaste_left"] = left
			state["last_use_note"] = "断粮绝境中靠薄荷牙膏吊着一口气（余 %d 口）"%left
		_event("use:toothpaste")
		return true
	elif e.has("cheap_backup"):
		if cheap_backup_used or float(state.battery) >= 100.:
			state["last_use_note"] = "杂牌充电宝电量已耗尽" if cheap_backup_used else "手机电量已满"
			return false
		if air < 2.0:
			if float(buffs.get("warmer", 0.)) <= 0. and not bool(env.get("tent", false)):
				state["last_use_note"] = "廉价电芯低温罢工，一格电也充不进去"
				_event("cheap_bank_frozen")
				return false
			state.battery = minf(100., float(state.battery) + float(e.get("cold_backup", 18.)))
			cheap_backup_used = true
			state["last_use_note"] = "暖和后杂牌充电宝勉强挤出 18% 电量"
			_event("backup_power_cheap")
			return true
		state.battery = minf(100., float(state.battery) + float(e.cheap_backup))
		cheap_backup_used = true
		state["last_use_note"] = "杂牌充电宝虚标严重，只充进了 25% 电量"
		_event("backup_power_cheap")
		return true
	elif e.has("camera_photo"):
		var lm_id := str(env.get("photo_landmark_id", ""))
		var lm_name := str(env.get("photo_landmark_name", ""))
		if lm_id.is_empty():
			state["last_use_note"] = "这里不是观景打卡点（林窗/风口/回望台/导向架可拍）"
			return false
		var photos: Dictionary = state.get("photos", {})
		if photos.has(lm_id):
			state["last_use_note"] = "「%s」已经拍过打卡照了"%lm_name
			return false
		photos[lm_id] = lm_name
		state["photos"] = photos
		state.stress = maxf(0., float(state.stress) - float(e.camera_photo))
		state["last_use_note"] = "咔嚓！在「%s」拍出山系大片（压力 -28）"%lm_name
		_event("photo:" + lm_id)
		return true
	elif e.has("lnt_pack"):
		if float(state.wetness) <= 0.45 and equipped.has("outer"):
			state["last_use_note"] = "衣服不算湿且有外层，暂无需套垃圾袋应急"
			return false
		buffs["plastic_wrap"] = maxf(float(buffs.get("plastic_wrap", 0.)), 180.)
		state["buffs"] = buffs
		state["last_use_note"] = "把无痕垃圾袋套在身上临时挡风防水（走起来哗啦作响）"
		drop(id)
		_event("use:lnt_bag")
		return true
	elif e.has("heal"):
		if state.wounds.is_empty() and state.injury == 0 and state.hp >= 100.: return false
		state.hp=minf(100.,state.hp+12.)
		state.fixed=true
		state.wrap=300.
		state.last_use_note="已急救并固定, 请休息"
	elif e.has("backup"):
		if battery_backup_used or state.battery>=100.: return false
		state.battery=minf(100.,state.battery+float(e.backup))
		battery_backup_used=true
		_event("backup_power")
		return true
	else: return equip(id)
	drop(id)
	_event("use:"+id)
	return true

func weight() -> float:
	var total := 1.75 + float(state.get("trash_kg",0.))
	for id: String in inventory:
		if id!="bike" or carrying_bike:total+=float(inventory[id])*float(catalog[id].weight_kg)
	return total

func load_ratio() -> float:
	return weight()/Hikers.comfort(persona)

# A small day pack costs roughly the same for everyone. With a full pack or
# a bike on the shoulder the individual load rating applies in full.
func travel_load() -> float:
	var kg:=weight()
	return lerpf(kg/Hikers.comfort(profiles.balanced),kg/Hikers.comfort(persona),smoothstep(3.,10.,kg))

func jog_form(blend:float) -> float:
	return maxf(0.,float(persona[2])-4.)*(1.-smoothstep(.5,1.,load_ratio()))*(1.-clampf(blend,0.,1.))

func terrain(env: Dictionary) -> Array:
	return GROUND.get(str(env.get("terrain","trail")),GROUND.trail)

func movement_mode(mode: String) -> String:
	if mode=="idle": return "idle"
	if state.down or state.injury>=2:return "careful"
	if mode in ["jog","fast"] and (state.dizzy>=74. or state.illness==2):return "walk"
	if mode=="jog" and state.stamina<8.:return "walk"
	if state.stamina<=.05: return "careful"
	if mode=="fast" and (state.stamina<20. or bool(state.get("sprint_locked",false))): return "walk"
	return mode

func speed(mode: String, env: Dictionary = {}) -> float:
	if state.is_empty() or outcome!="": return 0.
	if state.down:return 0. if mode=="idle" else (.42 if state.stamina>8. else .24)
	var run_speed := 4.0 - .32*pole_count
	var jog_speed:=2.85-.16*pole_count
	var blend:=float(env.get("run_blend",1. if mode=="fast" else 0.))
	var pace:=lerpf(jog_speed,run_speed,blend)
	if mode=="jog":pace*=1.+.065*jog_form(blend)
	var base:float={"idle":0.,"careful":.8,"walk":1.9,"jog":pace,"fast":pace,"push":1.40,"carry":1.23}.get(movement_mode(mode),1.9)
	var slope := clampf(float(env.get("slope",0.)),0.,1.)
	var buffs: Dictionary = state.get("buffs",{})
	var inj_pen := .0625 if float(buffs.get("painkiller",0.))>0. else .125
	var status := (1.-float(state.injury)*inj_pen)*lerpf(.62,1.,smoothstep(33.5,36.,float(state.temperature)))
	if state.hydration<15.: status *= lerpf(.82,1.,float(state.hydration)/15.)
	var ground_speed := float(terrain(env)[0])
	if inventory.has("crampons") and str(env.get("terrain","")) in ["snow","wet_rock"]:
		ground_speed = lerpf(ground_speed,1.,.5)
	if equipped.get("outer","") == "hiking_poncho" and float(weather().wind)*clampf(float(env.get("wind_multiplier",1.)),0.,2.) >= 7.0:
		ground_speed *= .94
	if season>=0:
		var descent:=float(env.get("downhill",0.))
		var downhill_gain:=.14*smoothstep(0.,.22,descent)-.39*smoothstep(.26,.92,descent)
		base*=(1.+downhill_gain)*(1.-.26*slope)
		if movement_mode(mode)=="fast":base*=1.-.18*smoothstep(153.,179.,state.hr)
		if state.injury>0 and mode=="fast":base*=.82
		if state.injury>=3:base*=.71
		base*=1.-.21*smoothstep(26.,90.,state.dizzy)
		if bool(env.get("crouch",false)):base*=.84
	return base/(1.+.45*pow(travel_load(),1.5))*(.9+float(persona[3])*.025)*ground_speed*(1.-.35*slope)*status

func drain_phone(amount:float)->void:
	var before:float=state.battery
	state.battery=maxf(0.,before-amount)
	if before>15. and state.battery<=15.:_event("battery_low")
	if before>0. and state.battery<=0.:_event("battery_depleted")

func next_weather()->String:
	if mountain.kind!="" and state.altitude>2800.:
		if mountain.age<0.:return mountain.kind
		for i in range(plan.size()-1,-1,-1):
			if plan[i][0]<=state.elapsed:return plan[i][1]
	for step in plan:
		if step[0]>state.elapsed:return step[1]
	return ""

func forecast() -> Dictionary:
	return {"current":weather().id,"first":plan[0][1],"front":plan[1][1],"front_at":plan[1][0],"clears_at":plan[2][0]}

func weather() -> Dictionary:
	var elapsed: float = state.get("elapsed",0.)
	var at := 0
	for i: int in range(1,plan.size()):
		if elapsed>=float(plan[i][0]): at=i
	var previous: String = plan[maxi(0, at-1)][1]
	var current: String = plan[at][1]
	var amount := clampf((elapsed-float(plan[at][0]))/22.,0.,1.) if at>0 else 1.
	var w := {}
	for k: String in WX[current]: w[k]=lerpf(float(WX[previous][k]),float(WX[current][k]),amount)
	if season>=0:
		w.temperature+=[7.,1.,-7.][season]
		w.wind*=[.82,1.,1.26][season]
	w["id"]=current
	w["night"]=state.get("night",false)
	w["warning"]=""
	if at+1<plan.size() and elapsed>=float(plan[at+1][0])-22.:
		w.warning=plan[at+1][1]
	mountain.apply(w,state.altitude)
	return w

func search_camp(id: String) -> Dictionary:
	if camps.has(id): return {}
	camps[id]=true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/camp/%s" % [seed_value,id])
	var v := rng.randf()
	var count := 0 if v<.35 else (1 if v<.85 else 2)
	var pool := ["water","maidong","bar","biscuit","snickers","zhacai","egg_sausage","instant_noodles","trail_mix","latiao","white_rabbit","seaweed_soup","glucose","cold_med","fengyoujing","bandage_kit","warmer","foot_warmer","electrolyte","painkiller","first_aid"]
	var found := {}
	for i: int in range(count):
		var item: String=pool[rng.randi_range(0,pool.size()-1)]
		inventory[item]=int(inventory.get(item,0))+1
		found[item]=int(found.get(item,0))+1
	_event("camp:"+id)
	return found

func can_pitch(env: Dictionary) -> bool:
	return inventory.has("tent") and bool(env.get("can_pitch_tent",false)) and float(weather().wind)*float(env.get("wind_multiplier",1.))<10.

func _event(id: String) -> void:
	log_events.append({"id":id,"at":state.elapsed})
	if log_events.size()>200: log_events.pop_front()

func tick(dt: float, env: Dictionary = {}, action: Dictionary = {}) -> Dictionary:
	if outcome!="": return state
	if not departed:
		departed=true
		initial_load=weight()
		if inventory.has("cut_toothbrush"):
			state.stress = maxf(0., float(state.stress) - 4.)
	state.distance += maxf(0.,float(action.get("distance",0.)))
	accumulator += clampf(dt,0.,60.)
	while accumulator>=.5-0.000000001 and outcome=="":
		accumulator=maxf(0.,accumulator-.5)
		_step(.5,env,action)
	return state

func _step(dt: float, env: Dictionary, action: Dictionary) -> void:
	var trail_rate:=.54 if expedition else 1.
	var min_step := dt/60.*trail_rate
	state.elapsed += dt
	state.world_minutes += dt/(4. if expedition else 3.)
	state.night = float(state.world_minutes)>=1080.
	mountain.advance(dt,state.altitude)
	var wx := weather()
	wx.visibility=minf(float(wx.visibility),float(env.get("visibility",INF)))
	var req_mode := str(action.get("mode","walk"))
	var displaced: bool = bool(action.get("displaced", req_mode!="idle"))
	var pushing: bool = bool(action.get("pushing", false))
	var mode := movement_mode(req_mode) if displaced else "idle"
	var moving := mode!="idle"
	var running := mode=="fast"
	if season>=0:
		sprint_seconds=clampf(sprint_seconds+(dt if running else -dt*2.6),0.,60.)
	var rest: bool = (not moving) and (not pushing) and bool(action.get("resting",false))
	var tent := rest and bool(action.get("tent",false)) and can_pitch(env)
	var jog:=mode=="jog"
	var riding:=mode=="ride"
	var effort:float=1.18 if state.down and moving else {"idle":0.,"careful":.6,"walk":1.,"jog":1.25+float(env.get("run_blend",0.))*.52,"fast":1.9,"ride":float(env.get("pedal",.4)),"push":1.26,"carry":1.76}.get(mode,1.)
	var load_cost:=travel_load()
	var exert := effort*(1.+.8*pow(load_cost,1.5))
	var slope := clampf(float(env.get("slope",0.)),0.,1.)
	var ground := terrain(env)
	var buffs: Dictionary = state.get("buffs",{})
	var has_satiety := float(buffs.get("satiety",0.))>0.
	var has_elec := float(buffs.get("electrolyte",0.))>0.
	var has_pain := float(buffs.get("painkiller",0.))>0.
	var has_warmer := float(buffs.get("warmer",0.))>0.
	var has_caffeine := float(buffs.get("caffeine",0.))>0.
	var has_altitude := float(buffs.get("altitude",0.))>0.
	var has_blister := float(buffs.get("blister",0.))>0.
	var has_foot_warmer := float(buffs.get("foot_warmer",0.))>0.
	var has_fever_patch := float(buffs.get("fever",0.))>0.
	var has_plastic_wrap := float(buffs.get("plastic_wrap",0.))>0.
	state["filter_cd"] = maxf(0., float(state.get("filter_cd",0.)) - dt)
	var prev_hr: float = float(state.get("hr",72.))
	var hr_target: float = 72.+42.*exert
	if moving:
		hr_target += slope*12.+clampf(float(state.fatigue)/100.,0.,1.)*8.
	if has_caffeine: hr_target += 14.
	if has_altitude: hr_target -= 12.
	hr_target = clampf(hr_target, 60., 180.)
	if season>=0:
		altitude_load(dt,rest,running or (riding and effort>1.6))
		hr_target=minf(186.,hr_target+state.dizzy*.14+state.injury*3.)
	var tau := 8. if hr_target>prev_hr else (12. if has_elec else 18.)
	if season>=0 and hr_target<prev_hr:
		tau=(36. if rest else 43.)*(.91 if has_elec else 1.)+.1*state.fatigue
	state.hr = clampf(prev_hr+(hr_target-prev_hr)*(1.-exp(-dt/tau)), 60., 180.)
	var hr_rate: float = (float(state.hr)-prev_hr)/dt
	state.hr_trend = 1 if hr_rate>.35 else (-1 if hr_rate<-.35 else 0)
	if float(state.hr)>=150.: state.exertion_strained=true
	elif float(state.hr)<135.: state.exertion_strained=false
	var sprint_stam_ps := (.50 if bool(state.exertion_strained) else .12) if running else 0.
	if season>=0 and running:
		sprint_stam_ps+=(.42+1.7*slope+.37*load_ratio()+.69*smoothstep(14.,38.,sprint_seconds))
	var sprint_energy_pm := 3. if (running and bool(state.exertion_strained)) else 0.
	var sprint_water_pm := 2. if (running and bool(state.exertion_strained)) else 0.
	if season>=0 and running:
		sprint_energy_pm+=2.6+4.5*slope
		sprint_water_pm+=1.8+3.*slope
	if jog:
		sprint_stam_ps=.075+.23*slope+.085*load_cost+.13*float(ground[2])+.06*float(env.get("loose",0.))+.38*pow(float(env.get("run_blend",0.)),3.)
	elif riding:
		sprint_stam_ps=.04+.86*maxf(0.,effort-1.)+.6*slope
	elif mode in ["carry","push"]:
		sprint_stam_ps=(.28 if mode=="carry" else .07)+.25*slope
	var insulation := .30 + (.75 if has_warmer else 0.) + (.45 if has_foot_warmer else 0.)
	var wind_resist := 0.
	var wind_bonus := 0.25 if has_plastic_wrap else 0.
	var fake_soaked: bool = bool(state.get("fake_shell_soaked", false))
	var wind := float(wx.wind)*clampf(float(env.get("wind_multiplier",1.)),0.,2.)*(.15 if tent else 1.)
	if equipped.get("outer","") == "disposable_poncho" and wind >= 9.0:
		state["poncho_wind_t"] = float(state.get("poncho_wind_t",0.)) + dt
		if float(state["poncho_wind_t"]) >= 3.0:
			state["poncho_wind_t"] = 0.
			drop("disposable_poncho")
			_event("poncho_torn")
			state["last_use_note"] = "山脊大风把一次性薄雨衣直接撕烂了！"
	else:
		state["poncho_wind_t"] = maxf(0., float(state.get("poncho_wind_t",0.)) - dt)
	var rain := float(wx.rain)*(1.-clampf(float(env.get("rain_protection",0.)),0.,1.))*(.06 if tent else 1.)
	if equipped.get("outer","") == "fake_shell" and not fake_soaked and rain > 0.05:
		state["fake_shell_rain_t"] = float(state.get("fake_shell_rain_t", 0.)) + dt
		if float(state["fake_shell_rain_t"]) >= 40.:
			state["fake_shell_soaked"] = true
			fake_soaked = true
			_event("fake_shell_soaked")
			state["last_use_note"] = "便宜冲锋衣涂层透水了，衣服里面比外面还湿！"
	var rain_resist := 0.
	for id: String in equipped.values():
		var e: Dictionary = catalog[id].effects
		insulation+=float(e.get("heat",0.))
		wind_resist=maxf(wind_resist,float(e.get("wind",0.)))
		wind_bonus+=float(e.get("wind_bonus",0.))
		var r_val := 0.05 if (id == "fake_shell" and fake_soaked) else float(e.get("rain",0.))
		rain_resist=maxf(rain_resist, r_val)
	if inventory.has("folding_umbrella") and not tent and not riding:
		if wind >= 7.0:
			state["umbrella_wind_t"] = float(state.get("umbrella_wind_t", 0.)) + dt
			if float(state["umbrella_wind_t"]) >= 2.0:
				state["umbrella_wind_t"] = 0.
				drop("folding_umbrella")
				_event("umbrella_flipped")
				state["last_use_note"] = "山风把折叠伞吹翻成大喇叭，伞骨全断了！"
		else:
			state["umbrella_wind_t"] = maxf(0., float(state.get("umbrella_wind_t", 0.)) - dt)
			if rain > 0.05: rain_resist = maxf(rain_resist, 0.55)
	if has_plastic_wrap:
		rain_resist += 0.45
	rain_resist = minf(.95, rain_resist)
	wind_resist = minf(.92, wind_resist + wind_bonus)
	if rest:
		for id:String in BEDDING:
			if state.bedding.has(id) and inventory.has(id):insulation+=float(catalog[id].effects.rest_heat)
		if inventory.has("stove_kit") and (tent or bool(env.get("shelter",false))):insulation+=.45
	var satiety_mul := .75 if has_satiety else 1.
	# Keep the cost of covering a kilometre consistent with the pre-GP03 pace.
	var distance_cost:float=(4.0/2.3) if running else (1.9/1.5 if mode=="walk" else (1.46 if jog else 1.))
	state.energy=clampf(state.energy-(((2.+3.*exert)*satiety_mul+sprint_energy_pm)*distance_cost+maxf(0.,36.-float(state.temperature)))*min_step,0.,100.)
	var water_mul:float=(1.25 if has_caffeine else 1.)*((1.12 if has_fever_patch else 1.34) if state.illness==2 else 1.)
	state.hydration=clampf(state.hydration-((1.5+2.5*exert)*water_mul+sprint_water_pm)*distance_cost*min_step,0.,100.)
	var gaiter_wet := (.65 if equipped.values().has("gaiters") else 1.)*(.75 if inventory.has("pack_cover") else 1.)
	var fake_shell_sweat := (0.08 * min_step) if (equipped.get("outer","") == "fake_shell" and fake_soaked and moving) else 0.
	state.wetness=clampf(state.wetness+(rain*(1.-rain_resist)*.20*gaiter_wet-(1.-rain)*(.11 if rest else .04))*min_step+fake_shell_sweat,0.,1.)
	var air := float(wx.temperature)-(2. if state.night else 0.)
	var heat := (.12+.14*effort)*lerpf(.54,1.,smoothstep(0.,40.,float(state.energy)))
	var wet_loss := .24*float(state.wetness)*(.60 if has_foot_warmer else 1.)
	var loss := (.14+.025*maxf(0.,10.-air)+.025*wind*(1.-wind_resist)+wet_loss)/(1.+.55*insulation)
	state.temperature=minf(37.3,state.temperature+clampf(heat-loss,-.65,.25)*min_step)
	lowest_temp=minf(lowest_temp,float(state.temperature))
	if season>=0:illness_step(dt,air,rest,tent or (rest and bool(env.get("shelter",false))))
	var slope_mul := .39 if inventory.has("knee_brace") else .60
	if has_altitude: slope_mul *= .85
	var stamina_load := float(ground[1])*(1.+slope_mul*slope)*(.88 if has_blister else 1.)
	var recovery := lerpf(.35,1.,smoothstep(0.,40.,minf(float(state.energy),float(state.hydration))))*lerpf(.35,1.,smoothstep(34.,36.5,float(state.temperature)))*(1.35 if has_elec else 1.)
	var ill_pen := float(([1.,.90,.82] if has_fever_patch else [1.,.78,.55])[int(state.illness)])
	recovery*=ill_pen*[1.,1.,.82,.62][state.altitude_stage]
	var fatigue_delta := (exert*stamina_load*2.5+(1.2 if state.energy<15. else 0.)) if moving else (-2. if rest and (tent or bool(env.get("shelter",false))) else -.25)
	var has_sunglasses: bool = str(equipped.get("eyes","")) == "sunglasses"
	if moving:
		if inventory.has("knee_brace"): fatigue_delta*=.82
		if has_pain: fatigue_delta*=.80
		if has_sunglasses and (str(wx.id)=="clear" or wind>=8.): fatigue_delta*=.90
	var stamina_delta := (-2.8*exert*stamina_load*(1.2-float(persona[2])*.06)-sprint_stam_ps*60./trail_rate) if moving else (40. if rest else 23.)*recovery/trail_rate
	if jog:stamina_delta*=1.-.24*jog_form(float(env.get("run_blend",0.)))
	if mode=="walk":stamina_delta*=distance_cost
	if season>=0:
		if not moving:stamina_delta*=3.6 if rest else 2.45
		elif mode=="walk" and slope<.28 and state.hr<144. and state.stamina<47.:stamina_delta=45.*recovery/trail_rate
		if running:fatigue_delta*=2.1
		elif jog:fatigue_delta*=1.18
		if rest:fatigue_delta*=3.
		frost=smoothstep(0.,1.,(36.-float(state.temperature))*.65)
	if not moving and rest and inventory.has("camp_chair"):
		stamina_delta*=1.35
	if (not moving) and pushing:
		fatigue_delta=0.
		stamina_delta=0.
	state.fatigue=clampf(state.fatigue+fatigue_delta*min_step,0.,100.)
	state.stamina=clampf(state.stamina+stamina_delta*min_step,0.,100.-float(state.fatigue)*.45)
	if float(state.stamina)<20.: state.sprint_locked=true
	elif float(state.stamina)>=30.: state.sprint_locked=false
	var stab := .85 if inventory.has("knee_brace") else 1.
	if mode in ["idle","careful","walk"] and not action.get("hands_busy",false):
		stab=minf(stab,1.-.20*pole_count)
	var terrain_id := str(env.get("terrain",""))
	if inventory.has("crampons") and terrain_id in ["snow","wet_rock"]: stab*=.50
	if equipped.values().has("gaiters") and terrain_id in ["scree","snow"]: stab*=.82
	if str(equipped.get("hands","")) == "gloves": stab*=.88
	if has_blister and terrain_id in ["scree","boulder","wet_rock"]: stab*=.85
	if has_plastic_wrap: stab*=1.15
	var danger := float(ground[2])*(1.+slope)*pow(effort,1.4)*(1.+load_ratio()*.6)*(1.+rain*.75+float(state.wetness)*.4)*(1.+float(state.fatigue)/130.)*stab/(.88+float(persona[3])*.065)
	if mode=="careful": danger*=.62
	if season>=0:
		balance_step(dt,mode,env,float(ground[2]),rain,wind,stab)
	else:
		var before: float=state.risk
		state.risk=clampf(before+(16.*(danger-.72) if moving else -18.)*dt/60.,0.,100.)
		if before<55. and state.risk>=55.: _event("unstable_footing")
		if state.risk>=100.:
			state.hp=maxf(0.,state.hp-9.)
			state.injury=mini(2,int(state.injury)+1)
			state.risk=25.
			_event("slip")
			_check_fragile_on_fall()
	var has_nav: bool = bool(action.get("navigation",false))
	var cold_batt := 0. if has_warmer else maxf(0.,4.-air)*.5
	var rain_batt := 0. if (inventory.has("lnt_bag") or inventory.has("pack_cover")) else rain*.6
	drain_phone((.7+(6. if has_nav else 0.)+(7. if bool(action.get("flashlight",false)) else 0.)+cold_batt+rain_batt)*min_step)
	_recover(dt,moving or pushing,running,rest,tent,float(env.get("downhill",0.)))
	var harm := (8. if state.energy<=0. else 0.)+(10. if state.hydration<=0. else 0.)+maxf(0.,35.-float(state.temperature))*10.
	state.hp=maxf(0.,state.hp-harm*min_step)
	var target := clampf((37.-float(state.temperature))*22.+float(state.fatigue)*.30+float(state.injury)*9.+(10. if wx.visibility<21. else 0.),0.,100.)
	if has_sunglasses and (str(wx.id)=="clear" or wind>=8.): target*=.80
	if inventory.has("cut_toothbrush"): target = maxf(0., target - 4.)
	if inventory.has("folding_umbrella") and str(wx.id)=="clear" and wind < 7.0 and not tent and not riding: target*=.88
	if rest and inventory.has("camp_chair"): target*=.50
	state.stress=move_toward(state.stress,target,dt*.32)
	if int(state.get("dropped_biscuits", 0)) > 0 and not bool(state.get("biscuit_regret_shown", false)) and float(state.energy) < 12.:
		state["biscuit_regret_shown"] = true
		_event("biscuit_regret")
		state["last_use_note"] = "肚子空了，你想起刚才嫌重扔掉的压缩干粮"
	for k: String in BUFF_KEYS:
		buffs[k]=maxf(0.,float(buffs.get(k,0.))-dt)
	state["buffs"]=buffs
	if state.hp<=0.: finish("failed")

func finish(result: String) -> Dictionary:
	if outcome=="": outcome=result
	var lnt_count := int(state.get("lnt_count",0))
	var lnt_bonus := clampf(float(lnt_count)*1.5,0.,5.)
	var pseudo_ul: bool = inventory.has("cut_toothbrush") and (initial_load > 14.0 or inventory.has("bike") or inventory.has("camp_chair") or inventory.has("watermelon"))
	var photo_count: int = (state.get("photos", {}) as Dictionary).size()
	var score := clampf(float(state.hp)*.4+(25. if outcome=="success" else (18. if outcome=="evacuated" else 0.))+15.*clampf((1320.-float(state.elapsed)*(.44 if expedition else 1.))/420.,0.,1.)+clampf(float(camps.size())*5.,0.,10.)+(float(state.energy)+float(state.hydration))*.05+lnt_bonus,0.,100.)
	return {"outcome":outcome,"score":score,"elapsed":state.elapsed,"distance":state.distance,"hp":state.hp,"temperature":state.temperature,"lowest_temperature":lowest_temp,"initial_weight":initial_load,"weight":weight(),"camps":camps.size(),"lnt_count":lnt_count,"pseudo_ul":pseudo_ul,"photo_count":photo_count,"events":log_events.duplicate(true)}

func capability(name: String) -> bool:
	match name:
		"analog_navigation": return inventory.has("paper_map")
		"digital_navigation": return state.battery>0.
		"backup_power": return (inventory.has("power_bank") and not battery_backup_used) or (inventory.has("cheap_power_bank") and not cheap_backup_used)
		"lighting": return inventory.has("headlamp")
		"shelter": return inventory.has("tent")
		"stability": return pole_count>0
		_: return false
