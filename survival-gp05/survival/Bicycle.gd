extends RefCounted

const Model=preload("res://characters/MountainBike.gd")
const Pace=preload("res://survival/Pace.gd")
const SPRINT_TIME:=Pace.TAP+Pace.BUILD
const RUNUP_TIME:=2.5
const DESCENT_LIMIT:=48./3.6
var hop:=preload("res://survival/BikeHop.gd").new()
var mode:="none"
var model:Variant
var speed:=0.
var steer:=0.
var heading:=0.
var brake:=false
var chapter:=0
var parked:=Vector3.ZERO
var saved_poles:=0
var yaw_offset:=0.
var rolling:AudioStreamPlayer
var brake_player:AudioStreamPlayer
var cadence:=0.
var pedal_age:=1.
var brake_age:=1.
var strokes:=0
var pulses:=0
var correction:=0.
var correction_side:=0
var turn_time:=0.
var last_turn:=0.
var sway:=0.
var boost_step:=0.
var feather:=0.
var sprint_time:=0.
var winded:=false
var scrape_body:=RID()
var scrape_shape:=-1
var scrape_left:=0.

func cut_power()->void:
	sprint_time=0.;pedal_age=1.;strokes=0;boost_step=0.

func sprint_blend()->float:
	return smoothstep(Pace.TAP,SPRINT_TIME,sprint_time)

func build_sprint(dt:float,incline:float,road:float)->float:
	# Keep the original launch. Only uninterrupted fast pedalling builds more speed.
	if sprint_time<SPRINT_TIME:
		sprint_time=minf(SPRINT_TIME,sprint_time+dt)
		return 0.
	# Use the actual hill in both modes. Roll over small rises, lose the gain on climbs.
	var clear:=road*smoothstep(3.,5.,speed)*(1.-smoothstep(.04,.17,incline))
	sprint_time=clampf(sprint_time+dt*lerpf(-3.,1.,clear),SPRINT_TIME,SPRINT_TIME+RUNUP_TIME)
	return smoothstep(SPRINT_TIME,SPRINT_TIME+RUNUP_TIME,sprint_time)*clear

func reset_controls()->void:
	if not hop.flying:hop.reset()
	cut_power()
	scrape_left=0.
	brake_age=1.;pulses=0
	correction=0.;correction_side=0;turn_time=0.;last_turn=0.
	sway=0.;feather=0.;brake=false

# Only physical press edges count. Holding a key never builds a streak.
func stroke(code:Key)->void:
	if hop.flying:return
	if code==KEY_S and brake_age>=.16:
		pulses=mini(pulses+1,3) if brake_age<=.70 else 1
		brake_age=0.;cut_power()
	elif code==KEY_W and pedal_age>=.16 and brake_age>.065:
		strokes=mini(strokes+1,3) if pedal_age<=.70 else 1
		pedal_age=0.;pulses=0;brake_age=1.

func pace()->String:
	if winded:return "缓口气" if speed<.1 else "减速休息"
	if feather>0.:return "点刹稳车"
	if brake:return "刹车"
	if sprint_time>=SPRINT_TIME:return "全力骑行"
	if sprint_time>Pace.TAP:return "加速"
	if boost_step>0.:return "连踩"
	return "骑行"

func attached()->bool:
	return mode in ["ride","push","carry"]

func enter(sim:Variant)->void:
	hop.reset()
	winded=false
	reset_controls()
	model=null
	rolling=null
	if not sim.core.inventory.has("bike"):return
	var parked_here:=mode=="parked" and same_map(sim.chapter_id)
	if parked_here:chapter=sim.chapter_id
	if mode=="none":mode="parked";chapter=sim.chapter_id
	if mode=="parked" and chapter!=sim.chapter_id:
		if not sim.core.touring:return
		chapter=sim.chapter_id
	model=Model.new()
	sim.scene.add_child(model)
	model.build()
	if mode=="parked":
		if not parked_here:
			var body:CharacterBody3D=sim.scene.player
			parked=body.position+body.basis*Vector3(.83,0.,-1.15)
			heading=body.rotation.y
		place(sim)
	else:
		heading=sim.scene.player.rotation.y
		sim.scene.camera.rotation.y=yaw_offset
		update_pose(sim,0.,0.)
	if not sim.qaa:
		rolling=AudioStreamPlayer.new()
		rolling.bus=&"Foley"
		model.add_child(rolling)
		rolling.stream=load("res://sound/bike_roll.wav")
		brake_player=AudioStreamPlayer.new()
		brake_player.bus=&"Foley"
		model.add_child(brake_player)
		brake_player.stream=load("res://sound/sfx_bike_brake.wav")

