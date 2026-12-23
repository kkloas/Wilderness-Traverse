extends SceneTree

var sim:Variant
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	print("CHECK ",title," ",ok)
	if not ok:failures+=1

func key(code:Key,down:=true)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.work/climb_"+tag+".png")

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(8)

func survival()->void:
	var c:=preload("res://survival/Core.gd").new()
	c.begin(28)
	for id in ["warmer","power_bank","cheap_power_bank","down"]:c.buy(id)
	var s:=c.state
	s.battery=30.
	for i in 200:c.cold_step(.5,-8.,11.,true,false)
	check(s.phone_frozen and s.battery==0. and s.frozen_battery==30.,"cold protection")
	check(not c.use("power_bank") and not c.use("cheap_power_bank"),"frozen charging blocked")
	check(c.use("warmer") and s.phone_frozen,"pack needs time")
	c.cold_step(14.,-8.,11.,false,false)
	check(s.phone_frozen,"pack still warming")
	c.cold_step(1.,-8.,11.,false,false)
	check(not s.phone_frozen and s.battery==25.5,"warm pack")
	s.buffs.warmer=0.
	s.phone_cold_load=90.
	c.freeze_phone()
	for i in 119:c.cold_step(.5,-5.,2.,false,true)
	check(s.phone_frozen,"shelter delay")
	c.cold_step(.5,-5.,2.,false,true)
	check(not s.phone_frozen and is_equal_approx(s.battery,20.4),"tent thaw")
	s.temperature=34.3
	for i in 24:c.cold_step(.5,2.,0.,false,false)
	check(s.delirium>.95 and c.equipped.values().has("down"),"no forced removal")
	c.equip("down")
	check(s.undressed and s.cold_reminder==5.,"voluntary removal")
	s.temperature=35.3
	c.cold_step(.5,2.,0.,false,false)
	check(not s.resisted_delirium and s.delirium==0.,"no false praise")
	s.temperature=34.1
	for i in 18:c.cold_step(.5,2.,0.,false,false)
	c.equip("down")
	s.temperature=35.4
	c.cold_step(.5,2.,0.,false,false)
	check(s.resisted_delirium,"resisted")

func shelves(point:Vector2)->void:
	var p:CharacterBody3D=sim.scene.player
	p.position=sim.scene.at(point+Vector2(0,1.18),.10)
	p.rotation.y=0.
	sim.scene.camera.rotation.x=-.35
	p.velocity=Vector3.ZERO
	sim.scene.cur_vel=Vector2.ZERO
	await frames(12)
	var base:float=sim.scene.ground_y(point)
	var cl:Variant=sim.trail.climb
	print("SHELVES ",point," ",p.position," -> ",cl.ledge(Vector3.FORWARD,false))
	key(KEY_W)
	key(KEY_SPACE)
	var peak:=0.
	var captured:=false
	for i in 245:
		await physics_frame
		peak=maxf(peak,p.position.y-base)
		if not captured and cl.active and cl.height>.8 and cl.progress>.33:
			captured=true
			await snap("rock"+str(sim.chapter_id))
		if peak>1.5 and not cl.active:break
	key(KEY_W,false)
	key(KEY_SPACE,false)
	await frames(12)
	print("LAND ",p.position," rise=",peak)
	check(p.is_on_floor() and p.position.y>base+1.48 and not cl.active,"two shelves "+str(point))
	if sim.chapter_id==3:await snap("shelf")

func visit_notes()->void:
	var w:Variant=sim.scene
	for note in sim.discoveries.sites:
		if note.kind!="note":continue
		w.player.position=note.node.position+Vector3(0,.12,.57)
		w.player.rotation.y=0.
		w.player.velocity=Vector3.ZERO
		await frames(10)
		if sim.here().get("role","")=="camp":
			sim.interact()
			check(sim.discoveries.card=="","camp has priority")
		sim.interact()
		check(sim.discoveries.card==note.id,"read "+note.id)
		sim.discoveries.close()

