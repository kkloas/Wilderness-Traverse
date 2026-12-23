extends SceneTree

var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	print("CHECK rescue ",title," ",ok)
	if not ok:failures+=1

func frames(count:int)->void:
	for i in count:await physics_frame

func key(code:Key,down:=true)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code:Key)->void:
	key(code)
	key(code,false)

func jump(sim:Variant,chapter:int)->void:
	root.get_node("Campaign").call_deferred("_open",chapter,{})
	while sim.chapter_id!=chapter:await process_frame
	await frames(6)

# Pass -- --rescue-routes to compare the actual evacuation routes in all five chapters.
func check_access(sim:Variant)->void:
	await frames(6)
	var s:Dictionary=sim.core.state
	var r:Variant=sim.rescue
	var weather:={"wind":2.,"rain":0.,"visibility":180.}
	sim.data_env.offset=0.
	sim.progress=0.
	s.night=false
	s.altitude=1550.
	var entrance:float=r.estimate(weather,true)
	check(entrance>=240. and entrance<=360. and r.estimate(weather,false)>=480. and r.estimate(weather,false)<=720.,"entrance and signal")
	sim.progress=650.
	var forest:float=r.estimate(weather,true)
	check(forest>entrance+240.,"route position")
	await jump(sim,2)
	sim.progress=740.
	var treeline:float=r.approach_time()
	sim.scene.player.position=sim.scene.at(sim.scene.Cross.EXIT)
	sim.data_env.offset=46.
	check(r.approach_time()<treeline-120.,"gully exit uses its own approach")
	await jump(sim,3)
	sim.data_env.offset=0.
	sim.progress=0.
	s.altitude=3550.
	var ridge:float=r.estimate(weather,true)
	check(ridge>=900. and ridge<=1200.,"remote ridge")
	s.altitude=1700.
	check(r.estimate(weather,true)<ridge-200.,"altitude")
	s.altitude=3550.
	sim.progress=687.
	check(r.estimate(weather,true)<ridge-180.,"evacuation junction shortens approach")
	sim.progress=0.
	sim.data_env.offset=30.
	check(r.estimate(weather,true)>ridge,"off trail")
	s.night=true
	check(r.estimate({"wind":18.,"rain":1.,"visibility":10.},false)==2700.,"night storm capped")
	s.night=false
	for chapter in [4,5]:
		await jump(sim,chapter)
		var routes:Variant=sim.scene.routes
		sim.data_env.offset=0.
		routes.locate(routes.nodes.start if chapter==4 else routes.nodes.peak)
		var deep:float=r.estimate(weather,true)
		print("ROUTE chapter=",chapter," distance=",routes.remaining(true)," eta=",deep)
		check(deep>=900. and deep<=1200.,"remote pass "+str(chapter))
		routes.locate(routes.nodes.station)
		check(r.estimate(weather,true)<deep-200.,"station shortcut "+str(chapter))
	sim.core.inventory["whistle"]=1
	sim.radio.lock_pos=sim.scene.player.position
	sim.radio.calibrated_until=s.elapsed+60.
	s.battery=40.
	var normal:float=r.estimate(sim.weather_read(),true)
	r.request()
	check(r.radio and is_equal_approx(r.eta,maxf(240.,normal*.72*(.85 if r.found_hub else 1.))),"whistle still shortens the search")