func same_map(index:int)->bool:
	return chapter==index or (chapter in [4,5] and index in [4,5])

func nearby(sim:Variant)->bool:
	return mode=="parked" and same_map(sim.chapter_id) and sim.scene.player.position.distance_to(parked)<2.7

func place(sim:Variant)->void:
	parked.y=sim.scene.ground_y(Vector2(parked.x,parked.z))
	model.position=parked
	model.rotation=Vector3(pitch(sim,parked),heading,-.12)
	model.bars.rotation.y=.14

func pitch(sim:Variant,p:Vector3)->float:
	var d:=Vector2(-sin(heading),-cos(heading))*.57
	var q:=Vector2(p.x,p.z)
	return clampf(atan((sim.scene.ground_y(q+d)-sim.scene.ground_y(q-d))/1.14),-.65,.65)

func park(sim:Variant,crash:=false)->void:
	if not attached():return
	var player:CharacterBody3D=sim.scene.player
	parked=player.position+player.basis*Vector3(.83,0.,-.56)
	heading=player.rotation.y
	chapter=sim.chapter_id
	hop.reset()
	reset_controls()
	mode="parked";speed=0.;steer=0.;yaw_offset=0.
	sim.core.carrying_bike=false
	sim.scene.camera.rotation.y=0.
	if is_instance_valid(rolling):rolling.stop()
	if is_instance_valid(brake_player):brake_player.stop()
	if not crash:sim.play_sfx("bike_gear",-14.,1.)
	if sim.chapter_id>=3:sim.scene.cur_vel=Vector2.ZERO
	if sim.core.inventory.has("poles"):sim.core.pole_count=saved_poles
	place(sim)
	if crash:model.rotation.z=1.46;model.position.y+=.29
	sim.repaint()

func switch_mode(sim:Variant,key:int)->void:
	if hop.flying:return
	if not sim.core.inventory.has("bike"):sim.hint("未携带山地车");return
	if sim.busy() or sim.core.state.down or sim.rest_until>0.:return
	if sim.core.touring and mode=="ride" and key in [KEY_B,KEY_E]:
		park(sim)
		sim.hint("已停放  /  W + 空格攀爬  /  B 召回并骑行")
		return
	var summon:bool=sim.core.touring and key==KEY_B and mode=="parked"
	if summon and not sim.scene.player.is_on_floor() and sim.core.departed:
		sim.hint("双脚落地后按 B 召回山地车")
		return
	if mode=="parked" and not summon and not nearby(sim):
		sim.hint("车留在原处, 靠近后再取车")
		return
	if mode=="ride" and speed>.35:
		sim.hint("按住 S 刹停后再下车")
		return
	if key==KEY_E and attached():
		park(sim)
		sim.hint("车已停放 / 靠近按 B 骑行, V 扛车")
		return
	var target:="push"
	if key==KEY_B and mode!="ride":target="ride"
	elif key==KEY_V and mode!="carry":target="carry"
	if target=="ride" and not can_ride(sim.core.state):
		sim.hint("体况不适合骑行 / 可以推车或停放")
		return
	if mode=="parked":
		saved_poles=sim.core.pole_count
		sim.core.pole_count=0
	mode=target
	reset_controls()
	sim.core.carrying_bike=mode=="carry"
	speed=0.;steer=0.;yaw_offset=0.
	heading=sim.scene.player.rotation.y
	sim.scene.camera.rotation.y=0.
	if mode=="ride":sim.scene.camera.rotation.x=-.16
	elif mode=="push":sim.scene.camera.rotation.x=-.38
	sim.pace_control.reset()
	sim.play_sfx("bike_gear",-14.,1.05)
	if sim.core.touring and mode=="ride":
		chapter=sim.chapter_id
		sim.msg_t=0.
	else:sim.hint({"ride":"W 踩踏, 连按爬坡 / 长按 Shift 加速 / 空格小跳, 长按抬轮 / S 刹车","carry":"扛车 / V 改推车 / E 停放","push":"推车 / B 骑行 / V 扛车 / E 停放"}[mode])
	sim.repaint()

