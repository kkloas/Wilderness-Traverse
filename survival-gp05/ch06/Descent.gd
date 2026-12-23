extends "res://ch04/Traverse.gd"

const ROAD_BEND:=Vector2(2384.,-1655.)
const CULVERT:=Vector2(2513.,-1595.)
const FIR_WINDOW:=Vector2(2328.5,-1317.)
var brook:AudioStreamPlayer3D

func prepare_terrain()->void:
	load_surface("res://ch06/")
	skyline.terrain.set_shader_parameter("north_slope",true)
	skyline.terrain.set_shader_parameter("shoulder",routes.nodes.join)
	skyline.terrain.set_shader_parameter("road_bend",ROAD_BEND)
	skyline.terrain.set_shader_parameter("forest_exit",routes.nodes.valley)
	skyline.terrain.set_shader_parameter("fork_tip",routes.nodes.fork)
	skyline.terrain.set_shader_parameter("slab_crest",routes.nodes.slabs)
	skyline.terrain.set_shader_parameter("fir_turn",routes.nodes.woods)
	preload("res://ch06/NorthSlope.gd").new().build(self,skyline)

func _ready()->void:
	trial=OS.get_cmdline_user_args()
	enter_terrain()
	if Scenario.qaa:
		auto=true
		var turn:="woods" if "--lower" in trial or "--detours" in trial else "slabs"
		route=routes.path_between(["gate","sky","fork",turn,"join","birch","valley"])
	elif not Scenario.enabled():Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func reset()->void:
	chapter=6
	entry="gate"
	var p:Vector2=routes.nodes.gate
	var axis:Vector2=routes.nodes.peak.direction_to(p)
	player.position=at(p,.1)
	player.velocity=Vector3.ZERO
	player.rotation.y=atan2(-axis.x,-axis.y)
	camera.rotation=Vector3(-.17,0.,0.)
	cur_vel=Vector2.ZERO
	skyline.pick(0)
	manual=false
	cleared=false
	routes.locate(p)
	waiting=5.
	prompt.text="06    归谷   /   沿北坡下至棠峪林口    R 回下山口"

func road_z(x:float)->float:
	# Same eased curves as the bank graded in BakeDescent.
	var d:=ROAD_BEND.x-x
	return ROAD_BEND.y+32.*smoothstep(0.,82.,d)-66.*smoothstep(82.,175.,d)

func roadside(p:Vector2)->float:
	if p.x<ROAD_BEND.x-175. or p.x>ROAD_BEND.x+246.:return INF
	return absf(p.y-road_z(p.x))

func on_crossing(p:Vector2)->bool:
	# Stop inside the worn lane, behind the fence and between its returns.
	return absf(p.x-routes.nodes.valley.x)<3.45 and roadside(p)<1.82

func creek_offset(u:float)->float:
	return (.36*u+1.1*sin(.29*u))*smoothstep(3.,22.,u)-.068*u*smoothstep(5.,15.,-u)

func opening(p:Vector2)->float:
	# The line from the turf lip to the bend passes through a tapering
	# gap in the firs. Keep the two side walls visible, even from below.
	var v:Vector2=p-routes.nodes.join
	var axis:Vector2=routes.nodes.join.direction_to(ROAD_BEND)
	var d:=v.dot(axis)
	var side:=absf(v.cross(axis))
	var glade:=1.-smoothstep(9.,18.,Vector2(side*.76,d).length())
	if d<0.:return glade
	var slit:=1.-smoothstep(5.+.11*d,9.+.16*d,side)
	return maxf(glade,slit*(1.-smoothstep(52.,139.,d)))

# Wind-scoured spurs carry fewer trees. The map and the planted stands
# sample the same transition from turf through tree islands into woodland.
func canopy(p:Vector2)->float:
	var y:=ground_y(p)
	var fold:=sin(p.x*.073+p.y*.028)+.63*cos(p.y*.122-p.x*.04)
	var limit:=226.+24.*shelter(p)+8.5*fold
	var woods:=1.-smoothstep(limit-28.,limit+5.,y)
	woods*=1.-.85*smoothstep(.54,.89,granite(p))
	# The exposed branch crosses a wide slab fan before the two paths rejoin.
	var fan:Vector2=p-routes.nodes.slabs
	woods*=smoothstep(9.,43.,Vector2(fan.x+.22*fan.y,.51*fan.y).length()+4.*fold)
	var fork:Vector2=p-routes.nodes.fork
	if fork.length()<68.:
		woods*=maxf(smoothstep(36.,66.,fork.length()),smoothstep(-11.,-4.,fork.x+fold*2.))
		var fir:=smoothstep(3.,12.,fork.x)*(1.-smoothstep(34.,64.,fork.length()))
		woods=maxf(woods,fir*(1.-smoothstep(12.,23.,absf(fork.y+.32*fork.x))))
	woods*=1.-opening(p)
	var v:Vector2=p-routes.nodes.valley
	if v.y<90.:
		woods*=smoothstep(3.7,7.7,roadside(p))
		if v.y<0.:woods*=smoothstep(41.,76.,absf(v.x)+.18*absf(v.y)+5.*fold)
		else:woods*=smoothstep(3.5,12.,absf(v.x)+v.y*.051+1.9*fold)
		var creek:=p-CULVERT
		if creek.x> -22. and creek.x<43.:
			woods*=smoothstep(2.1,5.3,absf(creek.y-creek_offset(creek.x)))
			# Keep a gap across the inside of the bank turn to the roofs.
			var view:=Geometry2D.get_closest_point_to_segment(v,Vector2(14.,73.),Vector2(0.,-36.))
			woods*=smoothstep(2.1,6.7,view.distance_to(v))
	# The road is seen from above between the nearer tree tops.
	if absf(p.x-ROAD_BEND.x)<59. and p.y>ROAD_BEND.y:
		woods*=.06+.94*smoothstep(22.,55.,roadside(p))
	return woods*(.58+.42*smoothstep(-1.3,.62,fold))

func creek_audio(pos:Vector2)->void:
	if not brook:return
	# Start outside the audible radius and keep the loop stable at its edge.
	var offset:=clampf(pos.x-CULVERT.x,-7.,34.)
	var source:=CULVERT+Vector2(offset,creek_offset(offset))
	var d:=pos.distance_squared_to(source)
	if d<39.*39.:brook.position=at(source,.35)
	if d<35.*35. and not brook.playing:brook.play()
	elif d>39.*39. and brook.playing:brook.stop()

func check_arrival(pos:Vector2,_state:Vector3,dt:float)->void:
	creek_audio(pos)
	waiting-=dt
	prompt.visible=waiting>0. and not Scenario.enabled()
	if Scenario.enabled() and (Scenario.phase!="play" or Scenario.rescue.stage!="" or Scenario.core.state.down):return
	if at_pass(pos,true) and p2(player.velocity).dot(Pass.AXIS[5])<0.:
		get_node("/root/Campaign").return_to_peak(self)
		return
	if not cleared and on_crossing(pos):
		cleared=true
		if Scenario.enabled():Scenario.finish("success")
		else:
			prompt.text="06 归谷 / 抵达棠峪林口"
			waiting=6.