func run()->void:
	survival()
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var ui:Variant=sim.ui.screen
	for op in ["season/0","five","prep"]:ui.select(op)
	sim.command("buy",{"id":"wild_track"})
	check(sim.core.inventory.has("wild_track"),"purchase")
	ui.select("check")
	ui.select("start")
	await frames(16)
	var w:Variant=sim.scene
	var p:CharacterBody3D=w.player
	var sites:Variant=sim.discoveries
	check(sites.sites.size()==2,"first notes")
	var log_pos:Vector2=w.FORK_A+Vector2(5.,-.8)
	p.position=w.at(log_pos+Vector2(0,.81),.07)
	p.rotation.y=0.
	w.camera.rotation.x=-.56
	await frames(12)
	var cl:Variant=sim.trail.climb
	var origin:=p.position
	var goal:Vector3=cl.ledge(Vector3.FORWARD,false)
	print("LEDGE ",origin," -> ",goal," grade=",sim.trail.pitch_deg)
	check(goal!=Vector3.INF,"log surface")
	sim.core.state.stamina=1.
	key(KEY_SPACE)
	key(KEY_W)
	await frames(3)
	check(not cl.active,"too exhausted")
	key(KEY_W,false)
	key(KEY_SPACE,false)
	sim.core.state.stamina=100.
	var ceiling:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var beam:=BoxShape3D.new()
	beam.size=Vector3(1.5,.12,1.7)
	shape.shape=beam
	ceiling.add_child(shape)
	w.add_child(ceiling)
	ceiling.position=origin+Vector3(0.,2.04,-.3)
	await frames(3)
	check(cl.ledge(Vector3.FORWARD,false)==Vector3.INF,"head clearance")
	ceiling.queue_free()
	await process_frame
	await frames(2)
	var cost:Vector2=cl.difficulty(1.,false)
	sim.core.persona=sim.core.profiles.heavy
	check(cl.difficulty(1.,false).x<cost.x,"strength")
	sim.core.persona=sim.core.profiles.nimble
	check(cl.difficulty(.5,true).y<=cost.y,"agility")
	sim.core.persona=sim.core.profiles.balanced
	key(KEY_W)
	key(KEY_SPACE)
	await frames(12)
	check(cl.active,"vault")
	key(KEY_W,false)
	key(KEY_SPACE,false)
	await frames(15)
	await snap("hands")
	await frames(90)
	print("TOP ",p.position)
	check(not cl.active and p.is_on_floor() and p.position.y>origin.y+.32,"finish on top")
	key(KEY_SPACE)
	await frames(12)
	check(cl.active and cl.descent,"controlled descent")
	key(KEY_SPACE,false)
	await frames(150)
	check(not cl.active and p.position.z<log_pos.y-.5 and not sim.core.state.down,"down intact")
	p.position=w.at(w.LOOK,.05)
	await frames(12)
	key(KEY_U)
	await frames(125)
	check(sim.radio.locked() and sim.radio.can_call(),"raise to lock")
	sim.core.state.altitude=3400.
	sim.reading.id="fog"
	check(sim.radio.gps_shift()==Vector2.ZERO,"GPS corrected")
	sim.reading.id="clear"
	await snap("search")
	key(KEY_U,false)
	await frames(25)
	sim.ui.set_overlay("map")
	await frames(32)
	await snap("track")
	check(sim.radio.line.size()>2 and not sim.view().paper_map,"digital chart")
	sim.ui.set_overlay("map")
	await frames(28)
	p.position=sites.sites[0].node.position+Vector3(0,.15,.51)
	await frames(12)
	sim.interact()
	check(sites.card=="log","read note")
	await snap("letter")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE,false)
	check(sites.card=="" and not paused,"close note")
	await visit_notes()
	p.position=w.at(sim.radio.line[2],.12)
	sim.data_env.offset=20.
	sim.radio.track()
	check(sim.trail_cues.has("wild_track_trap"),"wrong shortcut")
	sim.core.seed_value=10
	await jump(2)
	check(sites.sites.size()==3,"treeline sites")
	await visit_notes()
	check(sim.scene.has_node("BrokenEnclosure/DryWalls"),"ruined enclosure")
	var white:Dictionary=sites.sites[2]
	check(not white.node.get_node("Capstone").visible,"white cairn starts uncovered")
	sim.scene.player.position=white.node.position+Vector3(0.,.08,.6)
	sim.scene.player.rotation.y=0.
	await frames(7)
	check(sites.use() and not sites.use(),"white cairn")
	check(white.node.get_node("Capstone").visible,"white cairn receives the stone")
	p=sim.scene.player
	var edge:Vector2=sim.scene.LOOK+Vector2(0.,5.6)
	p.position=sim.scene.at(edge+Vector2(0.,1.2),.07)
	p.rotation.y=0.
	await frames(15)
	key(KEY_W)
	key(KEY_SPACE)
	await frames(11)
	check(sim.trail.climb.active and not sim.trail.climb.descent,"wind gap rock")
	key(KEY_W,false)
	key(KEY_SPACE,false)
	await frames(140)
	var herd:Variant=sim.scene.get_node("TakinHerd")
	p=sim.scene.player
	p.position=sim.scene.at(herd.origin+Vector2(0,7.),.06)
	await frames(14)
	if not herd.animals.is_empty():
		sim.core.inventory.biscuit=1
		sim.command("drop",{"id":"biscuit"})
		p.position=sim.scene.at(herd.origin+Vector2(0,15.),.06)
		await frames(34)
		check(herd.state==herd.State.CURIOUS,"curious takin")
		await frames(640)
		check(sim.core.log_events.any(func(e):return e.id=="takin_ate_biscuit"),"biscuit encounter")
	else:check(false,"takin spawn")
	await jump(3)
	check(sim.scene.has_node("GraniteAlcove/SplitGranite"),"granite alcove")
	var marker:StaticBody3D=sim.scene.saddle_cairn
	check(marker.get_shape_owners().size()==2 and marker.has_node("Stack"),"two bound cairns")
	check(sim.scene.ground_y(sim.scene.shift(240,-12.))<marker.position.y-3.,"open view below the pass")
	await shelves(Vector2(439,-788))
	await visit_notes()
	check(sites.sites.size()==5 and is_instance_valid(sites.tent),"ridge sites")
	for site in sites.sites:
		if site.kind=="note":continue
		var at:Vector3=site.node.position
		var info:Vector3=sim.scene.closest(sim.scene.p2(at))
		print("SITE ",site.key," ",at," ",info)
		if site.id=="lee":
			check(info.y>=14. and info.y<=22. and info.z>.5,"tent offset")
			var vantage:Vector3=at+site.node.basis*Vector3(-2.8,0.,-3.3)
			sim.scene.player.position=sim.scene.at(sim.scene.p2(vantage),.07)
			sim.scene.player.rotation.y=atan2(vantage.x-at.x,vantage.z-at.z)
			await frames(10)
			sim.scene.camera.look_at(at+Vector3.UP*.42)
			await snap("tent")
		sim.scene.player.position=at+Vector3(0,.14,.56)
		sim.scene.player.rotation.y=0.
		await frames(13)
		var kg:float=sim.core.weight()
		sim.interact()
		check(sim.trail_cues.has(site.key),"activate "+site.key)
		if site.kind=="cairn":check(site.node.get_node("Capstone").visible,"added "+site.key)
		if site.id=="lee":
			check(sim.core.weight()>kg,"loot")
			sites.close()
		check(not sites.use(),"single use "+site.key)
	sim.core.state.battery=30.
	sim.core.state.phone_cold_load=89.
	sim.navigation=true
	sim.ui.set_overlay("map")
	check(sim.view().paper_map and not sim.navigation and sim.core.state.phone_frozen,"freeze on wake falls back to paper")
	sim.ui.set_overlay("map")
	sim.core.thaw_phone(.85)
	sim.core.state.altitude=3400.
	sim.reading.id="fog"
	check(sim.radio.gps_shift().length()>=3.99,"fog drift")
	await jump(4)
	await shelves(Vector2(1056,-806))
	check(sim.radio.line.is_empty() and sites.sites.is_empty(),"reset at pass")
	await shelves(Vector2(1614,-1042))
	sim.scene.player.position=sim.scene.at(sim.scene.routes.CAIRNS,.1)
	await frames(10)
	check(sim.chapter_id==5 and sim.radio.signal_bars(true)>0,"chapter five")
	print("SCRAMBLE FINISH failures=",failures)
	root.get_node("Campaign").request_exit(1 if failures else 0)
