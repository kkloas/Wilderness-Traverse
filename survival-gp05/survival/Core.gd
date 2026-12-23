extends RefCounted

const Hikers=preload("res://survival/Hikers.gd")
const Regional=preload("res://survival/RegionalWeather.gd")

# Long passage keeps real-time heartbeat, short effects and sprint thresholds.
var expedition:=false
var touring:=false
var catalog: Dictionary = {}
var inventory: Dictionary = {}
var pole_count := 0
var season:=-1
var mountain:=preload("res://survival/MountainFront.gd").new()
var sprint_seconds:=0.
var low_stamina_time:=0.
var depleted_time:=0.
var climb_spent:=0.
var tilt:=0
# Warnings can start between half-second survival updates.
const BALANCE_WINDOW:=1.5
var balance_grace:=0.
var falls:=0
var saves:=0
var fall_time:=-50.
var frost:=0.
var elevation_ref:=INF
var recent_gain:=0.
var fatal_reason:=""
const BEDDING:=["pad","sleeping_bag","blanket","sit_pad"]
const PARTS:={"head":"头部","chest":"胸腹","arm_l":"左臂","arm_r":"右臂","leg_l":"左腿","leg_r":"右腿","ankle_l":"左踝","ankle_r":"右踝"}
const LIMP_ONLY:=45.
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
		state.wounds[part]=3 if amount>=LIMP_ONLY else (2 if amount>=25. else 1)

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
		state.injury=maxi(state.injury,3 if broken or value>=LIMP_ONLY else (2 if value>=25. else 1))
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

func arm_hurt()->bool:
	return state.wounds.has("arm_l") or state.wounds.has("arm_r")

# Pain relief permits effort, never removes damage. A wrap limits further strain.
func strain(mode:String,env:Dictionary,dt:float)->float:
	if state.injury<=0 or state.down or touring:return 0.
	var rough:=str(env.get("terrain","")) in ["scree","boulder","wet_rock","snow"]
	var force:=1.+.38*minf(1.5,load_ratio())+(.42 if rough else 0.)
	force+=.8*float(env.get("downhill",0.))
	var work:=0.
	if mode=="ride":
		work=clampf(float(env.get("pedal",.35))-.35,0.,1.65)*.7
	elif mode=="jog":work=.64
	elif mode=="fast":work=1.55
	if work<=0.:return 0.
	var load:=work*force*(.56 if state.wrap>0. else 1.)
	state.hp=maxf(0.,state.hp-dt*load*(.13 if state.injury==1 else .23))
	return load*6.

func _recover(dt:float,moving:bool,strain_rate:float,resting:bool,tent:bool,descent:float)->void:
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
				if strain_rate>0.:change=-strain_rate
				elif descent>.26:change=(-3. if load_ratio()>.55 else -1.)*(.56 if state.wrap>0. else 1.)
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
	if touring:return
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
	# Only altitude strain can start or renew an episode. Rest lowers its severity
	# gradually even when climbing stops and heart rate has already settled.
	var treated:bool=rest and state.altitude_med_until>0. and state.elapsed<=state.altitude_med_until
	var rate:=1.9 if rest else 1.1
	if state.altitude_linger>0. and state.dizzy>target:
		rate=1.45 if treated else (1. if rest else .55)
	var dizziness:=minf(100.,target+(18. if state.wounds.has("head") else 0.))
	state.dizzy=move_toward(state.dizzy,dizziness,dt*rate)
	if exposure<=0.:
		state.altitude_linger=0.
	elif target>=28. and state.dizzy>=28.:
		state.altitude_linger=300.
	else:
		state.altitude_linger=maxf(0.,state.altitude_linger-dt*(5. if treated else 1.))
	_sync_altitude()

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
var loot_seed := 1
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
const BUFF_KEYS := ["satiety","electrolyte","painkiller","warmer","caffeine","altitude","blister","foot_warmer","fever","plastic_wrap","shroom_trip","stomach_upset"]
const WX := {
	"clear":{"temperature":7.,"wind":2.,"rain":0.,"visibility":180.,"humidity":.48,"sky_density":.21,"low_clouds":.12,"fog":0.},
	"overcast":{"temperature":4.,"wind":4.,"rain":0.,"visibility":120.,"humidity":.73,"sky_density":.56,"low_clouds":.84,"fog":0.},
	"fog":{"temperature":2.,"wind":3.,"rain":0.,"visibility":12.,"humidity":.98,"sky_density":.71,"low_clouds":.77,"fog":1.},
	"wind":{"temperature":2.,"wind":12.,"rain":0.,"visibility":100.,"humidity":.56,"sky_density":.65,"low_clouds":.84,"fog":0.},
	"rain":{"temperature":0.,"wind":6.,"rain":1.,"visibility":50.,"humidity":.96,"sky_density":.88,"low_clouds":1.,"fog":0.},
	"snow":{"temperature":-3.,"wind":8.,"rain":.6,"visibility":25.,"humidity":.88,"sky_density":.93,"low_clouds":1.,"fog":0.}}
