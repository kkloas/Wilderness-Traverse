extends Node3D
# 天脊 • one measured surface, a windward and a leeward route, one physical landmark.
const M:=Vector2(687,-905)
const GATE:=Vector2(490,-510)
const FWD:=Vector2(.4472135955,-.894427191)
const LAT:=Vector2(.894427191,.4472135955)
const Y0:=221.66
var world:=Environment.new()
var sun:=DirectionalLight3D.new()
var skyline:=preload("res://ch03/env/Skyline.gd").new()
var player:=CharacterBody3D.new()
var camera:=Camera3D.new()
var wind:=AudioStreamPlayer.new()
var feet:=AudioStreamPlayer.new()
var ring:=AudioStreamPlayer3D.new()
var prompt:=Label.new()
var upper:=PackedVector2Array()
var lee:=PackedVector2Array()
var rel:=PackedFloat32Array()
var attr:=PackedByteArray()
var nx:=0
var nz:=0
var offset:=Vector2.ZERO
var cleared:=false
var manual:=false
var bank_t:=-1.
var event_t:=-1.
var bank_used:=false
var event_count:=0
var exposure:=0.
var step:=0.
var cadence:=0.
var cur_vel:=Vector2.ZERO
var waiting:=0.
var auto:=false
var fork:=false
var run_mode:=false
var reverse:=false
var alternate:=false
var route:=PackedVector2Array()
var cursor:=0
var seconds:=0.
var last_dist:=1e5
var stall:=0.
var last_ok:=Vector2.ZERO
var max_offset:=0.
var dense_frames:=0
var walk_s:=0.
var trial:=PackedStringArray()
var snowpack:Variant
var rig:Node3D
var bob_phase:=0.

func main(i:int)->Vector2:return upper[clampi(i+26,0,upper.size()-1)]
func tangent(i:int,low:bool=false)->Vector2:
	if low:return lee[mini(i+1,205)].direction_to(lee[maxi(i-1,0)])*-1.
	return main(i-1).direction_to(main(i+1))
func shift(i:int,d:float,low:bool=false)->Vector2:
	var t:=tangent(i,low)
	return (lee[i] if low else main(i))+Vector2(-t.y,t.x)*d
func p2(v:Vector3)->Vector2:return Vector2(v.x,v.z)
func ground_y(p:Vector2)->float:
	var d:=p-offset
	var col:=clampi(floori(d.x),0,nx-2);var row:=clampi(floori(d.y),0,nz-2)
	var x:=clampf(d.x-col,0,1);var z:=clampf(d.y-row,0,1)
	var i:=col+row*nx
	if x+z<1.:return rel[i]+(rel[i+1]-rel[i])*x+(rel[i+nx]-rel[i])*z
	return rel[i+nx+1]+(rel[i+nx]-rel[i+nx+1])*(1.-x)+(rel[i+1]-rel[i+nx+1])*(1.-z)
func at(p:Vector2,lift:float=0.)->Vector3:return Vector3(p.x,ground_y(p)+lift,p.y)
func idx(p:Vector2)->int:
	var d:=p-offset
	return clampi(roundi(d.x),0,nx-1)+clampi(roundi(d.y),0,nz-1)*nx
func granite(p:Vector2)->float:return attr[idx(p)+nx*nz]/255.
func footpath(p:Vector2)->float:return attr[idx(p)]*(8./255.)
func closest(q:Vector2)->Vector3:
	var best:=1e12
	var found:=0
	var low:=false
	for l in [false,true]:
		var p:PackedVector2Array=lee if l else upper
		for i in range(0,p.size(),6):
			var d:=q.distance_squared_to(p[i])
			if d<best:best=d;found=i;low=l
	var path:PackedVector2Array=lee if low else upper
	var k:=found
	for j in range(maxi(0,k-6),mini(path.size(),k+7)):
		var d:=q.distance_squared_to(path[j])
		if d<best:best=d;found=j
	var j:=clampi(found,1,path.size()-2)
	var advance:float=(q-path[found]).dot((path[j+1]-path[j-1]).normalized())
	var value:=found+advance
	return Vector3(240.+value/205.*160. if low else value-26.,sqrt(best),1. if low else 0.)