func run()->void:
	var sim:Variant=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var screen:Variant=sim.ui.screen
	var routes:="--rescue-routes" in OS.get_cmdline_user_args()
	for op in ["season/0" if routes else "season/2","five","prep","check"]:screen.select(op)
	if routes:
		screen.select("start")
		await check_access(sim)
		print("FINISH rescue routes errors=",failures)
		await shutdown(sim)
		return
	key(KEY_R)
	screen.select("start")
	key(KEY_R,false)
	await frames(245)
	var s:Dictionary=sim.core.state
	var r:Variant=sim.rescue
	check(s.down and r.prone>.99 and sim.scene.camera.position.y<.48,"drill")
	tap(KEY_SPACE)
	check(r.effort>0. and s.down,"failed stand")
	await frames(65)
	var origin:Vector3=sim.scene.player.position
	key(KEY_SHIFT)
	key(KEY_W)
	await frames(90)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	var distance:=origin.distance_to(sim.scene.player.position)
	check(distance>.29 and distance<.93 and r.cycle>1.,"crawl")
	tap(KEY_R)
	check(r.stage=="" and r.cooldown>0.,"short call")
	s.battery=0.
	tap(KEY_M)
	check(paused and sim.view().paper_map and not sim.view().nav_ok,"paper when phone dies")
	tap(KEY_M)
	key(KEY_R)
	await frames(91)
	key(KEY_R,false)
	check(r.stage=="" and not r.radio and r.eta==0. and r.aid.waiting,"a dead phone cannot dispatch rescuers")
	r.aid.next_roll=1.
	key(KEY_X)
	await frames(30)
	check(r.accelerated and r.stage=="" and r.eta==0.,"waiting for hikers does not start a search")
	r.aid.next_roll=0.
	await frames(12)
	key(KEY_X,false)
	check(not r.accelerated and is_instance_valid(r.aid.actor),"sighting stops acceleration")
	for i in 1250:
		if r.aid.given:break
		await physics_frame
	check(r.aid.given and r.aid.phase=="offer" and r.stage=="","hiker reaches player and provides aid")
	tap(KEY_R)
	check(r.stage=="search" and r.eta>=480. and r.relay_left>0. and s.battery==0.,"hiker must first carry message downhill")
	await frames(850)
	check(not is_instance_valid(r.aid.actor) and r.relay_left>0.,"hiker leaves without evacuating the player")
	r.eta-=r.relay_left-.5
	r.relay_left=.5
	await frames(32)
	check(r.relay_left==0. and r.stage=="search","relay precedes rescue search")
	var eta:float=r.eta
	key(KEY_X)
	tap(KEY_I)
	await frames(60)
	check(paused and not r.accelerated and r.eta==eta,"paused profile cancels wait")
	tap(KEY_I)
	key(KEY_X,false)
	var energy:float=s.energy
	var water:float=s.hydration
	var clock:float=s.elapsed
	key(KEY_X)
	await frames(60)
	check(r.accelerated and r.eta<eta-6.,"accelerated clock")
	check(is_equal_approx(eta-r.eta,s.elapsed-clock) and s.energy<energy and s.hydration<water,"shared clock and supplies")
	key(KEY_X,false)
	check(not r.accelerated,"release stops wait")
	key(KEY_X)
	root.focus_exited.emit()
	check(not r.accelerated,"lost focus stops wait")
	key(KEY_X,false)
	key(KEY_X)
	s.hydration=4.
	await frames(2)
	check(not r.accelerated,"danger stops wait")
	s.hydration=50.
	key(KEY_X,false)
	key(KEY_X)
	tap(KEY_1)
	check(not r.accelerated,"drink stops wait")
	key(KEY_X,false)
	await frames(180)
	check(s.hydration>50. and r.stage=="search","drink during search")
	key(KEY_X)
	check(r.accelerated,"can resume waiting")
	key(KEY_W)
	await frames(5)
	key(KEY_W,false)
	check(not r.accelerated and r.stage=="search" and r.eta<eta,"movement preserves the ongoing search")
	key(KEY_X,false)
	r.eta=40.
	await frames(135)
	var before:float=r.eta
	tap(KEY_R)
	check(r.responded and r.eta<=before-10.,"reply locates caller")
	key(KEY_X)
	await frames(90)
	check(not r.accelerated and r.eta<=18. and r.stage=="search","normal speed before arrival")
	key(KEY_X,false)
	r.eta=16.
	await frames(30)
	check(is_instance_valid(r.team) and r.stage=="approach","responding")
	var near:=false
	for i in 1200:
		if r.stage=="contact":
			near=sim.scene.player.position.distance_to(r.team.position)<2.5
			break
		await physics_frame
	check(near and sim.phase=="play","kneeling at player")
	await frames(360)
	check(sim.phase=="result" and sim.core.outcome=="rescued","handover")
	print("FINISH errors=",failures)
	await shutdown(sim)

func shutdown(sim:Variant)->void:
	# Allow active footstep and rescue streams to retire before closing the audio server.
	sim.scene.set_physics_process(false)
	sim.scene.set_process(false)
	sim.scene.wind.stop()
	if is_instance_valid(sim.rescue.voice):sim.rescue.voice.stop()
	if is_instance_valid(sim.rescue.team):sim.rescue.team.voice.stop()
	var deadline:=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await process_frame
	quit(failures)
