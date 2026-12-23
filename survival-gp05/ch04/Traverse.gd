extends "res://ch03/Ridge.gd"

# The two passes are in one continuous height field. Returning over either one
# keeps the same weather, physical objects, parked bicycle and footprints.
var routes:RefCounted
var entry:="upper"
var bounds:Rect2
var chapter:=4
var preview_edges:Array=[]

func load_surface(folder:String)->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"lines.json"))
	var descent:Dictionary={}
	if folder=="res://ch04/":
		# The first leg is the same courtyard on both sides of the handoff.
		descent=JSON.parse_string(FileAccess.get_file_as_string("res://ch06/lines.json"))
		data.edges.append_array(descent.edges.slice(0,2))
		preview_edges=preload("res://ch04/TraverseRoutes.gd").new(descent.edges).edges.slice(0,2)
	routes=preload("res://ch04/TraverseRoutes.gd").new(data.edges)
	nx=data.nx;nz=data.nz;offset=Vector2(data.x0,data.z0)
	bounds=Rect2(offset,Vector2(nx-1,nz-1)).grow(-3.)
	var f:=FileAccess.open(folder+"relief.bin",FileAccess.READ)
	rel=f.get_buffer(nx*nz*4).to_float32_array()
	attr=f.get_buffer(nx*nz*4)
	assert(rel.size()==nx*nz and attr.size()==nx*nz*4)
	if not descent.is_empty():_first_bend(descent)
	add_child(skyline)
	build_land(bounds.get_center(),930.,Vector2i(192,166) if folder=="res://ch06/" else Vector2i.ZERO,routes.nodes.peak)
	skyline.terrain.set_shader_parameter("stone_belt",true)
	setup()
	skyline.build(self)

func _first_bend(data:Dictionary)->void:
	# The former ending fell away behind the courtyard wall. Show the first
	# bend before crossing. Read just the facing slope, before physics, terrain
	# and the map are built. Do not disturb the original stair on the west.
	var peak:Vector2=routes.nodes.peak
	var axis:Vector2=peak.direction_to(routes.nodes.gate)
	var origin:=Vector2i(peak)-Vector2i(data.x0,data.z0)
	var file:=FileAccess.open("res://ch06/relief.bin",FileAccess.READ)
	var count:int=data.nx*data.nz
	# Include the full skyline of the foreground spur and transfer the
	# worn surface and granite with it. Neither grid extends past this patch.
	var reach:=mini(166,mini(nx-int(peak.x-offset.x),data.nz-origin.y))
	# The old southern shoulder rose above the new valley behind the blend.
	# Continue the fall of the far slope to the edge, clear of the west stair.
	var margin:=82
	for z in range(-24,nz-int(peak.y-offset.y)):
		var first:int=(origin.y+mini(z,reach-1))*int(data.nx)+origin.x-margin
		file.seek(4*first)
		var row:=file.get_buffer((reach+margin)*4).to_float32_array()
		file.seek(count*4+first)
		var trail:=file.get_buffer(reach+margin)
		file.seek(count*5+first)
		var granite_row:=file.get_buffer(reach+margin)
		for x in range(-margin,reach):
			var p:=Vector2(x,z)
			var blend:=smoothstep(2.,9.,p.dot(axis))*smoothstep(-24.,-4.,p.y)
			var west:=smoothstep(28.,104.,p.y)
			blend*=smoothstep(lerpf(-24.,-float(margin),west),lerpf(-4.,-38.,west),p.x)
			if blend>0.:
				var i:=idx(peak+p)
				var drop:=maxi(0,z-reach+1)
				var y:=row[x+margin]-.42*drop
				if drop>0:y=minf(y,rel[i]+maxf(0.,y-rel[i])*(1.-smoothstep(0.,56.,drop)))
				rel[i]=lerpf(rel[i],y,blend)
				if drop==0:
					attr[i]=roundi(lerpf(attr[i],trail[x+margin],blend))
					attr[i+nx*nz]=roundi(lerpf(attr[i+nx*nz],granite_row[x+margin],blend))

func prepare_terrain()->void:
	load_surface("res://ch04/")
	preload("res://ch04/TraverseRocks.gd").new().build(self,skyline)
	rig=preload("res://ch03/env/SurveyRig.gd").new()
	add_child(rig);rig.build()

func _ready()->void:
	trial=OS.get_cmdline_user_args()
	enter_terrain()
	if Scenario.qaa:
		auto=true
		var itinerary:=["start","saddle","teeth","upper","shoulder","view","peak"]
		if "--lower" in trial:itinerary=["start","saddle","scree","lower","sill","view","peak"]
		if "--cross" in trial:itinerary=["start","saddle","teeth","scree","lower","sill","shoulder","view","peak"]
		if "--detours" in trial:itinerary=["start","saddle","teeth","spur","teeth","scree","lower","sill","inlet","sill","view","peak"]
		itinerary.append_array(["gate","sky"])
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
	prompt.text="0%d    %s   /   WASD 行走    R 回入口    4 / 5 / 6 分章探索"%[chapter,Scenario.CHAPTER_NAMES[chapter]]

func accept_handoff(state:Dictionary)->void:
	super.accept_handoff(state)
	if state.get("from",0)==6:cleared=true
	var pos:=p2(player.position)
	routes.locate(pos)
	# The previous chapter already walked the shared approach. Targeting
	# the old trailhead would send the traversal back over the return gate.
	if auto and Scenario.qa=="through":
		var best:=INF
		for i in range(1,route.size()):
			var foot:=Geometry2D.get_closest_point_to_segment(pos,route[i-1],route[i])
			var gap:=pos.distance_squared_to(foot)
			if gap<best:
				best=gap
				cursor=i

func at_pass(pos:Vector2,returning:bool)->bool:
	return Pass.crossing(5,pos,returning)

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
	var sample:Dictionary=Scenario.atmosphere if Scenario.enabled() else {}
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
	if p.distance_to(routes.nodes.gate)<3.:return ["gate",routes.NAMES.gate]
	for key:String in routes.nodes:
		if key=="gate":continue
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
	if chapter!=5:return
	if pos.distance_to(routes.nodes.peak)<4. and not cleared:
		cleared=true
		if Scenario.enabled():Scenario.hint("登上拔云台 / 面向石屋, 从右侧石墙缺口下山")
		else:
			prompt.text="05 冰斗 / 面向石屋, 从右侧缺口下山"
			waiting=6.
	if at_pass(pos,false):
		if cleared:get_node("/root/Campaign").advance(self,5)
		elif Scenario.enabled() and Scenario.msg_t<=0.:Scenario.hint("先到石屋前的拔云台, 再从侧门下山")
