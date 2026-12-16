extends SceneTree
func _initialize()->void:
	call_deferred("record")
func frames(count:int)->void:
	for i in count:await RenderingServer.frame_post_draw
func record()->void:
	var game:Variant=root.get_node("Scenario")
	while game.phase!="title":await process_frame
	var screen:Variant=game.ui.screen
	await frames(49)
	screen.select("full")
	await frames(48)
	screen.select("prep")
	await frames(15)
	screen.select("gait")
	for i in 68:
		game.ui.hiker.rotation.y=-.49+1.32*smoothstep(0.,1.,i/67.)
		await frames(1)
	screen.select("gait")
	for pair in [["5","cola"],["4","hotpot"],["6","baiyao_spray"]]:
		screen.select("group/"+pair[0])
		screen.select("pick/"+pair[1])
		await frames(12)
		screen.select("buy")
		await frames(16)
	screen.select("check")
	await frames(43)
	screen.select("start")
	await frames(54)
	for id in ["cola","hotpot","baiyao_spray"]:
		game.ui.set_overlay("bag")
		screen.select("group/"+str({"cola":5,"hotpot":4,"baiyao_spray":6}[id]))
		screen.select("pick/"+id)
		await frames(24)
		screen.select("use")
		await frames(ceili(30.*game.hands.length_seconds())+14)
		assert(not game.core.inventory.has(id))
	await frames(20)
	game.scene.wind.stop()
	game.scene.audio.stop()
	await frames(8)
	print("FILM COMPLETE")
	quit()