func can_ride(s:Dictionary)->bool:
	return not s.down and (s.injury<2 or (s.injury==2 and s.buffs.painkiller>0.)) and s.dizzy<74. and s.illness<2

func rider(core:Variant,env:Dictionary)->void:
	env.touring=core.touring
	env.bike_tilt=core.tilt
	if core.touring:return
	env.arm_hurt=core.arm_hurt()
	env.bike_load=core.bike_load()
	env.strength=core.bike_strength()
	env.agility=float(core.persona[3])-4.
	env.endurance=float(core.persona[2])-4.
	env.up_grade=core.bike_grade(env.slope)
	env.down_grade=core.bike_grade(env.downhill)

func advance(dt:float,env:Dictionary,s:Dictionary,pedal:bool,boost:bool,stop:bool,turn:float)->void:
	var tour:=bool(env.get("touring",false))
	var slope:float=env.slope
	var descent:float=env.downhill
	var grip:float={"grass":.85,"scree":.57,"wet_rock":.38,"boulder":.32,"snow":.45}.get(env.terrain,1.)
	grip*=1.-.21*float(env.get("rain",0.))
	var loose:=clampf(float(env.loose),0.,1.)
	var road:=smoothstep(.80,1.,grip)*(1.-smoothstep(.04,.28,loose))
	if tour:
		slope*=.29
		# Keep slow descents gentle, but let a rolling bike gather speed on a clear run.
		descent*=lerpf(.36,1.,road*smoothstep(.08,.35,descent)*smoothstep(3.,8.,speed))
		grip=maxf(.91,grip)
	var pack:=float(env.get("bike_load",0.)) if not tour else 0.
	var strength:=float(env.get("strength",0.)) if not tour else 0.
	var grade:=float(env.get("up_grade",smoothstep(.065,.245,slope))) if not tour else 0.
	var burden:=pack*(1.-.18*strength)
	if tour:winded=false
	elif s.stamina<=5.:winded=true
	elif s.stamina>=15. and not pedal:winded=false
	pedal_age+=dt
	brake_age+=dt
	feather=float(maxi(0,pulses-1))*.5*(1.-smoothstep(.28,.59,brake_age))
	var fading:bool=not tour and s.injury==2 and not can_ride(s) and not s.down
	var hurt:=0. if tour else float(s.injury)
	if hurt>=2.:boost=false
	if fading:
		pedal=false
		cut_power()
	brake=stop or brake_age<.065 or winded or (not fading and not can_ride(s))
	var fresh:bool=not s.sprint_locked and s.stamina>=20.
	# Only held W builds sprint power. The tail of a tapped stroke still helps on climbs.
	if brake:cut_power()
	var runup:=0.
	if pedal and boost and fresh and not brake:
		runup=build_sprint(dt,env.slope,road)
	else:sprint_time=0.
	var sprint:=sprint_blend()
	boost_step=float(maxi(0,strokes-1))*.5*(1.-smoothstep(.34,.61,pedal_age)) if fresh and not brake else 0.
	pedal=(pedal or pedal_age<.16 or boost_step>0.) and not brake
	# A short countersteer catches a lean. Continuing to hold the key turns normally.
	turn_time=turn_time+dt if turn==last_turn else 0.
	last_turn=turn
	var side:=int(env.get("bike_tilt",0))
	if side!=correction_side:correction=0.
	var catch_lean:=side*turn<0. and turn_time<.23
	if catch_lean:
		correction_side=side
		correction=.55
	else:correction=maxf(0.,correction-dt)
	var response:=1. if tour else (1.+.16*float(env.get("agility",0.))+.10*strength)/(1.+burden*.85)
	if env.get("arm_hurt",false):response*=.68
	steer=move_toward(steer,turn*(.19 if catch_lean else 1.),dt*4.8*response)
	var climb:=smoothstep(.06,.48,slope)
	var drive:=sprint*grip*(1.-.55*loose)
	# Shift builds speed on the flat. On a grade, timed strokes supply torque.
	drive*=1.-.84*grade
	# Drag balances full power at 38 km/h on a long dry straight.
	var cap:=lerpf(6.,10.25+2.55*runup,drive)*(.54+.46*grip)*(1.-.57*slope)+boost_step*(.27+.82*climb)
	var power:=3.05+drive+boost_step*(.32+1.26*climb)
	power=(power+.86*grade*boost_step)/(1.+burden*.20)
	cap*=1.-.13*hurt
	power*=1.-.16*hurt
	if fading:pedal=false
	var thrust:=maxf(0.,1.-pow(speed/cap,2.))*power if pedal else 0.
	var drag:=.29+.009*speed*speed+(1.-grip)*1.55+loose*(.16 if tour else .8)
	# Gravity still pulls on a braking wheel. Pulses briefly keep drag between presses.
	var accel:=thrust+5.65*descent-5.5*slope-drag
	if fading and not brake:accel=minf(accel,-.72)
	if brake:accel-=maxf(2.1+5.65*descent,(3.+5.3*grip)/(1.+burden*.52))
	accel-=feather*(.46+descent*.78)*smoothstep(.85,4.5,speed)
	# Do not snap to the lower limit when entering loose or wet ground at speed.
	var limit:=lerpf(11.,DESCENT_LIMIT,road)
	speed=clampf(speed+dt*accel,0.,maxf(limit,speed-1.5*dt))
	if speed<.12 and not pedal:speed=0.
	var wobble:=climb*(1.-smoothstep(1.4,3.8,speed))*(1.-boost_step*.55)
	wobble+=grade*.66*(1.-boost_step)+burden*.60+.26*hurt+(.24 if env.get("arm_hurt",false) else 0.)
	sway=(sin(cadence*3.6)*wobble*.07+float(side)*smoothstep(30.,86.,s.risk)*.12)*smoothstep(.1,.95,speed)
	sway*=1.+.56*burden-.22*strength
	if correction>0. or brake or feather>.1:sway*=.28
	heading-=(steer*grip*minf(speed*1.2,2.15)/(1.+speed*.113)+sway)*dt
	env.bike_speed=speed
	env.bike_rest=speed<.1 and not pedal
	env.brake=brake
	env.steer=steer
	env.countersteer=correction>0.
	env.steady=feather
	env.strokes=boost_step
	env.pedal=(.92+.86*sprint*sprint+slope*1.18+boost_step*(.26+.42*climb)) if pedal else .35
	if pedal and not tour:env.pedal*=1.+.13*burden-.06*float(env.get("endurance",0.))+.18*hurt*(1.+slope)

