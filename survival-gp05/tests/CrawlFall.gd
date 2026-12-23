extends SceneTree

# The ridge fixture uses the real terrain and the normal chapter physics loop.
const RAMP:=Vector2(710,-615)
const FLAT:=Vector2(534,-865)
# Keep the full-route crossing guard from moving the body off the bank.
const BANK:=Vector2(445,-595)
var sim:Variant
var w:Variant
var p:CharacterBody3D
var errors:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,topic:String)->void:
	print("CHECK crawl ",topic," ",ok)
	if not ok:errors+=1

func frames(n:int)->void:
	for i in n:await physics_frame

func key(code:Key,held:=true)->void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=held
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func place(point:Vector2,height:=.08)->void:
	for code in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_X]:key(code,false)
	sim.rescue.reset()
	sim.core.begin(4817,"balanced","clear")
	sim.core.choose_season(0,"clear")
	sim.core.wound("leg_l",4)
	p.position=w.at(point,height)
	p.velocity=Vector3.ZERO
	p.rotation.y=PI*.5
	if sim.chapter_id>=3:w.cur_vel=Vector2.ZERO
	sim.trail.enter(true)
	sim.rescue.prone=1.
	sim.rescue.stage="search"
	sim.rescue.eta=960.
	sim.sim_acc=0.
	sim.sim_displaced_m=0.
	sim.pending_m=0.

