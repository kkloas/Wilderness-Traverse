extends SceneTree

var sim:Variant
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1

func frames(n:int)->void:
	for i in n:await physics_frame

func key(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code:Key)->void:
	key(code,true)
	key(code,false)
	await frames(4)

func click(action:String)->void:
	var screen:Variant=sim.ui.screen
	await process_frame
	await process_frame
	for hit in screen.hits:
		if hit[1]!=action:continue
		var pos:Vector2=screen.get_global_transform_with_canvas()*hit[0].get_center()
		for pressed in [true,false]:
			var e:=InputEventMouseButton.new()
			e.position=pos
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=pressed
			Input.parse_input_event(e)
			Input.flush_buffered_events()
		return
	check(false,"visible action "+action)

func camera_click()->void:
	await tap(KEY_TAB)
	check(paused and sim.overlay=="bag","open bag")
	await click("pick/pocket_camera")
	await click("use")
	await frames(6)
	print("CAMERA paused=",paused," overlay=",sim.overlay," hint=",sim.message," queued=",sim.queued_item)
	check(not paused and sim.overlay=="" and sim.ui.overlay=="" and not sim.busy(),"camera returns control")
	if paused:await tap(KEY_ESCAPE)

func photos()->void:
	var s:Dictionary=sim.core.state
	await camera_click()
	check(is_instance_valid(sim.ui.screen.images.get("bike")),"bike thumbnail on direct tour")
	check(s.photos.is_empty() and sim.bike.mode=="ride","no photo while riding")
	await tap(KEY_B)
	await camera_click()
	check(s.photos.is_empty(),"no photo off site")
	sim.scene.player.position=sim.scene.at(Vector2(79,2),.06)
	sim.scene.player.velocity=Vector3.ZERO
	await frames(8)
	check(sim._photo_spot()[0]=="window","at window")
	await camera_click()
	await frames(160)
	check(s.photos.has("window") and sim.queued_item=="" and not sim.busy(),"photo recorded")
	var count:int=sim.core.log_events.filter(func(e):return e.id=="photo:window").size()
	await camera_click()
	check(count==1 and sim.core.log_events.filter(func(e):return e.id=="photo:window").size()==1,"reject duplicate")
	await tap(KEY_TAB)
	await tap(KEY_ESCAPE)
	check(not paused,"bag and escape still usable")

func menu_return()->void:
	await tap(KEY_ESCAPE)
	await process_frame
	var button:Button
	for child in sim.ui.panel.get_children():
		if child is Button:
			if child.text.begins_with("脱困"):button=child
			check(child.get_global_rect().end.y<=root.size.y,"pause layout "+child.text)
	if not is_instance_valid(button):
		check(false,"unstuck button")
		await tap(KEY_ESCAPE)
		return
	button.pressed.emit()
	await frames(12)
	check(not paused and sim.overlay=="","resume after menu")

func tour_return(ch:int)->void:
	var p:CharacterBody3D=sim.scene.player
	var safe:=p.position
	var s:Dictionary=sim.core.state
	var metres:float=s.distance+sim.pending_m
	p.position+=Vector3(8.,-4.,0.)
	p.velocity=Vector3.DOWN*3.
	if ch==1:
		await menu_return()
	else:
		sim.unstuck.requested=true
		await frames(12)
	print("RETURN ",ch," ",safe," -> ",p.position," ",sim.message)
	check(sim.chapter_id==ch and p.position.distance_to(safe)<2. and p.is_on_floor(),"safe return "+str(ch))
	check(sim.bike.mode=="ride" and sim.bike.speed<.1 and s.hp==100. and s.wounds.is_empty(),"no injury or momentum")
	check(absf(s.distance+sim.pending_m-metres)<.3,"no distance credit")

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(24)

func survival()->void:
	sim.command("restart",{})
	while sim.phase!="title":await process_frame
	for action in ["five","prep","preset/shanxi","check","start"]:sim.ui.screen.select(action)
	await frames(24)
	var s:Dictionary=sim.core.state
	var p:CharacterBody3D=sim.scene.player
	var start:=p.position
	await menu_return()
	check(not sim.core.touring and s.wounds.is_empty() and p.position.distance_to(start)<.2,"open ground no penalty")
	sim.core.wound("arm_l",2)
	var first:int=sim.scene.support.get_child_count()
	for i in 4:
		var rotation:=Basis(Vector3.UP,PI*.5*i)
		sim.scene.hit_box(start+rotation*Vector3(.5,1.,0.),Vector3(.35,2.5,1.2),rotation)
	await frames(6)
	sim.unstuck.requested=true
	await frames(6)
	check(sim.message.begins_with("附近没有安全") and s.wounds.size()==1 and p.position.distance_to(start)<.1,"closed obstacles no teleport or injury")
	for i in range(first,sim.scene.support.get_child_count()):sim.scene.support.get_child(i).queue_free()
	await frames(4)
	sim.scene.hit_box(start+Vector3(.5,1.,0.),Vector3(.35,2.5,.48))
	await frames(5)
	s.down=true
	sim.unstuck.requested=true
	await frames(3)
	check(s.wounds.size()==1 and p.position.distance_to(start)<.2 and s.down,"cannot skip incapacitation")
	s.down=false
	await tap(KEY_BACKSPACE)
	check(s.wounds.size()==1 and p.position.distance_to(start)<.2,"short press cancelled")
	key(KEY_BACKSPACE,true)
	await frames(86)
	key(KEY_BACKSPACE,false)
	print("SQUEEZE ",start," -> ",p.position," ",sim.message," ",s.wounds)
	check(p.position.distance_to(start)>.5 and p.position.distance_to(start)<1.8 and p.position.x<start.x,"local escape")
	check(s.wounds.get("arm_r")==1 and s.wounds.get("arm_l")==2 and s.hp==100.,"single abrasion preserves injuries")
	var released:=p.position
	sim.unstuck.requested=true
	await frames(6)
	check(p.position.distance_to(released)<.1 and s.wounds.size()==2,"no repeat damage")
	p.position=sim.scene.at(Vector2(79,2),.06)
	p.velocity=Vector3.ZERO
	await frames(9)
	s.stress=55.
	await tap(KEY_E)
	check(s.photos.has("window") and s.stress<30. and not sim.busy(),"E photo and stress relief")