func ride(sim:Variant,dt:float,env:Dictionary,boost:bool)->void:
	var player:CharacterBody3D=sim.scene.player
	yaw_offset=clampf(yaw_offset+wrapf(player.rotation.y-heading,-PI,PI),-1.14,1.14)
	env.rain=sim.weather_read().rain
	rider(sim.core,env)
	if hop.flying:
		# Lean the frame without steering or accelerating the flight path.
		env.bike_speed=speed
		if not boost or not Input.is_physical_key_pressed(KEY_W):cut_power()
		steer=move_toward(steer,0.,dt*6.)
		sway=0.
	else:
		advance(dt,env,sim.core.state,Input.is_physical_key_pressed(KEY_W),boost,Input.is_physical_key_pressed(KEY_S),float(env.counter))
	player.rotation.y=heading
	sim.scene.camera.rotation.y=yaw_offset
	if speed<.1 and not hop.flying and not can_ride(sim.core.state):
		park(sim)
		sim.hint("已停车 / 体况不适合继续骑行")

func feedback(sim:Variant,dt:float)->void:
	if mode!="ride":return
	var body:CharacterBody3D=sim.scene.player
	scrape_left=maxf(0.,scrape_left-dt)
	if speed<.5:
		if body.is_on_wall():cut_power()
		return
	# Choose the most direct wall hit. Downhill floor snapping can also report
	# the underside of a height-map triangle, even on a clear trail.
	var floor_y:=cos(body.floor_max_angle)
	var normal:=Vector3.ZERO
	var approach:=0.
	var collider:=RID()
	var shape:=-1
	for i in body.get_slide_collision_count():
		var slide:=body.get_slide_collision(i)
		for j in slide.get_collision_count():
			var n:=slide.get_normal(j)
			var facing:=n.dot(body.basis.z)
			if absf(n.y)>=floor_y or facing<=approach:continue
			normal=n
			approach=facing
			collider=slide.get_collider_rid(j)
			shape=slide.get_collider_shape_index(j)
	var impact_speed:=speed*approach
	if impact_speed>.6:
		var lip:=normal.y>.4 and not hop.flying
		var repeated:=scrape_left>0. and collider==scrape_body and shape==scrape_shape
		scrape_body=collider
		scrape_shape=shape
		scrape_left=.1
		if impact_speed>3.1 or approach>.5:
			cut_power()
			hop.lifting=false
		# A rounded rider capsule can slide upward onto a lip the wheels hit head-on.
		if hop.flying:body.velocity.y=minf(0.,body.velocity.y)
		if impact_speed>3.1 and not lip:
			if sim.core.touring:
				speed=0.
				sim.hint("前方受阻  /  B 下车, W + 空格攀爬")
				return
			# Only a square, high-speed impact throws the rider immediately.
			# A root or glancing edge scrubs speed and leaves time to brake.
			var side:=normal.dot(body.basis.x)
			if impact_speed>=6.5 and approach>=.72:
				sim.core.impact(impact_speed,0.,true,side)
				park(sim,true)
				return
			if not repeated:
				sim.core.warn_lean(41.+minf(22.,(impact_speed-3.1)*5.),-side)
			if approach>.88:
				speed=0.
				return
		if not repeated:
			# Keep the velocity along the surface. A low ledge can roll under the wheels.
			var tangent:=sqrt(maxf(0.,1.-approach*approach))
			speed*=maxf(.72,tangent) if lip else tangent
	if body.get_position_delta().length()<.12*dt:
		speed=0.
		cut_power()