func survey()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://ch03/env/lines.json"))
	nx=data.nx;nz=data.nz;offset=Vector2(data.x0,data.z0)
	for p:Array in data.main:upper.append(Vector2(p[0],p[1]))
	for p:Array in data.lee:lee.append(Vector2(p[0],p[1]))
	var f:=FileAccess.open("res://ch03/env/relief.bin",FileAccess.READ)
	rel=f.get_buffer(nx*nz*4).to_float32_array()
	attr=f.get_buffer(nx*nz*2)
	build_land(Vector2(506,-732),335.)

func build_land(center:Vector2,horizon:float)->void:
	var ground:=StaticBody3D.new()
	var hm:=HeightMapShape3D.new()
	hm.map_width=nx;hm.map_depth=nz;hm.map_data=rel
	var hc:=CollisionShape3D.new();hc.shape=hm
	ground.add_child(hc)
	ground.position=Vector3(offset.x+(nx-1)*.5,0.,offset.y+(nz-1)*.5)
	add_child(ground)
	var mat:=skyline.surface(self)
	mat.set_shader_parameter("broken_rock",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	if DisplayServer.get_name()=="headless" and "--full" not in trial:return
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var mask:=PackedVector2Array()
	var triangles:=PackedInt32Array()
	vertices.resize(rel.size()); normals.resize(rel.size());mask.resize(rel.size())
	triangles.resize((nx-1)*(nz-1)*6)
	var j:=0
	for z in nz:
		for x in nx:
			var i:=z*nx+x
			vertices[i]=Vector3(offset.x+x,rel[i],offset.y+z)
			normals[i]=Vector3(rel[i-1 if x>0 else i]-rel[i+1 if x<nx-1 else i],2.,rel[i-nx if z>0 else i]-rel[i+nx if z<nz-1 else i]).normalized()
			# 0-8 trail distance, 8-12 dry bank, 12-16 shallows and open water.
			var shore:=attr[i+nx*nz*3] if attr.size()>nx*nz*3 else 0
			var u:=8.+8.*shore/255. if shore>0 else attr[i]*8./255.
			mask[i]=Vector2(u,attr[i+nx*nz]/255.)
			if x<nx-1 and z<nz-1:
				triangles[j]=i;triangles[j+1]=i+1;triangles[j+2]=i+nx
				triangles[j+3]=i+1;triangles[j+4]=i+nx+1;triangles[j+5]=i+nx;j+=6
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=triangles;arrays[Mesh.ARRAY_TEX_UV]=mask
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,mat)
	var layer:=MeshInstance3D.new();layer.mesh=mesh;add_child(layer)
	arrays.clear()
	vertices.clear();normals.clear();mask.clear();triangles.clear()
	# Real faceted ranges, with weather and shadow falloff, continue past the last shoulder.
	var n:=FastNoiseLite.new();n.seed=53153;n.frequency=.004
	n.fractal_octaves=4
	# The playable maps have very different aspect ratios. Fit the lower
	# slopes to each surveyed boundary so the valley continues off the map.
	var extent:=Vector2(nx-1,nz-1)*.5
	var azimuth:=PackedVector2Array()
	var rim:=PackedFloat32Array()
	var ridge_mat:=ShaderMaterial.new()
	ridge_mat.shader=preload("res://ch03/env/ranges.gdshader")
	ridge_mat.set_shader_parameter("field",skyline.field_tex)
	skyline.range_mat=ridge_mat
	# Share one index grid across all three belts. The ridge shader uses no UV map.
	var width:=1050
	var stride:=width+1
	var ridge_index:=PackedInt32Array()
	for col in width:
		var a:=TAU*col/width
		var dir:=Vector2(sin(a),-cos(a))
		azimuth.append(dir)
		# A rounded rectangle with no abrupt turn in the corner normals.
		var q:=dir.abs()/extent
		rim.append(1./pow(pow(q.x,6.)+pow(q.y,6.),1./6.))
	azimuth.append(azimuth[0])
	rim.append(rim[0])
	ridge_index.resize(width*34*6)
	for row in 34:
		for col in width:
			var first:=row*stride+col
			var slot:=(row*width+col)*6
			ridge_index[slot]=first;ridge_index[slot+1]=first+stride;ridge_index[slot+2]=first+1
			ridge_index[slot+3]=first+1;ridge_index[slot+4]=first+stride;ridge_index[slot+5]=first+stride+1
	for depth in 3:
		var points:=PackedVector3Array()
		var slopes:=PackedVector3Array()
		points.resize(stride*35);slopes.resize(stride*35)
		# Successive divides run at different angles. The crest meanders
		# with the large folds, while their smaller spurs drain into the valley.
		for col in stride:
			var dir:=azimuth[col]
			var axis:=dir*(horizon*.43+454.+depth*87.)+Vector2(723.,-197.)*depth
			var fold:=n.get_noise_2dv(axis*.49)
			var arm:=n.get_noise_2dv(axis*1.17+Vector2(86.,-352.))
			var crown:=19.8+4.1*fold+2.9*arm
			# Fit the last crest within the far plane when looking back
			# across the long axis of the traverse.
			var spacing:=lerpf(267.,222.,smoothstep(626.,789.,rim[col]))
			var reach:=rim[col]+spacing*depth+56.+87.*fold
			# Long tilted ledges interrupt the crest. The same fracture
			# continues onto the steeper slope below the shoulder.
			var fault:=n.get_noise_2dv(axis*1.46+Vector2(44.,71.))
			var ledge:=smoothstep(-.12,.07,fault)
			var crest:=195.+37.*depth+fold*85.+arm*21.+ledge*11.
			for row in 35:
				var below:=crown-row
				var op:=center+dir*(reach+row*10.)
				var ravine:=n.get_noise_2d(op.x*1.63+below*4.1,op.y*1.09-below*3.6)
				var joint:=n.get_noise_2d(op.x*4.32,op.y*3.76)
				var cut:=below+1.94*ravine
				var y:=crest-absf(below)*(.28+.021*absf(below))*10.
				y-=(12.+ledge*11.)*smoothstep(1.4,3.4,cut)
				y-=absf(ravine)*minf(53.,14.+absf(below)*3.9)
				y+=joint*10.7-106.*(1.-smoothstep(0.,9.,row))
				points[row*stride+col]=Vector3(op.x,y,op.y)
		# Wrap the horizon seam, and use the adjacent strip at either open edge.
		for row in 35:
			for col in stride:
				var left:=row*stride+((col+width-1)%width)
				var right:=row*stride+((col+1)%width)
				var outward:=points[mini(row+1,34)*stride+col]-points[maxi(row-1,0)*stride+col]
				slopes[row*stride+col]=(points[right]-points[left]).cross(outward).normalized()
		var surface:=[];surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX]=points;surface[Mesh.ARRAY_NORMAL]=slopes
		surface[Mesh.ARRAY_INDEX]=ridge_index
		var band:=ArrayMesh.new()
		band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		band.surface_set_material(0,ridge_mat)
		var hills:=MeshInstance3D.new()
		hills.mesh=band
		hills.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hills)
