extends SceneTree
const Core=preload("res://survival/Core.gd")
const Bike=preload("res://survival/Bicycle.gd")
var failures:=0
var sim:Variant
var output:=""

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--travel-shots="):output=arg.trim_prefix("--travel-shots=")
	call_deferred("run")

func check(ok:bool,topic:String)->void:
	if ok:return
	failures+=1
	push_error("TRAVEL: "+topic)

func kit()->RefCounted:
	var c:=Core.new()
	c.begin(4817)
	c.set_route(true,"clear")
	c.choose_season(0,"clear")
	for item in ["shell","fleece","bar","bar","water","water","paper_map","headlamp","blanket","first_aid"]:c.buy(item)
	return c

func slope_run(up:float,down:float,taps:bool,boost:=false)->Dictionary:
	var c:Variant=kit()
	var b:=Bike.new()
	b.speed=6. if down>0. else 0.
	var env:={"slope":up,"downhill":down,"terrain":"trail","loose":0.}
	var warned:=false
	for frame in 240:
		if frame==0 or (taps and frame%21==0):
			if up>0.:b.stroke(KEY_W)
			elif taps:b.stroke(KEY_S)
		env.bike_tilt=c.tilt
		var held:=not taps or frame%21<6
		b.advance(1./60.,env,c.state,up>0. and held,boost,down>0. and taps and held,0.)
		if frame%30==29:
			c.tick(.5,env,{"mode":"ride" if b.speed>.1 else "idle"})
			if c.tilt!=0:warned=true
			if c.falls>0:break
	return {"speed":b.speed,"cost":100.-c.state.stamina,"risk":c.state.risk,"warn":warned,"falls":c.falls}

func slopes()->void:
	var long_w:=slope_run(.42,0.,false)
	var quick_w:=slope_run(.42,0.,true)
	var shift_w:=slope_run(.42,0.,false,true)
	var coast:=slope_run(0.,.50,false)
	var pulse:=slope_run(0.,.50,true)
	print("CLIMB W=",long_w," taps=",quick_w," Shift=",shift_w)
	print("DESCENT coast=",coast," taps=",pulse)
	check(long_w.warn and long_w.risk>quick_w.risk,"slow climbing needs balance")
	check(quick_w.speed>long_w.speed+.6 and quick_w.cost>long_w.cost and quick_w.falls==0,"strokes trade stamina for torque")
	check(shift_w.speed>long_w.speed and shift_w.cost>long_w.cost,"shift still accelerates")
	check(coast.warn and coast.falls==1 and pulse.falls==0 and pulse.risk<25. and pulse.speed>1. and pulse.speed<coast.speed,"brake pulses control descent")
	var b:=Bike.new()
	var c:Variant=kit()
	var env:={"slope":0.,"downhill":.4,"terrain":"trail","loose":0.,"bike_tilt":1}
	b.speed=5.
	c.tilt=1;c.state.risk=61.
	for i in 30:b.advance(1./60.,env,c.state,false,false,false,-1. if i<5 else 0.)
	c.tick(.5,env,{"mode":"ride"})
	check(c.state.risk<=42. and absf(b.heading)<.10,"tap left corrects right lean without turning sharply")
	for i in 30:b.advance(1./60.,env,c.state,false,false,false,1.)
	c.tick(.5,env,{"mode":"ride"})
	check(c.state.risk>45. and b.heading<-.25,"holding the wrong way turns and increases risk")
	b.reset_controls()
	c.state.stamina=14.
	for i in 60:
		if i%20==0:b.stroke(KEY_W)
		b.advance(1./60.,env,c.state,true,true,false,0.)
	check(b.boost_step==0. and b.sprint_blend()==0.,"tired riders cannot chain power or sprint")
	b.speed=7.;b.cadence=1.3
	var gravel:=absf(b.bumps(.8))
	check(gravel>absf(b.bumps(.1))*5. and gravel<.065,"bounded gravel shake")
	b.speed=2.
	check(absf(b.bumps(.8))<gravel*.25,"slower is smoother")

