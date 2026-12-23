extends Node3D

const Outfit=preload("res://characters/Outfit.gd")
const Rainwear=preload("res://characters/Rainwear.gd")
var dark:StandardMaterial3D
var seam:StandardMaterial3D
var metal:StandardMaterial3D
var body:Node3D
var gear:={}
var first_person:=false
var stride:=0.
var elapsed:=0.
var phase:=0.
var target_speed:=0.
var on_ground:=true
var selected:="balanced"
var last_equipped:Dictionary={}
var last_inventory:Dictionary={}
var skeleton:Skeleton3D
var actor:Node3D
var skin:MeshInstance3D
var trek_mesh:Mesh
var hat:StandardMaterial3D
var scarf:StandardMaterial3D
var player:AnimationPlayer
var textile:ShaderMaterial
var mask:Node3D
var pack:Node3D
var pole:Node3D
var second:Node3D
var joint_ids:={}
var ready_pose:={}
var burden:=0.
var gait:Animation
var jacket:ShaderMaterial
var tucked_hair:StandardMaterial3D
var thighs:Array[Node3D]=[]
static var boot_mesh:ArrayMesh
var gait_height:=[0.,0.]

static func mat(color:Color,rough:float=.88)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=rough
	return m

static func fabric(color:Color,grain:float,rough:float=.88)->StandardMaterial3D:
	var m:=mat(color,rough)
	var n:=FastNoiseLite.new()
	n.frequency=.68
	n.fractal_octaves=2
	var t:=NoiseTexture2D.new()
	t.width=128
	t.height=128
	t.seamless=true
	t.as_normal_map=true
	t.bump_strength=grain
	t.noise=n
	m.vertex_color_use_as_albedo=true
	m.normal_enabled=true
	m.normal_texture=t
	m.uv1_scale=Vector3(5.,4.,1.)
	return m

static func tape(parent:Node3D,m:Material,a:Vector3,b:Vector3,w:float,d:float)->MeshInstance3D:
	var v:=box(parent,m,(a+b)*.5,Vector3(w,a.distance_to(b)+.001,d))
	v.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return v

static func pivot(parent:Node3D,label:String,p:Vector3)->Node3D:
	var n:=Node3D.new()
	n.name=label
	parent.add_child(n)
	n.position=p
	return n

static func mesh(parent:Node3D,shape:Mesh,m:Material,p:Vector3,angles:Vector3=Vector3.ZERO)->MeshInstance3D:
	var v:=MeshInstance3D.new()
	v.mesh=shape
	v.material_override=m
	parent.add_child(v)
	v.position=p
	v.rotation=angles
	return v

static func ball(parent:Node3D,m:Material,p:Vector3,size:Vector3)->MeshInstance3D:
	var g:=SphereMesh.new()
	g.radial_segments=18
	g.rings=10
	var n:=mesh(parent,g,m,p)
	n.scale=size
	return n

static func box(parent:Node3D,m:Material,p:Vector3,size:Vector3,r:Vector3=Vector3.ZERO)->MeshInstance3D:
	var g:=BoxMesh.new()
	g.size=size
	return mesh(parent,g,m,p,r)

static func bar(parent:Node3D,m:Material,a:Vector3,b:Vector3,r:float,tip:float=-1.0)->MeshInstance3D:
	var g:=CylinderMesh.new()
	g.top_radius=r if tip<0.0 else tip
	g.bottom_radius=r
	g.height=a.distance_to(b)
	g.radial_segments=20
	var v:=mesh(parent,g,m,(a+b)*.5)
	v.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return v