func reset()->void:
	player.position=at(GATE-FWD*6.,.105)
	player.velocity=Vector3.ZERO
	player.rotation.y=atan2(-FWD.x,-FWD.y)
	camera.rotation=Vector3.ZERO
	bank_t=-1.;event_t=-1.;bank_used=false;event_count=0;manual=false
	last_ok=GATE-FWD*6.
	skyline.pick(0)
	waiting=7.;cleared=false
	cur_vel=Vector2.ZERO
	camera.fov=53.;camera.rotation.z=0.
	prompt.text="03    天脊   /   看得见的远方\nWASD  行走     Shift  慢跑     R  回岩门     Esc  释放鼠标"
func accept_handoff(state:Dictionary)->void:
	var target:Vector3=state.get("position",player.position)
	if p2(target).distance_to(GATE)<14. or p2(target).distance_to(M)<14.:
		target.y=maxf(ground_y(p2(target))+.014,target.y)
		player.position=target
	player.velocity=state.get("velocity",Vector3.ZERO)
	cur_vel=Vector2(player.velocity.x,player.velocity.z)
	player.rotation.y=state.get("yaw",player.rotation.y)
	camera.rotation.x=state.get("pitch",0.)
	skyline.pick(int(state.get("weather",0)))
	# Keep the projected clouds in place through the rock gate, including the first frame.
	skyline.phase=float(state.get("phase",skyline.phase))
	skyline.drift=float(state.get("drift",skyline.drift))
	skyline.wet=float(state.get("wet",skyline.wet))
	skyline.flow(0.,exposure,0.,0.,Scenario.weather_read() if Scenario.enabled() else {})
	manual=bool(state.get("manual",false))
	waiting=0.;prompt.hide()