# Distance-based bumps keep their spacing at different frame rates.
func bumps(rough:float)->float:
	var noise:=.56*sin(cadence*12.7)+.28*sin(cadence*21.3+.65)+.16*sin(cadence*5.4)
	return noise*minf(1.12,rough)*smoothstep(.4,6.8,speed)*.056

func update_pose(sim:Variant,dt:float,distance:float)->void:
	if not attached() or not is_instance_valid(model):return
	var body:CharacterBody3D=sim.scene.player
	var cam:Camera3D=sim.scene.camera
	var riding:=mode=="ride"
	heading=body.rotation.y
	var offset:=Vector3.ZERO if riding else (Vector3(.52,.61,.05) if mode=="carry" else Vector3(.51,0.,-.18))
	var p:=body.position+body.basis*offset
	if mode=="push":p.y=sim.scene.ground_y(Vector2(p.x,p.z))
	var shake:=0.
	if riding:
		# enter() places an already mounted rider before the first ground sample.
		var rough:float=sim.core.terrain(sim.data_env)[2]+float(sim.data_env.get("loose",0.))
		cadence+=distance
		if not hop.flying:shake=bumps(rough)*(.35 if sim.core.touring else 1.)
		cam.position.y-=.32
		cam.position.z=.17
		if sim.opt_bob:
			cam.position.y+=shake*.64+hop.lift*.17-hop.compression*.066
			cam.rotation.z+=steer*speed*.009+shake*.34-sway*.34+hop.side*.035
		p.y+=shake*.45
	var tilt:float=steer*speed*.018-sway*.75+shake*.8 if riding else (.30 if mode=="carry" else -.07)
	model.position=p
	model.rotation=Vector3(.38 if mode=="carry" else pitch(sim,p),heading,tilt)
	if riding and (hop.lift!=0. or hop.flying or hop.side!=0.):
		# Pivot on the rear axle during the pull, then tuck the back wheel in flight.
		var rear:Vector3=model.to_global(Model.REAR)
		if hop.flying:model.rotation.x=hop.grade
		model.rotation+=Vector3(hop.lift,hop.side*.16,hop.side*.20)
		if not hop.flying:model.global_position+=rear-model.to_global(Model.REAR)
	model.bars.rotation.y=-steer*.28-sway*.35+shake*2.2-hop.side*.17 if riding else 0.
	if riding:
		# Keep the eye behind the bars on climbs. Lean over the pedals when
		# looking down without changing the player's pitch, yaw or field of view.
		var grade:float=model.rotation.x
		cam.position.z+=sin(grade)
		var look:=smoothstep(.36,1.32,-cam.rotation.x)
		if look>0.:
			# On a descent leave room above the rider's belt and raised knee.
			var drop:=maxf(0.,-grade)
			var head:=Vector3(0.,cam.position.y-shake*.45+.2*drop,-.115-.58*grade-.38*drop)
			cam.global_position=cam.global_position.lerp(model.to_global(head),look)
	if mode!="carry":
		for wheel in model.wheels:wheel.rotate_x(-distance/.35)
		if riding and float(sim.data_env.get("pedal",0.))>.4:model.crank.rotate_x(-distance*1.35)
	if is_instance_valid(rolling):
		if riding and speed>.45 and not hop.flying:
			rolling.pitch_scale=clampf(.84+speed*.042,.84,1.32)
			rolling.volume_db=lerpf(-28.,-13.,smoothstep(.45,9.,speed))+minf(3.5,absf(shake)*90.)
			if not rolling.playing:rolling.play()
		elif rolling.playing:rolling.stop()
	if is_instance_valid(brake_player):
		if riding and brake and speed>1.4:
			brake_player.pitch_scale=clampf(.88+speed*.025,.88,1.15)
			brake_player.volume_db=lerpf(-27.,-14.,smoothstep(1.4,9.,speed))
			if not brake_player.playing:brake_player.play()
		elif brake_player.playing:brake_player.stop()
	if not is_instance_valid(sim.hands):return
	var h:Variant=sim.hands
	h.stick_l.hide();h.stick_r.hide()
	for side in [-1.,1.]:
		if side<0. and not riding:continue
		var arm:Node3D=h.right if side>0. else h.left
		var grip:Vector3=model.bars.to_global(Vector3(side*.265,0.,.043))
		if riding:
			# The closed pole pose wraps a similar diameter. Align its palm
			# channel to the moving handlebar, with the thumb underneath.
			arm.show()
			h.set_grip(h.hand if side>0. else h.helper,1,1.)
			var wrist:=Basis.from_euler(Vector3(.31,side*.22,side*PI*.5)).scaled_local(Vector3(side,1.,1.))
			var facing:Basis=model.bars.global_basis*wrist
			arm.global_transform=Transform3D(facing,grip-facing*Vector3(-.041,0.,-.088))
			continue
		if mode=="push":grip=model.bars.to_global(Vector3(-.225,0.,.043))
		if mode=="carry":grip=model.to_global(Vector3(0.,.72,-.08))
		arm.show()
		h.set_grip(h.hand if side>0. else h.helper,0,.91)
		arm.global_basis=body.global_basis*Basis.from_euler(Vector3(.19,side*.26,side*1.35)).scaled_local(Vector3(side,1.,1.))
		arm.global_position=grip-arm.global_basis*Vector3(-.044,-.01,-.095)