const GROUND := {"trail":[1.,1.,.1],"grass":[.95,1.05,.18],"scree":[.75,1.3,.65],"boulder":[.55,1.5,.92],"wet_rock":[.65,1.35,.82],"snow":[.7,1.4,.62]}

func cycle_poles() -> bool:
	if not inventory.has("poles"): return false
	pole_count = (pole_count+1)%3
	return true

func begin(seed: int, character: String = "balanced", weather_override: String = "") -> void:
	pole_count = 0
	touring=false
	mountain.configure(seed,-1)
	season=-1;sprint_seconds=0.;tilt=0;balance_grace=0.;falls=0;saves=0;fall_time=-50.;frost=0.
	low_stamina_time=0.;depleted_time=0.;climb_spent=0.
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://survival/Data.json"))
	assert(parsed is Dictionary, "Missing survival catalog")
	catalog = parsed
	persona = profiles.get(character, profiles.balanced)
	seed_value = seed
	loot_seed = seed
	budget = 1000
	inventory.clear()
	# Already counted in the fixed 1.75 kg of personal equipment.
	inventory.phone=1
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
	state = {"hp":100., "stamina":100., "temperature":37., "energy":85., "hydration":85., "fatigue":0., "wetness":0., "stress":0., "injury":0, "risk":0., "battery":100., "elapsed":0., "world_minutes":660., "distance":0., "night":false, "hr":72., "hr_trend":0, "exertion_strained":false, "sprint_locked":false, "trash_kg":0., "lnt_count":0, "filter_cd":0., "poncho_wind_t":0., "fake_shell_rain_t":0., "fake_shell_soaked":false, "umbrella_wind_t":0., "toothpaste_left":0, "dropped_biscuits":0, "biscuit_regret_shown":false, "photos":{}, "last_use_note":"", "buffs":{"satiety":0., "electrolyte":0., "painkiller":0., "warmer":0., "caffeine":0., "altitude":0., "blister":0., "foot_warmer":0., "fever":0., "plastic_wrap":0., "shroom_trip":0., "stomach_upset":0.}}
	state.merge({"bedding":{},"wounds":{},"damage":{},"trend":{},"down":false,"spray":0.,"wrap":0.,"fixed":false,"ascent":0.,"altitude":1480.,"dizzy":0.,"altitude_stage":0,"cold_load":0.,"illness":0})
	state.merge({"altitude_linger":0.,"altitude_med_until":0.})
	state.merge({"phone_cold_load":0.,"phone_frozen":false,"frozen_battery":0.,"thaw":0.,"delirium":0.,"delirium_triggered":false,"undressed":false,"heat_prompt":0.,"cold_reminder":0.,"resisted_delirium":false})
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

func choose_season(index:int,override_weather:String="",outing_seed:Variant=null)->void:
	season=clampi(index,0,2)
	var weather_seed:=seed_value if outing_seed==null else int(outing_seed)
	mountain.configure(weather_seed,season if override_weather.is_empty() else -1)
	if override_weather!="":
		state.erase("weather_seed")
		state.erase("weather_exposure")
		state.erase("weather_moisture")
		return
	plan=Regional.start(state,season,weather_seed)

func fall(hard:bool)->void:
	if touring:return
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

func warn_lean(level:float,side:float)->void:
	if touring or state.down:return
	state.risk=maxf(state.risk,minf(level,94.))
	if tilt!=0:return
	balance_grace=BALANCE_WINDOW
	tilt=int(signf(side)) if absf(side)>.08 else (1 if sin(seed_value+state.distance*.23)>0. else -1)
	_event("unstable_footing")

