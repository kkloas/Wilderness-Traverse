extends Node

const Cross=preload("res://Crossing.gd")
const PAGE: Array[String]=["","res://ch01/Forest.tscn","res://ch02/Treeline.tscn","res://ch03/Ridge.tscn","res://ch04/Traverse.tscn","res://ch04/Traverse.tscn","res://ch06/Descent.tscn"]
var chapter:=1
var switching:=false
var ridge_snow:Dictionary={}
var qa:=false
var qa_max:=3

# A single neighbour is prepared outside the live tree. Building the survey,
# vegetation and collision takes much longer than reading the .tscn alone.
var worker:=Thread.new()
var neighbour:=0
var ready_stage:Node
var next_check:=0.
var generation:=0
var building_generation:=0
var closing:=false
var exit_code:=0
var drain_until:=0

# Load script dependencies with the engine's loader before starting the
# terrain thread. A blocking ResourceLoader.load() from that thread can
# wait on the main thread while the tree is being torn down.
var loading:=""

func preparing()->bool:
	return loading!="" or worker.is_started()

static func _build_neighbour(page:PackedScene,handheld:bool)->Node:
	var stage:=page.instantiate()
	if stage==null:return null
	stage.set_meta("handheld",handheld)
	stage.prepare_terrain()
	return stage

func _collect()->void:
	if loading!="":
		if ResourceLoader.load_threaded_get_status(loading)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		var page:=ResourceLoader.load_threaded_get(loading) as PackedScene
		loading=""
		if not closing and building_generation==generation and page!=null:
			if worker.start(_build_neighbour.bind(page,Scenario.has_node("Handheld")),Thread.PRIORITY_LOW)==OK:return
		_drop_neighbour()
	elif worker.is_started() and not worker.is_alive():
		ready_stage=worker.wait_to_finish()
		if closing or building_generation!=generation or not is_instance_valid(ready_stage):
			_drop_neighbour()

func _drop_neighbour()->void:
	generation+=1
	neighbour=0
	if is_instance_valid(ready_stage):
		ready_stage.free()
		ready_stage=null

# Resource creation in the worker may still need the render thread. Allow
# frames to finish on window close instead of blocking the renderer on join.
func request_exit(code:=0)->void:
	if closing:return
	closing=true
	exit_code=code
	get_tree().paused=true
	if is_instance_valid(Scenario.audio_mix):Scenario.audio_mix.set_process(false)
	if is_instance_valid(Scenario.music):Scenario.music.end_trip()
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in get_tree().root.find_children("*",kind,true,false):player.stop()
	# Keep pumping frames for the mixer even with a paused scene.
	drain_until=Time.get_ticks_msec()+100

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree() and not get_tree().auto_accept_quit:request_exit()

func _exit_tree()->void:
	# SceneTree.quit() can bypass the window notification. The worker may
	# be waiting for synchronous mesh uploads on this very thread.
	if loading!="":
		ResourceLoader.load_threaded_get(loading)
		loading=""
	while worker.is_alive():
		RenderingServer.force_sync()
		OS.delay_msec(1)
	if worker.is_started():ready_stage=worker.wait_to_finish()
	_drop_neighbour()

func prepared(index:int)->bool:
	return neighbour==index and is_instance_valid(ready_stage)

func prepare_nearby()->void:
	var w:Variant=Scenario.scene
	if closing or switching or not is_instance_valid(w) or w!=get_tree().current_scene:return
	var p:Vector2=w.p2(w.player.position)
	var choices:Dictionary={}
	if chapter==1:choices[2]=Cross.SEAM
	if chapter==2:
		choices[1]=Cross.SEAM
		choices[3]=Cross.PASS
	if chapter==3:
		if Scenario.full_route:choices[2]=Cross.PASS
		if Scenario.five:choices[4]=w.M
	if chapter==4:choices[3]=w.M
	if chapter==5:choices[6]=w.routes.nodes.peak
	if chapter==6:choices[5]=w.routes.nodes.peak
	var target:=0
	var radius:=clampf(w.player.velocity.length()*12.,200.,320.)
	var release:=radius+50.
	for index:int in choices:
		var distance:=p.distance_to(choices[index])
		if distance<radius:
			radius=distance
			target=index
	if neighbour!=0 and target!=neighbour:
		if target==0 and choices.has(neighbour) and p.distance_to(choices[neighbour])<release:return
		_drop_neighbour()
	if target==0 or neighbour!=0 or preparing():return
	neighbour=target
	building_generation=generation
	if ResourceLoader.load_threaded_request(PAGE[target],"PackedScene")!=OK:neighbour=0
	else:
		loading=PAGE[target]

