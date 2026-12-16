extends SceneTree
var sim:Variant
func _initialize()->void:
	call_deferred("film")
func frames(n:int)->void:
	for i in n:await RenderingServer.frame_post_draw
func film()->void:
	sim=root.get_node("Scenario")
	await root.get_node("Campaign")._open(3,{})
	var ui:Variant=sim.ui
	var avatar:Node3D=ui.hiker
	await frames(8)
	for i in 48:
		avatar.rotation.y=-.49+.9*smoothstep(0.,1.,i/48.)
		await frames(1)
	ui.screen.select("zoom")
	for i in 45:
		avatar.rotation.y=.41-.84*smoothstep(0.,1.,i/45.)
		await frames(1)
	ui.screen.select("zoom")
	ui.screen.select("gait")
	for i in 92:
		avatar.rotation.y=-.43-2.57*smoothstep(0.,1.,i/92.)
		await frames(1)
	sim.command("character",{"id":"heavy"})
	for i in 55:
		avatar.rotation.y=-3.-.88*smoothstep(0.,1.,i/55.)
		await frames(1)
	sim.command("character",{"id":"balanced"})
	sim.command("start",{})
	var stage:Variant=sim.scene
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var q:Vector2=stage.main(709)
	stage.player.position=stage.at(q,.08)
	stage.camera.look_at(stage.at(stage.main(755),1.6))
	stage.player.rotation.y=stage.camera.global_rotation.y
	stage.camera.rotation=Vector3(-.05,0,0)
	sim.progress=709.
	sim.core.state.distance=709.
	sim.core.state.elapsed=540.
	sim.read_weather(709.,0.)
	sim.repaint()
	for i in 78:
		stage.camera.rotation.x=-.05-.76*smoothstep(0.,.35,i/78.)+.62*smoothstep(.72,1.,i/78.)
		await frames(1)
	for item in ["water","bar","first_aid"]:
		if item=="first_aid":sim.core.state.hp=87.
		sim.use_item(item)
		sim.repaint()
		await frames(ceili(30.*sim.hands.length_seconds())+15)
	await frames(8)
	sim.scene.wind.stop()
	sim.scene.ring.stop()
	await create_timer(.30).timeout
	quit()
