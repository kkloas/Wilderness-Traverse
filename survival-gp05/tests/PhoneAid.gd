extends SceneTree

const Core=preload("res://survival/Core.gd")
const Bike=preload("res://survival/Bicycle.gd")
var errors:=0
var sim:Variant

func _initialize()->void:call_deferred("run")

func check(ok:bool,what:String)->void:
	if not ok:
		push_error(what)
		errors+=1
	print("CHECK ",what," ",ok)

func frames(n:int)->void:
	for i in n:await physics_frame

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless" or not "--aid-shots" in OS.get_cmdline_user_args():return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://../.work/phone-aid/"+tag+".png")==OK,"shot "+tag)

func supplies()->void:
	for role:String in Core.Hikers.STATS:
		var core:=Core.new()
		core.begin(731,role)
		check(core.inventory.phone==1 and core.weight()==1.75 and core.budget==1000,"permanent device "+role)
		check(not core.buy("phone") and not core.sell("phone") and not core.discard("phone"),"not for sale "+role)
	for kind in ["hut","tent","stove","lee","pack"]:
		var core:=Core.new()
		core.begin(731,"balanced","clear")
		core.choose_season(0,"clear")
		var env:={"hut":kind=="hut","shelter":true,"can_pitch_tent":true,"slope":0.}
		if kind=="tent":core.buy("tent")
		if kind=="stove":core.buy("stove_kit")
		if kind=="pack":core.buy("warmer")
		var s:=core.state
		s.battery=24.
		s.phone_cold_load=99.
		check(core.freeze_phone() and s.frozen_battery==24.,"protected energy "+kind)
		if kind=="pack":check(core.use("warmer") and s.phone_frozen,"pack does not instantly start device")
		var seconds:int={"hut":90,"tent":60,"stove":30,"lee":120,"pack":15}[kind]
		for i in seconds:
			core.tick(1.,env,{"mode":"idle","resting":true,"tent":kind=="tent"})
			if i==seconds-2:check(s.phone_frozen,"no early thaw "+kind)
		check(s.phone_frozen==(kind=="lee") and (s.phone_frozen or is_equal_approx(s.battery,20.4 if kind=="pack" else 19.2)),"thaw "+kind)

func injuries()->void:
	var bike:=Bike.new()
	var core:=Core.new()
	core.begin(731,"balanced","clear")
	core.choose_season(0,"clear")
	core.buy("painkiller")
	core.buy("painkiller")
	var s:=core.state
	core.wound("ankle_l",1)
	core.tick(2.,{"terrain":"trail"},{"mode":"fast","displaced":true})
	check(s.hp<100. and s.damage.ankle_l>18. and core.movement_mode("fast")=="fast","light injuries allow costly sprint")
	core.wound("ankle_l",2)
	check(not bike.can_ride(s) and core.movement_mode("jog")=="careful","medium injury limits walking")
	check(core.use("painkiller") and core.inventory.painkiller==1 and s.buffs.painkiller==240.,"one dose")
	check(bike.can_ride(s) and core.movement_mode("fast")=="jog","medicine allows limited movement")
	var env:={"terrain":"trail","slope":0.,"downhill":0.,"loose":0.}
	bike.rider(core,env)
	for i in 240:bike.advance(1./60.,env,s,true,true,false,0.)
	var speed:float=bike.speed
	check(speed>1. and speed<4.5 and bike.sprint_time==0.,"no sprint on injured leg")
	var hp:float=s.hp
	core.tick(1.,env,{"mode":"ride","displaced":true})
	check(s.hp<hp and s.damage.ankle_l>40.,"pedalling worsens injury despite pain relief")
	s.buffs.painkiller=.5
	core.tick(.5,env,{"mode":"idle"})
	bike.advance(.1,env,s,true,true,false,0.)
	check(bike.speed>0. and bike.speed<speed and not bike.brake and env.pedal==.35,"coast when relief expires")
	bike.advance(.1,env,s,false,false,true,0.)
	check(bike.brake and bike.speed<speed-.3,"braking still available")
	s.damage.ankle_l=46.
	core._grade("ankle_l")
	core._support()
	check(core.use("painkiller") and not core.inventory.has("painkiller") and not bike.can_ride(s) and not s.down,"severe limp despite relief")
	core.wound("leg_r",4)
	check(s.down and not core.can_rise() and not bike.can_ride(s),"fracture prevents riding")
	s.battery=0.
	core.cold_step(180.,15.,0.,false,true)
	check(s.battery==0.,"warming cannot recharge an empty phone")

func upper_body()->void:
	var fit:=Core.new()
	var hurt:=Core.new()
	for model in [fit,hurt]:
		model.begin(732,"balanced","clear")
		model.choose_season(0,"clear")
		model.state.stamina=30.
	hurt.wound("arm_l",1)
	hurt.wound("chest",1)
	hurt.wound("head",1)
	var response:=[]
	for model in [fit,hurt]:
		var bike:=Bike.new()
		var env:={"terrain":"trail","slope":0.,"downhill":0.,"loose":0.}
		bike.rider(model,env)
		bike.advance(.1,env,model.state,false,false,false,1.)
		response.append(bike.steer)
		model.tick(3.,{},{"mode":"idle","resting":true})
	check(response[1]<response[0] and hurt.state.injury==0,"arm affects steering without leg penalty")
	check(hurt.state.stamina<fit.state.stamina,"chest slows recovery")
	check(hurt.state.dizzy>fit.state.dizzy,"head affects balance")