func _process(dt:float)->void:
	_collect()
	if closing:
		if not preparing() and Time.get_ticks_msec()>=drain_until:get_tree().quit(exit_code)
		return
	if switching or not Scenario.enabled() or DisplayServer.get_name()=="headless":return
	if Scenario.phase!="play":
		if neighbour!=0 and Scenario.phase in ["title","result","prep"]:_drop_neighbour()
		return
	if get_tree().paused or not is_instance_valid(Scenario.scene) or not Scenario.scene.is_physics_processing():return
	next_check-=dt
	if next_check<=0.:
		next_check=.25
		prepare_nearby()

func _ready()->void:
	if "--core-test" in OS.get_cmdline_user_args() or "--ui-test" in OS.get_cmdline_user_args() or "--hiker-preview" in OS.get_cmdline_user_args():return
	if Scenario.enabled():chapter=Scenario.first_chapter()
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit=false
	qa="--campaign-smoke" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chapter="): chapter=clampi(a.get_slice("=",1).to_int(),1,PAGE.size()-1)
		if a.begins_with("--campaign-smoke-until="): qa_max=clampi(a.get_slice("=",1).to_int(),1,3)
	call_deferred("_open",chapter,{})

func _unhandled_key_input(e:InputEvent)->void:
	if Scenario.enabled():return
	if switching or not (e is InputEventKey) or not e.pressed or e.echo: return
	if e.keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6]:
		get_viewport().set_input_as_handled()
		switching=true
		call_deferred("_open",int(e.keycode-KEY_1)+1,{})

func advance(stage:Node,index:int)->void:
	if index==5:
		if Scenario.enabled() and not Scenario.five:return
	elif index>=(4 if Scenario.five else 3):return
	_transfer(stage,index,index+1)

func return_to_peak(stage:Node)->void:
	_transfer(stage,6,5)

func check_return(stage:Node,before:Vector2,pos:Vector2)->void:
	if not Scenario.full_route or chapter<2 or chapter>4 or switching:return
	if chapter==4 and not Scenario.five:return
	var gate:=chapter-1
	if Cross.crossing(gate,pos,true) and (pos-before).dot(Cross.AXIS[gate])<0.:
		_transfer(stage,chapter,chapter-1)

func _transfer(stage:Node,index:int,destination:int)->void:
	if switching or chapter!=index or stage!=get_tree().current_scene:return
	if Scenario.enabled() and (Scenario.phase!="play" or Scenario.rescue.stage!="" or Scenario.core.state.down):return
	switching=true
	var p:CharacterBody3D=stage.player
	var snapshot:Dictionary={"from":index,"position":p.position,"velocity":p.velocity,"yaw":p.rotation.y,"pitch":stage.camera.rotation.x}
	if stage.wind.playing:
		snapshot["wind"]=[stage.wind.stream,stage.wind.get_playback_position(),stage.wind.volume_db]
	var env:Variant=stage.skyline if index>=3 else stage.get("highland")
	if env is Node:
		for k in ["mode","phase","wet","drift","manual"]:
			var v:Variant=env.get(k)
			if v!=null:snapshot[k]=v
	if index>=3:
		snapshot["manual"]=stage.manual
		if Scenario.enabled():
			ridge_snow={"depth":stage.snowpack.depth,"elapsed":Scenario.core.state.elapsed}
	if snapshot.has("mode"): snapshot["weather"]=int(snapshot["mode"])
	_collect()
	if Scenario.enabled() and not Scenario.qaa and DisplayServer.get_name()!="headless":
		# A short dissolve hides changes in distant foliage, not a loading screen.
		# A rider covers more ground during the blend, so retire the old view sooner.
		snapshot["fade"]=lerpf(.22,.09,smoothstep(2.,8.,p.velocity.length())) if prepared(destination) else .38
		var frame:=get_viewport().get_texture().get_image()
		if is_instance_valid(frame) and not frame.is_empty():
			var blend:=TextureRect.new()
			blend.name="TrailTransition"
			blend.mouse_filter=Control.MOUSE_FILTER_IGNORE
			blend.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			blend.texture=ImageTexture.create_from_image(frame)
			Scenario.ui.add_child(blend)
			snapshot["blend"]=blend
			blend.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	call_deferred("_open",destination,snapshot)

