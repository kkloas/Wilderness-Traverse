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

const Cross=preload("res://Crossing.gd")

func tap(code:Key)->void:
	press(code)
	press(code,false)

func film()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	cam=sim.scene.camera
	var ui:Variant=sim.ui.screen
	for op in ["full","prep","check","start"]:ui.select(op)
	await frames(6)
	var w:Variant=sim.scene
	w.player.position=w.at(Vector2(271.53,-92.48),.04)
	w.player.rotation.y=.22
	sim.trail.guide_t=0.;sim.msg_t=0.;sim.repaint()
	cam.rotation.x=-.31
	await frames(50,-.31)
	w.player.rotation.y=-.38
	press(KEY_W)
	for i in 120:
		await RenderingServer.frame_post_draw
		if sim.chapter_id==2:break
	if sim.chapter_id!=2:quit(3);return
	w=sim.scene;cam=w.camera
	await frames(49,-.09)
	press(KEY_W,false)
	tap(KEY_M)
	await frames(63,-.09)
	ui.select("contours")
	await frames(40,-.09)
	tap(KEY_M)
	w.player.position=w.at(Vector2(372,-275),.06)
	w.player.velocity=Vector3.ZERO
	w.player.rotation.y=-.64
	cam.rotation.x=-.61
	sim.trail.enter(false)
	sim.msg_t=0.
	await frames(10,-.61)
	press(KEY_SHIFT);press(KEY_W)
	await frames(3,-.67)
	press(KEY_W,false);press(KEY_SHIFT,false)
	await frames(65,-.88)
	await frames(38,-.67)
	for i in 250:
		if not sim.trail.slide:break
		await frames(1,-.67)
	print("STOP ",w.player.position," speed=",sim.trail.peak," slide=",sim.trail.slide," wounds=",sim.core.state.wounds)
	tap(KEY_I)
	await frames(79,-.67)
	ui.select("vital/7")
	await frames(40,-.67)
	ui.select("rescue")
	await frames(40,-.67)
	ui.select("rescue")
	await frames(51,-.67)
	print("FILM COMPLETE ",sim.core.state.wounds," outcome=",sim.core.outcome)
	quit()
