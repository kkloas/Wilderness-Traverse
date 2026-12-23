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

func check_winter_woods()->void:
	var sky:Variant=sim.scene.highland
	check(sky.cover_mat.get_shader_parameter("season_tint")==1.,"winter grass after selection")
	var shoots:=false
	for mat:ShaderMaterial in sky.woodland_materials:
		if mat.get_shader_parameter("shrub")==true:shoots=true
		check(mat.get_shader_parameter("season_tint")==1.,"winter woodland "+mat.shader.resource_path)
	check(shoots,"winter shrub tips registered")

func test()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var ui:Variant=sim.ui.screen
	for op in ["season/2","full","prep","preset/heavy","check","start"]:ui.select(op)
	await frames(18)
	check(sim.trail.guide_t==0. and sim.core.season==2,"winter")
	check_winter_woods()
	sim.core.state.elapsed=204.
	await frames(42)
	await snap("winter")
	var w:Variant=sim.scene
	w.player.position=w.at(w.CAMP_E,.04)
	await frames(18)
	await tap(KEY_T)
	await frames(36)
	check(sim.tent_until>0. and is_instance_valid(sim.camp_mesh) and sim.trail.lying.get_child_count()>0,"rest with tent")
	if vis and "--weather-view" in OS.get_cmdline_user_args():
		w.camera.rotation.x=-.38
		var diff:Vector3=sim.camp_mesh.position-w.player.position
		w.player.rotation.y=atan2(-diff.x,-diff.z)
		w.camera.rotation.x=-.17
		await frames(4)
		await snap("tent")
		sim.ui.set_overlay("profile")
		await snap("winter-profile")
		w.wind.stop()
		await create_timer(.25,true,false,true).timeout
		quit(errors)
		return
	await jump(2)
	check_winter_woods()
	w=sim.scene
	w.player.position=w.at(Cross.SPUR[0],.04)
	await frames(18)
	# Probe real gaps in the talus. These test inputs are never visible to the player.
	var steps:=[Vector2(0,0),Vector2(0,5),Vector2(-1.,10),Vector2(.7,14),Vector2(-.45,17),Vector2(-.4,21.5),Vector2(-2.2,25),Vector2(-2.,28),Vector2(-.3,31),Vector2(-.5,35),Vector2(-.8,39.4)]
	press(KEY_CTRL)
	press(KEY_W)
	var slips:=0
	for i in steps.size():
		var target:=Cross.gully_point(steps[i].x,steps[i].y)
		var distance:=INF
		for j in 1800:
			var dir:Vector2=target-w.p2(w.player.position)
			distance=dir.length()
			if distance<.48:break
			w.player.rotation.y=atan2(-dir.x,-dir.y)
			if sim.trail.slide:
				slips+=1
				press(KEY_W,false)
				press(KEY_S)
				for j2 in 240:
					await physics_frame
					if not sim.trail.slide:break
				press(KEY_S,false)
				press(KEY_CTRL)
				press(KEY_W)
			elif sim.core.state.risk>37.:
				press(KEY_W,false)
				await frames(64)
				press(KEY_W)
			if sim.phase!="play" or sim.core.state.down:break
			await physics_frame
		print("BRANCH ",i," gap=",distance," at=",w.player.position)
		check(distance<.48,"walk")
		if distance>=.48:
			print("BLOCKER ",w.player.velocity," mode ",sim.last_move_mode," hp ",sim.core.state.hp," seconds ",sim.core.state.elapsed," floor ",w.player.get_floor_normal())
			for k in w.player.get_slide_collision_count():
				var col:KinematicCollision3D=w.player.get_slide_collision(k)
				print("OBSTACLE ",col.get_collider().name," at ",col.get_collider().position," normal ",col.get_normal())
			break
	press(KEY_W,false)
	press(KEY_CTRL,false)
	print("RUNOUT slips=",slips," hp=",sim.core.state.hp," injury=",sim.core.state.injury)
	check(sim.core.state.injury==0 and not sim.core.state.down and sim.phase=="play","cautious runout")
	check(sim.here().get("role","")=="evac","evac point")
	await tap(KEY_E)
	check(sim.phase=="play","confirm")
	await tap(KEY_E)
	check(sim.phase=="result" and sim.core.outcome=="evacuated","evacuated")
	print("FINISH errors=",errors)
	sim.scene.set_physics_process(false)
	sim.scene.set_process(false)
	sim.scene.wind.stop()
	var shutdown_ms:=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<shutdown_ms:await process_frame
	quit(errors)