# Each ring: height, half width, half depth, fore/aft offset.
static func garment(parent:Node3D,m:Material, rows:Array, p:Vector3=Vector3.ZERO)->MeshInstance3D:
	# Sample more densely near compression folds, keep a shared normal at the UV seam.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[Vector4]=[]
	for j in rows.size()-1:
		var start:Vector4=rows[j]
		var end:Vector4=rows[j+1]
		var count:=maxi(1,ceili(absf(end.x-start.x)/.012))
		for k in count:rings.append(start.lerp(end,float(k)/count))
	rings.append(rows.back())
	const N:=40
	var points:=PackedVector3Array()
	var occlusion:=PackedFloat32Array()
	var tall:=rings[-1].x-rings[0].x>.152
	for row in rings:
		var y:=row.x
		for i in N:
			var a:=i*TAU/N
			var t:=cos(a)
			var u:=sin(a)
			var f:=y*92.+t*3.+sin(4.*a+y*21.)*1.3
			var fold:=sin(f)*.019+sin(1.91*f+.4)*.011+sin(7.*a+y*30.)*.019
			var pleat:=sin(11.*a+1.6*sin(y*17.+a))*.014
			var sh:=1.+(fold+pleat)*(.30 if not tall else (1. if row.y<.1 else .67))
			if u<-.9 and row.y>.1:sh=lerpf(1.,sh,smoothstep(.0,.25,absf(t)))
			var fall:=.93+clampf((sh-1.)*2.8,-.25,.07)
			if row.y>.133 and u<-.45 and y<.45:
				fall*=1.-.35*exp(-pow((absf(row.y*t)-.097)/.027,2.))
			occlusion.append(fall)
			points.append(Vector3(row.y*t*sh,y,row.w+row.z*u*sh))
	for j in rings.size():
		for k in N+1:
			var i:=k%N
			var idx:=j*N+i
			var v:=points[idx]
			var along:=points[mini(j+1,rings.size()-1)*N+i]-points[maxi(j-1,0)*N+i]
			var around:=points[j*N+(i+1)%N]-points[j*N+(i+N-1)%N]
			var n:=along.cross(around).normalized()
			var ao:=occlusion[idx]
			st.set_normal(n)
			st.set_uv(Vector2(float(k)/N,(v.y-rings[0].x)*3.1))
			st.set_color(Color(ao,ao,ao))
			st.add_vertex(v)
			if j>0 and k>0:
				var z:=j*(N+1)+k
				for index in [z-N-2,z-N-1,z-1,z-N-1,z,z-1]:st.add_index(index)
	return mesh(parent,st.commit(),m,p)

