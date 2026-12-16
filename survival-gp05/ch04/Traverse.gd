extends "res://ch03/Ridge.gd"

# The two passes are in one continuous height field. Returning over either one
# keeps the same weather, physical objects, parked bicycle and footprints.
var routes:RefCounted
var entry:="upper"
var bounds:Rect2
var chapter:=4

func _ready()->void:
	trial=OS.get_cmdline_user_args()
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://ch04/lines.json"))
	routes=preload("res://ch04/TraverseRoutes.gd").new(data.edges)
	nx=data.nx;nz=data.nz;offset=Vector2(data.x0,data.z0)
	bounds=Rect2(offset,Vector2(nx-1,nz-1)).grow(-3.)
	var f:=FileAccess.open("res://ch04/relief.bin",FileAccess.READ)
	rel=f.get_buffer(nx*nz*4).to_float32_array()
	attr=f.get_buffer(nx*nz*4)
	assert(rel.size()==nx*nz and attr.size()==nx*nz*4)
	add_child(skyline)
	build_land(bounds.get_center(),930.)
	skyline.terrain.set_shader_parameter("stone_belt",true)
	setup()
	skyline.build(self)
	rig=preload("res://ch03/env/SurveyRig.gd").new()
	add_child(rig);rig.build()
	preload("res://ch04/TraverseRocks.gd").new().build(self,skyline)
	if Scenario.qaa:
		auto=true
		var itinerary:=["start","saddle","teeth","upper","shoulder","view","peak"]
		if "--lower" in trial:itinerary=["start","saddle","scree","lower","sill","view","peak"]
		if "--cross" in trial:itinerary=["start","saddle","teeth","scree","lower","sill","shoulder","view","peak"]
		if "--detours" in trial:itinerary=["start","saddle","teeth","spur","teeth","scree","lower","sill","inlet","sill","view","peak"]
		route=routes.path_between(itinerary)
	elif not Scenario.enabled():Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func reset()->void:
	chapter=get_node("/root/Campaign").chapter
	entry="lower" if "--lower" in trial else "upper"
	var key:String=entry if chapter==5 else "start"
	var p:Vector2=routes.nodes[key]
	player.position=at(p,.1)
	player.velocity=Vector3.ZERO
	player.rotation.y=-PI*.5
	camera.rotation=Vector3.ZERO
	cur_vel=Vector2.ZERO
	skyline.pick(0)
	manual=false
	cleared=false
	routes.locate(p)
	waiting=5.
	prompt.text="0%d    %s   /   WASD 行走    R 回入口    4 / 5 分章探索"%[chapter,Scenario.CHAPTER_NAMES[chapter]]

func accept_handoff(state:Dictionary)->void:
	super.accept_handoff(state)
	routes.locate(p2(player.position))

func closest(q:Vector2)->Vector3:
	return routes.locate(q)

func water(p:Vector2)->bool:
	return attr[nx*nz*3+idx(p)]>=128

func shelter(p:Vector2)->float:
	return attr[nx*nz*2+idx(p)]/255.

func constrain_step(dt:float)->void:
	var v:=p2(player.velocity)
	if v.is_zero_approx():return
	var p:=p2(player.position)
	var next:=p+v*dt
	if not bounds.has_point(next) or water(next):
		player.velocity.x=0.;player.velocity.z=0.
		cur_vel=Vector2.ZERO
		if Scenario.enabled() and Scenario.msg_t<=0.:
			Scenario.hint("湖岸止步, 沿石槛绕行" if water(next) else "已到地形边缘, 请折返")

func weather(dt:float,_s:float,_off:float,_low:bool)->void:
	var sample:Dictionary=Scenario.weather_read() if Scenario.enabled() else {}
	var local:=clampf(float(sample.get("local_wind",5.))/10.,0.,1.4)
	skyline.flow(dt,local,0.,0.,sample)
	wind.volume_db=-35.+20.*local
	if not auto and not wind.playing:wind.play()
	if not Scenario.enabled() and player.is_on_floor():
		step+=p2(player.velocity).length()*dt
		if step>.96:
			step=0.
			feet.stream=preload("res://sound/stone.wav")
			feet.play()

func nearby(p:Vector2)->Array:
	for key:String in routes.nodes:
		if p.distance_to(routes.nodes[key])<9.:return [key,routes.NAMES[key]]
	if p.distance_to(routes.CAIRNS)<33.:return ["cairns",routes.CAIRN_NAME]
	return ["",""]

func check_arrival(pos:Vector2,_state:Vector3,dt:float)->void:
	waiting-=dt
	prompt.visible=waiting>0. and not Scenario.enabled()
	if Scenario.enabled() and (Scenario.phase!="play" or Scenario.rescue.stage!="" or Scenario.core.state.down):return
	var boundary:float=routes.nodes.upper.x
	var next:=chapter
	if chapter==4 and pos.x>boundary+1.:next=5
	elif chapter==5 and pos.x<boundary-1.:next=4
	if next!=chapter:
		entry="upper" if pos.distance_to(routes.nodes.upper)<pos.distance_to(routes.nodes.lower) else "lower"
		chapter=next
		get_node("/root/Campaign").chapter=chapter
		if Scenario.enabled():
			Scenario.chapter_id=chapter
			Scenario.core._event("chapter:"+str(chapter))
			Scenario.hint(routes.NAMES[entry]+" / "+Scenario.CHAPTER_NAMES[chapter])
			Scenario.trail.introduction()
			Scenario.repaint()
		else:
			prompt.text=routes.NAMES[entry]+" / "+Scenario.CHAPTER_NAMES[chapter]
			waiting=4.
	if pos.distance_to(routes.nodes.peak)<4. and not cleared:
		cleared=true
		if Scenario.enabled():Scenario.finish("success")
		else:
			prompt.text="05 冰斗 / 已到拔云台"
			waiting=6.
