extends SceneTree

var sim:Variant
var bike:Variant
var rider:CharacterBody3D
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1

func key(code:Key,down:=true)->void:
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code:Key)->void:
	key(code);key(code,false)

func frames(n:int)->void:
	for i in n:await physics_frame

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless" or not "--hop-shots" in OS.get_cmdline_user_args():return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.work/bike_hop_"+tag+".png")

func line_up(at:Vector2,speed:float)->void:
	bike=sim.bike
	rider=sim.scene.player
	rider.position=sim.scene.at(at,.045)
	rider.rotation.y=0.
	rider.velocity=Vector3.ZERO
	sim.trail.air_peak=-INF
	bike.heading=0.;bike.speed=0.
	bike.reset_controls()
	sim.scene.camera.rotation.x=-.32
	await frames(6)
	bike.speed=speed

func low_root()->void:
	# A low root exists only in this test. Both passes use the same collision shape.
	var w:Variant=sim.scene
	var root_at:Vector3=w.at(Vector2(0,70),.10)
	w.hit_box(root_at,Vector3(1.8,.22,.20))
	w.log_between(root_at+Vector3.LEFT*.9,root_at+Vector3.RIGHT*.9,.115,w.Cross.wood(true,.43),.96)
	await line_up(Vector2(0,71.7),5.5)

func swing(speed:float,recover:bool)->void:
	await line_up(Vector2(0,88),speed)
	tap(KEY_SPACE)
	await frames(10)
	check(bike.hop.flying,"airborne")
	var forward:float=bike.heading
	tap(KEY_B)
	tap(KEY_SPACE)
	key(KEY_D)
	await frames(7)
	check(bike.mode=="ride" and bike.hop.side>.35 and is_equal_approx(bike.heading,forward),"lean without air steering")
	if recover:
		await snap("lean")
		key(KEY_D,false)
	for i in 35:
		if not bike.hop.flying:break
		await physics_frame
	key(KEY_D,false)
	print("LAND entry=",speed," exit=",bike.speed," risk=",sim.core.state.risk," falls=",sim.core.falls)
	check(not bike.hop.flying and rider.is_on_floor(),"land once")

func check_descent_contacts()->void:
	root.get_node("Campaign").call_deferred("_open",6,{})
	while sim.chapter_id!=6:await physics_frame
	await frames(10)
	var w:Variant=sim.scene
	w.set_physics_process(false)
	rider=w.player
	bike=sim.bike
	var entry:=30./3.6
	# These short runs on the north slope can report the back of the height map
	# while the wheels are on the floor. Isolate contact loss from drag and gravity.
	for run_line:Vector4 in [Vector4(1962.832,-990.76,.523166,.852231),Vector4(1966.828,-985.45,.734626,.678472),Vector4(1972.48,-981.04,.853287,.521442)]:
		rider.position=w.at(Vector2(run_line.x,run_line.y),.045)
		rider.rotation.y=atan2(-run_line.z,-run_line.w)
		rider.velocity=Vector3.DOWN*4.
		rider.move_and_slide()
		bike.reset_controls()
		bike.speed=entry
		for i in 26:
			rider.velocity=-rider.basis.z*bike.speed+Vector3.DOWN*.42
			rider.move_and_slide()
			bike.feedback(sim,1./60.)
		check(is_equal_approx(bike.speed,entry),"downhill floor is not a wall at "+str(run_line.x))
	# A vertical wall above the scene lets the same rider graze it without ground noise.
	var origin:=rider.position+Vector3.UP*30.
	var wall:=StaticBody3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.,5.,12.)
	var hit:=CollisionShape3D.new()
	hit.shape=box
	wall.add_child(hit)
	wall.position=origin+Vector3(.80,0.,0.)
	w.add_child(wall)
	await physics_frame
	var previous:=entry
	for angle:float in [8.,18.]:
		bike.reset_controls()
		bike.speed=entry
		rider.position=origin
		rider.rotation.y=-deg_to_rad(angle)
		var first:=0.
		for i in 12:
			rider.velocity=-rider.basis.z*bike.speed
			rider.move_and_slide()
			bike.feedback(sim,1./60.)
			if i==0:first=bike.speed
		check(first<previous and first>entry*.90,"glancing loss depends on angle "+str(angle))
		check(is_equal_approx(bike.speed,first),"sliding along one wall only costs speed once")
		print("GRAZE angle=",angle," entry=",entry*3.6," first=",first*3.6," sustained=",bike.speed*3.6)
		previous=first
	rider.rotation.y=-PI*.5
	rider.velocity=-rider.basis.z*bike.speed
	rider.move_and_slide()
	bike.feedback(sim,1./60.)
	check(bike.speed==0. and bike.mode=="ride","turning into the same wall still stops the bike")
	sim.core.touring=false
	var falls:int=sim.core.falls
	bike.reset_controls()
	bike.speed=4.8
	rider.position=origin
	rider.velocity=-rider.basis.z*bike.speed
	rider.move_and_slide()
	bike.feedback(sim,1./60.)
	check(bike.mode=="ride" and bike.speed==0. and sim.core.falls==falls and sim.core.tilt!=0 and sim.core.state.risk>=38.,"moderate contact gives a warning and keeps the rider mounted")
	for i in 3:
		sim.core.balance_step(.5,"ride",{"brake":true,"bike_speed":1.2},0.,0.,0.,1.)
	check(sim.core.tilt==0 and sim.core.falls==falls,"braking clears the warning")
	bike.speed=entry
	rider.position=origin
	rider.velocity=-rider.basis.z*bike.speed
	rider.move_and_slide()
	bike.feedback(sim,1./60.)
	check(bike.mode=="parked" and sim.core.falls==falls+1,"survival head-on impact still crashes")

