extends SceneTree

const Core=preload("res://survival/Core.gd")
const Bike=preload("res://survival/Bicycle.gd")
var failures:=0
var sim:Variant

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	if ok:return
	failures+=1
	push_error("BALANCE "+title)

func kit(id:="balanced",kg:=4.)->RefCounted:
	var c:=Core.new()
	c.begin(4817,id,"clear")
	c.set_route(true,"clear")
	c.choose_season(0,"clear")
	c.state.trash_kg=kg-c.weight()
	return c

func ride(id:String,kg:float,slope:float,taps:=false,tour:=false,rain:=false)->Dictionary:
	var c:Variant=kit(id,kg)
	var b:=Bike.new()
	c.touring=tour
	var env:={"terrain":"trail","slope":maxf(0.,slope),"downhill":maxf(0.,-slope),"loose":0.}
	if rain:
		c.plan[0][1]="rain"
		env.rain=1.
	b.speed=5.4
	var peak:=0.
	for i in 720:
		b.rider(c,env)
		if taps and i%21==0:b.stroke(KEY_W if slope>=0. else KEY_S)
		var held:=not taps or i%21<6
		b.advance(1./60.,env,c.state,slope>=0. and held,false,slope<0. and taps and held,0.)
		if i%30==29:
			c.tick(.5,env,{"mode":"ride"})
			peak=maxf(peak,c.state.risk)
			if c.falls>0:break
	print("RIDE ",id," ",kg,"kg slope=",slope," taps=",taps," tour=",tour," rain=",rain," peak=",snappedf(peak,.1)," falls=",c.falls)
	return {"peak":peak,"falls":c.falls,"cost":100.-c.state.stamina}

func control(id:String,kg:float)->Vector3:
	var c:Variant=kit(id,kg)
	var b:=Bike.new()
	var env:={"terrain":"trail","slope":0.,"downhill":0.,"loose":0.}
	b.rider(c,env)
	b.speed=7.
	for i in 6:b.advance(1./60.,env,c.state,false,false,false,1.)
	var response:=b.steer
	var distance:=0.
	for i in 180:
		b.advance(1./60.,env,c.state,false,false,true,0.)
		distance+=b.speed/60.
		if b.speed==0.:break
	c.tilt=1;c.state.risk=60.
	env.countersteer=true;env.bike_speed=5.;env.brake=false
	c.tick(.5,env,{"mode":"ride"})
	return Vector3(response,distance,c.state.risk)

func handling()->void:
	# An obstacle hits just before a balance tick. Even a nearly full meter
	# must give three whole intervals for the player to brake.
	var unstable:Variant=kit()
	var hazard:={"bike_speed":8.,"downhill":.35,"steer":1.}
	unstable.warn_lean(94.,-1.)
	for i in 3:unstable.balance_step(.5,"ride",hazard,.6,.6,0.,1.)
	check(unstable.tilt==-1 and unstable.falls==0,"contact warning lasts until a full reaction window has elapsed")
	unstable.balance_step(.5,"ride",hazard,.6,.6,0.,1.)
	check(unstable.falls==1,"ignoring a sustained lean still causes one crash")
	var light:=control("balanced",4.)
	var loaded:=control("balanced",13.)
	print("RESPONSE brake_m risk ",light," -> ",loaded)
	check(light.x>loaded.x and loaded.y>light.y*1.3,"pack slows steering and extends stop")
	check(control("nimble",4.).z<light.z,"agility catches lean")
	var flat:=ride("balanced",4.,0.)
	check(flat.peak==0. and ride("light",4.,0.).cost<flat.cost,"easy flat and endurance")
	var student:=ride("balanced",11.,0.)
	var strong:=ride("heavy",11.,0.)
	check(student.peak>38. and strong.peak<20.,"same pack, different limits")
	check(ride("heavy",18.,0.).peak>38.,"heavy still needs control")
	check(ride("heavy",4.,0.,false,false,true).peak>38.,"rain matters even for a strong rider")
	check(ride("nimble",11.,0.).falls>0,"overloading can cause a crash")
	check(ride("balanced",4.,.2).falls>0 and ride("heavy",4.,.2).peak<20.,"ordinary climbing grade")
	check(ride("balanced",4.,.2,true).peak<25.,"cadence on moderate grade")
	check(ride("balanced",4.,-.2).falls>0 and ride("balanced",4.,-.2,true).peak<25.,"pulse on moderate descent")
	check(ride("nimble",18.,-.4,false,true).peak==0.,"touring stays easy")
	var c:Variant=kit()
	c.state.stamina=0.
	var b:=Bike.new()
	var env:={"terrain":"trail","slope":0.,"downhill":.35,"loose":0.}
	b.rider(c,env)
	b.advance(.1,env,c.state,true,true,false,0.)
	c.tick(.5,env,{"mode":"idle","pushing":true})
	check(b.can_ride(c.state) and b.speed==0. and c.state.stamina>0.,"exhausted rider can rest on a slope")
	c.state.injury=2
	check(not b.can_ride(c.state),"serious injuries still stop riding")

