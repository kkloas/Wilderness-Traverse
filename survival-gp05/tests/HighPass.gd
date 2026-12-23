extends SceneTree
var sim:Variant

func _initialize()->void:
	call_deferred("test")

func press(code:Key,down:=true)->void:
	var key:=InputEventKey.new()
	key.physical_keycode=code
	key.keycode=code
	key.pressed=down
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

const Cross=preload("res://Crossing.gd")
var vis:=DisplayServer.get_name()!="headless"
var errors:=0

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:errors+=1

func snap(tag:String)->void:
	if not vis:return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/"+tag+".png")

func tap(key:Key)->void:
	press(key)
	press(key,false)
	await frames(2)

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(6)

func test()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	await frames(4)
	var f:Variant=sim.ui.screen
	f.select("season/2")
	await snap("seasons")
	f.select("season/0")
	f.select("full")
	check(sim.core.season==0,"summer")
	await snap("brief")
	f.select("prep")
	sim.command("buy",{"id":"pad"})
	f.select("check")
	f.select("start")
	await frames(18)
	await snap("arrival")
	await tap(KEY_I)
	check(paused and sim.overlay=="profile","profile")
	await snap("health")
	await tap(KEY_M)
	check(paused and sim.overlay=="map","map")
	await snap("chart1")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await snap("pause")
	await tap(KEY_ESCAPE)
	var w:Variant=sim.scene
	w.camera.rotation.x=-1.34
	press(KEY_CTRL)
	await frames(24)
	check(sim.trail.low>.9 and w.camera.position.y<1.4,"crouch")
	await snap("crouch")
	press(KEY_CTRL,false)
	await tap(KEY_C)
	await frames(31)
	check(not is_instance_valid(sim.trail.lying) and sim.core.state.bedding.is_empty() and sim.trail.sitting>.9,"plain seated rest")
	await snap("seated")
	await tap(KEY_TAB)
	f.select("pick/pad")
	f.select("use")
	await frames(4)
	check(not paused and is_instance_valid(sim.trail.lying) and sim.core.state.bedding.has("pad"),"manual pad")
	press(KEY_W)
	await frames(18)
	press(KEY_W,false)
	check(sim.rest_until<=0 and not is_instance_valid(sim.trail.lying),"resume")
	w.camera.rotation.x=-.05
	var s:Dictionary=sim.core.state
	s.risk=74.
	s.hr=171.
	s.temperature=34.6
	sim.core.frost=.85
	sim.core.tilt=-1
	sim.msg_t=0.
	sim.repaint()
	await frames(4)
	await snap("balance")
	s.temperature=37.
	s.hr=100.
	s.risk=0.
	sim.core.tilt=0
	sim.trail.guide_t=0.;sim.msg_t=0.;sim.core.frost=0.
	sim.repaint()
	w.player.position=w.at(Vector2(271.45,-92.78),.035)
	w.player.rotation.y=.18
	w.camera.rotation.x=-.30
	await frames(8)
	await snap("post")
	await jump(2)
	await tap(KEY_M)
	await snap("chart2")
	f.select("contours")
	await snap("contours")
	f.select("contours")
	await tap(KEY_M)
	w=sim.scene
	w.player.position=w.at(Vector2(372,-275),.06)
	w.player.velocity=Vector3.ZERO
	w.player.rotation.y=-.64
	sim.trail.enter(false)
	await frames(8)
	press(KEY_CTRL);press(KEY_W)
	await frames(128)
	press(KEY_CTRL,false);press(KEY_W,false)
	check(not sim.trail.slide and s.injury==0 and w.p2(w.player.position).distance_to(Vector2(372,-275))>.65,"cautious descent")
	await frames(12)
	w.player.position=w.at(Cross.gully_point(0.,12.),.06)
	w.player.velocity=Vector3.ZERO
	sim.trail.enter(false)
	w.player.rotation.y=-.64
	await frames(8)
	press(KEY_W);press(KEY_SHIFT)
	await frames(32)
	check(sim.core.tilt!=0 and not sim.trail.slide,"show direction on a slippery step")
	press(KEY_W,false);press(KEY_SHIFT,false)
	await frames(130)
	check(not sim.trail.slide and sim.core.tilt==0 and sim.core.falls==0 and s.injury==0,"stopping regains balance without another slip")
	for brake in [true,false]:
		# Allow about a metre of movement during the warning before the
		# original 12 m mark, where the unbraked slide is survivable.
		w.player.position=w.at(Cross.gully_point(0.,11.),.06)
		w.player.velocity=Vector3.ZERO
		sim.trail.enter(false)
		w.player.rotation.y=-.64
		w.camera.rotation.x=-.65
		await frames(8)
		press(KEY_W);press(KEY_SHIFT)
		await frames(5)
		check(not sim.trail.slide and sim.core.tilt!=0 and s.risk>27.,"warning before slide")
		await frames(80)
		check(not sim.trail.slide and s.injury==0,"time to correct on the gully")
		for i in 12:
			await physics_frame
			if sim.trail.slide:break
		press(KEY_W,false);press(KEY_SHIFT,false)
		check(sim.trail.slide,"auto slide")
		if brake:press(KEY_S)
		for i in 680:
			await physics_frame
			if i==85 and not brake:await snap("sliding")
			if not sim.trail.slide:break
		press(KEY_S,false)
		print("LAND brake=",brake," at=",w.player.position," peak=",sim.trail.peak," injury=",s.wounds)
		check((s.injury==0 if brake else s.injury==3 and s.down and s.hp>0.),"outcome")
		await frames(12)
	await tap(KEY_I)
	await snap("broken")
	await tap(KEY_I)
	await jump(3)
	await tap(KEY_M)
	await snap("chart3")
	await tap(KEY_M)
	check(s.injury==3,"persistent")
	s.dizzy=61.;sim.repaint()
	await frames(4)
	await snap("dizzy")
	await tap(KEY_I)
	await snap("trauma")
	f.select("rescue")
	check(sim.phase=="play" and sim.trail.rescue_pending,"pending rescue")
	f.select("rescue")
	check(sim.phase=="play" and sim.rescue.stage=="search" and not paused,"rescue waiting")
	sim.rescue.eta=18.
	await frames(142)
	check(sim.rescue.stage=="approach" and is_instance_valid(sim.rescue.team),"rescue approach")
	for i in 1650:
		if sim.phase=="result":break
		await physics_frame
	check(sim.phase=="result" and sim.core.outcome=="rescued","rescue")
	await snap("rescue")
	print("FINISH errors=",errors)
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	quit(errors)
