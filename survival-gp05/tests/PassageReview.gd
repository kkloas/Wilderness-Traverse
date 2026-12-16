extends SceneTree
var run:Variant
var screen:Variant
var mode:=""
func _initialize()->void:
	call_deferred("review")

func snap(label:String)->void:
	for i in 5:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_png(ProjectSettings.globalize_path("res://shots/"+label+".png"))==OK)
	print("REVIEW ",label)

func review()->void:
	run=root.get_node("Scenario")
	for i in 120:
		await process_frame
		if run.phase=="title":break
	assert(run.phase=="title")
	screen=run.ui.screen
	var args:=OS.get_cmdline_user_args()
	var quick:bool="--quick" in args
	if not quick:
		await snap("01-title")
	screen.select("quick" if quick else "full")
	if not quick:await snap("02-intro")
	screen.select("prep")
	if not quick:await snap("03-shop")
	if "--handoff" in args:run.command("buy",{"id":"poles"})
	if "--kit" in args:
		for id in ["knee_brace","crampons","sunglasses","gaiters","buff_gaiter"]:
			run.command("buy",{"id":id})
		var actor:Variant=run.ui.hiker
		for k in ["LeftFoot","RightFoot","RightToeBase","LeftToeBase","RightLeg","Head"]:
			print(k,actor.skeleton.get_bone_global_rest(actor.joint_ids[k]).origin*.01)
		await snap("09-outfit")
		screen.select("gait")
		for i in 18:await process_frame
		await snap("10-outfit-walk")
		quit()
		return
	screen.select("pick/cola")
	screen.select("buy")
	assert(run.core.inventory.has("cola"))
	screen.select("check")
	if not quick:await snap("04-check")
	screen.select("prep")
	assert(run.core.inventory.has("cola"))
	screen.select("check")
	screen.select("start")
	for i in 40:await process_frame
	assert(run.phase=="play" and run.chapter_id==(3 if quick else 1))
	await snap("quick" if quick else "05-forest")
	if quick:
		run.finish("success")
		await snap("quick-result")
		run.command("restart",{})
		for i in 40:await process_frame
		assert(run.phase=="title")
		print("QUICK RESTART OK")
		quit()
		return
	run.ui.set_overlay("map")
	await snap("06-map")
	run.ui.set_overlay("map")
	if "--handoff" in args:
		run.command("poles",{})
		run.music.toggle()
		run.core.state.hp=83.
		run.core.state.stamina=61.
		run.core.state.hydration=67.
		for i in [1,2]:
			var old:Node=run.scene
			var at:=Vector2(273.12,-94.48) if i==1 else Vector2(490.2,-510.4)
			old.player.position=old.at(at,.12)
			old.player.velocity=Vector3.ZERO
			var start:float=run.core.state.elapsed
			for n in 36:await process_frame
			assert(run.chapter_id==i+1 and run.phase=="play")
			assert(run.core.inventory.has("cola") and run.core.state.stamina<85. and run.core.state.hp==83.)
			assert(run.core.state.hydration<68. and run.core.state.elapsed>=start)
			assert(is_instance_valid(run.hands) and run.hands.poles==1 and run.core.pole_count==1 and run.music.playing)
			await snap("route-"+str(i+1))
		print("LIVE HANDOFF OK")
		quit()
		return
	if "--front-only" in args:
		quit()
		return
	run.ui.set_overlay("bag")
	screen.select("pick/cola")
	screen.select("use")
	assert(not paused and run.hands.action=="cola")
	run.use_item("water")
	assert(run.hands.action=="cola")
	for i in 220:await process_frame
	assert(not run.core.inventory.has("cola") and run.core.inventory.has("water"))
	var h:Variant=run.hands
	paused=true
	for fast in [false,true]:
		h.lift=1.;h.run_pose=1. if fast else 0.;h.moving=1.
		h.update(.1,2.2 if fast else 1.31,0.,"fast" if fast else "walk",1.2)
		await snap("08-run" if fast else "07-walk")
	for id:String in run.core.catalog:
		var d:Dictionary=run.core.catalog[id]
		if d.category=="tool" and id not in ["water_filter","power_bank"]:continue
		run.hint(str(d.name))
		run.repaint()
		h.use_item(id)
		assert(h.action==id)
		h.update(.31*h.length_seconds(),0.,0.)
		if id in ["thermos","redbull","jerky","baiyao_spray","bandage_kit","painkiller","hotpot","warmer","power_bank","hiking_poncho"]:await snap("item-"+id)
		h.update(.25*h.length_seconds(),0.,0.)
		if id in ["cola","instant_noodles","energy_gel","cherry_tomatoes","wool_socks","water_filter","baiyao_spray"]:await snap("use-"+id)
		h.update(5.,0.,0.)
		assert(h.action=="")
	print("PASSAGE REVIEW OK")
	quit()