func balance_step(dt:float,mode:String,env:Dictionary,ground:float,rain:float,wind:float,stab:float)->void:
	if state.down:
		state.risk=0.
		tilt=0
		return
	var sprint:=mode=="fast"
	var jogging:=mode=="jog"
	var riding:=mode=="ride"
	if riding and env.get("bike_air",false):return
	# Trail.drive owns the warning timer while traversing a slippery slope.
	if env.get("slope_warning",false):return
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
		var pack:=bike_load()
		var strength:=bike_strength()
		var uphill:=bike_grade(slope)
		var downhill:=bike_grade(down)*smoothstep(2.1,6.8,v)
		var cadence:=float(env.get("strokes",0.))
		# On a smooth trail the extra high-speed risk comes from steering.
		var bumps:=maxf(0.,rough-float(GROUND.trail[2]))
		hazard=hazard*.43+v*v*(.006+bumps*.058+wet*.02+turn*(.020+.012*wet)+down*.028)+rough*.61
		hazard+=uphill*(1.55+.84*(1.-smoothstep(1.25,3.65,v)))*(1.-.87*cadence)+1.45*downhill
		hazard+=wet*.68*smoothstep(2.,5.,v)
		hazard+=(.23*state.injury+(.26 if arm_hurt() else 0.))*smoothstep(.5,4.,v)
		# A high pack shifts the centre of mass even before the rider starts turning.
		hazard+=pack*(.34+smoothstep(1.,6.,v)*.44+turn*.55+wet*.34)
		hazard+=.18*smoothstep(.75,1.15,pack)
		hazard*=1.-.23*strength+.12*pack+.24*smoothstep(0.,25.,25.-state.stamina)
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
		elif steady>.1:delta=-30.-25.*steady
		elif bool(env.get("brake",false)):delta=-24.+16.*smoothstep(3.,8.,v)*minf(1.,wet+bike_load())
		else:
			delta=clampf((hazard-.74)*19.,-16.,44.)
			if tilt!=0 and int(env.get("counter",0))*tilt>0:delta=minf(delta+12.,48.)
		if tilt!=0 and counter:delta=minf(delta,-40.-8.*(float(persona[3])-4.))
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
		warn_lean(state.risk,0.)
	elif tilt!=0 and state.risk<(21. if riding else 32.):
		tilt=0
		saves+=1
	# Test before subtracting. An impact immediately before this tick must
	# still leave the player three full half-second intervals to respond.
	if tilt!=0 and balance_grace>0.:
		state.risk=minf(state.risk,99.)
		balance_grace=maxf(0.,balance_grace-dt)
	if state.risk>=100. and riding:
		impact(maxf(3.2,float(env.get("bike_speed",0.))*1.17),0.,true,float(tilt))
	elif state.risk>=100.:fall(down>.21 or rough>.49 or wet>.55 or state.stamina<41. or falls%2==1)

func buy(id: String) -> bool:
	if id=="phone" or departed or not catalog.has(id): return false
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
	if equipped.get(slot,"")==id:
		equipped.erase(slot)
		if state.delirium>.45 and id in ["down","shell","fleece","fake_shell","hiking_poncho","disposable_poncho"]:
			if not state.undressed:_event("paradoxical_undress")
			state.undressed=true
			state.cold_reminder=5.
	else: equipped[slot]=id
	return true

func discard(id: String) -> bool:
	if not drop(id): return false
	if id == "biscuit" and departed:
		state["dropped_biscuits"] = int(state.get("dropped_biscuits", 0)) + 1
	return true

func drop(id: String) -> bool:
	if id=="phone" or not inventory.has(id): return false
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
	if state.altitude_linger<=0.:
		state.altitude_stage=0
		return
	# Oxygen and general dizziness relief cannot clear a lingering episode.
	var residual:=28.
	if state.altitude_med_until>state.elapsed:residual*=state.altitude_linger/300.
	state.dizzy=maxf(residual,state.dizzy)
	state.altitude_stage=3 if state.dizzy>=74. else (2 if state.dizzy>=50. else 1)

func use(id: String, env: Dictionary = {}) -> bool:
	if not inventory.has(id) or outcome!="": return false
	state["last_use_note"] = ""
	if state.phone_frozen and id in ["power_bank","cheap_power_bank"]:
		state.last_use_note="低温保护 / 先用暖宝宝, 或在帐篷和棚屋内休整"
		return false
	var raw_e: Dictionary = catalog[id].effects
	var e: Dictionary = raw_e.duplicate()
	var wx := weather()
	var air := air_temperature(wx)
	var buffs: Dictionary = state.get("buffs",{})
	var has_hot := _has_hot_water(env)
	var via_stove := (not inventory.has("thermos")) and inventory.has("stove_kit") and has_hot
	if e.has("filter_water"):
		if float(state.get("filter_cd",0.)) > 0.:
			state["last_use_note"] = "滤水器冷却中"
			return false
		var lake_source := bool(env.get("lake_source",false))
		var spring_source := bool(env.get("spring_source",false))
		var has_water_src: bool = lake_source or spring_source or float(wx.rain) > 0.1 or str(wx.id) == "snow" or bool(env.get("shelter",false)) or bool(env.get("can_pitch_tent",false))
		if not has_water_src:
			state["last_use_note"] = "干脊无水源，请在背风岩/营地或雨雪时使用"
			return false
		state.hydration = clampf(float(state.hydration)+(34. if spring_source else 28.), 0., 100.)
		if spring_source:
			state.stress = maxf(0., float(state.stress) - 6.)
		state["filter_cd"] = 35. if spring_source else 45.
		state["last_use_note"] = "在山涧活水处滤满清冽泉水（水分 +34）" if spring_source else ("已过滤湖水, 补充水分" if lake_source else "已过滤山间水源补充水分")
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
		elif id == "huoxiang":
			if float(buffs.get("shroom_trip", 0.)) > 0. or float(buffs.get("stomach_upset", 0.)) > 0.:
				buffs["shroom_trip"] = 0.
				buffs["stomach_upset"] = 0.
				state["buffs"] = buffs
				state["last_use_note"] = "灌下藿香正气液，胃肠翻涌与眩晕立刻压住"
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
		if id=="altitude_med":
			state.altitude_med_until=state.elapsed+float(e.altitude_sec)
			state.last_use_note="已服用高原安, 停下休整可逐渐缓解高反"
		_apply_buffs(e)
		_pack_trash(e)
		if id=="warmer" and state.phone_frozen:state.last_use_note="正在为手机回温 / 保持暖宝宝贴身"
		if id=="painkiller":state.last_use_note="止痛生效 / 带伤跑骑仍会损伤身体"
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
			state["last_use_note"] = "请到观景点拍照, 前两章可在地图上找金圈"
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