func bike_sprint()->void:
	var c:Variant=kit()
	var b:=Bike.new()
	var env:={"slope":0.,"downhill":0.,"terrain":"trail","loose":0.}
	for i in 180:b.advance(1./60.,env,c.state,false,true,false,0.)
	check(b.sprint_blend()==0. and b.speed==0.,"Shift alone cannot store power")
	for i in 360:b.advance(1./60.,env,c.state,true,false,false,0.)
	var cruise:=b.speed
	var normal:float=env.pedal
	for i in 12:b.advance(1./60.,env,c.state,true,true,false,0.)
	check(b.sprint_blend()==0. and env.pedal==normal,"tap does not sprint")
	for i in 69:b.advance(1./60.,env,c.state,true,true,false,0.)
	var halfway:=b.speed
	var effort:float=env.pedal
	check(halfway>cruise and absf(b.sprint_blend()-.5)<.02,"progressive power")
	var remaining:=ceili((Bike.SPRINT_TIME-b.sprint_time)*60.)
	for i in remaining+1:b.advance(1./60.,env,c.state,true,true,false,0.)
	check(b.sprint_blend()==1. and b.speed>halfway and normal<effort and effort<(normal+env.pedal)*.5,"late sprint costs more")
	for i in 720:
		b.advance(1./60.,env,c.state,true,true,false,0.)
		if i%30==29:c.tick(.5,env,{"mode":"ride"})
	var top:=b.speed
	print("BIKE km/h cruise=",cruise*3.6," halfway=",halfway*3.6," sprint=",top*3.6," risk=",c.state.risk," stamina=",c.state.stamina)
	check(absf(top*3.6-38.)<.2 and c.falls==0 and c.tilt==0,"stable dry sprint")
	b.advance(1./60.,env,c.state,true,false,false,0.)
	check(b.sprint_blend()==0. and b.speed<top and b.speed>top-.1 and env.pedal==normal,"release keeps momentum")
	for i in 180:b.advance(1./60.,env,c.state,true,true,false,0.)
	b.advance(1./60.,env,c.state,false,true,false,0.)
	check(b.sprint_blend()==0. and env.pedal<normal and b.speed>cruise,"coast clears sprint")
	for i in 180:b.advance(1./60.,env,c.state,true,true,false,0.)
	b.advance(.25,env,c.state,true,true,true,0.)
	check(b.brake and b.sprint_blend()==0. and b.speed<top-1. and env.pedal<normal,"brake overrides sprint")
	env.downhill=.5
	for i in 240:b.advance(1./60.,env,c.state,false,false,false,0.)
	check(b.speed*3.6>40. and b.speed*3.6<=48.01,"a sustained descent passes the old limit")
	for i in 120:b.advance(1./60.,env,c.state,false,false,false,0.)
	check(b.speed*3.6>47.5 and b.speed*3.6<=48.01,"gravity approaches 48 km/h")
	print("BIKE downhill km/h=",b.speed*3.6)
	env.downhill=0.
	for surface:String in ["trail","scree","wet_rock"]:
		b.reset_controls()
		b.speed=0.
		env.terrain=surface
		env.loose=.32
		env.rain=1. if surface=="wet_rock" else 0.
		for i in 360:b.advance(1./30.,env,c.state,true,true,false,0.)
		print("BIKE loose ",surface," km/h=",b.speed*3.6)
		check(b.speed<top-.5 and b.speed>0.,"traction limits sprint on "+surface)
		top=b.speed
	var corner:Variant=kit()
	corner.tick(1.5,{"terrain":"trail","bike_speed":cruise,"steer":1.},{"mode":"ride"})
	check(corner.tilt==0,"cruising turn stays controlled")
	corner=kit()
	var turn:={"terrain":"trail","bike_speed":8.9,"steer":1.}
	corner.tick(1.5,turn,{"mode":"ride"})
	check(corner.state.risk>27. and corner.tilt==0,"fast turn shows balance arc before lean")
	corner.tick(.5,turn,{"mode":"ride"})
	check(corner.tilt!=0 and corner.falls==0,"sustained fast turn leans before falling")

