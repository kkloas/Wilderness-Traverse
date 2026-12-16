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

func test()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var board:Variant=sim.ui.screen
	board.select("full")
	board.select("prep")
	var core:Variant=sim.core
	assert(not core.inventory.has("poles") and not core.cycle_poles())
	assert(core.buy("poles") and not core.capability("stability") and not core.buy("poles"))
	assert(core.sell("poles") and not core.cycle_poles())
	sim.command("buy",{"id":"poles"})
	board.select("check")
	board.select("start")
	await frames(30)
	var p:Variant=sim.music
	assert(not p.active)
	press(KEY_P)
	await frames(2)
	assert(p.active and p.playing and p.stream.get_length()>120.)
	press(KEY_P,false)
	press(KEY_P)
	assert(not p.active and p.stream_paused)
	press(KEY_P,false)
	press(KEY_N)
	press(KEY_N,false)
	assert(p.active and p.index==1 and p.stream.get_length()>100.)
	p.advance(1)
	assert(p.active and p.index==2 and p.stream.get_length()>130.)
	var base:float=p.volume_db
	core.state.risk=67.
	p._process(.5)
	assert(p.volume_db<base-14.)
	core.state.risk=0.
	p._process(5.)
	assert(absf(p.volume_db-base)<.01)
	var base_n:int=p.builtin_count
	assert(base_n==10)
	for k in base_n:
		p.start_at(k)
		assert(p.index==k and p.stream is AudioStreamOggVorbis and p.stream.get_length()>60.)
	var files:=PackedStringArray([ProjectSettings.globalize_path("res://sound/valley_waltz.ogg"),ProjectSettings.globalize_path("res://sound/path0.wav"),ProjectSettings.globalize_path("res://../.work/gp03-local.mp3"),ProjectSettings.globalize_path("res://project.godot")])
	root.files_dropped.emit(files)
	print("LOCAL ",p.titles," ",p.notice)
	assert(p.paths.size()==base_n+3 and p.index==base_n and p.stream is AudioStreamOggVorbis)
	p.advance(1)
	assert(p.stream is AudioStreamWAV)
	p.advance(1)
	assert(p.stream is AudioStreamMP3)
	p.advance(1)
	assert(p.index==0)
	p.toggle()
	var h:Variant=sim.hands
	sim.scene.camera.rotation.x=-1.44
	press(KEY_W)
	var mass:float=core.weight()
	for count in 3:
		if count>0:
			press(KEY_G)
			press(KEY_G,false)
		await frames(30)
		assert(core.pole_count==count and core.weight()==mass)
		assert(h.stick_r.visible==(count>0) and h.stick_l.visible==(count>1))
		var steps:int=sim.steps_played
		var taps:int=sim.taps_played
		await frames(180)
		steps=sim.steps_played-steps
		taps=sim.taps_played-taps
		print("WALK ",count," ",steps," steps ",taps," taps ",sim.scene.player.position)
		assert(steps>=5 and absf(steps*count*.5-taps)<=1.)
		assert(core.capability("stability")==bool(count>0))
	for count in [2,0,1]:
		if count!=2:
			press(KEY_G)
			press(KEY_G,false)
		press(KEY_SHIFT)
		await frames(30)
		var at:Vector3=sim.scene.player.position
		var taps:int=sim.taps_played
		await frames(120)
		var v:=at.distance_to(sim.scene.player.position)/2.
		print("RUN ",count," ",v," m/s, taps ",sim.taps_played-taps)
		assert(core.pole_count==count and sim.last_move_mode=="fast" and taps==sim.taps_played and v>2.45)
		press(KEY_SHIFT,false)
	press(KEY_W,false)
	press(KEY_1)
	press(KEY_1,false)
	await frames(35)
	assert(sim.busy() and not h.stick_r.visible and not h.stick_l.visible)
	await frames(153)
	assert(h.stick_r.visible and not h.stick_l.visible)
	sim.command("drop",{"id":"poles"})
	await frames(30)
	assert(core.pole_count==0 and not h.stick_r.visible and not core.capability("stability"))
	sim.command("restart",{})
	await frames(35)
	assert(sim.phase=="title" and not p.playing and not p.active)
	print("TRAIL CHECK PASS")
	quit()