func weather_and_costs()->void:
	var readings:=[]
	for speed:float in [0.,6.,6.]:
		var c:Variant=kit()
		c.plan[0][1]="rain"
		if readings.size()==2:c.buy("shell")
		c.tick(30.,{"bike_speed":speed,"terrain":"trail","wind_multiplier":.3,"steady":.5},{"mode":"ride" if speed>0. else "walk"})
		check(c.falls==0,"uninterrupted rain exposure")
		readings.append(c.state.wetness)
		check(c.weather().humidity>.9,"humid air in rain")
	print("RAIN walking, cycling, shell ",readings)
	check(readings[1]>readings[0]*1.4 and readings[2]>.08 and readings[2]<readings[1]*.3,"wetness and protection")
	var fog:Variant=kit()
	var clear:Variant=kit()
	fog.plan[0][1]="fog"
	for c in [fog,clear]:
		c.state.wetness=.4
		c.tick(20.,{},{"mode":"idle"})
	check(fog.state.wetness>clear.state.wetness and fog.state.wetness<=.4,"humidity slows drying")
	var base:=Vector2.ZERO
	for level in [50.,20.,10.]:
		var c:Variant=kit()
		c.state.stamina=level
		var idle:={"mode":"idle","pushing":true}
		c.tick(4.5,{},idle)
		check(c.supply_rate()==1.,"no short dip penalty")
		var start:=Vector2(c.state.energy,c.state.hydration)
		c.tick(5.,{},idle)
		var spent:=start-Vector2(c.state.energy,c.state.hydration)
		if level==50.:base=spent
		var rate:=1.2 if level<15. else (1.1 if level<30. else 1.)
		check((spent/base-Vector2.ONE*rate).length()<.001,"food and water x"+str(rate))
		c.state.stamina=40.
		c.tick(.5,{},idle)
		check(c.supply_rate()==1.,"recovery clears drain")
	var climber:Variant=kit()
	climber.spend_climb(12.)
	climber.tick(.5,{},{"mode":"idle"})
	check(climber.state.energy<84.53 and climber.state.hydration<84.65 and climber.state.stamina==88.,"climbing work counted in the air")
	climber.tick(.5,{},{"mode":"idle"})
	check(climber.state.energy>84.4 and climber.state.hydration>84.5,"work billed once")

func key(code:Key,pressed:=true)->void:
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless" or not "--balance-shots" in OS.get_cmdline_user_args():return
	sim.repaint()
	sim.ui.screen.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.work/balance_"+tag+".png")

func mounted()->void:
	var b:Variant=sim.bike
	var c:Variant=sim.core
	key(KEY_B);key(KEY_B,false)
	await frames(4)
	b.speed=4.
	c.state.stamina=4.
	key(KEY_W)
	await frames(90)
	check(b.mode=="ride" and b.winded and b.speed==0. and c.state.stamina>4.,"exhaustion stops without dismount")
	check(sim.view().hint.contains("车上休息"),"recovery overrides mount tutorial")
	await snap("rest")
	c.state.stamina=17.
	await frames(6)
	check(b.speed==0.,"no restart while holding W")
	key(KEY_W,false)
	await frames(3)
	key(KEY_W)
	await frames(40)
	check(not b.winded and b.speed>1.,"pedal after recovery")
	key(KEY_W,false);key(KEY_S)
	await frames(55)
	key(KEY_S,false)
	check(b.mode=="ride" and b.speed==0. and c.state.stamina>17.,"recover while braking")
	key(KEY_E);key(KEY_E,false)
	await frames(5)

