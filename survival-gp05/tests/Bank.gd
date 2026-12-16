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
	for op in ["full","prep","check","start"]:sim.ui.screen.select(op)
	await frames(12)
	for ch in ([1] if "--forest" in OS.get_cmdline_user_args() else ([3] if "--ridge-only" in OS.get_cmdline_user_args() else [2])):
		if sim.chapter_id!=ch:await jump(ch)
		var w:Variant=sim.scene
		var a:Vector2=[Vector2.ZERO,Vector2(34,14),Vector2(407,-225),Vector2(560,-585)][ch]
		w.player.position=w.at(a,.08)
		await frames(4)
		check(w.p2(w.player.position).distance_to(a)<1.,"no teleport")
		print("CHECK offset ch",ch," dist=",sim.data_env.offset," actual=",w.p2(w.player.position).distance_to(a))
		var best:=0.
		var spot:=Vector2.ZERO
		for j in range(0,5000,2):
			var p:Vector2
			if ch<3:
				var v:Vector3=w.PATH[(j/2)%w.PATH.size()]
				p=w.p2(v)+Vector2.from_angle(j*1.274)*(.5+fmod(.427*j,30.))
			else:p=w.main(j%915)+Vector2.from_angle(j*1.274)*(.5+fmod(.427*j,30.))
			if not sim.trail.limits.grow(-22).has_point(p):continue
			var grad:Vector2=sim.trail.downhill(p)
			if grad.length()<.7 or grad.length()>1.04:continue
			var q:=p
			for k in 23:q+=sim.trail.downhill(q).normalized()
			var drop:float=w.ground_y(p)-w.ground_y(q)
			if drop>best:best=drop;spot=p
		print("SLOPE ch",ch," spot=",spot," grade=",sim.trail.downhill(spot)," 23m drop=",best)
		if ch==2:spot=Vector2(372,-275)
		w.player.position=w.at(spot,.065);w.player.velocity=Vector3.ZERO
		sim.trail.enter(false)
		var d:Vector2=sim.trail.downhill(spot)
		w.player.rotation.y=atan2(-d.x,-d.y)
		await frames(8)
		press(KEY_W);press(KEY_SHIFT)
		var seen:=false
		for j in 600:
			await physics_frame
			if sim.trail.slide:seen=true
			if j%90==0:print("TRACE ",j," p=",w.player.position," pitch=",sim.trail.pitch_deg," speed=",sim.trail.speed)
			if seen and not sim.trail.slide or sim.phase!="play":break
		press(KEY_W,false);press(KEY_SHIFT,false)
		print("LAND slide=",seen," pos=",w.player.position," peak=",sim.trail.peak," health=",sim.core.state.hp," wounds=",sim.core.state.wounds," state=",sim.phase)
		check(seen,"automatic slide")
		if ch==2:check(sim.trail.runaway>=11. or sim.trail.peak>=10.5,"uncontrolled tumble")
		if seen:
			check(sim.phase=="dying" and sim.core.state.hp==0.,"death sequence")
			await frames(55)
			press(KEY_SPACE)
			await frames(3)
			check(sim.phase=="result","death skip")
	sim.scene.set_physics_process(false)
	sim.scene.wind.stop()
	sim.scene.feet.stop()
	sim.breath_player.stop()
	sim.pulse_player.stop()
	print("FINISH errors=",errors)
	var shutdown:=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<shutdown:await process_frame
	quit(errors)
