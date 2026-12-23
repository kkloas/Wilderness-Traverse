extends RefCounted

# Encounters advance on the survival clock. Only the visible walk and exchange
# use wall time, so accelerating the wait never skips the conversation.
const Walker=preload("res://survival/RescueTeam.gd")
const Prop=preload("res://characters/Prop.gd")
const HUBS=["trailhead","gully","edge","gate","rig","saddle","upper","lower","start","sill","view","peak","station"]
var sim:Variant
var rng:=RandomNumberGenerator.new()
var next_roll:=-1.
var quiet:=0.
var waiting:=false
var actor:Variant
var origin:=Vector3.ZERO
var phase:=""
var clock:=0.
var text:=""
var given:=false
var cooldown:=0.
var parcel:Node3D
var parcel_floor:=0.
var fall_speed:=0.

func _init(owner:Node)->void:
	sim=owner

func clear()->void:
	if is_instance_valid(actor):actor.queue_free()
	if is_instance_valid(parcel):parcel.queue_free()
	actor=null
	parcel=null
	phase=""
	text=""
	clock=0.
	given=false

func reset()->void:
	clear()
	quiet=0.
	next_roll=-1.
	waiting=false
	cooldown=0.

func landmark()->String:
	var m:Dictionary=sim.here()
	var z:Array=sim._landmark_zone()
	if m.get("id","")=="forest_hut":return "冷杉旧营地"
	if m.get("id","")=="last_tree":return "最后一棵树"
	if m.get("role","") in ["camp","water","evac"]:return m.get("label","撤离岔口")
	if absf(sim.data_env.get("offset",0.))>12.:return ""
	if z[0] in HUBS or z[0]=="water":return z[1]
	if sim.chapter_id<=2 and sim.progress>sim.DISTANCES[sim.chapter_id]-14.:return "章节路口"
	return ""

func probability(wx:Dictionary,shouting:bool)->float:
	var site:=landmark()
	var p:=.05
	if site=="冷杉旧营地":p=.15
	elif site!="":p=.10 if sim.here().get("role","") in ["camp","water"] else .12
	elif absf(sim.data_env.get("offset",0.))>12.:p=.005
	elif sim.data_env.get("terrain","") in ["scree","boulder"] or sim.chapter_id>=3:p=.02
	if sim.core.state.night:p*=.52
	if wx.id=="snow":p*=.55
	if wx.get("visibility",180.)<45.:p*=.60
	if shouting:p*=2.5 if sim.core.inventory.has("whistle") else 1.65
	return p

func tick(dt:float,shouting:bool)->void:
	if sim.core.touring or sim.qaa or phase!="" or sim.trail.slide:return
	var s:Dictionary=sim.core.state
	if next_roll<0.:
		rng.seed=int(sim.core.loot_seed)^0x6a5b
		next_roll=-log(maxf(.000001,1.-rng.randf()))
	if cooldown>0.:
		cooldown-=dt
		return
	quiet=quiet+dt if sim.last_move_mode=="idle" else 0.
	if not (s.down or waiting or shouting or not s.wounds.is_empty() or quiet>=60.):return
	if sim.bike.attached() or sim.busy() or sim.trail.falling>0. or sim.radio.raised:return
	# A single exponential draw gives the requested one-minute probability
	# regardless of tick size. Leaving a site never grants an extra roll.
	next_roll+=log(1.-probability(sim.weather_read(),shouting))*dt/60.
	if next_roll<=0.:
		next_roll=-log(maxf(.000001,1.-rng.randf()))
		arrive()

func arrive()->void:
	sim.rescue.accelerated=false
	sim.rescue.hold=-1.
	actor=Walker.new()
	sim.scene.add_child(actor)
	actor.deploy(sim,["balanced","light","heavy","nimble"][rng.randi_range(0,3)])
	origin=actor.position
	phase="approach"
	clock=0.
	sim.core._event("hiker_seen")

func assist()->void:
	given=true
	var c:Variant=sim.core
	if not c.state.wounds.is_empty() and c.state.wrap<=0. and rng.randf()<.34:
		c.state.wrap=300.
		text="我给你包扎一下. 需要我帮你报信吗?"
		c._event("hiker:wrap")
	else:
		var id:="water" if rng.randf()<.55 else "bar"
		parcel=Prop.new()
		sim.scene.add_child(parcel)
		parcel.setup(id)
		var model:Variant=actor.medic
		var hand:Vector3=model.skeleton.get_bone_global_pose(model.joint_ids.RightHand).origin*.01
		parcel.position=model.body.to_global(hand)-Vector3.UP*(.14 if id=="water" else .04)
		parcel_floor=sim.scene.ground_y(sim.scene.p2(parcel.position))+.025
		parcel.position.y=maxf(parcel_floor,parcel.position.y)
		fall_speed=0.
		text=("这瓶水给你." if id=="water" else "这根能量棒给你.")+" 要我帮你报信吗?"
		c.inventory[id]=int(c.inventory.get(id,0))+1
		c._event("hiker:"+id)
	sim.repaint()

func accept()->void:
	if phase!="offer" or not given:return
	var connected:bool=sim.radio.signal_bars(false)>=2
	sim.rescue.dispatch(connected,true)
	text="已经打通了, 他们会来找你." if connected else "这里打不通, 我下山帮你找人."
	phase="reply"
	clock=0.

func frame(dt:float)->void:
	if phase=="":return
	if not is_instance_valid(actor):
		clear()
		return
	clock+=dt
	if is_instance_valid(parcel) and parcel.position.y>parcel_floor:
		fall_speed+=9.8*dt
		parcel.position.y=maxf(parcel_floor,parcel.position.y-fall_speed*dt)
	var gap:float=actor.position.distance_to(sim.scene.player.position)
	if phase in ["offer","approach"] and (sim.rescue.stage!="" or gap>27. or (phase=="offer" and gap>4.)):
		phase="depart"
		waiting=false
		clock=0.
	match phase:
		"approach":
			text=actor.bearing()+"有脚步声 / 有驴友过来了"
			if actor.approach(dt,Vector3.INF,2.35):
				phase="offer"
				text="你还好吗? 我来看看."
				clock=0.
			elif actor.blocked>2. or clock>25.:
				# Do not lose a successful encounter to a local collision.
				actor.position=actor.choose_entry()
				origin=actor.position
				actor.blocked=0.
				clock=0.
		"offer","reply":
			actor.attend(dt,clock+3. if phase=="reply" else clock)
			if not given and clock>=1.4:assist()
			if phase=="reply" and clock>=3.:
				phase="depart"
				clock=0.
		"depart":
			text=""
			if actor.approach(dt,origin) or actor.blocked>1.5 or clock>=12.:
				clear()
				cooldown=180.