func _join_wind(wind:AudioStreamPlayer,previous:Array)->void:
	if wind.stream==previous[0]:
		wind.volume_db=previous[2]
		wind.play(previous[1])
		return
	# Different recordings below the tree line. The old bus may already be gone.
	var tail:=AudioStreamPlayer.new()
	tail.stream=previous[0]
	tail.bus=&"Ambience"
	tail.volume_db=previous[2]
	wind.add_child(tail)
	tail.play(previous[1])
	var fade:=tail.create_tween()
	fade.tween_property(tail,"volume_linear",0.,.85)
	fade.tween_callback(tail.queue_free)

func ground(stage:Node,p:Vector3)->float:
	if stage.has_method("ground_y"):return float(stage.call("ground_y",Vector2(p.x,p.z)))
	return p.y

func _open(index:int,state:Dictionary)->void:
	if closing:return
	_collect()
	# A fast U-turn may catch the return page still building. Keep the last
	# complete frame and let that one job finish instead of building it twice.
	if not state.is_empty() and neighbour==index and preparing():
		var previous:=get_tree().current_scene
		var previous_mode:=previous.process_mode
		previous.process_mode=Node.PROCESS_MODE_DISABLED
		Scenario.phase="transfer"
		while preparing():
			await get_tree().process_frame
			_collect()
		if closing or previous!=get_tree().current_scene:return
		previous.process_mode=previous_mode
		Scenario.phase="play"
	var incoming:Node
	if not state.is_empty() and prepared(index):
		incoming=ready_stage
		ready_stage=null
	if neighbour!=0:_drop_neighbour()
	chapter=index
	var err:=get_tree().change_scene_to_node(incoming) if incoming!=null else get_tree().change_scene_to_file(PAGE[index])
	if err!=OK:
		push_error("Campaign chapter load error "+str(err)+" at "+PAGE[index])
		switching=false
		if qa:get_tree().quit(2)
		return
	await get_tree().scene_changed
	if closing:return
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
			if index==1:
				# A returning hiker already passed the camp, even at the trail edge.
				stage.cleared=true
				for k in ["mode","phase","wet","drift"]:
					if state.has(k):stage.highland.set(k,state[k])
				stage.highland.flow(0.,-1.)
		print("CAMPAIGN TRANSFER chapter=",index," x=",at.x," z=",at.z," floor_gap=",gap," yaw=",p.rotation.y)
		if qa and (gap>.40 or p.position.distance_to(state["position"])>.01 or absf(p.rotation.y-float(state["yaw"]))>.001):
			push_error("Campaign seam mismatch at chapter "+str(index))
			get_tree().quit(4)
			return
	switching=false
	print("CAMPAIGN READY chapter=",index)
	if Scenario.enabled():
		if state.is_empty():ridge_snow.clear()
		Scenario.bind_world(stage,int(state.get("from",0))>index,ridge_snow,not state.is_empty())
		if state.has("wind"):_join_wind(stage.wind,state.wind)
		if is_instance_valid(Scenario.ui):
			# A fast U-turn can start before the previous dissolve has finished.
			var blend:TextureRect=state.get("blend")
			if is_instance_valid(blend):
				await get_tree().process_frame
				var dissolve:=blend.create_tween()
				dissolve.tween_property(blend,"modulate:a",0.,float(state.get("fade",.22))).set_trans(Tween.TRANS_SINE)
				dissolve.tween_callback(blend.queue_free)
	if qa and index<qa_max:
		var seam:Vector2=Cross.STATION[index]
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
