extends SceneTree

var failures:=0
var sim:Variant
var screen:Variant

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	print("CHECK bedding ",title," ",ok)
	if not ok:failures+=1

func frames(n:int)->void:
	for i in n:await physics_frame

func tap(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await frames(3)

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless":return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bedding-shots="):
			await process_frame
			await RenderingServer.frame_post_draw
			var shot:=root.get_texture().get_image()
			shot.resize(1120,630,Image.INTERPOLATE_LANCZOS)
			var path:=str(arg).trim_prefix("--bedding-shots=").path_join(tag+".jpg")
			check(shot.save_jpg(path,.94)==OK,"render "+tag)

func use(id:String)->void:
	await tap(KEY_TAB)
	screen.select("group/2")
	screen.select("pick/"+id)
	await frames(3)
	if id=="sleeping_bag" and not sim.core.state.bedding.has(id):await snap("pack")
	screen.select("use")
	await frames(4)
	check(not paused and sim.overlay=="","bag action "+id)

func temperature(carry:bool,spread:bool)->float:
	var model:Variant=preload("res://survival/Core.gd").new()
	model.begin(4817)
	model.choose_season(2)
	model.state.temperature=36.
	for id:String in model.BEDDING:
		if carry:model.buy(id)
		if spread:model.state.bedding[id]=true
	model.tick(60.,{},{"mode":"idle","resting":true})
	return model.state.temperature

func run()->void:
	var bare:=temperature(false,false)
	check(is_equal_approx(bare,temperature(true,false)),"carrying gives no heat")
	check(temperature(true,true)>bare,"laid gear warms")
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	screen=sim.ui.screen
	for op in ["season/2","full","prep","preset/empty","buy/tent","buy/sleeping_bag","buy/blanket","buy/pad","check","start"]:
		screen.select(op)
	await frames(40)
	var w:Variant=sim.scene
	var s:Dictionary=sim.core.state
	w.camera.rotation.x=-.84
	await tap(KEY_C)
	await frames(34)
	check(sim.trail.sitting>.95 and s.bedding.is_empty() and not is_instance_valid(sim.trail.lying),"sit only")
	await snap("sit")
	await tap(KEY_T)
	check(sim.tent_until==0. and s.bedding.is_empty(),"failed pitch leaves bed packed")
	await use("blanket")
	var foil:MeshInstance3D=sim.trail.lying.get_node("blanket")
	check(foil.material_override.normal_enabled and foil.mesh.get_surface_count()==1,"foil detail")
	var heading:float=w.player.rotation.y
	w.player.rotation.y=heading-.88
	await snap("foil")
	w.player.rotation.y=heading
	await use("blanket")
	await use("sleeping_bag")
	check(s.bedding.size()==1 and sim.trail.lying.has_node("sleeping_bag"),"separate bag")
	await snap("sleeping-bag")
	await use("pad")
	await use("blanket")
	check(s.bedding.size()==3 and sim.trail.lying.get_child_count()==3,"all layers")
	await snap("layers")
	await use("blanket")
	check(s.bedding.size()==2 and sim.core.inventory.has("blanket"),"stow without consumption")
	sim.rest_until=.5
	await frames(36)
	check(s.bedding.is_empty() and not is_instance_valid(sim.trail.lying),"timeout")
	await use("pad")
	check(sim.rest_until>0. and s.bedding.has("pad"),"place from standing")
	sim.command("drop",{"id":"pad"})
	check(s.bedding.is_empty() and not is_instance_valid(sim.trail.lying),"drop clears benefit")
	sim.end_rest()
	w.player.position=w.at(w.CAMP_E,.04)
	await frames(36)
	await tap(KEY_T)
	await frames(32)
	check(sim.tent_until>0. and s.bedding.size()==2 and is_instance_valid(sim.trail.lying),"pitch all remaining")
	if is_instance_valid(sim.camp_mesh) and is_instance_valid(sim.trail.lying):
		check(sim.trail.lying.transform.is_equal_approx(sim.camp_mesh.transform),"inside tent")
		var diff:Vector3=sim.camp_mesh.position-w.player.position
		w.player.rotation.y=atan2(-diff.x,-diff.z)
		w.camera.rotation.x=-.17
		await snap("camp")
		await use("sleeping_bag")
		check(s.bedding.size()==1 and sim.tent_until>0.,"remove one inside tent")
	sim.end_rest()
	check(s.bedding.is_empty() and not is_instance_valid(sim.camp_mesh),"camp packed")
	print("FINISH errors=",failures)
	w.set_physics_process(false)
	w.wind.stop()
	w.feet.stop()
	if is_instance_valid(sim.audio_mix):sim.audio_mix.stop_all()
	var stop:=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<stop:await process_frame
	quit(failures)