static func webbing(parent:Node3D,m:Material,path:Array,width:float,across:=Vector3.RIGHT)->MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset:=across.normalized()*width*.5
	var length:=0.
	for i in path.size()-1:
		var a:Vector3=path[i]
		var b:Vector3=path[i+1]
		var seg:=a.distance_to(b)
		for side:float in [-1.,1.]:
			for xy:Vector2 in [Vector2(-1,0),Vector2(1,0),Vector2(-1,1),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
				st.set_normal((b-a).normalized().cross(across).normalized()*side)
				st.set_uv(Vector2(xy.x*.5+.5,(length+xy.y*seg)/.14))
				st.add_vertex(a.lerp(b,xy.y)+offset*xy.x*side)
		length+=seg
	return mesh(parent,st.commit(),m,Vector3.ZERO)

func cinch(parent:Node3D,web:Material,p:Vector3,w:float)->void:
	box(parent,dark,p,Vector3(w,.031,.013))
	box(parent,web,p+Vector3(0,.004,.007),Vector3(w*.76,.008,.003))
	box(parent,metal,p+Vector3(0,-.009,.007),Vector3(w*.70,.003,.003))

# Both bags gather under the webbing; the flared caps are not solid pipe ends.
func stuff_sack(pack:Node3D,label:String,p:Vector3,half:float,r:float,dye:String,tilt:float)->Node3D:
	var sack:=pivot(pack,label,p)
	sack.rotation=Vector3(.04,.04*tilt,tilt)
	var shell:=fabric(Color(dye),.32,.86)
	var rows:=[]
	for a:Vector2 in [Vector2(-1,.01),Vector2(-.994,.57),Vector2(-.957,.81),Vector2(-.91,.91),Vector2(-.79,.97),Vector2(-.66,.94),Vector2(-.615,.82),Vector2(-.49,.82),Vector2(-.43,.96),Vector2(-.23,1.0),Vector2(.04,1.03),Vector2(.31,1.02),Vector2(.43,.94),Vector2(.49,.82),Vector2(.615,.82),Vector2(.67,.94),Vector2(.78,1.),Vector2(.86,.94),Vector2(.925,.91),Vector2(.977,.70),Vector2(1.,.01)]:
		rows.append(Vector4(a.x*half,a.y*r,a.y*r*1.09,.005*sin(a.x*4.)))
	garment(sack,shell,rows).rotation.z=-PI*.5
	for d:float in [-1.,1.]:
		var x:=d*half*.55
		var belt:=[]
		for i in 21:
			var ang:=TAU*i/20.
			belt.append(Vector3(x,cos(ang)*r*.873,sin(ang)*r*.963+.005*sin(d*2.2)))
		webbing(sack,dark,belt,.025)
		cinch(sack,seam,Vector3(x,0,r*.965+.004*d),.035)
		bar(sack,dark,Vector3(half*d*.992,0,0),Vector3(half*d*1.008,0,0),.013,.006)
	return sack


func _ready()->void:
	body=pivot(self,"Body",Vector3.ZERO)
	body.rotation.y=PI
	actor=preload("res://characters/rig/Trek.glb").instantiate()
	body.add_child(actor)
	skeleton=actor.get_node("Armature/Skeleton3D")
	player=actor.get_node("AnimationPlayer")
	gait=player.get_animation("Animation")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play("Animation")
	for i in skeleton.get_bone_count():
		joint_ids[skeleton.get_bone_name(i)]=i
		ready_pose[i]=skeleton.get_bone_rest(i)
	skin=skeleton.get_node("char1")
	trek_mesh=skin.mesh
	var src:StandardMaterial3D=skin.mesh.surface_get_material(0)
	textile=ShaderMaterial.new()
	textile.shader=preload("res://characters/rig/Clothing.gdshader")
	textile.set_shader_parameter("base",src.albedo_texture)
	textile.set_shader_parameter("detail",src.normal_texture)
	textile.set_shader_parameter("full_body",not first_person)
	if first_person:
		# Trim on the bind mesh only. A height discard after skinning cuts raised knees.
		if boot_mesh==null:
			var arrays:=skin.mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var lower:=PackedInt32Array()
			for tri in range(0,indices.size(),3):
				if minf(vertices[indices[tri]].y,minf(vertices[indices[tri+1]].y,vertices[indices[tri+2]].y))<.648:
					lower.append(indices[tri])
					lower.append(indices[tri+1])
					lower.append(indices[tri+2])
			arrays[Mesh.ARRAY_INDEX]=lower
			boot_mesh=ArrayMesh.new()
			boot_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		skin.mesh=boot_mesh
	skin.set_surface_override_material(0,textile)
	if not first_person:
		dark=mat(Color("181f21"))
		metal=mat(Color("7e8a85"),.34)
		seam=mat(Color("545847"))
		mask=pivot(body,"Face",Vector3.ZERO)
		pack=pivot(body,"Cargo",Vector3.ZERO)
		pole=pivot(body,"Stick",Vector3.ZERO)
		face_gear()
		cargo()
		gear.rain_hood=MeshInstance3D.new()
		mask.add_child(gear.rain_hood)
		gear.raincoat=MeshInstance3D.new()
		pack.add_child(gear.raincoat)
		pole_gear()
		second=pole.duplicate()
		body.add_child(second)
		second.scale.x=-1.
		var shades:=pivot(mask,"Glasses",Vector3(0,1.655,.184))
		gear.sunglasses=shades
		bar(shades,dark,Vector3(-.064,.013,.009),Vector3(.064,.013,.009),.004)
		for side in [-1,1]:
			var lens:=ball(shades,mat(Color("332922"),.14),Vector3(side*.041,-.002,.005),Vector3(.081,.049,.016))
			lens.rotation.y=side*.34
			bar(shades,dark,Vector3(side*.008,.015,.017),Vector3(side*.081,.012,-.006),.004)
			bar(shades,dark,Vector3(side*.079,.007,0),Vector3(side*.096,.013,-.114),.005)
		gear.buff_gaiter=garment(mask,fabric(Color("7e4931"),.3),[Vector4(1.52,.113,.118,.088),Vector4(1.535,.108,.129,.086),Vector4(1.56,.109,.122,.092),Vector4(1.58,.102,.126,.091)])
		gear.gaiters=pivot(body,"ShinCovers",Vector3.ZERO)
		for side in [-1,1]:
			var leg:=pivot(gear.gaiters,"Cover",Vector3.ZERO)
			garment(leg,fabric(Color("293835"),.35),[Vector4(.128,.091,.112,.026),Vector4(.179,.084,.093,.017),Vector4(.32,.079,.083,.012),Vector4(.397,.086,.093,.018)])
			bar(leg,dark,Vector3(0,.365,.018),Vector3(0,.387,.018),.089)
			box(leg,metal,Vector3(side*.086,.375,.02),Vector3(.013,.019,.028))
	if first_person:
		# Closed hip and the bottom of the outer layer overlap the skinned trousers.
		jacket=ShaderMaterial.new()
		jacket.shader=preload("res://characters/rig/CloseFabric.gdshader")
		var trouser:=fabric(Color("444a55"),.22)
		var pocket:=fabric(Color("384251"),.28)
		var zipper:=mat(Color("272d36"))
		var pull:=mat(Color("8e8778"),.65)
		for side:float in [-1.,1.]:
			var leg:=pivot(body,"Trouser",Vector3.ZERO)
			thighs.append(leg)
			garment(leg,trouser,[Vector4(-.044,0.,0.,0.),Vector4(-.018,.071,.073,.002),Vector4(.026,.084,.092,.005),Vector4(.05,.094,.095,0.),Vector4(.084,.099,.103,0.),Vector4(.139,.105,.114,.001),Vector4(.166,.11,.113,.001),Vector4(.186,.106,.116,.002),Vector4(.254,.117,.123,.004),Vector4(.36,.113,.122,.009),Vector4(.409,.103,.108,.01),Vector4(.461,.08,.078,.006),Vector4(.484,0,0,.0)])
			var flap:=pivot(leg,"Welt",Vector3(.071*side,.199,.087))
			flap.rotation.y=.67*side
			box(flap,pocket,Vector3.ZERO,Vector3(.087,.099,.011),Vector3(.05,0.,0.))
			box(flap,trouser,Vector3(0.,.033,.009),Vector3(.092,.025,.008))
			box(flap,zipper,Vector3(0.,.018,.01),Vector3(.081,.003,.004))
			box(flap,pull,Vector3(-side*.032,.011,.014),Vector3(.006,.018,.004),Vector3(0.,0.,side*.26))
		var waist:=pivot(body,"Waist",Vector3.ZERO)
		gear.waist=waist
		garment(waist,jacket,[Vector4(.76,0,0,.04),Vector4(.798,.209,.151,.063),Vector4(.858,.218,.165,.064),Vector4(.901,.226,.16,.062),Vector4(.928,.214,.159,.058),Vector4(.96,.224,.164,.059),Vector4(1.05,.228,.161,.051),Vector4(1.132,.215,.13,.038),Vector4(1.18,0,0,0)])
		var trim:=mat(Color("2b3032"))
		gear.belt=pivot(waist,"HipBelt",Vector3.ZERO)
		garment(gear.belt,trim,[Vector4(.944,.222,.169,.061),Vector4(.992,.228,.172,.062)])
		box(gear.belt,trim,Vector3(0,.967,.237),Vector3(.083,.049,.019))
		box(gear.belt,mat(Color("545651")),Vector3(0,.967,.249),Vector3(.048,.028,.006))
	leg_kit()
	set_loadout(selected,last_equipped,last_inventory)

func leg_kit()->void:
	gear.knee_brace=pivot(body,"KneeBraces",Vector3.ZERO)
	gear.crampons=pivot(body,"Grips",Vector3.ZERO)
	var strap:=mat(Color("302f2a"))
	var band:=fabric(Color("262d31"),.43)
	var orange:=mat(Color("c26824"))
	var steel:=mat(Color("989784"),.38)
	for i in 2:
		var knee:=pivot(gear.knee_brace,"Brace",Vector3.ZERO)
		garment(knee,band,[Vector4(-.092,.088,.094,0),Vector4(-.032,.093,.095,.006),Vector4(.013,.095,.096,.011),Vector4(.077,.1,.103,0)])
		for y in [-.077,.031]:bar(knee,strap,Vector3(0,y,.005),Vector3(0,y+.021,.005),.101)
		box(knee,orange,Vector3(.059 if i else -.059,.037,.087),Vector3(.019,.018,.013))
		var boot:=pivot(gear.crampons,"Traction",Vector3.ZERO)
		for side in [-1,1]:
			bar(boot,orange,Vector3(side*.061,-.115,-.045),Vector3(side*.062,-.114,.174),.007)
			for n in 4:
				var p:=Vector3(side*.059,-.114,n*.061-.034)
				bar(boot,steel,p,p-Vector3.UP*.025,.009,.002)
		for z in [.046,.149]:
			bar(boot,orange,Vector3(-.061,-.108,z),Vector3(0.,.024-z*.43,z),.008)
			bar(boot,orange,Vector3(.061,-.108,z),Vector3(0.,.024-z*.43,z),.008)

func align_kit()->void:
	if not (gear.knee_brace.visible or gear.crampons.visible):return
	for i in 2:
		var prefix:="Right" if not i else "Left"
		var knee:Vector3=skeleton.get_bone_global_pose(joint_ids[prefix+"Leg"]).origin*.01
		var heel:Vector3=skeleton.get_bone_global_pose(joint_ids[prefix+"Foot"]).origin*.01
		var foot_index:int=joint_ids[prefix+"Foot"]
		var delta_rot:=skeleton.get_bone_global_pose(foot_index).basis*skeleton.get_bone_global_rest(foot_index).basis.inverse()
		var brace:Node3D=gear.knee_brace.get_child(i)
		brace.position=knee
		brace.basis=Basis(Quaternion(Vector3.UP,(knee-heel).normalized()))
		var tread:Node3D=gear.crampons.get_child(i)
		tread.position=heel
		tread.basis=delta_rot.orthonormalized()*Basis(Vector3.UP,-.21 if i==0 else .23)


func face_gear()->void:
	hat=fabric(Color("323736"),.45)
	scarf=fabric(Color("292f30"),.48)
	var amber:=mat(Color("d07629"),.63)
	garment(mask,hat,[Vector4(1.685,.101,.122,.077),Vector4(1.703,.105,.125,.077),Vector4(1.73,.103,.124,.077),Vector4(1.757,.094,.118,.077),Vector4(1.784,.08,.096,.075),Vector4(1.805,.061,.071,.071),Vector4(1.816,.028,.038,.065),Vector4(1.82,.001,.001,.065)])
	garment(mask,dark,[Vector4(1.691,.104,.126,.076),Vector4(1.697,.107,.128,.076),Vector4(1.734,.106,.126,.076),Vector4(1.74,.102,.125,.076)])
	# Wind gaiter fits below the eyes. Extra fabric gathers at the jacket collar.
	gear.collar=pivot(mask,"Collar",Vector3.ZERO)
	var c:=garment(gear.collar,scarf,[Vector4(1.44,.077,.088,.089),Vector4(1.48,.092,.099,.083),Vector4(1.505,.106,.114,.084),Vector4(1.514,.11,.121,.086),Vector4(1.527,.101,.113,.088),Vector4(1.538,.104,.121,.089),Vector4(1.549,.101,.113,.087),Vector4(1.558,.102,.121,.087),Vector4(1.571,.097,.122,.086),Vector4(1.592,.098,.129,.085),Vector4(1.605,.10,.127,.083),Vector4(1.621,.099,.124,.081),Vector4(1.628,.101,.127,.084)])
	var arrays:=c.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v:=verts[i]
		var top:=smoothstep(1.56,1.628,v.y)
		var nose:=exp(-pow(v.x/.034,2.))*smoothstep(.11,.19,v.z)
		v.z+=nose*top*.014
		v.y+=top*(nose*.014-.009)
		verts[i]=v
	arrays[Mesh.ARRAY_VERTEX]=verts
	var shaped:=ArrayMesh.new()
	shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	c.mesh=shaped
	var line_trim:=[]
	for i in 19:
		var a:=-1.12+i*.124
		var x:=.101*sin(a)
		var n:=exp(-pow(x/.034,2.))
		line_trim.append(Vector3(x,1.617+n*.014,.086+.127*cos(a)+n*.014))
	webbing(gear.collar,dark,line_trim,.005,Vector3.UP)
	gear.high_neck=pivot(mask,"FleeceCollar",Vector3.ZERO)
	garment(gear.high_neck,fabric(Color("617655"),.66),[
		Vector4(1.411,.139,.13,.062),Vector4(1.452,.131,.133,.073),
		Vector4(1.474,.12,.13,.081),Vector4(1.486,.116,.13,.082),
		Vector4(1.491,.122,.132,.082),Vector4(1.512,.114,.128,.084),
		Vector4(1.53,.117,.129,.084),Vector4(1.529,.101,.11,.084)])
	var binding:=fabric(Color("2c3e37"),.5)
	garment(gear.high_neck,binding,[Vector4(1.522,.118,.131,.084),Vector4(1.532,.117,.131,.084)])
	tape(gear.high_neck,binding,Vector3(0,1.414,.196),Vector3(0,1.531,.219),.013,.008)
	box(gear.high_neck,metal,Vector3(.001,1.503,.219),Vector3(.009,.026,.006))
	var lamp:=pivot(mask,"HeadlampSocket",Vector3(0,1.721,.203))
	gear.headlamp=lamp
	garment(lamp,mat(Color("484d49")),[Vector4(-.013,.11,.131,-.128),Vector4(.012,.109,.13,-.128)])
	garment(lamp,amber,[Vector4(.005,.111,.132,-.128),Vector4(.007,.111,.132,-.128)])
	box(lamp,dark,Vector3.ZERO,Vector3(.073,.035,.033))
	box(lamp,amber,Vector3(0,.018,.004),Vector3(.023,.005,.016))
	for i in 3:bar(lamp,[metal,dark,mat(Color("e8e1c4"),.24)][i],Vector3(.009,0,.016+.003*i),Vector3(.009,0,.019+.003*i),.016-.003*i)
	box(lamp,metal,Vector3(-.021,0,.018),Vector3(.012,.018,.003))

func cargo()->void:
	gear.tent=stuff_sack(pack,"Tent",Vector3(0,1.609,-.164),.24,.065,"a47343",.025)
	gear.sleeping_bag=stuff_sack(pack,"Roll",Vector3(0,.976,-.169),.236,.092,"944221",-.02)
	for k in ["tent","sleeping_bag"]:gear[k].rotation.y=PI
	var bottle:=pivot(pack,"Flask",Vector3(-.179,1.142,-.139))
	gear.water=bottle
	bar(bottle,mat(Color("326978"),.36),Vector3.ZERO,Vector3(0,.148,0),.037)
	bar(bottle,metal,Vector3(0,.148,0),Vector3(0,.165,0),.037,.025)
	bar(bottle,dark,Vector3(0,.165,0),Vector3(0,.188,0),.029)
	for y in [.008,.09]:
		bar(bottle,dark,Vector3(0,y,0),Vector3(0,y+.021,0),.039)
	gear.strap=pivot(pack,"ChestStrap",Vector3.ZERO)
	for s in [-1.,1.]:
		var x:float=.11*s
		webbing(gear.strap,dark,[Vector3(x,1.356,.179),Vector3(x*.74,1.35,.192),Vector3(0,1.35,.20)],.018,Vector3.UP)
		box(gear.strap,seam,Vector3(x,1.35,.185),Vector3(.028,.026,.012))
	box(gear.strap,dark,Vector3(0,1.35,.203),Vector3(.046,.026,.012))
	box(gear.strap,mat(Color("d6742c")),Vector3(0,1.35,.21),Vector3(.018,.013,.004))

func pole_gear()->void:
	gear.pole=pole
	var glove_scene:=preload("res://characters/rig/Grip.glb").instantiate()
	pole.add_child(glove_scene)
	var glove:MeshInstance3D=glove_scene.get_node("Glove")
	glove.rotation.y=PI
	glove.set_blend_shape_value(1,1.)
	var glove_m:=mat(Color("787976"))
	glove_m.vertex_color_use_as_albedo=true
	glove.material_override=glove_m
	var handle:=pivot(pole,"Pole",Vector3(.041,0,.089))
	bar(handle,dark,Vector3(0,-1.17,0),Vector3(0,-.052,0),.005,.009)
	bar(handle,mat(Color("b95425")),Vector3(0,-.46,0),Vector3(0,-.13,0),.01)
	bar(handle,mat(Color("865738")),Vector3(0,-.082,0),Vector3(0,.064,0),.018)
	bar(handle,dark,Vector3(0,.055,0),Vector3(0,.078,0),.02)
	bar(handle,dark,Vector3(0,-1.082,0),Vector3(0,-1.075,0),.028)

func set_loadout(character_id:String,equipped:Dictionary,inventory:Dictionary)->void:
	selected=character_id
	last_equipped=equipped.duplicate()
	last_inventory=inventory.duplicate()
	if not body:return
	var frame:float={"light":.94,"heavy":1.064,"nimble":.926}.get(selected,1.)
	var compact:=selected=="nimble"
	body.scale=Vector3(frame,.916 if compact else 1.+(frame-1.)*.53,frame)
	for k in ["knee_brace","crampons"]:gear[k].visible=inventory.has(k)
	align_kit()
	var cut:=Outfit.cut(equipped)
	var loft:float=Outfit.LOFT[cut]+Outfit.padding(equipped)
	if first_person:
		gear.waist.scale=Vector3(.91,1.,.94) if compact else Vector3.ONE
		gear.belt.visible=cut<Outfit.Cut.FILM
		gear.belt.scale=Vector3(1.+loft*4.6,1.,1.+loft*3.8)
		Outfit.dress(jacket,equipped)
		return
	# Both full-body meshes bind to the same skeleton. Surface 1 is braided hair.
	skin.mesh=preload("res://characters/rig/XuNing.res") if compact else trek_mesh
	skin.set_surface_override_material(0,textile)
	if compact:
		# Keep the braids inside the rain hood without changing the shared skin.
		if not tucked_hair:
			tucked_hair=mat(Color.TRANSPARENT)
			tucked_hair.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		skin.set_surface_override_material(1,tucked_hair if cut>=Outfit.Cut.FILM else null)
	gear.strap.position.z=(.012 if compact else 0.)+maxf(loft,.68*loft)+(.008 if cut==Outfit.Cut.DOWN else 0.)
	gear.strap.scale.x=(.91 if compact else 1.)+loft*4.8
	gear.collar.position.y=.009 if compact else 0.
	hat.albedo_color=Color({"heavy":"ae6426","light":"38557a","nimble":"237672"}.get(selected,"323736"))
	scarf.albedo_color=Color({"heavy":"3e362b","light":"23374a","nimble":"183944"}.get(selected,"292f30"))
	for item in ["headlamp","water","tent","sleeping_bag"]:
		gear[item].visible=inventory.get(item,0)>0
	gear.pole.visible=false
	second.visible=gear.pole.visible
	for k in ["sunglasses","buff_gaiter","gaiters"]:gear[k].visible=k in equipped.values()
	burden=.6*float(gear.tent.visible)+.4*float(gear.sleeping_bag.visible)
	var layer:String=Outfit.IDS[cut]
	for k in ["shell","down","fleece"]:gear[k]={"visible":k==layer}
	gear.high_neck.visible=cut==Outfit.Cut.FLEECE
	gear.raincoat.visible=cut>=Outfit.Cut.FILM
	gear.rain_hood.visible=gear.raincoat.visible
	if gear.raincoat.visible:
		var thin:=cut==Outfit.Cut.FILM
		Rainwear.fit(gear.raincoat,thin,false,gear.tent.visible,Outfit.padding(equipped))
		Rainwear.fit(gear.rain_hood,thin,true,false,0.)
	textile.set_shader_parameter("pattern",Outfit.pattern(skin.mesh))
	Outfit.dress(textile,equipped)
	textile.set_shader_parameter("holding",gear.pole.visible)
	textile.set_shader_parameter("load_size",clampf(inventory.size()/10.+.28*burden,0.,1.2))
	_pose()

func set_motion(speed_mps:float,grounded:bool)->void:
	target_speed=maxf(speed_mps,0.)
	on_ground=grounded

# Reuse the walking skeleton. The bike faces -Z, the character rig faces +Z.
func ride_pose(bike:Node3D)->void:
	var frame:=body.global_transform.affine_inverse()*bike.global_transform
	var forward:=frame.basis.orthonormalized()*Basis(Vector3.UP,PI)
	var pelvis:=skeleton.get_bone_global_rest(joint_ids.Hips)
	var seat:=Vector3(0.,.995+.28*(body.scale.y-1.),.235)
	var hips:=skeleton.get_bone_global_rest(joint_ids.RightUpLeg).origin.lerp(
		skeleton.get_bone_global_rest(joint_ids.LeftUpLeg).origin,.5)*.01
	var shift:=frame*seat-hips
	pelvis.origin+=shift*100.
	skeleton.set_bone_global_pose(joint_ids.Hips,pelvis)
	gear.waist.position=shift
	for i in 2:
		var side:=1. if i else -1.
		var platform:Node3D=bike.crank.pedals[1-i]
		var contact:=body.to_local(platform.to_global(Vector3.UP*.01))
		# Roll around the ball of the foot as the heel rises on recovery.
		var lift:float=.04-.08*side*bike.crank.basis.y.z
		var shoe:=forward*Basis(Vector3.RIGHT,lift)*Basis(Vector3.UP,-side*.22)
		var ankle:=contact-shoe*Vector3(side*.022,-.147,.09)
		_pose_leg(i,shift,ankle,forward*Vector3(side*.13,0.,1.),shoe)
	align_kit()

# Solve both legs against the walking surface. The planted part of each step
# moves backwards by the distance travelled, then the heel lifts on recovery.
func trail_pose(cycle:float,amount:float,run:float,direction:Vector3,period:float,world:Node,dt:float,seated:=0.,crouched:=0.,sliding:=false)->void:
	if not visible:return
	var hips:int=joint_ids.Hips
	var pelvis:=skeleton.get_bone_global_rest(hips)
	var sink:=(.059+.036*run+.017*cos(2.*cycle-.54))*amount
	var shift:=Vector3(.021*sin(cycle)*amount,-sink-.59*seated-.345*crouched,.024*run-.09*crouched)
	pelvis.origin+=shift*100.
	skeleton.set_bone_global_pose(hips,pelvis)
	if first_person:gear.waist.position=shift
	for i in 2:
		var side:=1. if i==1 else -1.
		var key:="Left" if i==1 else "Right"
		var c:=skeleton.get_bone_global_rest(joint_ids[key+"Foot"])
		var t:=fposmod(cycle/TAU+(.5 if i==0 else 0.),1.)
		var plant:=lerpf(.51,.318,run)
		var swing:=maxf(0.,(t-plant)/(1.-plant))
		var travel:=period*(plant*.5-t+smoothstep(0.,1.,swing))
		var rise:=sin(PI*swing)
		var goal:=Vector3(side*.11,.147,.063)-direction*travel
		goal.x=side*maxf(.088,goal.x*side)
		var contact:=body.to_global(goal)
		var dh:=float(world.ground_y(Vector2(contact.x,contact.z)))-global_position.y
		gait_height[i]=move_toward(gait_height[i],clampf(dh,-.19,.24),dt*2.6)
		goal=c.origin*.01+(goal-c.origin*.01)*amount
		goal.y+=clampf(float(gait_height[i]),-.12,.08)*amount+rise*(.104+.13*run)*amount
		var folded:=Vector3(side*.15,.165,.774) if sliding else Vector3(side*.032,.16+.055*i,.414+.076*i)
		goal=goal.lerp(folded,seated)
		var hint:=Vector3(side*(.09+seated*(.08 if sliding else 1.81)),seated*.72,1.)
		var roll:=-.84*seated+((.48+.33*run)*sin(swing*TAU)*rise-.09*cos(t*TAU))*amount
		_pose_leg(i,shift,goal,hint,Basis(Vector3.RIGHT,roll)*Basis(Vector3.UP,-side*.14*amount))
	align_kit()

func _pose_leg(i:int,shift:Vector3,goal:Vector3,hint:Vector3,shoe:Basis)->void:
	var key:="Left" if i==1 else "Right"
	var thigh:int=joint_ids[key+"UpLeg"]
	var shin:int=joint_ids[key+"Leg"]
	var boot:int=joint_ids[key+"Foot"]
	var a:=skeleton.get_bone_global_rest(thigh)
	var b:=skeleton.get_bone_global_rest(shin)
	var c:=skeleton.get_bone_global_rest(boot)
	var upper:Vector3=(b.origin-a.origin)*.01
	var lower:Vector3=(c.origin-b.origin)*.01
	var hip:=a.origin*.01+shift
	var axis:=(goal-hip).normalized()
	var length:=clampf(hip.distance_to(goal),.24,upper.length()+lower.length()-.002)
	var along:=(length*length+upper.length_squared()-lower.length_squared())/(2.*length)
	var offset:=sqrt(maxf(0.,upper.length_squared()-along*along))
	var knee:=hip+axis*along+hint.slide(axis).normalized()*offset
	var ankle:=hip+axis*length
	if first_person:
		thighs[i].position=knee
		thighs[i].basis=Basis(Quaternion(Vector3.UP,(hip-knee).normalized()))
	a.origin=hip*100.
	b.origin=knee*100.
	c.origin=ankle*100.
	a.basis=Basis(Quaternion(upper.normalized(),(knee-hip).normalized()))*a.basis
	b.basis=Basis(Quaternion(lower.normalized(),(ankle-knee).normalized()))*b.basis
	c.basis=shoe*c.basis
	skeleton.set_bone_global_pose(thigh,a)
	skeleton.set_bone_global_pose(shin,b)
	skeleton.set_bone_global_pose(boot,c)

func _process(dt:float)->void:
	if first_person or not visible:return
	elapsed+=dt
	stride=move_toward(stride,clampf(target_speed/1.15,0.,1.) if on_ground else 0.,dt*4.)
	phase=fposmod(phase+dt*target_speed/1.61,1.)
	_pose()

func bend(id:String,v:Vector3)->void:
	var idx:int=joint_ids[id]
	var base:=skeleton.get_bone_global_rest(idx).basis.orthonormalized()
	var local:=base.inverse()*Basis.from_euler(v)*base
	skeleton.set_bone_pose_rotation(idx,(ready_pose[idx].basis*local).orthonormalized().get_rotation_quaternion())

func _pose()->void:
	if stride>.001:
		player.seek(phase*gait.length,true)
		for i in ready_pose:
			var rest:Transform3D=ready_pose[i]
			var pose:=rest.interpolate_with(skeleton.get_bone_pose(i),stride)
			skeleton.set_bone_pose(i,pose)
	else:skeleton.reset_bone_poses()
	align_kit()
	if first_person:return
	var breath:=sin(elapsed*1.85)
	bend("Spine01",Vector3(.111+burden*.062+.009*breath,.028*(1.-stride),.022*(1.-stride)))
	bend("Head",Vector3(.015-.04*burden,.04*sin(elapsed*.65),-.012))
	var waving:=-sin(phase*TAU)*stride
	if gear.raincoat.visible:gear.raincoat.material_override.set_shader_parameter("swing",waving)
	var armed:bool=gear.pole.visible
	for s in [-1,1]:
		var prefix:="Right" if s<0 else "Left"
		var swing:float=s*waving
		var reach:=(-.055 if s<0 else .105)*(1.-stride)
		bend(prefix+"Arm",Vector3((-.06 if armed else .10)+reach*.32+swing*(.34 if armed else .33),s*.04,-s*(.25 if armed else .38)))
		bend(prefix+"ForeArm",Vector3((-1.03+.08*s+.14*swing if armed else -.39-.09*absf(swing)),s*.065,-s*.048))
	attach(mask,"Head")
	attach(pack,"Spine")
	for side in [-1,1]:
		var prefix:="Right" if side<0 else "Left"
		if gear.gaiters.visible and joint_ids.has(prefix+"Leg") and joint_ids.has(prefix+"Foot"):
			var leg_axis:Transform3D=skeleton.get_bone_global_pose(joint_ids[prefix+"Leg"])
			var root:Vector3=leg_axis.origin*.01
			var ankle:Vector3=skeleton.get_bone_global_pose(joint_ids[prefix+"Foot"]).origin*.01
			var cover:Node3D=gear.gaiters.get_child(0 if side<0 else 1)
			cover.basis=Basis(Quaternion(Vector3.UP,(root-ankle).normalized()))
			cover.position=ankle-cover.basis.y*.11
		if not armed:continue
		var grip:Node3D=pole if side<0 else second
		grip.position=skeleton.get_bone_global_pose(joint_ids[prefix+"Hand"]).origin*.01
		var stick:=grip.get_node("Pole") as Node3D
		stick.rotation.x=.12+.34*side*waving
		stick.rotation.z=-.046
		var swing_lift:=.058*maxf(0.,side*cos(phase*TAU))*stride
		stick.scale.y=maxf(.1,(grip.position.y-swing_lift)/(1.17*cos(stick.rotation.x)))

func attach(node:Node3D,key:String)->void:
	var i:int=joint_ids[key]
	var d:=skeleton.get_bone_global_pose(i)*skeleton.get_bone_global_rest(i).affine_inverse()
	d.origin*=.01
	node.transform=d