func bike_load()->float:
	var ratio:=load_ratio()
	return smoothstep(.28,1.15,ratio)+.32*smoothstep(1.15,1.8,ratio)

func bike_strength()->float:
	return (float(persona[1])-3.)*.5

func bike_grade(incline:float)->float:
	var strong:=maxf(0.,bike_strength())
	return smoothstep(.065+.095*strong,.245+.15*strong,incline)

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
	if state.down or state.injury>=3:return "careful"
	if state.injury==2:
		if state.buffs.painkiller<=0. or mode not in ["ride","jog","fast"]:return "careful"
		if mode=="fast":mode="jog"
	if mode in ["jog","fast"] and (state.dizzy>=74. or state.illness==2):return "walk"
	if mode=="jog" and state.stamina<8.:return "walk"
	if state.stamina<=.05: return "careful"
	if mode=="fast" and (state.stamina<20. or bool(state.get("sprint_locked",false))): return "walk"
	return mode

func speed(mode: String, env: Dictionary = {}) -> float:
	if state.is_empty() or outcome!="": return 0.
	if state.down:
		if mode=="idle":return 0.
		var pace_factor:=1.-.42*float(env.get("slope",0.))+.22*float(env.get("downhill",0.))
		return (.42 if state.stamina>8. else .24)*pace_factor
	var run_speed := 5.75 - .32*pole_count
	var jog_speed:=3.30-.16*pole_count
	var blend:=float(env.get("run_blend",1. if mode=="fast" else 0.))
	var pace:=lerpf(jog_speed,run_speed,blend)
	if mode=="jog":pace*=1.+.065*jog_form(blend)
	if state.injury>=2:pace=minf(pace,2.45)
	var base:float={"idle":0.,"careful":.8,"walk":1.9,"jog":pace,"fast":pace,"push":1.75,"carry":1.23}.get(movement_mode(mode),1.9)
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

func freeze_phone()->bool:
	if touring or state.phone_frozen or state.battery<=0. or state.battery>32. or state.phone_cold_load<85. or state.buffs.warmer>0.:return false
	state.frozen_battery=state.battery
	state.phone_frozen=true
	state.battery=0.
	state.thaw=0.
	_event("phone_frozen")
	return true

func thaw_phone(fraction:float)->void:
	if not state.phone_frozen:return
	state.battery=state.frozen_battery*fraction
	state.frozen_battery=0.
	state.phone_frozen=false
	state.phone_cold_load=0.
	state.thaw=0.
	state.last_use_note="手机回温开机  /  剩余电量 %d%%"%ceili(state.battery)
	_event("phone_thawed")

func cold_step(dt:float,air:float,wind:float,screen:bool,warm_rest:bool,seconds:=60.)->void:
	if touring:return
	if state.phone_frozen:
		var pack:bool=state.buffs.warmer>0.
		var previous:float=state.thaw
		if pack or warm_rest:
			state.thaw=minf(1.,previous+dt/(15. if pack else seconds))
			if previous==0.:state.last_use_note="手机正在回温"
			if state.thaw>=.99999:thaw_phone(.85 if pack else .80)
		else:
			state.thaw=maxf(0.,previous-dt/30.)
	elif air<0. and not warm_rest and state.buffs.warmer<=0.:
		var rate:=.69+(.25 if screen else 0.)+clampf(wind*.012,0.,.18)
		if inventory.has("pack_cover") or inventory.has("lnt_bag"):rate*=.65
		var previous:float=state.phone_cold_load
		state.phone_cold_load=minf(100.,state.phone_cold_load+rate*dt)
		if previous<40. and state.phone_cold_load>=40.:state.last_use_note="手机温度过低 / 耗电加快"
		if state.battery<=32. and previous<70. and state.phone_cold_load>=70.:state.last_use_note="手机即将冻关机 / 尽快回温"
		freeze_phone()
	else:state.phone_cold_load=maxf(0.,state.phone_cold_load-3.*dt)
	if state.temperature<34.6:state.delirium=minf(1.,state.delirium+dt/12.)
	elif state.temperature<35.2:state.delirium=maxf(0.,state.delirium-dt/55.)
	else:
		if state.delirium_triggered and not state.undressed:
			state.resisted_delirium=true
			state.last_use_note="意识逐渐清醒, 你扛过了失温致幻期"
			_event("resisted_delirium")
		state.delirium=0.
		state.delirium_triggered=false
		state.undressed=false
		state.heat_prompt=0.
		state.cold_reminder=0.
	if state.cold_reminder>0.:
		state.cold_reminder-=dt
		if state.cold_reminder<=0.:state.last_use_note="寒风刺骨, 刚才是失温引发的热感错觉. 快检查保暖层!"
	if state.delirium>.55:
		state.delirium_triggered=true
		state.heat_prompt-=dt
		if state.heat_prompt<=0. and not state.undressed and (equipped.has("outer") or equipped.has("insulation") or equipped.values().has("fleece")):
			state.last_use_note="怎么这么热... 想脱掉外套透透气...    Tab 查看穿着"
			state.heat_prompt=18.