func setup()->void:
	var cap:=CapsuleShape3D.new();cap.height=1.79;cap.radius=.29
	var c:=CollisionShape3D.new();c.shape=cap;c.position.y=.91
	player.add_child(c)
	player.floor_snap_length=.50;player.floor_max_angle=deg_to_rad(49.)
	player.floor_constant_speed=true
	camera.position.y=1.65;camera.fov=53.;camera.near=.065;camera.far=2250.
	player.add_child(camera);add_child(player)
	add_child(wind);add_child(feet);add_child(ring)
	wind.stream=preload("res://sound/ridge.wav");wind.volume_db=-25.
	feet.stream=preload("res://sound/tread.wav");feet.volume_db=-15.
	ring.stream=preload("res://sound/rattle.wav");ring.position=Vector3(M.x,284.,M.y)
	ring.unit_size=16.;ring.max_distance=79.;ring.volume_db=-16.
	var layer:=CanvasLayer.new();add_child(layer);layer.add_child(prompt)
	prompt.position=Vector2(31.,28.);prompt.add_theme_font_size_override("font_size",20)
	prompt.add_theme_color_override("font_shadow_color",Color(.02,.027,.022,.96))
	prompt.add_theme_constant_override("shadow_offset_x",2);prompt.add_theme_constant_override("shadow_offset_y",2)
	if not auto:wind.play()
	reset()

func _ready()->void:
	trial=OS.get_cmdline_user_args()
	fork="--fork" in trial;run_mode="--jog" in trial;reverse="--reverse" in trial
	alternate="--right" in trial
	auto=fork or "--walk" in trial or "--audit" in trial or Array(trial).any(func(s:String)->bool:return s.begins_with("--shots="))
	if Scenario.qaa:
		auto=true;fork=Scenario.qa=="fork"
	add_child(skyline)
	survey()
	setup()
	skyline.build(self)
	preload("res://ch03/env/Scree.gd").new().build(self,skyline)
	rig=preload("res://ch03/env/SurveyRig.gd").new()
	add_child(rig);rig.build()
	print("CH03 READY base=",ground_y(GATE)," crown=",ground_y(M)," verts=",rel.size()," vis=53deg")
	if not auto:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;return
	if "--audit" in trial:
		set_physics_process(false);audit();return
	for arg in trial:
		if arg.begins_with("--shots="):set_physics_process(false);capture(arg.trim_prefix("--shots="));return
	for i in range(0,241,2):route.append(main(i))
	if fork:
		for i in range(2,205,2):route.append(lee[i])
		if reverse:
			for i in range(204,-1,-2):route.append(lee[i])
	if not fork or reverse:
		for i in range(242,400,2):route.append(main(i))
	for i in range(400,901,2):route.append(main(i))
	if alternate:
		for q:Vector2 in [Vector2(-2.6,-4.),Vector2(2.,-3.5),Vector2(4.,-.6),Vector2(4.5,4.)]:route.append(M+LAT*q.x+FWD*q.y)
	else:
		for i in range(902,920,2):route.append(main(i))
	route.append(main(920))

func _input(e:InputEvent)->void:
	if auto:return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.rotation.y-=e.relative.x*.002
		camera.rotation.x=clampf(camera.rotation.x-e.relative.y*.002,-1.18,1.38)
	if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if Scenario.enabled():return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		if e.keycode==KEY_R:reset()
		if e.keycode>=KEY_F1 and e.keycode<=KEY_F4:take_weather(e.keycode-KEY_F1)

func take_weather(mode:int)->void:
	skyline.pick(mode);manual=true;event_t=-1.;bank_t=-1.
	skyline.veil.hide()