func visits_and_snacks()->void:
	sim.core.inventory.erase("pocket_camera")
	sim.scene.player.position=sim.scene.at(Vector2(148.,47.),.04)
	await frames(8)
	check(sim._photo_spot()[0]!="baiqi" and not sim.scene.has_node("BaiqiShrine"),"no shrine on forest bend")
	sim.trail_cues["visit:baiqi"]=true
	await jump(2)
	check(sim.visited("baiqi"),"previous forest visit survives transfer")
	sim.trail_cues.erase("visit:baiqi")
	check(not sim.visited("baiqi"),"no duplicate visit record")
	var ruin:Node3D=sim.scene.get_node("BrokenEnclosure")
	check(sim.scene.p2(ruin.position)==sim.scene.ENCLOSURE,"map uses the stone enclosure")
	sim.scene.player.position=sim.scene.at(sim.scene.ENCLOSURE+Vector2(-2.,2.),.04)
	sim.scene.player.velocity=Vector3.ZERO
	await frames(8)
	await tap(KEY_E)
	check(sim.visited("baiqi") and not sim.core.state.photos.has("baiqi"),"visit ruins without a camera")
	for site in sim.sights:
		sim.scene.player.position=sim.scene.at(site[2],.06)
		check(sim._photo_spot()[0]==site[0],"map and site agree "+str(site[0]))
	var pass_data:Variant=sim.scene.Cross
	for sign_x:float in [-1.,1.]:
		var beyond:Vector2=pass_data.PASS+pass_data.ACROSS_PASS*sign_x*23.+pass_data.UPHILL*8.
		sim.scene.player.position=sim.scene.at(beyond,.04)
		pass_data.guard_pass(sim.scene.player,false,false)
		var actual:Vector2=sim.scene.p2(sim.scene.player.position)
		check(pass_data.pass_edge(pass_data.pass_frame(actual),false)<.001,"blocked outside pass")
	for ch in [3,4]:
		await jump(ch)
		check(sim.visited("baiqi"),"ruin visit survives transfer")
		sim.core.inventory.clear()
		sim.core.inventory["zhacai"]=2
		sim.core.state.energy=42.
		await tap(KEY_TAB)
		await click("pick/zhacai")
		await click("use")
		check(sim.hands.action=="zhacai" and sim.queued_item=="zhacai","bag action "+str(ch))
		var packet:Node3D=sim.hands.field_item
		await tap(KEY_2)
		await frames(145)
		check(sim.core.inventory.get("zhacai")==1 and not sim.busy(),"one serving during repeated input")
		await tap(KEY_2)
		check(is_instance_valid(packet) and sim.hands.field_item==packet and packet.visible,"reuse snack prop")
		await frames(145)
		check(not sim.core.inventory.has("zhacai") and sim.queued_item=="" and not sim.busy(),"last serving and hand cleanup "+str(ch))
		check(sim.core.state.buffs.electrolyte>0. and sim.core.state.energy>52.,"food effects "+str(ch))
		sim.core.inventory["white_rabbit"]=1
		await tap(KEY_2)
		check(sim.hands.field_item.id=="white_rabbit" and not is_instance_valid(packet),"change snack")
		await frames(145)

func run()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	sim.ui.screen.select("tour")
	await frames(24)
	await tour_return(1)
	await photos()
	sim.unstuck.cooldown=0.
	var start:Vector3=sim.unstuck.entry
	sim.unstuck.requested=true
	await frames(12)
	check(sim.bike.nearby(sim) and sim.scene.player.position.distance_to(start)<2. and sim.scene.player.position.distance_to(sim.bike.parked)>.7,"parked bike returns beside walker")
	await tap(KEY_B)
	for ch in [2,3,4]:
		await jump(ch)
		await tour_return(ch)
	var w:Variant=sim.scene
	w.player.position=w.at(w.routes.nodes.upper+Vector2(2.,0.),.1)
	await frames(15)
	check(sim.chapter_id==5 and sim.unstuck.chapter==5,"reset on shared terrain")
	await tour_return(5)
	await survival()
	await visits_and_snacks()
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("SAFETY FINISH failures=",failures)
	quit(1 if failures else 0)