func drain_phone(amount:float)->void:
	if touring:return
	var before:float=state.battery
	state.battery=maxf(0.,before-amount)
	if before>15. and state.battery<=15.:_event("battery_low")
	if before>0. and state.battery<=0.:_event("battery_depleted")

func next_weather()->String:
	var at:=_weather_index()
	if mountain.kind!="" and state.altitude>2800.:
		if mountain.age<0.:return mountain.kind
		return plan[at][1]
	return plan[at+1][1] if at+1<plan.size() else ""

func forecast() -> Dictionary:
	var at:=_weather_index()
	var upcoming:=mini(at+1,plan.size()-1)
	return {"current":weather().id,"first":plan[at][1],"front":plan[upcoming][1],"front_at":plan[upcoming][0],"clears_at":plan[at+2][0] if at+2<plan.size() else null}

func air_temperature(wx:Dictionary)->float:
	return float(wx.temperature)-(2. if state.night else 0.)

func _weather_index()->int:
	var at:=plan.size()-1
	while at>0 and plan[at][0]>state.elapsed:at-=1
	return at

func weather() -> Dictionary:
	var elapsed:float=state.elapsed
	var at:=_weather_index()
	var previous: String = plan[maxi(0, at-1)][1]
	var current: String = plan[at][1]
	var dynamic:=state.has("weather_seed")
	var age:=elapsed-float(plan[at][0])
	var amount:=smoothstep(0.,Regional.BLEND,age) if dynamic else clampf(age/22.,0.,1.)
	var w := {}
	for k: String in WX[current]: w[k]=lerpf(float(WX[previous][k]),float(WX[current][k]),amount)
	if season>=0:
		w.temperature+=[7.,1.,-7.][season]
		w.wind*=[.82,1.,1.26][season]
	if dynamic:Regional.localize(w,state)
	w["id"]=current
	w["night"]=state.get("night",false)
	w["warning"]=""
	if at+1<plan.size() and elapsed>=float(plan[at+1][0])-(Regional.WARNING if dynamic else 22.):
		w.warning=plan[at+1][1]
	mountain.apply(w,state.altitude)
	# The label changes before the last flakes have fallen.
	w["snowing"]=w.id=="snow" or (previous=="snow" and current!="rain" and amount<1.)
	w.humidity=maxf(w.humidity,lerpf(.48,.96,w.rain))
	w.humidity=lerpf(w.humidity,.98,float(w.get("mountain_mist",0.)))
	return w