func run()->void:
	upper_body()
	supplies()
	injuries()
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var f:Variant=sim.ui.screen
	for op in ["season/0","five","prep","check","start"]:f.select(op)
	await frames(35)
	var c:Variant=sim.core
	var s:Dictionary=c.state
	var r:Variant=sim.rescue
	var w:Variant=sim.scene
	var here:Vector3=w.player.position
	var hut:Vector3=w.at(Vector2(264,-83),.05)
	var wx:={"id":"clear","wind":1.,"rain":0.,"visibility":180.}
	var a:Variant=r.aid
	s.night=false
	w.player.position=hut
	check(is_equal_approx(a.probability(wx,false),.15) and a.probability(wx,true)>.15,"old hut and calls improve encounter odds")
	s.night=true
	check(a.probability(wx,false)<.15,"night reduces traffic")
	s.night=false
	w.player.position=here
	sim.progress=350.
	sim.data_env.offset=25.
	check(is_equal_approx(a.probability(wx,false),.005),"remote hillside")
	sim.data_env.offset=0.
	check(sim.radio.network()==0,"no passive reception on lower forest slope")
	s.battery=40.
	r.request()
	check(r.stage=="" and s.battery==40. and a.waiting,"weak network cannot dispatch")
	sim.radio.last_weather={"id":"fog","label":"浓雾"}
	sim.radio.cached_at=s.elapsed
	check(sim.view().phone_weather.id=="fog" and sim.view().weather.id!="fog","offline history and live environment separated")
	sim.radio.last_weather.clear()
	sim.ui.set_overlay("profile")
	f.select("rescue")
	f.select("rescue")
	check(r.stage=="" and sim.overlay=="" and s.battery==40.,"profile cannot bypass reception")
	s.battery=22.
	sim.radio.lock_pos=here
	sim.radio.calibrated_until=s.elapsed+60.
	s.phone_cold_load=90.
	c.freeze_phone()
	r.request()
	check(r.stage=="" and s.phone_frozen,"frozen phone rejects even locked signal")
	c.inventory.power_bank=1
	sim.ui.set_overlay("bag")
	f.select("pick/phone")
	check(f.picked=="phone" and f.listing().front()=="phone","device first in bag")
	await snap("frozen")
	c.thaw_phone(.8)
	sim.repaint()
	var nav:bool=sim.navigation
	f.select("navigation")
	check(nav!=sim.navigation,"device navigation switch")
	await snap("phone")
	f.select("map")
	check(sim.overlay=="map" and not sim.paper_mode,"device opens map")
	sim.ui.set_overlay("map")
	sim.ui.set_overlay("bag")
	f.select("pick/phone")
	f.select("use/power_bank")
	await frames(165)
	check(c.battery_backup_used and s.battery>30.,"charge from bag")
	s.battery=3.5
	r.request()
	check(r.stage=="" and s.battery==3.5,"insufficient call reserve")
	s.battery=4.
	sim.radio.lock_pos=w.player.position
	sim.radio.calibrated_until=s.elapsed+60.
	sim.progress=350.
	r.request()
	check(r.radio and r.stage=="search" and s.battery==0.,"confirmed distress survives loss of power")
	var old_eta:float=r.eta
	sim.progress=350.
	w.player.position=here+Vector3.RIGHT*45.
	r.update_location()
	check(r.eta>old_eta,"moving away delays search")
	w.player.position=hut
	r.update_location()
	var better:float=r.eta
	r.update_location()
	check(better<old_eta and r.eta==better,"landmark reduces delay once")
	r.reset()
	w.player.position=sim.scene.at(Vector2(79,2),.03)
	await frames(24)
	print("OVERLOOK ",w.player.position," progress=",sim.progress," zone=",sim._landmark_zone()," bars=",sim.radio.signal_bars(false))
	a.waiting=true
	a.next_roll=0.
	for i in 1100:
		if a.given:break
		await physics_frame
	check(a.given and is_instance_valid(a.actor),"visitor after waiting")
	if is_instance_valid(a.actor):
		w.player.look_at(Vector3(a.actor.position.x,w.player.position.y,a.actor.position.z))
		w.camera.rotation.x=-.38
		await frames(34)
		if is_instance_valid(a.parcel):
			check(is_equal_approx(a.parcel.position.y,a.parcel_floor) and a.parcel.position.distance_to(a.actor.position)<1.35,"supplies placed beside visitor")
	await snap("hiker")
	if a.given:
		check(sim.radio.signal_bars(false)>=2,"overlook has service")
		a.accept()
		check(r.stage=="search" and r.radio and r.relay_left==0. and s.battery==0.,"hiker can call using own device")
	r.reset()
	c.touring=true
	a.next_roll=0.
	a.waiting=true
	a.tick(60.,true)
	check(a.phase=="","no encounters forced in touring")
	print("PHONE FINISH errors=",errors)
	w.set_physics_process(false)
	w.wind.stop()
	w.feet.stop()
	sim.breath_player.stop()
	sim.pulse_player.stop()
	await frames(3)
	quit(errors)
