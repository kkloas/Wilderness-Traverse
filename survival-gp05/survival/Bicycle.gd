extends RefCounted

const Model=preload("res://characters/MountainBike.gd")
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

func reset_controls()->void:
	pedal_age=1.;brake_age=1.;strokes=0;pulses=0
	correction=0.;correction_side=0;turn_time=0.;last_turn=0.
	sway=0.;boost_step=0.;feather=0.;brake=false

# Only physical press edges count. Holding a key never builds a streak.
func stroke(code:Key)->void:
	if code==KEY_S and brake_age>=.16:
		pulses=mini(pulses+1,3) if brake_age<=.70 else 1
		brake_age=0.;strokes=0;pedal_age=1.
	elif code==KEY_W and pedal_age>=.16 and brake_age>.065:
		strokes=mini(strokes+1,3) if pedal_age<=.70 else 1
		pedal_age=0.;pulses=0;brake_age=1.

func pace()->String:
	if feather>0.:return "点刹稳车"
	if brake:return "刹车"
	if boost_step>0.:return "连踩"
	return "骑行"

func attached()->bool:
	return mode in ["ride","push","carry"]

func enter(sim:Variant)->void:
	reset_controls()
	model=null
	rolling=null
	if not sim.core.inventory.has("bike"):return
	if mode=="none":mode="parked";chapter=sim.chapter_id
	if mode=="parked" and chapter!=sim.chapter_id:return
	model=Model.new()
	sim.scene.add_child(model)
	model.build()
	if mode=="parked":
		var body:CharacterBody3D=sim.scene.player
		parked=body.position+body.basis*Vector3(.83,0.,-1.15)
		heading=body.rotation.y
		place(sim)
	else:
		heading=sim.scene.player.rotation.y
		speed=0.;steer=0.;yaw_offset=0.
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

func nearby(sim:Variant)->bool:
	return mode=="parked" and chapter==sim.chapter_id and sim.scene.player.position.distance_to(parked)<2.7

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
	if not sim.core.inventory.has("bike"):sim.hint("未携带山地车");return
	if sim.busy() or sim.core.state.down or sim.rest_until>0.:return
	if mode=="parked" and not nearby(sim):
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
	sim.hint({"ride":"W 踩踏, 连按爬坡 / Shift 加速 / 连按 S 稳车, 长按刹停 / A D 纠偏","carry":"扛车 / V 改推车 / E 停放","push":"推车 / B 骑行 / V 扛车 / E 停放"}[mode])
	sim.repaint()

func can_ride(s:Dictionary)->bool:
	return not s.down and s.injury<2 and s.dizzy<74. and s.illness<2 and s.stamina>5.

func advance(dt:float,env:Dictionary,s:Dictionary,pedal:bool,boost:bool,stop:bool,turn:float)->void:
	var slope:float=env.slope
	var descent:float=env.downhill
	var grip:float={"grass":.85,"scree":.57,"wet_rock":.38,"boulder":.32,"snow":.45}.get(env.terrain,1.)
	grip*=1.-.21*float(env.get("rain",0.))
	pedal_age+=dt
	brake_age+=dt
	feather=float(maxi(0,pulses-1))*.5*(1.-smoothstep(.28,.59,brake_age))
	brake=stop or brake_age<.065 or not can_ride(s)
	var fresh:bool=not s.sprint_locked and s.stamina>=20.
	boost_step=float(maxi(0,strokes-1))*.5*(1.-smoothstep(.34,.61,pedal_age)) if fresh and not brake else 0.
	pedal=(pedal or pedal_age<.16 or boost_step>0.) and not brake
	boost=pedal and boost and fresh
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
	steer=move_toward(steer,turn*(.19 if catch_lean else 1.),dt*4.8)
	var climb:=smoothstep(.06,.48,slope)
	var cap:float=(8.35 if boost else 6.)*(.54+.46*grip)*(1.-.57*slope)+boost_step*(.27+.82*climb)
	var power:float=(4.05 if boost else 3.05)+boost_step*(.32+1.26*climb)
	var thrust:=maxf(0.,1.-pow(speed/cap,2.))*power if pedal else 0.
	var drag:=.29+.009*speed*speed+(1.-grip)*1.55+float(env.loose)*.8
	# Gravity still pulls on a braking wheel. Pulses briefly keep drag between presses.
	var accel:=thrust+5.65*descent-5.5*slope-drag
	if brake:accel-=3.+5.3*grip
	accel-=feather*(.46+descent*.78)*smoothstep(.85,4.5,speed)
	speed=clampf(speed+dt*accel,0.,11.)
	if speed<.12 and not pedal:speed=0.
	var wobble:=climb*(1.-smoothstep(1.4,3.8,speed))*(1.-boost_step*.55)
	sway=(sin(cadence*3.6)*wobble*.07+float(side)*smoothstep(30.,86.,s.risk)*.12)*smoothstep(.1,.95,speed)
	if correction>0. or brake:sway*=.28
	heading-=(steer*grip*minf(speed*1.2,2.15)/(1.+speed*.113)+sway)*dt
	env.bike_speed=speed
	env.brake=brake
	env.steer=steer
	env.countersteer=correction>0.
	env.steady=feather
	env.strokes=boost_step
	env.pedal=((1.78 if boost else .92)+slope*1.18+boost_step*(.26+.42*climb)) if pedal else .35