func rock()->void:
	var w:Variant=sim.scene
	var p:CharacterBody3D=w.player
	var base:Vector3=w.at(Vector2(0,76),2.)
	w.hit_box(base+Vector3.DOWN*.1,Vector3(4.,.2,4.))
	w.hit_box(base+Vector3(0.,.80,-1.59),Vector3(2.,1.6,1.46))
	p.position=base+Vector3.UP*.06
	p.rotation.y=0.
	p.velocity=Vector3.ZERO
	sim.trail.air_peak=-INF
	sim.core.state.stamina=100.
	await frames(12)
	var cl:Variant=sim.trail.climb
	check(cl.ledge(Vector3.FORWARD,false)==Vector3.INF and cl.ledge(Vector3.FORWARD,true)!=Vector3.INF,"manual unmarked high shelf")
	key(KEY_W);key(KEY_SPACE)
	await frames(8)
	check(cl.active and sim.core.state.stamina<82.,"high step costs stamina")
	key(KEY_W,false);key(KEY_SPACE,false)
	await frames(163)
	check(not cl.active and p.is_on_floor() and p.position.y>base.y+1.54,"land on high shelf")

func bank()->void:
	var w:Variant=sim.scene
	var p:CharacterBody3D=w.player
	var base:Vector3=w.at(Vector2(0,62),3.)
	var slope:=Basis(Vector3.RIGHT,deg_to_rad(35.))
	w.hit_box(base-slope.y*.10,Vector3(3.,.20,5.),slope)
	p.position=base+Vector3.UP*.18
	p.velocity=Vector3.ZERO
	sim.trail.air_peak=-INF
	await frames(10)
	var y:=p.position.y
	var stamina:float=sim.core.state.stamina
	var angle:=p.floor_max_angle
	key(KEY_W);key(KEY_SPACE)
	await frames(60)
	print("BANK rise=",p.position.y-y," cost=",stamina-sim.core.state.stamina)
	check(sim.trail.climb.scrambling and p.position.y>y+.19 and sim.core.state.stamina<stamina-4.,"scramble on an inclined surface")
	key(KEY_SPACE,false);key(KEY_W,false)
	await frames(5)
	check(not sim.trail.climb.scrambling and is_equal_approx(p.floor_max_angle,angle),"restore ordinary floor angle")

func vision()->void:
	var c:Variant=sim.core
	var altitude:Variant=kit()
	altitude.state.altitude=3700.
	altitude.recent_gain=220.
	altitude.state.hr=170.
	for stage in range(1,4):
		altitude.state.dizzy=[0.,30.,55.,76.][stage]
		altitude.altitude_load(.5,false,true)
		check(altitude.state.altitude_stage==stage,"altitude stage "+str(stage))
	altitude.state.altitude=1600.
	altitude.altitude_load(.5,false,false)
	check(altitude.state.altitude_stage==0,"dizziness at low altitude stays distinct")
	c.plan[0][1]="rain"
	c.state.wetness=.38
	sim.read_weather(0.,0.)
	await frames(40)
	await snap("rain")
	key(KEY_M);key(KEY_M,false)
	await frames(38)
	await snap("map")
	key(KEY_M);key(KEY_M,false)
	await frames(28)
	c.state.dizzy=80.;c.state.altitude_stage=3
	sim.trail.timer=.19
	await frames(2)
	check(sim.trail.vision_pulse()>.9 and sim.scene.camera.fov<53.,"altitude pulse and field of view")
	await snap("pulse")
	sim.trail.effects=false
	await frames(2)
	check(is_equal_approx(sim.scene.camera.fov,53.),"effects off")
	await snap("off")

func run()->void:
	handling()
	weather_and_costs()
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for choice in ["season/0","five","prep"]:sim.ui.screen.select(choice)
	sim.command("buy",{"id":"bike"})
	sim.ui.screen.select("group/3")
	sim.ui.screen.select("pick/bike")
	await frames(2)
	await snap("bike")
	for choice in ["check","start"]:sim.ui.screen.select(choice)
	await frames(16)
	await mounted()
	await rock()
	await bank()
	await vision()
	# A standing hiker has time to step away after getting up.
	var falls:int=sim.core.falls
	sim.core.fall(false)
	await frames(108)
	check(sim.trail.falling<=0. and sim.trail.slip_cooldown>1.9,"post-fall protection survives the getting-up animation")
	await frames(110)
	check(sim.core.falls==falls+1 and not sim.trail.slide,"no repeat fall during recovery")
	print("BALANCE FINISH failures=",failures)
	paused=true
	# The always-on mixer would restart rain during shutdown.
	if is_instance_valid(sim.audio_mix):sim.audio_mix.set_process(false)
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failures else 0)
