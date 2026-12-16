extends SceneTree
var sim:Variant
func _initialize()->void:
	call_deferred("review")

func snap(label:String)->void:
	for i in 3:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_png(ProjectSettings.globalize_path("res://shots/"+label+".png"))==OK)
	print("CAPTURE ",label)

func review()->void:
	sim=root.get_node("Scenario")
	for i in 120:
		await process_frame
		if sim.phase=="title":break
	var board:Variant=sim.ui.screen
	board.select("full")
	board.select("prep")
	print("BASE ",sim.core.weight()," ",sim.core.speed("walk")," ",sim.core.speed("fast"))
	assert(not sim.core.inventory.has("poles"))
	board.select("pick/poles")
	sim.command("buy",{"id":"poles"})
	assert(sim.core.inventory.has("poles") and sim.core.pole_count==0)
	board.select("check")
	board.select("start")
	for i in 35:await process_frame
	var world:Variant=sim.scene
	var cam:Camera3D=world.camera
	cam.rotation.x=-1.44
	for i in 20:await process_frame
	await snap("01-boots")
	sim.ui.set_overlay("bag")
	board.select("pick/poles")
	await snap("02-switch")
	board.select("poles")
	assert(sim.core.pole_count==1 and not paused)
	for i in 25:await process_frame
	await snap("03-single")
	sim.command("poles",{})
	for i in 25:await process_frame
	await snap("04-double")
	sim.ui.set_overlay("pause")
	await snap("05-player")
	sim.ui.set_overlay("pause")
	paused=true
	for n in [2,0,1]:
		if n!=2:sim.command("poles",{})
		for fast in [false,true]:
			sim.last_move_mode="fast" if fast else "walk"
			var speed:float=sim.core.speed(sim.last_move_mode)
			print("SPEED ",n," ",fast," ",speed)
			for i in 42:sim._stride(1./60.,speed/60.,true)
			for pitch:float in [-1.44,-.23]:
				cam.rotation.x=pitch
				sim.trail_cycle=-.001
				sim._stride(1./60.,.001,true)
				await snap("step-%s-%s-%s"%[n,int(fast),int(pitch<-.5)])
	cam.rotation.x=-1.44
	sim.command("poles",{})
	sim.command("poles",{})
	for i in 48:sim._stride(1./60.,.026,true)
	for i in 12:
		sim.trail_cycle=TAU*i/12.
		sim._stride(1./60.,.026,true)
		await snap("cycle-%02d"%i)
	quit()