func weather(dt:float,s:float,off:float,low:bool)->void:
	var target:=.57
	if s>188 and s<240:target=.25
	if s>=240 and s<400:
		target=.16 if low else (.78+.54*exp(-pow((s-282.)/12.,2.))+.51*exp(-pow((s-354.)/13.,2.)))
	if s>=400 and s<462:target=.15
	if s>640:target=.89
	if p2(player.position).distance_to(shift(718,2.5))<3.:target=.15
	exposure=move_toward(exposure,target,dt*1.3)
	var dense:=0.;var cloud:=0.
	var sim_dt:=dt
	if Scenario.enabled() and Scenario.phase=="play" and Scenario.rest_until>0.:sim_dt=dt*4.
	if not manual:
		if bank_t<0. and s>565. and not bank_used:bank_t=0.
		if bank_t>=0.:bank_t+=sim_dt
		cloud=smoothstep(0.,8.,bank_t)*(1.-smoothstep(756.,807.,s))
		if not bank_used and s>=700. and s<758. and off<=13.:
			event_t=0.;bank_used=true;event_count+=1
		if event_t>=0.:
			event_t+=sim_dt
			if event_t>25.5 or s>=760. or s<691. or off>=16.:
				event_t=-1.;bank_t=-1.;cloud=0.
			else:dense=skyline.whiteout(event_t,s,off)
	if Scenario.enabled() and Scenario.phase=="play":
		var sample:Dictionary=Scenario.weather_read()
		skyline.flow(sim_dt,clampf(float(sample.get("local_wind",3.))/10.,0.,1.4),dense,cloud,sample)
	else:skyline.flow(dt,exposure,dense,cloud)
	if dense>.85:dense_frames+=1
	if auto:return
	wind.volume_db=-31.+15.*exposure
	if Scenario.enabled() and Scenario.phase=="play":wind.volume_db=-35.+20.*clampf(float(Scenario.weather_read().get("local_wind",3.))/12.,0.,1.)
	if not wind.playing:wind.play()
	if s>797 and not ring.playing:ring.play()
	if not player.is_on_floor():return
	if Scenario.enabled() and not auto:return
	step+=Vector2(player.velocity.x,player.velocity.z).length()*dt
	if step>.96:
		step=0.;cadence+=1.
		var stony:=granite(p2(player.position))>.66
		if not Scenario.enabled():
			stony=stony or low or (s>534. and s<663.) or s>757.
		feet.stream=preload("res://sound/stone.wav") if stony else preload("res://sound/tread.wav")
		feet.pitch_scale=.89+.135*absf(sin(cadence*3.41));feet.volume_db=-17.+3.*float(low)
		feet.play()

func _physics_process(dt:float)->void:
	var v:=Vector3.ZERO
	var speed:=4.6 if (run_mode if auto else Input.is_physical_key_pressed(KEY_SHIFT)) else 2.3
	var q:=p2(player.position)
	if auto:
		if cursor>=route.size():return
		if Scenario.qaa and Scenario.qa=="fail":
			Scenario.movement(dt,Vector3.ZERO,closest(q),player.is_on_floor())
			Scenario.step(dt,0.)
			return
		if Scenario.qaa and Scenario.rest_until>0.:
			Scenario.movement(dt,Vector3.ZERO,closest(q),player.is_on_floor())
			Scenario.step(dt,0.)
			return
		seconds+=dt
		var dist:=q.distance_to(route[cursor])
		stall=stall+dt if dist>=last_dist-.002 else 0.
		last_dist=dist
		if dist<.27:
			cursor+=1;last_dist=1e5
			if cursor>=route.size():
				if Scenario.qaa:
					Scenario.finish("success" if cleared else "failed");return
				var ok:=cleared and event_count==1 and dense_frames>0
				print("CH03 TRAVERSED fork=",fork," jog=",run_mode," reverse=",reverse," right=",alternate," elapsed=",seconds," cloud_count=",event_count," peak_seconds=",dense_frames/60.," offset=",max_offset," cleared=",cleared)
				get_tree().quit(0 if ok else 3);return
		if stall>(10. if Scenario.qaa else 3.) or seconds>(2400. if Scenario.five and Scenario.qaa else (1500. if Scenario.qaa else 720.)):
			push_error("Traversal stalled at "+str(cursor)+" "+str(player.position)+" target "+str(route[cursor]));get_tree().quit(2);return
		var towards:=route[cursor]-q
		v=Vector3(towards.x,0.,towards.y)
	else:
		var x:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		var z:=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
		v=player.basis*Vector3(x,0.,z)
	var intended:=v.length_squared()>.0001
	if Scenario.enabled():speed=Scenario.movement(dt,v,closest(q),player.is_on_floor())
	v=v.normalized()*speed
	if not auto and Scenario.enabled():
		var target_vel:=Vector2(v.x,v.z)
		var accel:=8.2 if target_vel.length_squared()>cur_vel.length_squared() else 11.
		cur_vel=cur_vel.move_toward(target_vel,accel*dt)
		player.velocity.x=cur_vel.x;player.velocity.z=cur_vel.y
	else:
		player.velocity.x=v.x;player.velocity.z=v.z
	player.velocity.y=-.42 if player.is_on_floor() else player.velocity.y-18.*dt
	if Scenario.enabled():Scenario.trail.drive(dt)
	constrain_step(dt)
	player.move_and_slide()
	if Scenario.enabled():Scenario.trail.resolve(dt)
	var pos:=p2(player.position)
	var moved:=pos.distance_to(q)
	var state:=closest(pos)
	max_offset=maxf(state.y,max_offset)
	if state.y<1.52:last_ok=pos
	if auto and (state.y>34. or player.position.y<152.):
		get_tree().quit(4)
		return
	weather(dt,state.x,state.y,state.z>.5)
	if Scenario.enabled():
		Scenario.step(dt,pos.distance_to(q),intended,player.is_on_floor())
	check_arrival(pos,state,dt)

