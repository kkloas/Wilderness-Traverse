extends SceneTree
var sim:Variant
func _initialize()->void:
	call_deferred("measure")
func sample(label:String)->void:
	for i in 75:await RenderingServer.frame_post_draw
	var frames:Array[float]=[]
	var start:=Time.get_ticks_usec()
	for i in 240:
		await RenderingServer.frame_post_draw
		var at:=Time.get_ticks_usec()
		frames.append(float(at-start)*.001)
		start=at
	frames.sort()
	print("PROFILE ",label," median_ms=%.3f p95_ms=%.3f draws=%d triangles=%d renderMB=%.1f"%[frames[120],frames[227],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1000000.])
func measure()->void:
	sim=root.get_node("Scenario")
	await root.get_node("Campaign")._open(3,{})
	await sample("prep")
	sim.command("start",{})
	sim.scene.camera.rotation.x=-.8
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	await sample("pole")
	sim.scene.camera.rotation.x=-.07
	await sample("trail")
	sim.scene.wind.stop()
	sim.scene.ring.stop()
	await create_timer(.30).timeout
	quit()
