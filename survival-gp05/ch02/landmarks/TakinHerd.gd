extends Node3D
# Two short corridors across the forest edge. They never become route objectives.
const AUTUMN:=[Vector2(281,-294),Vector2(282,-287),Vector2(281.8,-282),Vector2(281,-278),Vector2(278,-275.6),Vector2(274,-278),Vector2(272,-283),Vector2(271,-288)]
const SUMMER:=[Vector2(388,-371),Vector2(393,-370.6),Vector2(397,-370),Vector2(402,-370.5),Vector2(406,-372),Vector2(409,-373.5),Vector2(411,-371)]
const STEP:=.1
enum State { FAR, GRAZE, ALERT, CROSS, RETREAT, GONE, CURIOUS }
var food:Node3D
var food_id:=""
var detour:=Vector2.ZERO
var sniff:=0.

func register_food(pos:Vector3,id:String)->void:
	if animals.is_empty() or state not in [State.GRAZE,State.CROSS] or animals[0].position.distance_to(pos)>=18.:return
	if is_instance_valid(food):food.queue_free()
	food=preload("res://characters/Prop.gd").new()
	add_child(food)
	food.setup("biscuit" if id=="biscuit" else "bar")
	food.position=pos+Vector3.UP*.035
	food_id=id
	food.scale=Vector3.ONE*1.32
	sniff=0.

func _investigate(dt:float)->void:
	if state!=State.CURIOUS:
		detour=detour.move_toward(Vector2.ZERO,dt*(2.4 if state==State.RETREAT else .94))
		return
	var aim:Vector2=world.p2(food.position)-trail.sample_baked(distance)
	var goal:=aim.limit_length(maxf(0.,aim.length()-1.2))
	var old:=detour
	if timer>.64:detour=detour.move_toward(goal,dt*.89)
	cadence+=old.distance_to(detour)*4.8
	if detour.distance_to(goal)>.04:return
	if sniff==0.:_sound("leaf",.49)
	sniff+=dt
	if sniff<2.5:return
	if food_id=="biscuit":
		sim.hint("羚牛淡定地吃掉了你扔在路边的压缩干粮...")
		sim.core._event("takin_ate_biscuit")
		food.queue_free()
	else:
		food.scale.y=.16
		sim.hint("羚牛闻了闻路餐, 一脚踩扁后走开了")
	food=null
	_change(State.CROSS)

var state:=State.FAR
var origin:=Vector2.ZERO
var trail:=Curve2D.new()
var world:Variant
var sim:Variant
var animals:Array[MeshInstance3D]=[]
var rustle:AudioStreamPlayer3D
var hoofs:MultiMesh
var limit:=0.
var distance:=0.
var direction:=1.
var moving:=0.
var timer:=0.
var clock:=0.
var decision:=0.
var cadence:=0.
var look:=0.
var taps:=0
var pole_time:=0.
var blocked:=false
var old_only:=false
var started:=false

func _ready()->void:
	world=get_parent()
	sim=get_node("/root/Scenario")

func _prepare()->void:
	started=true
	var season:int=sim.trail.season
	var roll:=posmod(int(sim.core.seed_value)*7+season,10)
	if season==2 or roll in [2,6] or sim.trail_cues.has("takin_gone"):
		set_physics_process(false)
		return
	old_only=roll in [3,4,5]
	var path:Array=AUTUMN if season==1 else SUMMER
	origin=path[2]
	for i in path.size():
		var tangent:Vector2=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)])*.15
		trail.add_point(path[i],-tangent,tangent)
	limit=trail.get_baked_length()
	distance=trail.get_closest_offset(origin)
	taps=sim.taps_played
	if origin.distance_to(world.p2(world.player.position))<8.5:old_only=true
	_build_tracks()
	if old_only:
		_reveal(limit)
		set_physics_process(false)
	else:_build_pair()

