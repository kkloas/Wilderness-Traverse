extends SceneTree
var sim:Variant
var cam:Camera3D
var held:={}

func _initialize()->void:
	call_deferred("film")

func press(code:Key,down:=true)->void:
	if code in [KEY_W,KEY_SHIFT]:held[code]=down
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func frames(n:int,target:=0.)->void:
	var start:=cam.rotation.x
	for i in n:
		for k:Key in held.keys():
			if held[k] and not Input.is_physical_key_pressed(k):press(k)
		cam.rotation.x=lerpf(start,target,smoothstep(0.,minf(24.,n*.67),float(i)))
		await RenderingServer.frame_post_draw

func film()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	cam=sim.scene.camera
	var board:Variant=sim.ui.screen
	board.select("full")
	board.select("prep")
	board.select("group/3")
	board.select("pick/poles")
	await frames(16)
	board.select("buy")
	await frames(26)
	board.select("check")
	board.select("start")
	await frames(28,-.21)
	press(KEY_W)
	await frames(67,-1.44)
	await frames(26,-.19)
	for count in 2:
		press(KEY_G)
		press(KEY_G,false)
		await frames(45,-.32)
		await frames(61,-1.44)
		await frames(32,-.24)
	press(KEY_SHIFT)
	await frames(58,-.21)
	await frames(61,-1.4)
	press(KEY_G)
	press(KEY_G,false)
	await frames(41,-1.33)
	await frames(60,-.22)
	press(KEY_SHIFT,false)
	press(KEY_W,false)
	await frames(18,-.18)
	sim.ui.set_overlay("pause")
	await frames(21,-.18)
	press(KEY_P)
	press(KEY_P,false)
	await frames(34,-.18)
	sim.ui.set_overlay("pause")
	press(KEY_W)
	press(KEY_SHIFT)
	await frames(127,-.115)
	press(KEY_SHIFT,false)
	press(KEY_W,false)
	await frames(27,-.12)
	sim.music.end_trip()
	sim.scene.wind.stop()
	sim.scene.feet.stop()
	await frames(23,-.12)
	print("FILM COMPLETE meters=",sim.progress," footfalls=",sim.steps_played)
	quit()