func constrain_step(_dt:float)->void:
	pass

func check_arrival(pos:Vector2,state:Vector3,dt:float)->void:
	waiting-=dt
	if not cleared and (pos-M).dot(FWD)>4.48 and pos.distance_to(M)<12.:
		cleared=true;waiting=9.
		prompt.text="03    天脊  /  已抵达架后石座\n山脊还在向远处延伸。  R  重走本章"
	if Scenario.enabled() and (not auto or Scenario.five) and state.x>0. and cleared and Scenario.phase=="play":
		if Scenario.five:
			if (pos-M).dot(FWD)>4.48 and pos.distance_to(M)<12. and not Scenario.core.state.down:
				get_node("/root/Campaign").advance(self,3)
		else:Scenario.finish("success")
	prompt.visible=waiting>0. and not auto and not Scenario.enabled()

func audit()->void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ok:=true
	for i:int in [-6,0,107,124,212,342,-87,-134,400,700,714,790,885]:
		var q:Vector2=main(i) if i>=-6 else lee[-i]
		var p:=at(q,1.65)
		var state:=""
		for lift:float in [.5,3.6,6.44]:
			var ray:=PhysicsRayQueryParameters3D.create(p,Vector3(M.x,280.66+lift,M.y),4294967295,[player.get_rid()])
			var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
			state+="+" if hit.is_empty() else "-"
		print("VIS ",i," foot / mid / tip ",state," y=",ground_y(q)," d=",q.distance_to(M))
		if (state.ends_with("+"))!=(i>=-6 and i!=212):ok=false
	for test:int in [0,1,2,3,4]:
		reset()
		var peak:=0;var max_s:=0.
		for j in 3600:
			var t:=j/60.
			var s:float=[709.,697.+4.6*t,710.-2.3*t if t<10. else 687.+2.3*(t-10.),714.,753.+10.*sin(t)][test]
			if test==3 and j==500:take_weather(2)
			weather(1./60.,s,.5,false)
			if skyline.visible_distance<=5.:peak+=1
			if skyline.visible_distance<25.:max_s=maxf(max_s,s)
		print("CLOUD ",test," peak_s=",peak/60.," last_section_under25=",max_s," triggers=",event_count," clear=",event_t<0.," manual=",manual)
		ok=ok and event_count==1 and max_s<760. and event_t<0.
	get_tree().quit(0 if ok else 5)

func capture(dir:String)->void:
	prompt.hide()
	var horizon:=Vector3(687,285.9,-905)
	var shots:Array=[
		["Gate",GATE-FWD*6.,horizon,0.],
		["A-lip",main(121),horizon,-.275],
		["A-down",main(133),horizon,-.275],
		["B",main(235),at(main(260).lerp(lee[21],.50),1.13),-.164],
		["C1",main(342),horizon,-.113],
		["C2",lee[134],at(lee[161],1.8),-.088],
		["D",main(400),horizon,-.079],
		["E",main(609),at(main(643),3.8),-.044],
		["F-before",main(715),horizon,-.392],
		["F-cloud",main(715),horizon,-.392],
		["G",main(882),horizon,-.144],
		["H",M-FWD*3.9+LAT*.53,Vector3(687,282.45,-905),.035],
		["H-rig",Vector2(678.50,-899.32),Vector3(687,283.6,-905),-.072]]
	for shot in shots:
		var id:String=shot[0]
		player.position=at(shot[1]);player.rotation.y=0.
		camera.look_at(shot[2]);camera.rotation.x+=float(shot[3])
		skyline.flow(0.,.72,1. if id=="F-cloud" else 0.,1. if id.begins_with("F-") or id=="E" else 0.)
		for j in 6:await RenderingServer.frame_post_draw
		var img:=get_viewport().get_texture().get_image()
		print("FRAME ",id," ",img.get_size()," ",img.save_png(dir.path_join(id+".png")))
		img.resize(800,450,Image.INTERPOLATE_LANCZOS)
		img.save_jpg(dir.path_join(id+"-small.jpg"),.90)
	get_tree().quit()

func _exit_tree()->void:
	for voice in [wind,feet,ring]:
		voice.stop()
