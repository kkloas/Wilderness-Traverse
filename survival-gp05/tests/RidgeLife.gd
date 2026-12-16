extends SceneTree
var sim:Variant
var failures:=0

func _initialize()->void:call_deferred("test")

func frames(n:int)->void:
	for i in n:await physics_frame

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(8)

func survey(herd:Variant,label:String)->void:
	var w:Variant=sim.scene
	var hits:=0
	var grade:=0.
	var path:Curve2D=herd.trail
	for i in range(1,ceili(herd.limit/.4)):
		var p:=path.sample_baked(i*.4)
		var f:=p.direction_to(path.sample_baked(i*.4+.3))
		var side:=Vector2(-f.y,f.x)
		var forward:float=w.ground_y(p+f*.5)-w.ground_y(p-f*.5)
		var across:float=w.ground_y(p+side*.5)-w.ground_y(p-side*.5)
		grade=maxf(grade,Vector2(forward,across).length())
		for d:float in [-.29,0.,.29]:
			var at:=p+side*d
			var q:=PhysicsRayQueryParameters3D.create(w.at(at,1.36),w.at(at,.21))
			q.hit_from_inside=true
			if not w.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				hits+=1
				if hits<=6:print("Hit ",label," ",at)
	print("GRADE ",label," ",grade," hits ",hits)
	check(grade<.58 and hits==0,label+" gentle and clear")

func sample(season:int,seed_val:int)->Variant:
	sim.trail.season=season
	sim.core.seed_value=seed_val
	var node:=preload("res://ch02/landmarks/TakinHerd.gd").new()
	sim.scene.add_child(node)
	node._prepare()
	return node

func test()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	await frames(3)
	for op in ["season/1","full","prep","check","start"]:sim.ui.screen.select(op)
	while sim.phase!="play":await process_frame
	await jump(2)
	var w:Variant=sim.scene
	var herd:Variant=w.get_node("TakinHerd")
	check(herd.animals.size()==2 and herd.state==herd.State.FAR,"autumn pair")
	survey(herd,"autumn")
	var eye:=Vector2(292,-279)
	w.player.position=w.at(eye,.025)
	await frames(75)
	check(herd.state==herd.State.GRAZE,"quiet watching")
	var marks:int=herd.hoofs.visible_instance_count
	await frames(425)
	check(herd.state==herd.State.CROSS and herd.hoofs.visible_instance_count>marks,"cross and leave tracks")
	for i in 36:
		if herd.state==herd.State.GONE:break
		await frames(60)
	check(herd.state==herd.State.GONE and sim.trail_cues.has("takin_gone"),"one passage")
	w.player.position=w.at(Vector2(318,-273),.025)
	var later:Variant=sample(1,4817)
	check(later.animals.is_empty(),"no repeat")
	later.free()
	sim.trail_cues.erase("takin_gone")
	var winter:Variant=sample(2,4817)
	check(winter.animals.is_empty() and winter.hoofs==null,"winter exclusion")
	winter.free()
	var empty:Variant=sample(1,4815)
	check(empty.animals.is_empty() and empty.hoofs==null,"empty seed")
	empty.free()
	var old:Variant=sample(1,4816)
	check(old.animals.is_empty() and old.hoofs.visible_instance_count>0,"tracks only")
	old.free()
	var summer:Variant=sample(0,4817)
	survey(summer,"summer")
	var observer:=Vector2(395,-380)
	w.player.velocity=Vector3(0,0,3.)
	sim.last_move_mode="fast"
	summer._decide(observer)
	check(summer.state==summer.State.ALERT,"runner startles")
	summer.timer=1.
	summer._decide(observer)
	check(summer.state==summer.State.RETREAT,"retreat")
	summer.free()
	sim.last_move_mode="idle"
	w.player.velocity=Vector3.ZERO
	var poles:Variant=sample(1,4817)
	poles._decide(eye)
	for i in 2:
		sim.taps_played+=1
		poles._decide(eye)
	check(poles.state==poles.State.ALERT,"repeated poles")
	poles.free()
	var block:Variant=sample(1,4817)
	var front:Vector2=block.trail.sample_baked(block.distance+4.)
	block._decide(front)
	check(block.blocked and block.state==block.State.ALERT,"blocked warning")
	block.timer=1.5
	block._decide(eye)
	check(not block.blocked and block.state==block.State.RETREAT,"back off")
	block.free()
	var urgent:Variant=sample(1,4817)
	sim.rescue.stage="search"
	urgent._decide(eye)
	check(urgent.state==urgent.State.RETREAT and sim.rescue.stage=="search","yield to rescue")
	sim.rescue.stage=""
	urgent.free()
	sim.trail.season=2
	sim.core.choose_season(2)
	sim.core.state.elapsed=0.
	await jump(3)
	w=sim.scene
	var pack:Variant=w.snowpack
	var p:Vector2=w.lee[82]
	var high:Vector2=w.main(290)
	check(pack.cover(p)<.38 and pack.count==0,"old winter dusting")
	var start:float=pack.depth
	sim.phase="pause"
	sim.step(6.,0.)
	check(pack.depth==start,"simulation pause")
	sim.phase="play"
	sim.core.plan=[[0.,"snow"],[9999.,"overcast"],[19999.,"clear"]]
	sim._survival_tick()
	check(pack.depth>start,"weather advances with survival")
	for i in 240:pack.tick(sim.reading,.5)
	check(pack.cover(p)>.95 and pack.cover(high)<.38,"lee drifts, crest exposed")
	w.player.position=w.at(p,.02)
	sim.movement(.016,Vector3.ZERO,w.closest(p),true)
	check(sim.data_env.terrain=="snow","buried trail surface")
	sim.play_footstep("snow",false)
	check(sim.last_surface=="slush","muffled steps")
	var clear:={"id":"overcast","rain":0.,"wind":4.,"temperature":-3.}
	pack.tick(clear,35.)
	check(pack.cover(p)>.9,"residual snow")
	w.player.velocity=Vector3(1.3,0.,0.)
	for i in 63:pack.stamp(w.player,i%2==0)
	check(pack.active==24 and pack.prints.instance_count==24,"footprint pool")
	pack.tick(sim.reading,41.)
	check(pack.active==0 and pack.prints.visible_instance_count==0,"fresh snow fills prints")
	w.player.position=w.at(high,.02)
	sim.movement(.016,Vector3.ZERO,w.closest(high),true)
	check(sim.data_env.terrain!="snow","scoured surface")
	sim.play_footstep("trail",false)
	check(sim.last_surface=="path","wind-scoured footfall")
	pack.tick({"id":"clear","rain":0.,"temperature":8.,"wind":2.},360.)
	check(pack.depth==0. and pack.cover(p)==0.,"thaw")
	check(w.find_children("*","MeshInstance3D",true,false).any(func(child:Node)->bool:return child.get_script()==preload("res://ch03/env/LostCup.gd")),"camp object")
	print("FINISH RidgeLife failures=",failures)
	quit(1 if failures else 0)