func bike_momentum(tour:bool)->void:
	var c:=Core.new()
	c.begin(4817,"balanced","clear")
	c.set_route(true,"clear")
	c.choose_season(0,"clear")
	c.touring=tour
	var b:=Bike.new()
	var env:={"slope":0.,"downhill":0.,"terrain":"trail","loose":0.}
	b.rider(c,env)
	# Start from rest, then ride across a small rise and a series of real climbs.
	for i in 120:b.advance(1./30.,env,c.state,true,true,false,0.)
	var early:=b.speed*3.6
	for i in 120:b.advance(1./30.,env,c.state,true,true,false,0.)
	var flat:=b.speed*3.6
	check(early>27. and early<32. and flat>37. and flat<38.2,"flat run-up takes several seconds")
	env.slope=.06
	b.rider(c,env)
	for i in 9:b.advance(1./30.,env,c.state,true,true,false,0.)
	var rise:=b.speed*3.6
	check(rise>flat-1.5,"short rise preserves momentum")
	for i in 90:
		env.slope=.24 if i%30<15 else 0.
		b.rider(c,env)
		b.advance(1./30.,env,c.state,true,true,false,0.)
	var hills:=b.speed*3.6
	check(hills<flat-4. and b.sprint_blend()==1.,"repeated climbs shed the extra speed")
	env.downhill=.5
	# Coast without power, tapping against the lean when the balance warning appears.
	for i in 240:
		b.rider(c,env)
		env.counter=-c.tilt if i%15<3 else 0
		b.advance(1./30.,env,c.state,false,false,false,env.counter)
		if i%15==14:c.tick(.5,env,{"mode":"ride"})
	var downhill:=b.speed*3.6
	check(absf(downhill-48.)<.1 and c.falls==0,"controlled coast to the downhill limit")
	check(c.saves==0 if tour else c.saves>0,"only survival needs countersteering")
	print("BIKE tour=",tour," km/h 4s=",early," 8s=",flat," rise=",rise," hills=",hills," descent=",downhill," saves=",c.saves)
	env.loose=.32
	b.advance(1./30.,env,c.state,false,false,false,0.)
	check(b.speed*3.6>47. and b.speed*3.6<downhill,"no speed snap entering gravel")
	for i in 90:b.advance(1./30.,env,c.state,false,false,false,0.)
	check(b.speed*3.6<=39.61,"gravel limits downhill speed")

func mechanics()->void:
	slopes()
	bike_sprint()
	bike_momentum(false)
	bike_momentum(true)
	var cost:={}
	for mode:String in ["walk","jog","fast"]:
		var c:Variant=kit()
		var metres:=0.
		for i in 60:
			metres+=c.speed(mode)*.5
			c.tick(.5,{},{"mode":mode})
		cost[mode]=100.-c.state.stamina
		print("METRIC ",mode," 30s metres=",metres," stamina_cost=",cost[mode]," HR=",c.state.hr)
	check(cost.walk<cost.jog and cost.jog<cost.fast*.35,"jog between walk and sprint")
	var uphill:Variant=kit()
	uphill.tick(30.,{"slope":.45},{"mode":"jog"})
	check(100.-uphill.state.stamina>cost.jog,"climbing surcharge")
	var road:Variant=kit()
	road.tick(60.,{},{"mode":"jog"})
	check(road.falls==0 and road.state.stamina>75.,"sustained jog")
	var wet:Variant=kit()
	wet.state.wetness=1.
	wet.tick(5.,{"terrain":"wet_rock","downhill":.45},{"mode":"jog"})
	check(wet.state.risk>53.,"wet descent warns")
	wet.tick(2.,{},{"mode":"idle"})
	check(wet.falls==0 and wet.tilt==0,"can stop before falling")
	var bank:Variant=kit()
	var standby:Variant=kit()
	bank.tick(60.,{},{"mode":"idle","navigation":true})
	standby.tick(60.,{},{"mode":"idle"})
	check(bank.state.battery<standby.state.battery-3.,"navigation costs power")
	var cold:Variant=kit()
	cold.state.temperature=35.2
	cold.state.wetness=1.
	cold.tick(60.,{},{"mode":"idle"})
	check(cold.state.illness==1,"cold from sustained exposure")
	cold.tick(60.,{},{"mode":"idle"})
	cold.tick(10.,{},{"mode":"idle"})
	check(cold.state.illness==2,"fever")
	cold.state.wetness=0.;cold.state.temperature=37.
	cold.tick(10.,{"shelter":true},{"mode":"idle","resting":true})
	check(cold.state.illness>0,"no instant cure")
	for i in 3:cold.tick(60.,{"shelter":true},{"mode":"idle","resting":true})
	check(cold.state.illness==0,"warm dry recovery")
	var high:Variant=kit()
	high.altitude(286.,true)
	high.recent_gain=220.
	high.state.fatigue=65.;high.state.hr=166.;high.state.dizzy=80.
	high.tick(.5,{},{"mode":"fast"})
	check(high.state.altitude_stage==3 and high.movement_mode("fast")=="walk","severe altitude limit")
	var b:=Bike.new()
	var env:={"slope":0.,"downhill":0.,"terrain":"trail","loose":0.}
	for i in 240:b.advance(1./60.,env,road.state,true,false,false,0.)
	var top:=b.speed
	b.advance(.25,env,road.state,false,false,false,.5)
	check(top>5. and b.speed<top and b.speed>4. and b.heading<0.,"rolling and steering")
	b.advance(.4,env,road.state,false,false,true,0.)
	var dry_stop:=b.speed
	b.speed=top;env.terrain="snow"
	b.advance(.4,env,road.state,false,false,true,0.)
	check(b.speed>dry_stop,"snow braking")
	var rough:Variant=kit()
	var rocky:={"bike_speed":8.6,"terrain":"scree","loose":.15}
	rough.tick(1.5,rocky,{"mode":"ride"})
	check(rough.tilt!=0 and rough.falls==0,"bike warns before crash")
	rocky.brake=true
	rough.tick(2.,rocky,{"mode":"ride"})
	check(rough.tilt==0 and rough.falls==0,"brake to recover")
	rocky.brake=false
	rough.tick(3.,rocky,{"mode":"ride"})
	check(rough.falls==1 and not rough.state.wounds.is_empty(),"riding crash uses injury system")

