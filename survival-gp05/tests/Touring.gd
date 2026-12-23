extends SceneTree

var sim:Variant
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1

func press(code:Key,down:=true)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

func tap(code:Key)->void:
	press(code)
	press(code,false)
	await frames(3)

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.work/tour_"+tag+".png")

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(12)

func run()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	await frames(5)
	var screen:Variant=sim.ui.screen
	var choices:Array=[]
	for row in screen.hits:choices.append(row[1])
	check(choices.has("five") and choices.has("tour") and not choices.has("full") and not choices.has("quick"),"two routes in menu")
	await snap("title")
	await tap(KEY_ENTER)
	check(sim.phase=="brief" and sim.five and sim.full_route and not sim.core.touring,"Enter starts full survival")
	await snap("brief")
	await tap(KEY_ESCAPE)
	check(sim.phase=="title","back")
	screen.select("season/2")
	screen.select("tour")
	await frames(14)
	var c:Variant=sim.core
	var s:Dictionary=c.state
	var bike:Variant=sim.bike
	check(sim.phase=="play" and not paused and sim.overlay=="" and sim.five and sim.full_route and sim.chapter_id==1,"direct departure")
	check(c.touring and c.season==2 and c.inventory.has("bike") and c.equipped.values().has("down"),"winter touring kit")
	check(bike.mode=="ride" and is_instance_valid(bike.model) and sim.navigation,"mounted")
	await snap("start")
	var start:Vector3=sim.scene.player.position
	press(KEY_W)
	await frames(118)
	check(bike.speed>1. and start.distance_to(sim.scene.player.position)>2. and s.ride_distance>2.,"hold W")
	await snap("ride")
	press(KEY_W,false)
	await tap(KEY_M)
	check(paused and sim.overlay=="map" and s.battery==100. and sim.view().nav_ok,"map while riding")
	await tap(KEY_M)
	check(sim.overlay=="" and not paused,"close map")
	press(KEY_W)
	press(KEY_SHIFT)
	await frames(81)
	check(absf(bike.sprint_blend()-.5)<.05,"touring Shift ramp")
	await snap("bike_accelerating")
	await frames(74)
	check(bike.sprint_blend()==1. and bike.speed>4. and s.stamina==100.,"full sprint without exhaustion")
	await snap("bike_sprint")
	# Approach the practice log with real momentum and both keys still held.
	var w:Variant=sim.scene
	var p:CharacterBody3D=w.player
	p.position=w.at(w.FORK_A+Vector2(5.,.4),.045)
	p.rotation.y=0.
	bike.heading=0.
	p.velocity=Vector3.ZERO
	await frames(14)
	check(sim.message.begins_with("前方受阻"),"log collision hint")
	check(bike.speed<.6 and bike.sprint_blend()==0.,"log breaks sprint")
	press(KEY_SHIFT,false)
	press(KEY_W,false)
	check(s.hp==100. and s.injury==0 and bike.mode=="ride","touring collision protection")
	await tap(KEY_B)
	check(bike.mode=="parked" and not bike.attached(),"B dismount with free hands")
	p.position=w.at(w.FORK_A+Vector2(5.,.01),.065)
	p.rotation.y=0.
	p.velocity=Vector3.ZERO
	await frames(15)
	press(KEY_W)
	press(KEY_SPACE)
	await frames(12)
	check(sim.trail.climb.active,"climb after dismount")
	press(KEY_W,false)
	press(KEY_SPACE,false)
	await frames(125)
	check(not sim.trail.climb.active and s.stamina==100.,"climb no exhaustion")
	# The bike is now parked by the log. Walk beyond pickup range before recalling it.
	press(KEY_W)
	await frames(150)
	press(KEY_W,false)
	await frames(10)
	check(not bike.nearby(sim),"walk beyond parked bike")
	await tap(KEY_B)
	check(bike.mode=="ride" and bike.model.position.distance_to(p.position)<1.,"recall and ride")
	await tap(KEY_B)
	await jump(2)
	check(c.touring and is_instance_valid(bike.model),"parked bike across chapter")
	await tap(KEY_B)
	check(bike.mode=="ride","mount in new chapter")
	var terrain:={"slope":1.,"downhill":0.,"loose":.5,"rain":1.,"terrain":"boulder","touring":true}
	for i in 300:bike.advance(1./60.,terrain,s,true,false,false,0.)
	check(bike.speed>1.,"climb steep wet rocks")
	for i in 90:bike.advance(1./60.,terrain,s,false,false,true,0.)
	check(bike.speed<.1,"brakes")
	await jump(3)
	check(c.touring and bike.mode=="ride","riding across chapter")
	c.impact(25.,35.,true,1.,21.)
	c.fall(true)
	s.altitude=3700.
	var before:float=s.elapsed
	for i in 40:c.tick(60.,terrain,{"mode":"ride","navigation":true,"displaced":true})
	check(s.elapsed>before+2300. and s.world_minutes>1000.,"weather clock")
	check(s.hp==100. and not s.down and s.injury==0 and s.energy>80. and s.hydration>80. and s.temperature==37.,"no injuries or survival loss")
	check(s.battery==100. and not s.phone_frozen and s.dizzy==0. and s.illness==0,"phone and health")
	await jump(4)
	check(c.touring and bike.mode=="ride","pass")
	sim.scene.player.position=sim.scene.at(sim.scene.routes.CAIRNS,.05)
	await frames(8)
	check(sim.chapter_id==5 and c.touring,"ice basin")
	sim.scene.player.position=sim.scene.at(sim.scene.routes.nodes.peak,.05)
	await frames(6)
	check(sim.phase=="play" and sim.scene.cleared and c.touring,"summit rest")
	sim.scene.player.position=sim.scene.at(sim.scene.routes.nodes.gate,.05)
	await frames(12)
	check(sim.chapter_id==5 and sim.scene.cleared,"ride around the summit before descending")
	sim.scene.player.position=sim.scene.at(sim.scene.Pass.STATION[5]+Vector2(.5,0.),.05)
	await frames(12)
	check(sim.chapter_id==6 and c.touring and bike.mode=="ride","mounted at the descent")
	var near_gate:Vector3=sim.unstuck.entry
	sim.scene.player.position+=Vector3(8.,-4.,0.)
	sim.unstuck.requested=true
	await frames(12)
	check(sim.chapter_id==6 and sim.scene.player.position.distance_to(near_gate)<2. and bike.mode=="ride","recover at the descent without returning uphill")
	check(not sim.unstuck._allowed(sim.scene.routes.nodes.valley),"no recovery over finish line")
	sim.scene.player.position=sim.scene.at(sim.scene.routes.nodes.valley,.05)
	await frames(6)
	check(sim.phase=="result" and c.outcome=="success","valley")
	await snap("result")
	sim.command("restart",{})
	while sim.phase!="title":await process_frame
	await frames(5)
	for choice in ["five","prep","check","start"]:sim.ui.screen.select(choice)
	await frames(20)
	check(sim.phase=="play" and not c.touring and not sim.navigation and sim.bike.mode=="none" and sim.five,"survival restored")
	c.drain_phone(2.)
	c.impact(8.,0.,true,.5)
	check(c.state.battery<99. and c.state.injury>0,"normal damage and battery")
	# The restarted scene has active fall and wind clips. Let the audio thread release them.
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("TOUR FINISH failures=",failures)
	quit(1 if failures else 0)