func _physics_process(dt:float)->void:
	if sim.phase!="play" or sim.scene!=world:return
	if not started:
		_prepare()
		if not is_physics_processing():return
	decision-=dt
	if decision<=0.:
		decision=STEP
		_decide(world.p2(world.player.position))
	if state==State.FAR or animals.is_empty():return
	clock+=dt
	timer+=dt
	var speed:=0.
	if state==State.CROSS and detour.length()<.5:speed=.91
	elif state==State.RETREAT and (direction>0. or timer>.82):speed=2.46
	elif state==State.ALERT and blocked and timer>1.9 and timer<2.46:speed=.53
	moving=move_toward(moving,speed,dt*2.8)
	_investigate(dt)
	look=move_toward(look,float(state!=State.GRAZE and state!=State.GONE and (state!=State.CURIOUS or sniff<=0.)),dt*2.1)
	var previous:=distance
	distance=clampf(distance+moving*direction*dt,2.45,limit)
	cadence+=absf(distance-previous)*4.8
	for i in animals.size():_pose(i,dt)
	if direction>0. and distance>previous:_reveal(distance-.32)
	if state!=State.GONE and moving>.1 and (distance>=limit or distance<=2.45):
		sim.trail_cues["takin_gone"]=true
		moving=0.
		_change(State.GONE)

func _change(next:State)->void:
	state=next
	timer=0.

func _sound(kind:String,pitch:float)->void:
	if not sim.foot_sounds.has(kind):return
	rustle.position=animals[0].position+Vector3.UP*.5
	rustle.stream=sim.foot_sounds[kind][1]
	rustle.pitch_scale=pitch
	rustle.play()

func _decide(p:Vector2)->void:
	if state==State.GONE:
		var seen:=false
		for a in animals:
			if a.position.distance_to(world.player.position)<45. and -world.camera.global_basis.z.dot(world.camera.global_position.direction_to(a.position+Vector3.UP))>.39:seen=true
		if not seen:
			for a in animals:a.queue_free()
			animals.clear()
			set_physics_process(false)
		return
	if state==State.FAR:
		if origin.distance_squared_to(p)>21.*21.:return
		_change(State.GRAZE)
		taps=sim.taps_played
		_sound("leaf",.56)
	var d:=minf(world.p2(animals[0].position).distance_to(p),world.p2(animals[1].position).distance_to(p))
	var rescue:bool=sim.rescue.stage!="" or sim.core.state.down
	var noisy:bool=sim.last_move_mode in ["fast","jog","ride"] and world.player.velocity.length_squared()>2.
	pole_time=maxf(0.,pole_time-STEP)
	if sim.taps_played>taps:
		noisy=noisy or pole_time>0.
		pole_time=1.4
		taps=sim.taps_played
	if state in [State.GRAZE,State.CROSS,State.CURIOUS]:
		if rescue or d<5.2 or (d<14. and noisy):
			blocked=not rescue and not noisy and d>2.6 and trail.sample_baked(minf(distance+3.,limit)).distance_to(p)<2.2
			_change(State.ALERT)
			_sound("leaf",.78)
		elif state!=State.CURIOUS and is_instance_valid(food) and d>6.5 and p.distance_to(world.p2(food.position))>6.5 and not noisy and animals[0].position.distance_to(food.position)<18.:
			_change(State.CURIOUS)
			_sound("leaf",.56)
		elif state==State.GRAZE and timer>6.5:
			_change(State.CROSS)
			_sound("leaf",.44)
	if state!=State.ALERT:return
	if blocked and (rescue or d>5.45 or d<2.6):blocked=false
	if rescue or timer>(2.7 if blocked else .94):
		var ahead:=trail.sample_baked(minf(limit,distance+3.))
		var behind:=trail.sample_baked(maxf(0.,distance-5.))
		direction=1. if ahead.distance_squared_to(p)>behind.distance_squared_to(p) else -1.
		_change(State.RETREAT)
		_sound("stone",.64)

func _build_pair()->void:
	var mesh:=preload("res://ch02/landmarks/TakinMesh.gd").new().build()
	for i in 2:
		var actor:=MeshInstance3D.new()
		var hide_mat:=ShaderMaterial.new()
		hide_mat.shader=preload("res://ch02/landmarks/takin.gdshader")
		hide_mat.set_shader_parameter("fibre",world.highland.field_tex)
		hide_mat.set_shader_parameter("yearling",float(i))
		actor.mesh=mesh
		actor.extra_cull_margin=.8
		actor.material_override=hide_mat
		actor.scale=Vector3.ONE*(1. if i==0 else .79)
		add_child(actor)
		animals.append(actor)
		_pose(i,10.)
	rustle=AudioStreamPlayer3D.new()
	rustle.max_distance=35.
	rustle.unit_size=6.
	rustle.volume_db=-8.
	add_child(rustle)
	_reveal(distance-.32)