func key(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

func tap(code:Key)->void:
	key(code,true)
	await frames(2)
	key(code,false)
	await frames(2)

func snap(tag:String)->void:
	if output=="" or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(tag+".png"))==OK,tag)

func run()->void:
	mechanics()
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var field:Variant=sim.ui.screen
	field.select("full");field.select("prep")
	var load_before:float=sim.core.weight()
	var budget_before:int=sim.core.budget
	sim.command("buy",{"id":"bike"})
	check(sim.core.inventory.has("bike") and sim.core.budget==budget_before-int(sim.core.catalog.bike.price) and sim.core.weight()==load_before,"vehicle purchase")
	field.select("group/3")
	field.select("pick/bike")
	await frames(2)
	await snap("shop")
	field.select("check");field.select("start")
	await frames(20)
	await snap("trail")
	key(KEY_W,true)
	await frames(8)
	await tap(KEY_SHIFT)
	check(sim.last_move_mode=="jog","tap jog")
	key(KEY_SHIFT,true)
	await frames(60)
	check(sim.last_move_mode=="jog" and sim.pace_control.blend>0.,"ramp")
	await frames(100)
	check(sim.last_move_mode=="fast","long press")
	key(KEY_SHIFT,false)
	await frames(2)
	check(sim.last_move_mode=="jog","release to jog")
	await tap(KEY_SHIFT)
	check(sim.last_move_mode=="walk","tap to walk")
	await tap(KEY_SHIFT)
	key(KEY_W,false)
	await frames(6)
	check(not sim.pace_control.jog and sim.last_move_mode=="idle","stop resets")
	await tap(KEY_M)
	await frames(15)
	await snap("lift")
	await frames(22)
	check(paused and sim.overlay=="map" and not sim.view().paper_map and sim.hands.phone_visible(),"phone with paper in pack")
	await snap("phone")
	field.select("navigation")
	check(sim.navigation,"enable navigation")
	field.select("source/paper")
	await frames(20)
	check(sim.view().paper_map and not sim.navigation,"paper mode")
	await snap("paper")
	field.select("source/phone")
	await frames(32)
	field.select("navigation")
	await tap(KEY_M)
	await frames(22)
	check(not sim.hands.phone_visible() and sim.navigation,"stow phone")
	await snap("navigation")
	sim.core.state.battery=.01
	await frames(40)
	check(not sim.navigation and sim.core.state.battery==0.,"depleted")
	await tap(KEY_M)
	check(sim.view().paper_map and sim.overlay=="map","offline fallback")
	await tap(KEY_M)
	sim.command("drop",{"id":"paper_map"})
	await tap(KEY_M)
	check(not paused and sim.overlay=="","no offline chart without paper")
	sim.core.inventory.power_bank=1
	sim.use_item("power_bank")
	await frames(90)
	await snap("bank")
	await frames(70)
	check(sim.core.battery_backup_used and sim.core.state.battery>44.,"charge")
	await tap(KEY_I)
	await snap("profile")
	await tap(KEY_I)
	var w:Variant=sim.scene
	w.player.position=sim.bike.parked+Vector3(-.85,.02,.65)
	await frames(6)
	await tap(KEY_B)
	check(sim.bike.mode=="ride","mount")
	await snap("ride")
	await tap(KEY_M)
	check(paused and sim.overlay=="map","read while stopped")
	await tap(KEY_M)
	await frames(20)
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await frames(70)
	check(sim.bike.speed>1. and sim.last_move_mode=="ride","pedal")
	check(sim.bike.sprint_blend()>.2 and sim.bike.sprint_blend()<.7,"real Shift builds power")
	await snap("accelerating")
	key(KEY_SHIFT,false)
	await tap(KEY_M)
	check(not paused,"cannot read at speed")
	check(sim.bike.boost_step==0.,"holding W is not tapping")
	key(KEY_W,false)
	for i in 3:
		await frames(12)
		await tap(KEY_W)
	check(sim.bike.boost_step>.9,"real W taps")
	await snap("pedalling")
	for i in 3:
		await frames(12)
		await tap(KEY_S)
	check(sim.bike.feather>.9 and sim.bike.boost_step==0.,"real S taps cancel power")
	await snap("braking")
	key(KEY_S,true)
	await frames(60)
	key(KEY_S,false)
	check(sim.bike.speed==0.,"stop")
	await tap(KEY_B)
	check(sim.bike.mode=="push","push")
	await snap("push")
	await tap(KEY_V)
	check(sim.bike.mode=="carry" and sim.core.weight()>load_before+11.,"carry including bike weight")
	await tap(KEY_E)
	check(sim.bike.nearby(sim) and sim.core.weight()<load_before+1.,"park nearby, weight removed")
	w.player.position+=Vector3(-1.35,.0,.8)
	w.camera.look_at(sim.bike.parked+Vector3.UP*.5)
	await frames(2)
	await snap("park")
	var parked:Vector3=sim.bike.parked
	w.player.position+=Vector3(0.,0.,5.)
	await tap(KEY_B)
	check(sim.bike.mode=="parked" and sim.bike.parked==parked,"no summoning")
	w.player.position=parked+Vector3(-.75,.05,.25)
	await frames(4)
	await tap(KEY_V)
	check(sim.bike.mode=="carry","pick up parked bike")
	sim.core.state.cold_load=70.;sim.core.state.illness=1
	root.get_node("Campaign").call_deferred("_open",2,{})
	while sim.chapter_id!=2:await process_frame
	await frames(8)
	check(sim.bike.mode=="carry" and sim.bike.model.get_parent()==sim.scene,"carry across chapter")
	check(sim.core.state.illness==1,"illness persists")
	await tap(KEY_E)
	root.get_node("Campaign").call_deferred("_open",3,{})
	while sim.chapter_id!=3:await process_frame
	await frames(8)
	w=sim.scene
	await tap(KEY_B)
	check(sim.bike.mode=="parked" and not is_instance_valid(sim.bike.model),"abandoned bike stays behind")
	sim.core.state.battery=4.
	sim.navigation=true
	sim.rescue.request()
	check(sim.rescue.radio and sim.core.state.battery==0. and not sim.navigation,"last charge for rescue")
	sim.rescue.voice.stop()
	print("TRAVEL FINISH failures=",failures)
	w.set_physics_process(false)
	w.wind.stop();w.feet.stop();w.ring.stop()
	sim.breath_player.stop();sim.pulse_player.stop()
	var deadline:=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await process_frame
	quit(1 if failures else 0)