func loot_rng(site: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%s" % [loot_seed,site])
	return rng

func search_camp(id: String) -> Dictionary:
	if camps.has(id): return {}
	camps[id]=true
	var rng := loot_rng("camp/"+id)
	var picks: Array[String] = []
	if id=="forest_hut":
		var snacks := ["bar","biscuit","snickers","trail_mix"]
		picks.append("water")
		picks.append(snacks[rng.randi_range(0,snacks.size()-1)])
	else:
		var v := rng.randf()
		var count := 0 if v<.35 else (1 if v<.85 else 2)
		var pool := ["water","maidong","bar","biscuit","snickers","zhacai","egg_sausage","instant_noodles","trail_mix","latiao","white_rabbit","seaweed_soup","glucose","cold_med","fengyoujing","bandage_kit","warmer","foot_warmer","electrolyte","painkiller","first_aid"]
		for i in count:picks.append(pool[rng.randi_range(0,pool.size()-1)])
	var found := {}
	for item in picks:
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
		if initial_load<=0.:initial_load=weight()
		if inventory.has("cut_toothbrush"):
			state.stress = maxf(0., float(state.stress) - 4.)
	state.distance += maxf(0.,float(action.get("distance",0.)))
	accumulator += clampf(dt,0.,60.)
	while accumulator>=.5-0.000000001 and outcome=="":
		accumulator=maxf(0.,accumulator-.5)
		_step(.5,env,action)
	return state

func spend_climb(cost:float)->void:
	if touring:return
	climb_spent+=minf(cost,state.stamina)
	state.stamina=maxf(0.,state.stamina-cost)

func supply_rate()->float:
	return 1.2 if depleted_time>=5. else (1.1 if low_stamina_time>=5. else 1.)

func _step(dt: float, env: Dictionary, action: Dictionary) -> void:
	var trail_rate:=.54 if expedition else 1.
	var min_step := dt/60.*trail_rate
	state.elapsed += dt
	state.world_minutes += dt/(4. if expedition else 3.)
	state.night = float(state.world_minutes)>=1080.
	if mountain.season>=0:
		# Older checkpoints contain a finite plan. Keep its history and continue it.
		if not state.has("weather_seed"):
			state.merge({"weather_seed":seed_value,"weather_exposure":.3,"weather_moisture":1.})
		Regional.advance(plan,state,season,env,dt)
		mountain.advance(dt,state.altitude,state.weather_exposure,state.weather_moisture)
	# Touring keeps the world clock, route tracking and weather, without attrition.
	if touring:
		var aim:=104. if action.get("displaced",false) else 72.
		state.hr=move_toward(state.hr,aim,dt*4.)
		for key in BUFF_KEYS:state.buffs[key]=maxf(0.,state.buffs.get(key,0.)-dt)
		return
	var wx := weather()
	wx.visibility=minf(float(wx.visibility),float(env.get("visibility",INF)))
	var req_mode := str(action.get("mode","walk"))
	var displaced: bool = bool(action.get("displaced", req_mode!="idle"))
	var seated:bool=not displaced and bool(env.get("bike_rest",false))
	var climbing:bool=bool(env.get("climbing",false)) or climb_spent>0.
	var pushing:bool=(bool(action.get("pushing",false)) and not seated) or climbing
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
	var has_upset := float(buffs.get("stomach_upset",0.))>0.
	state["filter_cd"] = maxf(0., float(state.get("filter_cd",0.)) - dt)
	var prev_hr: float = float(state.get("hr",72.))
	var hr_target: float = 72.+42.*exert
	if moving:
		hr_target += slope*12.+clampf(float(state.fatigue)/100.,0.,1.)*8.
	if has_caffeine: hr_target += 14.
	if has_altitude: hr_target -= 12.
	hr_target = clampf(hr_target, 60., 180.)
	if season>=0:
		altitude_load(dt,rest or seated,running or climbing or (riding and effort>1.6))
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
	if state.down and moving:sprint_stam_ps+=1.45*slope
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
	if inventory.has("folding_umbrella") and not tent and not riding and not seated:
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
	var distance_cost:float=(5.75/2.3) if running else (1.9/1.5 if mode=="walk" else (1.69 if jog else 1.))
	low_stamina_time=low_stamina_time+dt if state.stamina<30. else 0.
	depleted_time=depleted_time+dt if state.stamina<15. else 0.
	var food:=(((2.+3.*exert)*satiety_mul+sprint_energy_pm)*distance_cost+maxf(0.,36.-float(state.temperature)))*min_step
	var water_mul:float=(1.25 if has_caffeine else 1.)*((1.12 if has_fever_patch else 1.34) if state.illness==2 else 1.)*(1.20 if has_upset else 1.)
	var water:=((1.5+2.5*exert)*water_mul+sprint_water_pm)*distance_cost*min_step
	# A mantle can happen entirely between ground samples. Charge the actual work once.
	state.energy=clampf(state.energy-(food+climb_spent*.04*satiety_mul)*supply_rate(),0.,100.)
	state.hydration=clampf(state.hydration-(water+climb_spent*.03*water_mul)*supply_rate(),0.,100.)
	climb_spent=0.
	var gaiter_wet := (.65 if equipped.values().has("gaiters") else 1.)*(.75 if inventory.has("pack_cover") else 1.)
	var fake_shell_sweat := (0.08 * min_step) if (equipped.get("outer","") == "fake_shell" and fake_soaked and moving) else 0.
	# Exposure follows real seconds, independent of the expedition clock.
	var airflow:=clampf(float(env.get("bike_speed",0.))/9.,0.,1.2) if riding else 0.
	var soaking:=rain*(1.-rain_resist)*gaiter_wet*.009*(1.+.88*airflow)
	var drying:=(.0024 if rest else .00085)*(1.-.84*float(wx.humidity))*(1.+airflow*.45)
	if tent:drying=maxf(drying,.0012)
	else:drying*=1.-smoothstep(0.,.08,rain)
	state.wetness=clampf(state.wetness+(soaking-drying)*dt+fake_shell_sweat,0.,1.)
	var air := air_temperature(wx)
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
	if has_upset: fatigue_delta += .6
	var has_sunglasses: bool = str(equipped.get("eyes","")) == "sunglasses"
	if moving:
		if inventory.has("knee_brace"): fatigue_delta*=.82
		if has_pain: fatigue_delta*=.80
		if has_sunglasses and (str(wx.id)=="clear" or wind>=8.): fatigue_delta*=.90
	var stamina_delta := (-2.8*exert*stamina_load*(1.2-float(persona[2])*.06)-sprint_stam_ps*60./trail_rate) if moving else (40. if rest else 23.)*recovery/trail_rate
	if jog:stamina_delta*=1.-.24*jog_form(float(env.get("run_blend",0.)))
	if mode=="walk":stamina_delta*=distance_cost
	if season>=0:
		if not moving:stamina_delta*=3.6 if rest else (4.2 if seated else 2.45)
		elif mode=="walk" and slope<.28 and state.hr<144. and state.stamina<47.:stamina_delta=45.*recovery/trail_rate
		if running:fatigue_delta*=2.1
		elif jog:fatigue_delta*=1.18
		if rest:fatigue_delta*=3.
		frost=smoothstep(0.,1.,(36.-float(state.temperature))*.65)
	if state.wounds.has("chest"):
		stamina_delta*=.65 if stamina_delta>0. else 1.35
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
	var stove:=rest and inventory.has("stove_kit") and (tent or bool(env.get("shelter",false)))
	var hut:=rest and bool(env.get("hut",false))
	cold_step(dt,air,wind,has_nav,tent or stove or hut,30. if stove else (60. if tent else 90.))
	var strain_rate:=strain(mode,env,dt)
	var prior_injury:int=state.injury
	_recover(dt,moving or pushing,strain_rate,rest,tent,float(env.get("downhill",0.)))
	if state.injury>prior_injury:state.last_use_note="伤势恶化 / 已无法承重" if state.down else "伤势加重 / 停下护理伤处"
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
	if state.injury>0 and buffs.painkiller>12. and buffs.painkiller-dt<=12.:
		state.last_use_note="止痛效果正在消退 / 请及时减速"
	for k: String in BUFF_KEYS:
		buffs[k]=maxf(0.,float(buffs.get(k,0.))-dt)
	state["buffs"]=buffs
	if state.hp<=0.: finish("failed")

func finish(result: String, extra: Dictionary = {}) -> Dictionary:
	if outcome=="": outcome=result
	var lnt_count := int(state.get("lnt_count",0))
	var pseudo_ul: bool = inventory.has("cut_toothbrush") and (initial_load > 14.0 or inventory.has("bike") or inventory.has("camp_chair") or inventory.has("watermelon"))
	var photo_count: int = (state.get("photos", {}) as Dictionary).size()
	var ev_set := {}
	var slide_injuries := 0
	var disc_count := 0
	for item in log_events:
		if not (item is Dictionary): continue
		var ev_id := str(item.get("id",""))
		ev_set[ev_id] = true
		if ev_id == "slide:injury": slide_injuries += 1
		if ev_id == "signal_lock" or ev_id.begins_with("note:") or ev_id.begins_with("cairn:") or ev_id.begins_with("relic_tent:") or ev_id.begins_with("lookback:") or ev_id.begins_with("photo:"):
			disc_count += 1
	var default_total := 2420. if expedition else 920.
	var route_ratio := clampf(float(extra.get("route_ratio", 1.0 if outcome == "success" else clampf(float(state.distance) / default_total, 0., 1.))), 0., 1.)
	var progress_pts := 0.0
	if outcome == "success": progress_pts = 30.0
	elif outcome == "evacuated": progress_pts = clampf(16.0 + route_ratio * 12.0, 16.0, 28.0)
	elif outcome == "rescued": progress_pts = clampf(8.0 + route_ratio * 16.0, 8.0, 24.0)
	else: progress_pts = clampf(route_ratio * 22.0, 0.0, 22.0)
	var hp_pts := clampf(float(state.hp) / 100.0, 0., 1.) * 12.0
	var temp_pts := 9.0 if lowest_temp >= 36.0 else clampf((lowest_temp - 33.5) / 2.5, 0., 1.) * 9.0
	var health_pts := clampf(4.0 - (1.5 if int(state.illness) >= 1 else 0.) - (1.5 if int(state.illness) >= 2 else 0.) - (1.0 if int(state.altitude_stage) >= 2 else 0.), 0., 4.0)
	var cond_pts := hp_pts + temp_pts + health_pts
	var dist_scale := smoothstep(0., 200., float(state.distance)) if outcome == "failed" else 1.0
	var stab_pts := clampf(13.0 * dist_scale - float(falls) * 2.5 - float(slide_injuries) * 2.5 - (4.0 if fatal_reason != "" else 0.0) + minf(float(saves) * 0.6, 3.0), 0.0, 15.0)
	var reserve_pts := (float(state.energy) + float(state.hydration)) / 200.0 * 6.0 + clampf(float(state.battery) / 100.0, 0., 1.) * 2.0
	var pace_pts := 7.0 * clampf((1320. - float(state.elapsed) * (.44 if expedition else 1.)) / 540., 0.2, 1.0) if outcome in ["success","evacuated"] else (2.0 if outcome == "rescued" else 0.0)
	var supply_pts := clampf(reserve_pts + pace_pts, 0.0, 15.0)
	var explore_pts := clampf(minf(float(camps.size()) * 3.0, 6.0) + minf(float(disc_count) * 2.0, 6.0) + minf(float(lnt_count) * 1.5, 3.0), 0.0, 15.0)
	var modifiers: Array = []
	var add_mod := func(label: String, delta: int) -> void:
		modifiers.append({"label": label, "delta": delta})
	if season == 2 and outcome == "success": add_mod.call("冬季困难通关", 8)
	elif season == 2 and (outcome in ["evacuated","rescued"] or route_ratio >= 0.5): add_mod.call("冬季困难挑战", 4)
	elif season == 1 and outcome == "success": add_mod.call("秋季普通通关", 3)
	if bool(state.get("resisted_delirium", false)): add_mod.call("识破反常脱衣", 6)
	if ev_set.has("use:toothpaste"): add_mod.call("绝境牙膏续命", 5)
	if inventory.has("bike") and outcome == "success" and not touring: add_mod.call("猛蛇扛车登顶", 6)
	if ev_set.has("rescue_whistle") or ev_set.has("signal_lock"): add_mod.call("专业求生信号", 4)
	if lnt_count >= 3: add_mod.call("无痕山林模范", 3)
	if photo_count >= 3: add_mod.call("山系出片大师", 3)
	if ev_set.has("paradoxical_undress"): add_mod.call("失温误脱保暖层", -8)
	if ev_set.has("fake_shell_soaked"): add_mod.call("99元伪鸟透水", -3)
	if ev_set.has("wild_track_trap"): add_mod.call("误信网友野路", -3)
	if ev_set.has("poncho_torn"): add_mod.call("大风撕烂薄雨衣", -2)
	if ev_set.has("umbrella_flipped"): add_mod.call("山风吹翻折叠伞", -2)
	if ev_set.has("watermelon_smashed"): add_mod.call("摔碎山顶冰西瓜", -2)
	if ev_set.has("tomato_crushed"): add_mod.call("压烂盒装圣女果", -2)
	if ev_set.has("takin_ate_biscuit"): add_mod.call("干粮被羚牛炫了", -2)
	if ev_set.has("biscuit_regret"): add_mod.call("扔干粮饿到后悔", -2)
	if pseudo_ul: add_mod.call("伪轻量化(锯牙刷超重)", -2)
	var base_score := progress_pts + cond_pts + stab_pts + supply_pts + explore_pts
	var mod_sum := 0
	for modifier: Dictionary in modifiers:
		mod_sum += int(modifier.delta)
	var score := clampf(base_score + float(mod_sum), 0.0, 100.0)
	if outcome == "failed": score = minf(score, 52.0)
	var score_detail := {
		"progress": snappedf(progress_pts, 0.1),
		"condition": snappedf(cond_pts, 0.1),
		"stability": snappedf(stab_pts, 0.1),
		"supply": snappedf(supply_pts, 0.1),
		"explore": snappedf(explore_pts, 0.1),
		"base": snappedf(base_score, 0.1),
		"modifiers": modifiers
	}
	return {
		"outcome": outcome,
		"score": score,
		"score_detail": score_detail,
		"elapsed": state.elapsed,
		"distance": state.distance,
		"ascent": float(state.get("ascent", 0.)),
		"hp": state.hp,
		"energy": float(state.energy),
		"hydration": float(state.hydration),
		"battery": float(state.battery),
		"temperature": state.temperature,
		"lowest_temperature": lowest_temp,
		"initial_weight": initial_load,
		"weight": weight(),
		"falls": falls,
		"saves": saves,
		"camps": camps.size(),
		"lnt_count": lnt_count,
		"pseudo_ul": pseudo_ul,
		"photo_count": photo_count,
		"resisted_delirium": bool(state.get("resisted_delirium", false)),
		"season": int(extra.get("season", season)),
		"character": str(extra.get("character", "balanced")),
		"chapter": int(extra.get("chapter", 1)),
		"chapter_name": str(extra.get("chapter_name", "")),
		"route_ratio": route_ratio,
		"fatal_reason": fatal_reason,
		"touring": touring,
		"has_bike": inventory.has("bike"),
		"had_cut_toothbrush": inventory.has("cut_toothbrush"),
		"had_camp_chair": inventory.has("camp_chair"),
		"had_wild_track": inventory.has("wild_track"),
		"events": log_events.duplicate(true)
	}

func capability(name: String) -> bool:
	match name:
		"analog_navigation": return inventory.has("paper_map")
		"digital_navigation": return state.battery>0.
		"backup_power": return (inventory.has("power_bank") and not battery_backup_used) or (inventory.has("cheap_power_bank") and not cheap_backup_used)
		"lighting": return inventory.has("headlamp")
		"shelter": return inventory.has("tent")
		"stability": return pole_count>0
		_: return false