func _pose(i:int,dt:float)->void:
	var a:=animals[i]
	var t:=distance-2.38*i
	var p:=trail.sample_baked(t)
	var f:=trail.sample_baked(maxf(0.,t-.4)).direction_to(trail.sample_baked(minf(limit,t+.4)))*direction
	if i==0:
		p+=detour
		if state==State.CURIOUS:f=p.direction_to(world.p2(food.position))
		elif detour.length()>.2:f=-detour.normalized()
	var yaw:=atan2(-f.x,-f.y)
	a.rotation.y=rotate_toward(a.rotation.y,yaw,dt*3.8)
	f=Vector2(-sin(a.rotation.y),-cos(a.rotation.y))
	a.position=world.at(p)
	var stride:float=a.scale.x
	var fore:float=(world.ground_y(p+f*.44*stride)-a.position.y)/stride
	var hind:float=(world.ground_y(p-f*.46*stride)-a.position.y)/stride
	var graze:=clampf(-1.05+fore*.83,-1.21,-.73)+.075*sin(clock*2.+3.*i)
	var raising:=smoothstep(.05,.94,look) if i==0 else smoothstep(.31,1.,look)
	var head:=lerpf(graze,.23 if state==State.ALERT else .025,raising)
	var turn:=.18*sin(clock*1.25+3.*i)
	if state==State.ALERT:
		if blocked and timer>1.74:head=-.23
		var toward:=p.direction_to(world.p2(world.player.position))
		turn=clampf(f.cross(toward),-.58,.58)
	var mat:=a.material_override as ShaderMaterial
	var investigate:=i==0 and ((state==State.CURIOUS and timer>.64 and sniff<=0.) or (state!=State.CURIOUS and detour.length()>.2))
	mat.set_shader_parameter("pose",Vector4(head,cadence+2.*i,.89 if investigate else clampf(moving,0.,1.),turn))
	mat.set_shader_parameter("feet",Vector2(fore,hind))

func _build_tracks()->void:
	hoofs=MultiMesh.new()
	hoofs.transform_format=MultiMesh.TRANSFORM_3D
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side:float in [-1.,1.]:
		for j in 8:
			for angle in [TAU*j/8.,TAU*(j+1)/8.,-1.]:
				var z:=sin(angle)*.074 if angle>=0. else 0.
				var x:float=side*(.03+z*.134)+(.024*cos(angle) if angle>=0. else 0.)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(x,0.,z))
	var clay:=StandardMaterial3D.new()
	clay.albedo_color=Color("635546" if old_only else "43372b")
	clay.roughness=1.
	clay.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(clay)
	hoofs.mesh=st.commit()
	hoofs.instance_count=floori(limit/.62)*2
	hoofs.visible_instance_count=0
	for j in hoofs.instance_count:
		var t:=floorf(j*.5)*.62+.24*(j%2)
		var f:=trail.sample_baked(t).direction_to(trail.sample_baked(t+.2))
		var x:=Vector2(-f.y,f.x)
		var p:=trail.sample_baked(t)+x*((.108 if j%4<2 else -.108)-.31*(j%2))
		var across:Vector3=(world.at(p+x*.06)-world.at(p-x*.06))/.12
		var back:Vector3=(world.at(p-f*.08)-world.at(p+f*.08))/.16
		var b:=Basis(across,back.cross(across).normalized(),back)
		hoofs.set_instance_transform(j,Transform3D(b.scaled_local(Vector3.ONE*(1. if j%2==0 else .72)),world.at(p,.012)))
	var batch:=MultiMeshInstance3D.new()
	batch.multimesh=hoofs
	batch.visibility_range_end=32.
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

func _reveal(t:float)->void:
	hoofs.visible_instance_count=clampi(floori(t/.62)*2,0,hoofs.instance_count)
