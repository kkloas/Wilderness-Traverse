extends Node

const PAGE: Array[String]=["","res://ch01/Forest.tscn","res://ch02/Treeline.tscn","res://ch03/Ridge.tscn","res://ch04/Traverse.tscn","res://ch04/Traverse.tscn"]
var chapter:=1
var switching:=false
var qa:=false
var qa_max:=3

func _ready()->void:
	if "--core-test" in OS.get_cmdline_user_args() or "--ui-test" in OS.get_cmdline_user_args() or "--hiker-preview" in OS.get_cmdline_user_args():return
	if Scenario.enabled():chapter=Scenario.first_chapter()
	process_mode=Node.PROCESS_MODE_ALWAYS
	qa="--campaign-smoke" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chapter="): chapter=clampi(a.get_slice("=",1).to_int(),1,5)
		if a.begins_with("--campaign-smoke-until="): qa_max=clampi(a.get_slice("=",1).to_int(),1,3)
	call_deferred("_open",chapter,{})

func _unhandled_key_input(e:InputEvent)->void:
	if Scenario.enabled():return
	if switching or not (e is InputEventKey) or not e.pressed or e.echo: return
	if e.keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]:
		get_viewport().set_input_as_handled()
		switching=true
		call_deferred("_open",int(e.keycode-KEY_1)+1,{})

func advance(stage:Node,index:int)->void:
	if Scenario.enabled() and Scenario.rescue.stage!="":return
	if switching or index>=(4 if Scenario.five else 3) or stage!=get_tree().current_scene:return
	switching=true
	var p:CharacterBody3D=stage.player
	var snapshot:Dictionary={"position":p.position,"velocity":p.velocity,"yaw":p.rotation.y,"pitch":stage.camera.rotation.x}
	var env:Variant=stage.skyline if index==3 else stage.get("highland")
	if env is Node:
		for k in ["mode","phase","wet","drift","manual"]:
			var v:Variant=env.get(k)
			if v!=null:snapshot[k]=v
	if index==3:
		snapshot["manual"]=stage.manual
		snapshot["depth"]=stage.snowpack.depth
	if snapshot.has("mode"): snapshot["weather"]=int(snapshot["mode"])
	if Scenario.enabled() and not Scenario.qaa and DisplayServer.get_name()!="headless":
		var frame:=get_viewport().get_texture().get_image()
		if is_instance_valid(frame) and not frame.is_empty():
			var blend:=TextureRect.new()
			blend.name="TrailTransition"
			blend.mouse_filter=Control.MOUSE_FILTER_IGNORE
			blend.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			blend.texture=ImageTexture.create_from_image(frame)
			Scenario.ui.add_child(blend)
			blend.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	call_deferred("_open",index+1,snapshot)

func ground(stage:Node,p:Vector3)->float:
	if stage.has_method("ground_y"):return float(stage.call("ground_y",Vector2(p.x,p.z)))
	return p.y

func _open(index:int,state:Dictionary)->void:
	chapter=index
	var err:=get_tree().change_scene_to_file(PAGE[index])
	if err!=OK:
		push_error("Campaign chapter load error "+str(err)+" at "+PAGE[index])
		switching=false
		if qa:get_tree().quit(2)
		return
	await get_tree().scene_changed
	var stage:Node=get_tree().current_scene
	if stage==null:
		push_error("Campaign missing chapter scene")
		if qa:get_tree().quit(3)
		switching=false
		return
	if index==2 and stage.has_signal("chapter_finished") and "--campaign-walk" not in OS.get_cmdline_user_args():
		stage.connect("chapter_finished",advance.bind(stage,2),CONNECT_ONE_SHOT)
	if not state.is_empty():
		var p:CharacterBody3D=stage.player
		var at:Vector3=state["position"]
		var floor_y:=ground(stage,at)
		var gap:=absf(floor_y-at.y)
		# Audit queue uses identical coords; only clamp if path shoulder differs substantially.
		if gap>.40:at.y=floor_y+.10
		var adjusted:Dictionary=state.duplicate()
		adjusted["position"]=at
		if index==2:
			var w:Dictionary={}
			for k in ["mode","phase","wet","drift","manual"]:
				if state.has(k):w[k]=state[k]
			adjusted["weather"]=w
		if stage.has_method("accept_handoff"):stage.call("accept_handoff",adjusted)
		else:
			p.position=at
			p.velocity=state["velocity"]
			p.rotation.y=state["yaw"]
			stage.camera.rotation.x=state["pitch"]
		print("CAMPAIGN TRANSFER chapter=",index," x=",at.x," z=",at.z," floor_gap=",gap," yaw=",p.rotation.y)
		if qa and (gap>.40 or p.position.distance_to(state["position"])>.01 or absf(p.rotation.y-float(state["yaw"]))>.001):
			push_error("Campaign seam mismatch at chapter "+str(index))
			get_tree().quit(4)
			return
	switching=false
	print("CAMPAIGN READY chapter=",index)
	if Scenario.enabled():
		Scenario.bind_world(stage)
		if state.has("depth"):
			stage.snowpack.depth=state.depth
			stage.snowpack._sync()
		if is_instance_valid(Scenario.ui):
			var blend:Node=Scenario.ui.get_node_or_null("TrailTransition")
			if blend:
				await get_tree().process_frame
				var dissolve:=blend.create_tween()
				dissolve.tween_property(blend,"modulate:a",0.,.45).set_trans(Tween.TRANS_SINE)
				dissolve.tween_callback(blend.queue_free)
	if qa and index<qa_max:
		var seam:Vector2=Vector2(273.,-94.) if index==1 else Vector2(490.,-510.)
		var test_pos:=Vector3(seam.x,0.,seam.y)
		test_pos.y=ground(stage,test_pos)+.10
		stage.player.position=test_pos
		stage.player.rotation.y=.423
		stage.camera.rotation.x=-.08
		stage.player.velocity=Vector3(1.,-.4,-2.)
		advance(stage,index)
	elif qa:
		stage.set_physics_process(false)
		stage.set_process(false)
		for node in stage.get_children():
			if node is AudioStreamPlayer3D or node is AudioStreamPlayer:node.stop()
		await get_tree().create_timer(0.28).timeout
		get_tree().quit(0)
