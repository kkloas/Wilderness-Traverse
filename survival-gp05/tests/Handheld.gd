extends SceneTree
# Automated touch regression with real input dispatch. Only use with --touch-test.
var sim:Variant
var h:Variant
var bad:=0
var visuals:=false

func _initialize()->void:call_deferred("run")

func verify(ok:bool,msg:String)->void:
	if not ok:
		push_error(msg)
		bad+=1
	else:print("TOUCH PASS ",msg)

func frames(n:=4)->void:
	for i in n:await process_frame

func touch(id:int,p:Vector2,down:=true)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=p
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func drag(id:int,p:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=p
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func locate(op:String)->Vector2:
	if h.panel.hits.has(op):return h.panel.get_global_transform_with_canvas()*h.panel.hits[op].get_center()
	for hit in sim.ui.screen.hits:
		if hit[1]==op:return sim.ui.screen.get_global_transform_with_canvas()*hit[0].get_center()
	verify(false,"missing "+op+" in "+sim.phase+"/"+sim.overlay+" "+str(h.panel.hits.keys()))
	return Vector2.ZERO

func tap(op:String)->void:
	var point:=locate(op)
	touch(5,point)
	await frames(1)
	touch(5,point,false)
	await frames(5)

func capture(tag:String)->void:
	if not visuals:return
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var folder:=OS.get_environment("TOUCH_SHOTS")
	if folder!="":img.save_jpg(folder+"/"+tag+".jpg",.90)

func check_shrub_colors()->void:
	var packed:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	var groups:=0
	for node:MultiMeshInstance3D in sim.scene.highland.find_children("*","MultiMeshInstance3D",true,false):
		var mm:=node.multimesh
		if not mm or not mm.mesh or mm.mesh.get_surface_count()==0:continue
		var mat:=node.material_override if node.material_override else mm.mesh.surface_get_material(0)
		if not mat is ShaderMaterial or mat.get_shader_parameter("shrub")!=true:continue
		groups+=1
		if mm.use_colors!=packed or mm.use_custom_data==packed or mat.get_shader_parameter("instance_color_tint")!=packed:
			verify(false,"shrub tint channel in chapter "+str(sim.chapter_id))
			return
	verify(groups>0,"shrub tint chapter %d (%d groups)"%[sim.chapter_id,groups])

func run()->void:
	sim=root.get_node("Scenario")
	h=sim.get_node_or_null("Handheld")
	if h==null:quit(2);return
	visuals=DisplayServer.get_name()!="headless"
	while sim.phase!="title":await process_frame
	await frames(7)
	await capture("title")
	await tap("options")
	verify(h.settings and h.panel.hits.has("grade"),"title settings")
	await capture("options")
	await tap("sound_tab")
	verify(h.panel.hits.has("toggle_pulse") and not h.panel.hits.has("music"),"title audio")
	await tap("back")
	await tap("tour")
	await frames(20)
	verify(sim.phase=="play" and sim.core.touring and sim.bike.mode=="ride","bike start")
	if sim.phase!="play":quit(1);return
	check_shrub_colors()
	await capture("tour")
	var transform:Transform2D=h.panel.get_global_transform_with_canvas()
	var stick:Vector2=transform*h.panel.base
	var start:Vector3=sim.scene.player.position
	touch(0,stick)
	drag(0,transform*(h.panel.base+Vector2.UP*90.))
	var p:Vector2=transform*Vector2(h.panel.center,409.)
	var pitch:float=sim.scene.camera.rotation.x
	touch(1,p)
	drag(1,p+Vector2(40.,-82.))
	touch(2,locate("speed"))
	await frames(24)
	verify(Input.is_physical_key_pressed(KEY_W) and Input.is_physical_key_pressed(KEY_SHIFT) and sim.scene.camera.rotation.x>pitch,"three fingers")
	verify(start.distance_to(sim.scene.player.position)>.05,"pedaling")
	await tap("pause")
	verify(paused and sim.overlay=="pause" and not Input.is_physical_key_pressed(KEY_W),"pause releases keys")
	await capture("pause")
	await tap("sound_tab")
	verify(h.panel.hits.has_all(["volume","next","ambience","toggle_pulse"]),"audio controls")
	await capture("sound")
	var before_pulse:bool=sim.opt_audio_pulse
	await tap("toggle_pulse")
	verify(before_pulse!=sim.opt_audio_pulse,"toggle pulse")
	await tap("toggle_pulse")
	await tap("display_tab")
	verify(h.panel.hits.has("lookspeed") and not h.panel.hits.has("music"),"display controls")
	await tap("back")
	await tap("map")
	await frames(45)
	verify(sim.overlay=="map","map")
	touch(0,p-Vector2(80,0))
	touch(1,p+Vector2(80,0))
	drag(1,p+Vector2(250,0))
	touch(1,p,false)
	touch(0,p,false)
	await frames()
	verify(h.zoom>1.5,"pinch")
	await capture("zoom")
	await tap("zoom")
	await tap("dismiss")
	await frames(45)
	await tap("brake")
	await frames(22)
	await tap("pause")
	await tap("save")
	verify(h.book.slots.has("bike"),"bike checkpoint")
	await tap("exit")
	while sim.phase!="title":await process_frame
	await frames(5)
	await tap("five")
	await capture("brief")
	await tap("prep")
	await capture("gear")
	await tap("check")
	await tap("start")
	await frames(35)
	verify(sim.phase=="play" and not sim.core.touring and sim.five,"survival start")
	await capture("hike")
	verify(h.panel.hits.has_all(["drink","food","coat","lamp"]),"survival shortcuts")
	sim.core.warn_lean(64.,-1.)
	await frames(6)
	await capture("foot-warning")
	touch(0,stick)
	drag(0,transform*(h.panel.base+Vector2.RIGHT*90.))
	await frames(42)
	touch(0,stick,false)
	await frames(85)
	verify(sim.core.tilt==0 and sim.core.falls==0,"correct on foot with the stick")
	var w:Variant=sim.scene
	var obstacle:Vector2=w.FORK_A+Vector2(5.,-.8)
	w.player.position=w.at(obstacle+Vector2(0,.81),.07)
	w.player.rotation.y=0.
	w.camera.rotation.x=-.56
	await frames(15)
	var floor_y:float=w.player.position.y
	touch(0,stick)
	# Use panel units even on a scaled or headless viewport.
	drag(0,transform*(h.panel.base+Vector2.UP*82.))
	verify(not h.auto_walk,"short stroke stays manual")
	drag(0,transform*(h.panel.base+Vector2.UP*168.))
	verify(h.auto_walk,"long stroke enables cruise")
	touch(1,locate("climb"))
	await frames(12)
	verify(sim.trail.climb.active,"climb touch")
	verify(not h.auto_walk and Input.is_physical_key_pressed(KEY_W),"climb cancels cruise but keeps held stick")
	touch(0,stick,false)
	touch(1,p,false)
	await frames(14)
	verify(not Input.is_physical_key_pressed(KEY_W),"released stick stops after climb")
	await capture("vault")
	await frames(90)
	verify(w.player.is_on_floor() and w.player.position.y>floor_y+.32,"finish on ledge")
	touch(1,locate("climb"))
	await frames(12)
	verify(sim.trail.climb.active and sim.trail.climb.descent,"controlled descent")
	touch(1,p,false)
	await frames(150)
	verify(not sim.core.state.down and w.player.position.z<obstacle.y-.5,"land safely")
	await tap("bag")
	verify(sim.overlay=="bag","inventory")
	await tap("close")
	await tap("more")
	await capture("more")
	await tap("more")
	await tap("pause")
	await tap("save")
	verify(h.book.slots.has_all(["bike","hike"]),"independent save slots")
	await tap("exit")
	while sim.phase!="title":await process_frame
	await frames(6)
	await capture("resume")
	if h.book.slots.has("bike"):
		var before:Dictionary=h.book.slots.bike
		await tap("bike")
		await frames(12)
		verify(sim.phase=="play" and sim.core.touring and sim.bike.mode=="ride" and sim.scene.player.position.distance_to(before.position)<.7,"bike resumed")
	if "--all-mobile" in OS.get_cmdline_user_args():
		# Simulate a v0.6.3 save standing on the now removed forest foundation.
		await tap("pause")
		await tap("exit")
		while sim.phase!="title":await process_frame
		await frames(8)
		var legacy:Dictionary=h.book.slots.bike
		legacy.position=Vector3(151.6,89.16,44.7)
		legacy.player.trail_cues["visit:baiqi"]=true
		legacy.core.state.photos["baiqi"]=true
		await tap("bike")
		await frames(24)
		var body:CharacterBody3D=sim.scene.player
		verify(body.is_on_floor() and body.position.distance_to(legacy.position)<9. and sim.core.falls==0,"legacy shrine save on forest trail")
		verify(sim.visited("baiqi") and sim.core.state.photos.has("baiqi"),"legacy landmark and photo")
		for ch in [2,3,4,5,6]:
			await root.get_node("Campaign")._open(ch,{})
			await frames(34)
			await capture("ch"+str(ch))
			verify(sim.chapter_id==ch and sim.phase=="play","chapter "+str(ch))
			if ch==2:
				check_shrub_colors()
				await tap("map")
				await frames(45)
				await capture("ruins-map")
				await tap("dismiss")
				await frames(45)
			if visuals and RenderingServer.get_current_rendering_method()=="gl_compatibility":
				var ground:ShaderMaterial=sim.scene.highland.ridge_materials[0] if ch==2 else sim.scene.skyline.terrain
				verify(ground.shader==preload("res://mobile/Highland.gdshader"),"mobile mountain shader chapter "+str(ch))
			verify(h.book.save(),"saved chapter "+str(ch))
		await tap("pause")
		await tap("exit")
		while sim.phase!="title":await process_frame
		await frames(8)
		await tap("bike")
		await frames(16)
		verify(sim.chapter_id==6 and sim.phase=="play" and sim.core.touring,"resume descent")
	# Let the resumed scene release its audio buffers before quitting.
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("TOUCH DONE errors=",bad)
	quit(1 if bad else 0)