func run()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for choice in ["season/0","five","prep"]:sim.ui.screen.select(choice)
	sim.command("buy",{"id":"bike"})
	for choice in ["check","start"]:sim.ui.screen.select(choice)
	await frames(16)
	tap(KEY_B)
	await frames(4)
	check(sim.bike.mode=="ride","mounted")
	tap(KEY_SPACE)
	await frames(11)
	check(not sim.bike.hop.flying and not sim.bike.hop.lifting,"no standing jump")
	await line_up(Vector2(0,91),5.5)
	key(KEY_SPACE)
	await frames(28)
	var axle:float=bike.model.wheels[1].global_position.y-bike.model.wheels[0].global_position.y
	check(rider.is_on_floor() and not bike.hop.flying and axle>.26,"hold raises front wheel")
	await snap("lift")
	key(KEY_SPACE,false)
	await frames(16)
	check(rider.is_on_floor() and bike.hop.lift==0. and not bike.hop.flying,"manual settles without hopping")
	key(KEY_SPACE)
	await frames(10)
	key(KEY_S)
	await frames(10)
	key(KEY_S,false);key(KEY_SPACE,false)
	check(not bike.hop.lifting and not bike.hop.flying and bike.hop.lift==0.,"braking lowers wheel")

	var w:Variant=sim.scene
	await low_root()
	var stamina:float=sim.core.state.stamina
	tap(KEY_SPACE)
	await frames(17)
	var height:float=rider.position.y-w.ground_y(w.p2(rider.position))
	print("HOP clearance=",height," speed=",bike.speed)
	check(bike.hop.flying and height>.25 and height<.6,"low arc")
	await snap("hop")
	await frames(24)
	check(rider.position.z<69.5 and rider.is_on_floor() and bike.mode=="ride" and bike.speed>4.,"clear low root")
	check(sim.core.state.stamina<stamina-1. and sim.core.falls==0,"survival effort")
	await swing(8.8,true)
	check(bike.mode=="ride" and bike.speed>7.5 and sim.core.falls==0,"center before landing")
	await swing(5.5,false)
	check(bike.mode=="ride" and bike.speed<4.5 and sim.core.state.risk>27.,"off-axis landing slows and wobbles")
	sim.core.state.risk=0.
	await swing(9.5,false)
	check(bike.mode=="parked" and sim.core.falls==1 and sim.core.state.injury>0,"fast sideways landing crashes once")
	if "touring" in sim.core:
		sim.command("restart",{})
		while sim.phase!="title":await process_frame
		sim.ui.screen.select("tour")
		await frames(16)
		await swing(9.5,false)
		check(bike.mode=="ride" and bike.speed<5. and sim.core.falls==0 and sim.core.state.stamina==100.,"touring loses speed only")
		await low_root()
		await frames(42)
		check(rider.position.z>70. and bike.speed<1.,"same root stops a non-jumping rider")
		await line_up(sim.scene.CAMP+Vector2(0.,-.38),5.8)
		tap(KEY_SPACE)
		await frames(45)
		check(rider.position.z<sim.scene.CAMP.y-3. and bike.speed>3.,"clear the existing low camp barrier")
		await line_up(sim.scene.FORK_A+Vector2(5.,.9),5.5)
		tap(KEY_SPACE)
		await frames(44)
		check(rider.position.z>sim.scene.FORK_A.y-.8 and bike.speed<1.,"high trunk blocks hop")
		await check_descent_contacts()
	print("BIKE MOVES FINISH failures=",failures)
	root.get_node("Campaign").request_exit(1 if failures else 0)
