extends SceneTree

var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	print("CHECK rescue ",title," ",ok)
	if not ok:failures+=1

func frames(count:int)->void:
	for i in count:await physics_frame

func key(code:Key,down:=true)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code:Key)->void:
	key(code)
	key(code,false)

func run()->void:
	var sim:Variant=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var screen:Variant=sim.ui.screen
	for op in ["season/2","full","prep","check"]:screen.select(op)
	key(KEY_R)
	screen.select("start")
	key(KEY_R,false)
	await frames(245)
	var s:Dictionary=sim.core.state
	var r:Variant=sim.rescue
	check(s.down and r.prone>.99 and sim.scene.camera.position.y<.48,"drill")
	tap(KEY_SPACE)
	check(r.effort>0. and s.down,"failed stand")
	await frames(65)
	var origin:Vector3=sim.scene.player.position
	key(KEY_SHIFT)
	key(KEY_W)
	await frames(90)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	var distance:=origin.distance_to(sim.scene.player.position)
	check(distance>.29 and distance<.93 and r.cycle>1.,"crawl")
	tap(KEY_R)
	check(r.stage=="" and r.cooldown>0.,"short call")
	s.battery=0.
	tap(KEY_M)
	check(paused and sim.view().paper_map and not sim.view().nav_ok,"paper when phone dies")
	tap(KEY_M)
	key(KEY_R)
	await frames(91)
	key(KEY_R,false)
	check(r.stage=="search" and not r.radio and r.eta>90.,"voice fallback")
	var eta:float=r.eta
	tap(KEY_I)
	await frames(60)
	check(paused and r.eta==eta,"paused profile")
	tap(KEY_I)
	tap(KEY_X)
	await frames(60)
	check(r.accelerated and r.eta<eta-6.,"accelerated clock")
	key(KEY_W)
	await frames(5)
	key(KEY_W,false)
	check(not r.accelerated,"move cancels wait")
	r.eta=40.
	await frames(135)
	var before:float=r.eta
	tap(KEY_R)
	check(r.responded and r.eta<=before-10.,"reply locates caller")
	r.eta=16.
	await frames(30)
	check(is_instance_valid(r.team) and r.stage=="approach","responding")
	var near:=false
	for i in 1200:
		if r.stage=="contact":
			near=sim.scene.player.position.distance_to(r.team.position)<2.5
			break
		await physics_frame
	check(near and sim.phase=="play","kneeling at player")
	await frames(360)
	check(sim.phase=="result" and sim.core.outcome=="rescued","handover")
	print("FINISH errors=",failures)
	# Allow active footstep and rescue streams to retire before closing the audio server.
	if is_instance_valid(r.team):r.team.voice.stop()
	var deadline:=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await process_frame
	quit(failures)