func ride(sim:Variant,dt:float,env:Dictionary,boost:bool)->void:
	var player:CharacterBody3D=sim.scene.player
	yaw_offset=clampf(yaw_offset+wrapf(player.rotation.y-heading,-PI,PI),-1.14,1.14)
	env.rain=sim.weather_read().rain
	env.bike_tilt=sim.core.tilt
	advance(dt,env,sim.core.state,Input.is_physical_key_pressed(KEY_W),boost,Input.is_physical_key_pressed(KEY_S),float(env.counter))
	player.rotation.y=heading
	sim.scene.camera.rotation.y=yaw_offset
	if speed<.1 and not can_ride(sim.core.state):
		park(sim)
		sim.hint("已停车 / 体况不适合继续骑行")

func feedback(sim:Variant,dt:float)->void:
	if mode!="ride" or speed<.5:return
	var body:CharacterBody3D=sim.scene.player
	for i in body.get_slide_collision_count():
		var normal:=body.get_slide_collision(i).get_normal()
		if normal.y>.4:continue
		var impact_speed:=speed*maxf(0.,normal.dot(body.basis.z))
		if impact_speed>3.1:
			sim.core.impact(impact_speed,0.,true,normal.dot(body.basis.x))
			park(sim,true)
			return
		if impact_speed>.6:speed*=.38
	if body.get_position_delta().length()<.12*dt:speed=0.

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
		var rough:float=sim.core.terrain(sim.data_env)[2]+float(sim.data_env.loose)
		cadence+=distance
		shake=bumps(rough)
		cam.position.y-=.32
		cam.position.z=.17
		if sim.opt_bob:
			cam.position.y+=shake*.64
			cam.rotation.z+=steer*speed*.009+shake*.34-sway*.34
		p.y+=shake*.45
	var tilt:float=steer*speed*.018-sway*.75+shake*.8 if riding else (.30 if mode=="carry" else -.07)
	model.position=p
	model.rotation=Vector3(.38 if mode=="carry" else pitch(sim,p),heading,tilt)
	model.bars.rotation.y=-steer*.28-sway*.35+shake*2.2 if riding else 0.
	if mode!="carry":
		for wheel in model.wheels:wheel.rotate_x(-distance/.35)
		if riding and float(sim.data_env.get("pedal",0.))>.4:model.crank.rotate_x(-distance*1.35)
	if is_instance_valid(rolling):
		if riding and speed>.45:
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
		if mode=="push":grip=model.bars.to_global(Vector3(-.225,0.,.043))
		if mode=="carry":grip=model.to_global(Vector3(0.,.72,-.08))
		arm.show()
		h.set_grip(h.hand if side>0. else h.helper,0,.91)
		arm.global_basis=body.global_basis*Basis.from_euler(Vector3(.19,side*.26,side*1.35)).scaled_local(Vector3(side,1.,1.))
		arm.global_position=grip-arm.global_basis*Vector3(-.044,-.01,-.095)