func solid(center:Vector3,size:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	var hit:=CollisionShape3D.new()
	hit.shape=shape
	body.add_child(hit)
	w.add_child(body)
	body.position=center
	return body

func controls()->void:
	place(FLAT)
	await frames(18)
	var s:Dictionary=sim.core.state
	var base:float=sim.core.speed("walk")
	check(is_equal_approx(base,.42) and sim.core.speed("walk",{"slope":.4})<base and sim.core.speed("walk",{"downhill":.4})>base,"flat and gentle gradients")
	var grip:float=sim.trail.crawl_grip(0.)
	check(sim.trail.crawl_grip(1.)<grip,"rain")
	sim.data_env.terrain="snow"
	check(sim.trail.crawl_grip(0.)<grip,"snow")
	sim.data_env.terrain="grass"
	sim.core.inventory.water=30
	check(sim.trail.crawl_grip(0.)<grip,"large pack")
	sim.core.inventory.erase("water")
	sim.core.wound("arm_r",1)
	check(sim.trail.crawl_grip(0.)<grip,"arm injury")
	var injured:float=sim.trail.crawl_grip(0.)
	s.stamina=2.
	check(sim.trail.crawl_grip(0.)<injured,"low stamina")
	for way in [KEY_A,KEY_D]:
		place(RAMP)
		await frames(15)
		key(KEY_W)
		await frames(6)
		key(KEY_W,false)
		var before:float=sim.core.state.stamina
		key(way)
		await frames(10)
		check(sim.trail.lateral*(-1. if way==KEY_A else 1.)>.3,"steer "+OS.get_keycode_string(way))
		key(way,false)
		key(KEY_S)
		for i in 90:
			await physics_frame
			if not sim.trail.slide:break
		key(KEY_S,false)
		print("BRAKE ",sim.core.state.stamina," speed=",sim.trail.speed," hp=",sim.core.state.hp)
		check(not sim.trail.slide and sim.core.state.stamina<before and sim.core.state.hp==100.,"bracing arrests an early slide")
	place(RAMP)
	await frames(15)
	sim.core.state.stamina=0.
	key(KEY_W)
	await frames(5)
	key(KEY_W,false)
	key(KEY_S)
	await frames(22)
	key(KEY_S,false)
	check(sim.trail.slide and sim.trail.speed>2.,"no free braking at zero stamina")
	check(sim.core.state.stamina==0.,"sliding is not recovery")

func obstacles()->void:
	place(RAMP)
	var wall:=solid(w.at(RAMP+Vector2(-3.8,0.)),Vector3(.3,10.,7.))
	await frames(16)
	key(KEY_W)
	await frames(8)
	key(KEY_W,false)
	for i in 130:
		await physics_frame
		if sim.core.falls>0:break
	check(sim.core.falls==1 and sim.core.state.hp<100. and sim.core.state.down,"secondary rock impact")
	wall.queue_free()
	place(BANK,.18)
	var spawn:=p.position
	w.Pass.guard_pass(p,true,true,true,BANK)
	check(p.position.is_equal_approx(spawn),"rescue starts clear of the extended crossing guard")
	check(w.Pass.pass_edge(w.Pass.pass_frame(BANK),true)<0. and sim.trail.downhill(BANK).length()>1.,"steep bank is inside the playable ridge")
	sim.rescue.accelerated=true
	await frames(22)
	check(not sim.rescue.accelerated and sim.trail.slide and not sim.rescue.safe_to_wait(),"steep slope interrupts rescue wait even without input")
	place(RAMP)
	sim.core.touring=true
	await frames(18)
	key(KEY_W)
	await frames(45)
	key(KEY_W,false)
	check(not sim.trail.slide and sim.core.state.hp==100.,"touring protection")
	sim.core.touring=false

func cliff(height:float)->void:
	# A true vertical lip over the chapter's ground collider. Crawl across the
	# top and off the edge via movement input, never inject a landing impact.
	var shelf:=solid(w.at(FLAT,height-.2),Vector3(2.,.4,5.))
	place(FLAT+Vector2(-.64,0.),height+.06)
	await frames(18)
	check(p.is_on_floor() and not sim.trail.slide,"supported on ledge")
	key(KEY_W)
	var airborne:=false
	var base:float=p.position.y
	for i in 280:
		await physics_frame
		if not p.is_on_floor():
			airborne=true
			if sim.rescue.safe_to_wait():check(false,"fast forward in midair")
		if sim.phase!="play" or sim.core.falls>0:break
	key(KEY_W,false)
	print("CLIFF drop=",base-p.position.y," hp=",sim.core.state.hp," falls=",sim.core.falls)
	check(airborne and base-p.position.y>height-.5,"left actual support")
	check(sim.core.falls==1 and sim.core.state.hp<100.,"landing damage once")
	if height>=11.:
		check(sim.phase=="dying" and sim.core.state.hp==0.,"fatal drop")
	else:
		check(sim.phase=="play" and sim.core.state.hp>0. and sim.rescue.stage=="search","survivable fall keeps search")
	shelf.queue_free()

func chapters()->void:
	for ch in [1,2,3,4,5]:
		if sim.chapter_id!=ch:
			sim.rescue.reset()
			root.get_node("Campaign").call_deferred("_open",ch,{})
			while sim.chapter_id!=ch:await process_frame
		await frames(24)
		w=sim.scene
		p=w.player
		var surface:=p.position
		place(w.p2(surface))
		p.position=surface+Vector3.UP*3.
		sim.rescue.accelerated=true
		await frames(7)
		check(not p.is_on_floor() and not sim.rescue.accelerated,"chapter %d falling stops wait"%ch)
		await frames(50)
		check(sim.core.falls==1 and sim.core.state.hp<100. and sim.core.state.down,"chapter %d landing"%ch)

func run()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for op in ["season/0","five","prep","check","start"]:sim.ui.screen.select(op)
	await chapters()
	sim.rescue.reset()
	root.get_node("Campaign").call_deferred("_open",3,{})
	while sim.chapter_id!=3 or sim.phase!="play":await process_frame
	await frames(8)
	w=sim.scene
	p=w.player
	place(RAMP)
	await frames(18)
	var origin:=p.position
	print("RAMP origin=",origin," grounded=",p.is_on_floor()," grade=",sim.trail.downhill(RAMP).length())
	key(KEY_W)
	await frames(40)
	key(KEY_W,false)
	print("RAMP displacement=",p.position-origin," speed=",sim.trail.speed," slide=",sim.trail.slide)
	check(sim.trail.slide and sim.trail.speed>1.,"crawling downhill during search starts a slide")
	await controls()
	await obstacles()
	await cliff(5.)
	if sim.phase=="play":await cliff(12.)
	print("CRAWL FINISH errors=",errors)
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	quit(errors)
