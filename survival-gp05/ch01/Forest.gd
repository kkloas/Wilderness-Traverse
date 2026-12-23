extends Node3D

# X/Z in game metres, with original fictional relative elevations.
# The first bend rounds the bank before the boundary notice. The fork is
# also the anchor for the upper shortcut, independent of approach density.
const FORK_INDEX := 14
const PATH := [
	Vector3(0,0,95),Vector3(0,.8,86),Vector3(-3.07,1.7,78),Vector3(-2.2,2.4,71),
	Vector3(-.75,3.25,63),Vector3(0,4.1,55),Vector3(0,4.85,48),Vector3(2,5.35,40),
	Vector3(5.6,6.35,31),Vector3(5.9,7.26,21),Vector3(4.7,8.25,11),Vector3(5.1,9.26,2),
	Vector3(10,12.2,-18),Vector3(17,14.8,-39),Vector3(21,16,-48),
	Vector3(22,25,-105),Vector3(75,41,-142),Vector3(111,53,-111),Vector3(106,62,-79),Vector3(94,66,-34),Vector3(79,70,2),
	# Traverse above the hollow, then wrap around the second shoulder.
	Vector3(99,74.8,13.5),Vector3(122.6,80.6,25.4),Vector3(141,86.6,39.4),Vector3(155,92,58),
	Vector3(166,94.2,53.3),Vector3(177,96.9,42),Vector3(192,100,29),Vector3(221,105,-10),Vector3(244,106,-49),Vector3(264,108,-83)]
const Cross=preload("res://Crossing.gd")
const STEP := 1.5
const ORIGIN := Vector2(-90,-229)
const NX := 296
const NZ := 263
const FORK_A := Vector2(17,-39)
const FORK_B := Vector2(21,-48)
const FORK_C := Vector2(22,-65)
const FORK_M := Vector2(11,-49)
const LOG_P := Vector2(28,-48)
const CAMP := Vector2(264,-83)
const LOOK := Vector2(79,2)
const SIGHTS:=[
	["window","林窗回望",LOOK,10.,"从树隙回望倒木岔口"],
]
const EXIT := Vector2(273,-94)
const CAMP_E := Vector2(268.4,-83.)
const CAMP_NE := Vector2(271.,-86.)
var terrain_noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var h := PackedFloat32Array()
var col := PackedColorArray()
var player := CharacterBody3D.new()
var camera := Camera3D.new()
var world := Environment.new()
var sun := DirectionalLight3D.new()
var prompt := Label.new()
var audio := AudioStreamPlayer3D.new()
var feet := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var length := PackedFloat32Array()
var timed := false
var auto_route: Array[Vector3]=[]
var auto_idx := 1
var auto_branch := false
var auto_elapsed := 0.0
var auto_stall := 0.0
var last_dist := INF
var cleared := false
var fog_started := false
var fog_timer := -1.0
var crown:ShaderMaterial
var highland := preload("res://ch01/env/Highland.gd").new()
var boot_pos := Vector3.ZERO
var foot_time := 0.0
var batches := {}
var trunk_mats : Array[StandardMaterial3D]=[]
var canopy_mats : Array[StandardMaterial3D]=[]
var rock_mat: StandardMaterial3D
var wet: StandardMaterial3D
var look_target := Vector3.ZERO
var root_marker := Node3D.new()
var support := StaticBody3D.new()
var shortcut:=preload("res://ch01/RootPath.gd").new()

func p2(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func seg(p:Vector2,a:Vector2,b:Vector2)->Vector2:
	var ab := b-a
	var t := clampf((p-a).dot(ab)/ab.length_squared(),0,1)
	return Vector2(p.distance_to(a+ab*t),t)

func field(p:Vector2)->Vector3:
	var sample:=shortcut.field(p,main_field(p))
	if Cross.forest_edge(p)<40.:sample.y=minf(sample.y,Cross.gap(p,Cross.MAIN))
	return sample

# During construction the source height is supplied for each grid vertex.
# Later queries sample the final mesh, including the shortcut and camp seam.
func main_field(p:Vector2,source:=INF)->Vector3:
	var d := INF
	var py := 0.
	var along := 0.
	for i in range(1,PATH.size()):
		var a:Vector3=PATH[i-1]
		var b:Vector3=PATH[i]
		var q := seg(p,p2(a),p2(b))
		if q.x<d:
			d=q.x
			py=lerpf(a.y,b.y,q.y)
			along=lerpf(length[i-1],length[i],q.y)
	var q0 := seg(p,FORK_A,FORK_M)
	var q1 := seg(p,FORK_M,FORK_C)
	var fd := minf(q0.x,q1.x)
	if fd<d:
		d=fd
		py=lerpf(14.8,18.7,(q0.y*.5 if q0.x<q1.x else .5+q1.y*.5))
	if source==INF:return Vector3(ground_y(p),d,along)
	var raw := .30*p.x-.087*p.y+5.8+terrain_noise.get_noise_2dv(p)*15.
	# A drained gully slopes below B and creates the look-back from D.
	var g := p.distance_to(Vector2(30.+.22*(p.y+48.),p.y))
	var cut := (1.-smoothstep(3.,28.,g))*16.*smoothstep(-93.,-62.,p.y)*(1.-smoothstep(-15.,27.,p.y))
	raw-=cut
	var local_y := py + terrain_noise.get_noise_2d(p.x*3.,p.y*3.)*minf(1.7,d*.46)
	var blend := smoothstep(lerpf(2.6,1.42,smoothstep(30.,100.,along)),20.,d)
	var y := lerpf(local_y,raw,blend)
	# Preserve the log recess, climbing stones, and the full chapter transfer.
	# Elsewhere the tread cuts across a continuous measured valley side.
	var weight:=smoothstep(52.,83.,p.distance_to(EXIT))
	weight*=smoothstep(11.,28.,p.distance_to(LOG_P))
	if shortcut.bounds.grow(16.).has_point(p):
		weight*=smoothstep(4.6,17.,shortcut.nearest(p).x)
	if weight>0.:
		var entrance:=smoothstep(-34.,-12.,p.y)*(1.-smoothstep(18.,40.,p.x))
		var shoulder:=1.86+1.94*entrance*(1.-smoothstep(5.,13.,absf(p.y-75.)))
		var relief:=terrain_noise.get_noise_2d(p.x*1.8,p.y*1.8)
		var tread:=lerpf(local_y,py+.08*minf(d,1.)*relief,entrance)
		var free:=maxf(0.,d-shoulder)
		var bank:=1.16*free
		var rock:=source+relief*minf(1.65,free*.58)
		var cut_y:=tread+clampf(rock-tread,-bank,bank)*smoothstep(.0,2.19,free)
		# Return to the uncut hillside beyond the reach of the trail.
		cut_y=lerpf(cut_y,rock,smoothstep(13.,33.,d))
		# Both notice posts rest on one short landing beside a single tread.
		var pad:=(1.-smoothstep(1.68,3.6,absf(p.y-52.)))*(1.-smoothstep(2.8,5.2,absf(p.x-3.)))
		cut_y=lerpf(cut_y,4.44+.093*(52.-p.y),pad)
		y=lerpf(y,cut_y,weight)
	# Terrace and exit formed in-place; they aren't physics platforms.
	var cp := p-CAMP
	var terrace := maxf(absf(cp.x)/6.9,absf(cp.y)/9.2)
	y=lerpf(y,108.,1.-smoothstep(.85,1.45,terrace))
	y=lerpf(y,109.+(CAMP.y-p.y)*.06,1.-smoothstep(2.,6.5,minf(seg(p,CAMP,CAMP_E).x,minf(seg(p,CAMP_E,CAMP_NE).x,seg(p,CAMP_NE,EXIT).x))))
	# Small shadowed basin around the same forked trunk seen from both levels.
	y=lerpf(y,15.1,1.-smoothstep(.8,5.,p.distance_to(LOG_P)))
	var ll:=seg(p,LOOK,LOG_P)
	if ll.y>.02 and ll.y<.97:
		var cap_y:=lerpf(71.1,16.4,ll.y)-smoothstep(.04,.19,ll.y)*2.3
		y=lerpf(y,minf(y,cap_y),(1.-smoothstep(3.,10.,ll.x))*smoothstep(1.5,4.,d))
	return Vector3(y,d,along)

func ground_y(p:Vector2)->float:
	var u:Vector2=(p-ORIGIN)/STEP
	var x:=clampi(floori(u.x),0,NX-2)
	var z:=clampi(floori(u.y),0,NZ-2)
	var tx:=clampf(u.x-x,0,1)
	var tz:=clampf(u.y-z,0,1)
	var i:=z*NX+x
	if tx+tz<=1.:
		return h[i]+(h[i+1]-h[i])*tx+(h[i+NX]-h[i])*tz
	return h[i+NX+1]+(h[i+NX]-h[i+NX+1])*(1.-tx)+(h[i+1]-h[i+NX+1])*(1.-tz)

func ground() -> void:
	var slopes:=FileAccess.get_file_as_bytes("res://ch01/env/foothills.bin").to_float32_array()
	assert(slopes.size()==NX*NZ)
	var next:=FileAccess.get_file_as_bytes("res://ch02/env/treeline.bin").to_float32_array()
	h.resize(NX*NZ)
	col.resize(h.size())
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	vertices.resize(h.size()); normals.resize(h.size())
	triangles.resize((NX-1)*(NZ-1)*6)
	for z in NZ:
		for x in NX:
			var p:=ORIGIN+Vector2(x,z)*STEP
			var info:=main_field(p,slopes[z*NX+x])
			info.x=shortcut.bank(p,info)
			info.x=shortcut.bed.ground(shortcut,p,info.x)
			var i:=z*NX+x
			var edge:=Cross.forest_edge(p)
			if edge<52.:
				var weight:=1.-smoothstep(29.,52.,edge)
				info.x=Cross.approach(p,lerpf(info.x,next[(z+534)*480+x-130],weight))
				info.y=minf(info.y,Cross.gap(p,Cross.MAIN))
			h[i]=info.x
			vertices[i]=Vector3(p.x,info.x,p.y)
			var n:float=terrain_noise.get_noise_2d(p.x*8.,p.y*8.)
			var early:=Color("#77714c").lerp(Color("#3a4735"),smoothstep(9.,100.,info.x))
			var leaves:=early.lerp(Color("#8b815a"),clampf(.22+n*.52,0,1))
			var dirt:=Color("#78674c").lerp(Color("#53483b"),smoothstep(22.,100.,info.x))
			var damp:float=(1.-smoothstep(2.,10.,absf(p.x-(30.+.22*(p.y+48.)))))*smoothstep(-105.,-68.,p.y)*(1.-smoothstep(-32.,-13.,p.y))
			col[i]=dirt.lerp(leaves,smoothstep(1.05,3.9,info.y)).lerp(Color("#454c38"),damp*.8).darkened(clampf(-n*.22,0,.14)).srgb_to_linear()
	for z in NZ:
		for x in NX:
			var i:=z*NX+x
			normals[i]=Vector3(h[i-1 if x>0 else i]-h[i+1 if x<NX-1 else i],2.*STEP,h[i-NX if z>0 else i]-h[i+NX if z<NZ-1 else i]).normalized()
	var k:=0
	for z in NZ-1:
		for x in NX-1:
			var i:=z*NX+x
			for j in [i,i+1,i+NX,i+1,i+NX+1,i+NX]:
				triangles[k]=j
				k+=1
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=triangles
	arrays[Mesh.ARRAY_COLOR]=col
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,highland.surface(self))
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	add_child(node)
	var gshape:=HeightMapShape3D.new()
	gshape.map_width=NX
	gshape.map_depth=NZ
	gshape.map_data=h
	var ground_body := StaticBody3D.new()
	add_child(ground_body)
	ground_body.position=Vector3(ORIGIN.x+(NX-1)*STEP*.5,0,ORIGIN.y+(NZ-1)*STEP*.5)
	# Keep physical centres in sync with the visible grid.
	var ground_hit := CollisionShape3D.new()
	ground_hit.shape=gshape
	ground_hit.scale=Vector3(STEP,1,STEP)
	ground_body.add_child(ground_hit)

func mat(c:String,rough:=.91)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(c)
	m.roughness=rough
	return m

func make_instance(mesh:Mesh,m:Material,at:Vector3,rot:=Basis.IDENTITY)->MeshInstance3D:
	var ob:=MeshInstance3D.new()
	ob.mesh=mesh
	ob.material_override=m
	ob.position=at
	ob.basis=rot
	add_child(ob)
	return ob

func hit_box(at:Vector3,size:Vector3,rot:=Basis.IDENTITY)->void:
	var b:=BoxShape3D.new()
	b.size=size
	var hit:=CollisionShape3D.new()
	hit.shape=b
	hit.transform=Transform3D(rot,at)
	support.add_child(hit)

func log_between(a:Vector3,b:Vector3,r:float,m:Material,taper:=.67)->void:
	var cy:=CylinderMesh.new()
	cy.bottom_radius=r;cy.top_radius=r*taper
	cy.height=a.distance_to(b)
	cy.radial_segments=8;cy.rings=1
	var yvec:=(b-a).normalized()
	var xvec:=Vector3.FORWARD.cross(yvec).normalized()
	if xvec.length_squared()<.1: xvec=Vector3.RIGHT.cross(yvec).normalized()
	var basis:=Basis(xvec,yvec,xvec.cross(yvec))
	make_instance(cy,m,(a+b)/2.,basis)

func box(at:Vector3,size:Vector3,m:Material,rot:=Basis.IDENTITY,solid:=false)->void:
	var mesh:=BoxMesh.new()
	mesh.size=size
	make_instance(mesh,m,at,rot)
	if solid:hit_box(at,size,rot)

func place_batch(key:String,chunk:Vector2i,mesh:Mesh,m:Material,t:Transform3D,c:Color)->void:
	var label:=key+str(chunk)
	if not batches.has(label):batches[label]=[mesh,m,[],[]]
	batches[label][2].append(t)
	batches[label][3].append(c)

func tree_mesh()->CylinderMesh:
	var m:=CylinderMesh.new()
	m.bottom_radius=.46;m.top_radius=.15;m.height=1.
	m.radial_segments=7;m.rings=1
	return m

func round_mesh(n:int)->SphereMesh:
	var m:=SphereMesh.new()
	m.height=1.;m.radius=.5;m.radial_segments=n;m.rings=5
	return m

func cone_mesh()->CylinderMesh:
	var m:=CylinderMesh.new()
	m.height=1.;m.bottom_radius=.5;m.top_radius=.034;m.radial_segments=8;m.rings=1
	return m

func woods()->void:
	var art=preload("res://ch01/landmarks/Woodlands.gd").new(self)
	# Keep original random draws, then clear only the new path.
	for i in 3050:
		var p:=Vector2(rng.randf_range(-64,317),rng.randf_range(-189,132))
		var q:=main_field(p)
		if q.y<3.8 or seg(p,CAMP,EXIT).x<5. or p.distance_to(CAMP)<12. or p.distance_to(LOG_P)<6. or p.distance_to(LOOK)<6. or (seg(p,LOOK,LOG_P).x<7. and p.distance_to(LOOK)<69.):continue
		if terrain_noise.get_noise_2d(p.x*.78,p.y*.78)<-.26:continue
		var kind:=0 if q.x<20. else (1 if q.x<62. else 2)
		if q.x>51. and q.x<70. and terrain_noise.get_noise_2dv(p)>.15:kind=2
		var height:=rng.randf_range(7.,14.) if kind!=2 else rng.randf_range(11.,20.)
		var width:=rng.randf_range(.31,.73)
		var yaw:=rng.randf_range(-PI,PI)
		rng.randf_range(0,.18)
		for j in (3 if kind==2 else 4):rng.randf_range(.79,1.18)
		var ground_at:=at(p)
		if Cross.forest_edge(p)<27. or art.open_view(p):continue
		art.plant(ground_at,kind,height,width,yaw,q.y<16.,q.y<7.4)
		if q.y<7.4 and not shortcut.clear_lane(p,2.):hit_box(ground_at+Vector3.UP*height*.42,Vector3(width*.66,height*.83,width*.66))
	crown=art.spray
	Cross.join_woods(self,art)
	art.scatter(self)

func at(p:Vector2,dy:=0.)->Vector3:
	return Vector3(p.x,ground_y(p)+dy,p.y)

func waymarks()->void:
	var timber:=Cross.wood(true,.43)
	var cap:=Cross.painted("88755b",Vector3(.057,.011,.055))
	var enamel:=Cross.painted("cf6828",Vector3(.056,.106,.053))
	var ivory:=Cross.painted("f3e6c5",Vector3(.055,.017,.053))
	# The five posts face the approach. The two strokes point along the outgoing path.
	for entry in [[Vector2(-1.82,51),0.,0.],[Vector2(6.84,2),-.16,-.25],[Vector2(16,-40),-.4,.29],[Vector2(24,-103),0.,-1.],[Vector2(78.9,4.),2.75,1.26]]:
		var base:=at(entry[0])
		var facing:=Basis(Vector3.UP,entry[1])
		box(base+Vector3.UP*.55,Vector3(.105,1.27,.10),timber,facing,true)
		box(base+Vector3.UP*1.19,Vector3(.113,.022,.11),cap,facing)
		box(base+Vector3.UP*1.012,Vector3(.111,.212,.106),enamel,facing)
		box(base+Vector3.UP*.787,Vector3(.11,.034,.105),ivory,facing)
		var orient:=facing*Basis(Vector3.BACK,entry[2])
		for side:float in [-1.,1.]:
			box(base+orient*Vector3(side*.018,.014,.055)+Vector3.UP*1.012,Vector3(.017,.066,.005),ivory,orient*Basis(Vector3.BACK,side*.71))

func _boundary_notice()->void:
	Cross.trailhead(self,Vector2(2.19,52.),-.24)
	var anchor:=at(Vector2(4.26,52.61))
	var basis_y:=Basis(Vector3.UP,-.38)
	var iron:=Cross.painted("88877d",Vector3(.033,1.02,.037))
	var enamel:=Cross.painted("34538a",Vector3(.765,.385,.006))
	var rim:=Cross.painted("c4c1ac",Vector3(.79,.41,.026))
	for side:float in [-1.,1.]:
		var pipe:=CylinderMesh.new()
		pipe.height=2.14
		pipe.top_radius=.027
		pipe.bottom_radius=.031
		pipe.radial_segments=12
		pipe.material=iron
		var post:=MeshInstance3D.new()
		post.mesh=pipe
		post.position=anchor+basis_y*Vector3(side*.806,.79,-.018)
		add_child(post)
		hit_box(post.position,Vector3(.06,2.14,.06))
		var cap:=MeshInstance3D.new()
		var top:=SphereMesh.new()
		top.radius=.049
		top.height=.105
		top.radial_segments=12
		top.rings=6
		top.material=iron
		cap.mesh=top
		cap.position=post.position+Vector3.UP*1.073
		add_child(cap)
		for y:float in [1.08,1.72]:
			box(anchor+basis_y*Vector3(side*.677,y,-.042),Vector3(.264,.044,.019),iron,basis_y)
	box(anchor+basis_y*Vector3(0.,.91,-.018),Vector3(1.58,.036,.032),iron,basis_y)
	box(anchor+Vector3.UP*1.42,Vector3(1.58,.82,.024),rim,basis_y,true)
	box(anchor+basis_y*Vector3(0,1.42,.013),Vector3(1.55,.79,.005),enamel,basis_y)
	for side:float in [-1.,1.]:
		for y:float in [1.11,1.73]:
			box(anchor+basis_y*Vector3(side*.57,y,.019),Vector3(.022,.022,.011),iron,basis_y)
	for row in [["棠口林道    /    保护区边界",1.64,.0019],["禁止穿越",1.414,.0041],["保护高山植被    请勿越界",1.17,.00165]]:
		var label:=Label3D.new()
		label.text=row[0]
		label.font_size=52
		label.pixel_size=row[2]
		label.modulate=Color("f4ebd0")
		label.shaded=true
		label.outline_size=0
		label.double_sided=false
		label.transform=Transform3D(basis_y,anchor+basis_y*Vector3(0,row[1],.017))
		add_child(label)

func landmarks()->void:
	_boundary_notice()
	Cross.post(self,Vector2(271.1,-94.6),"林线   /   盆景原",-.15)
	if Scenario.enabled():waymarks()
	var a:=at(LOG_P,1.2)
	add_child(root_marker)
	root_marker.position=a+Vector3.UP*.68
	look_target=root_marker.position
	hit_box(a+Vector3(3.6,0,-2.1),Vector3(8.,1.25,.9),Basis(Vector3.UP,.48))
	support.get_child(-1).set_meta("scramble",true)
	for k in 14:rng.randf_range(-.4,.4)
	var camp_p:=at(CAMP)
	for v in [Vector3(-2.45,0,-1.42),Vector3(2.45,0,-1.42),Vector3(-2.45,0,1.42),Vector3(2.45,0,1.42)]:
		var tall:=2.36 if v.z>0 else 1.91
		hit_box(camp_p+v+Vector3.UP*tall*.48,Vector3(.32,tall,.32))
	for i in 8:rng.randf_range(-.03,.03)
	for i in 10:
		var x:float=-3.+i*.61
		hit_box(camp_p+Vector3(x,.17,-2.22),Vector3(.55,.31,.51),Basis(Vector3.UP,rng.randf_range(-.35,.35)))

func lighting()->void:
	add_child(highland)
	highland.build(self)

func setup_player()->void:
	var cap:=CapsuleShape3D.new()
	cap.height=1.79;cap.radius=.29
	var c:=CollisionShape3D.new()
	c.shape=cap;c.position.y=.91
	player.add_child(c)
	player.floor_snap_length=.50
	player.floor_max_angle=deg_to_rad(49)
	player.floor_constant_speed=true
	camera.position.y=1.65
	camera.fov=53.
	camera.near=.065
	# Keep the far side of the surveyed valley in frame on the return view.
	camera.far=1600.
	player.add_child(camera)
	add_child(player)
	boot_pos=at(p2(PATH[0]),.10)
	reset()

func reset()->void:
	player.position=boot_pos
	player.velocity=Vector3.ZERO
	player.rotation=Vector3.ZERO
	camera.rotation=Vector3.ZERO
	fog_started=false
	fog_timer=-1.
	cleared=false
	prompt.text="01 / 入山\nWASD 行走 · 鼠标观察 · R 回到入口 · Esc 释放鼠标"

func media()->void:
	add_child(audio);audio.position=at(LOG_P)
	audio.max_distance=66.;audio.unit_size=10.;audio.volume_db=-17
	audio.stream=preload("res://sound/stone.wav")
	add_child(feet);feet.stream=preload("res://sound/tread.wav");feet.volume_db=-20.
	add_child(wind);wind.stream=preload("res://sound/forest_wind.wav");wind.volume_db=-32.
	var layer:=CanvasLayer.new()
	add_child(layer);layer.add_child(prompt)
	prompt.position=Vector2(18,17)
	prompt.add_theme_color_override("font_shadow_color",Color(.02,.027,.022,.96))
	prompt.add_theme_constant_override("shadow_offset_x",2)
	prompt.add_theme_constant_override("shadow_offset_y",2)

func prepare_terrain()->void:
	terrain_noise.seed=43217; terrain_noise.frequency=.044
	rng.seed=76434
	length.append(0.)
	for i in range(1,PATH.size()):length.append(length[-1]+PATH[i].distance_to(PATH[i-1]))
	shortcut.setup(self,false)
	trunk_mats=[mat("#544737"),mat("#735449"),mat("#494440")]
	canopy_mats=[mat("#71613a"),mat("#896045"),mat("#354a41")]
	rock_mat=mat("#6a6a60")
	wet=mat("#3e5959",.22)
	wet.cull_mode=BaseMaterial3D.CULL_DISABLED
	add_child(support)
	ground();lighting();landmarks();woods();media();setup_player()
	shortcut.build(self)

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	timed=Scenario.qa=="through" or "--walk" in args or "--fork" in args or Array(args).any(func(s:String)->bool:return s.begins_with("--shots="))
	auto_branch="--fork" in args
	if h.is_empty():prepare_terrain()
	highland.flow(0.,-1.)
	if not timed and not Scenario.enabled():wind.play()
	print("CHAPTER01 READY length_m=",length[-1]," elevation_gain_m=108 terrain_vertices=",h.size())
	if timed:
		for i in PATH.size():
			if auto_branch and i==FORK_INDEX:
				for b in [FORK_M,FORK_C]: auto_route.append(at(b))
			else: auto_route.append(at(p2(PATH[i])))
		auto_route.append(at(CAMP_E))
		auto_route.append(at(CAMP_NE))
		auto_route.append(at(EXIT))
	for arg in args:
		if arg.begins_with("--shots="):capture(arg.trim_prefix("--shots="));return
	if not timed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func capture(dir:String)->void:
	timed=true
	set_physics_process(false)
	prompt.hide()
	var poses:Array=[Vector2(-.75,63),FORK_A,LOOK,CAMP+Vector2(0,8),Vector2(24.,-50.5),CAMP+Vector2(-1.4,4.2)]
	var targets:Array=[at(Vector2(4.,35.),1.7),look_target,look_target,at(CAMP,1.06),at(LOG_P,.95),at(CAMP+Vector2(-.44,2.02),.40)]
	for i in poses.size():
		player.position=at(poses[i],-.73 if i==5 else .07)
		player.rotation.y=0
		camera.look_at(targets[i])
		highland.flow(0.,-1.)
		for j in 5: await RenderingServer.frame_post_draw
		print("SHOT ",i," save=",get_viewport().get_texture().get_image().save_png(dir.path_join("0"+str(i+1)+".png")))
	get_tree().quit()

func _input(e:InputEvent)->void:
	if timed or (Scenario.enabled() and Scenario.phase!="play"):return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.rotation.y-=e.relative.x*.002
		camera.rotation.x=clampf(camera.rotation.x-e.relative.y*.002,-1.44,1.44)
	if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if Scenario.enabled():return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			KEY_R:reset()
			KEY_F1:highland.pick(0)
			KEY_F2:highland.pick(1)
			KEY_F3:highland.pick(2)
			KEY_F4:highland.pick(3)

func _physics_process(delta:float)->void:
	var motion:=Vector3.ZERO
	var speed:=4.6 if Input.is_key_pressed(KEY_SHIFT) else 2.3
	if timed:
		if auto_idx>=auto_route.size():return
		auto_elapsed+=delta
		var d:=p2(player.position).distance_to(p2(auto_route[auto_idx]))
		auto_stall=auto_stall+delta if d>=last_dist-.003 else 0.
		last_dist=d
		if d<.65:
			print("WAYPOINT ",auto_idx," ground_gap=",player.position.y-auto_route[auto_idx].y," sim_time=",auto_elapsed)
			if p2(auto_route[auto_idx]).distance_to(LOOK)<1.:
				var rq:=PhysicsRayQueryParameters3D.create(player.position+Vector3.UP*1.65,look_target,4294967295,[player.get_rid()])
				var hit:=get_world_3d().direct_space_state.intersect_ray(rq)
				print("LOOKBACK visible=",hit.is_empty()," hit=",hit.get("position",Vector3.ZERO)," collider=",hit.get("collider",null))
			auto_idx+=1
			last_dist=INF
			if auto_idx>=auto_route.size():
				print("CHAPTER01 TRAVERSED branch=",auto_branch," elapsed=",auto_elapsed," completed=",cleared)
				if cleared and ("--campaign-walk" in OS.get_cmdline_user_args() or Scenario.qa=="through"): Campaign.advance(self,1)
				else: get_tree().quit(0 if cleared else 3)
				return
		if auto_stall>4. or auto_elapsed>(1200. if Scenario.qaa else 390.):
			push_error("Chapter traversal stalled at "+str(auto_idx)+" "+str(player.position))
			get_tree().quit(2)
			return
		motion=auto_route[auto_idx]-player.position
	else:
		var x:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		var z:=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
		motion=player.basis*Vector3(x,0,z)
	motion.y=0.
	var from_point:=p2(player.position)
	if Scenario.enabled():
		if Scenario.phase!="play":return
		var path_info:=field(from_point)
		speed=Scenario.movement(delta,motion.normalized(),Vector3(path_info.z,path_info.y,0.),player.is_on_floor())
	motion=motion.normalized()*speed
	player.velocity.x=motion.x;player.velocity.z=motion.z
	player.velocity.y=-.4 if player.is_on_floor() else player.velocity.y-18.*delta
	if Scenario.enabled():Scenario.trail.drive(delta)
	player.move_and_slide()
	if Scenario.enabled():Scenario.trail.resolve(delta)
	var p:=p2(player.position)
	if Scenario.enabled():
		Scenario.step(delta,p.distance_to(from_point),motion.length_squared()>.001,player.is_on_floor())
		if Scenario.phase!="play":return
		highland.mode=int({"clear":0,"overcast":1,"fog":2,"rain":3,"wind":1,"snow":3}.get(Scenario.weather_read().id,0))
	var state:=field(p)
	if timed and (state.y>31. or player.position.y< -25.):get_tree().quit(4)
	if not Scenario.enabled() and state.z>444. and state.z<625. and not fog_started:
		fog_started=true;fog_timer=0.
	if fog_timer>=0.:
		fog_timer+=delta
	highland.flow(delta,fog_timer)
	if Scenario.enabled():prompt.hide()
	if p.distance_to(CAMP)<11. and not cleared:prompt.text="旧营地\n绕过残棚，沿后方的小路继续。"
	if p.distance_to(EXIT)<4. and not cleared:
		cleared=true
		prompt.text="第一章完成 · 冷杉林旧营地\n下一段将走出林缘。按 R 重新入山。"
	if not timed and Cross.crossing(1,p):
		cleared=true
		Campaign.advance(self,1)
	if not timed:
		var near_log:=not Scenario.enabled() and p.distance_to(LOG_P)<48.
		if near_log and not audio.playing:audio.play()
		elif not near_log and audio.playing:audio.stop()
		if not wind.playing:wind.play()
		wind.volume_db=lerpf(-34.,-22.,smoothstep(15.,108.,player.position.y))
		if not Scenario.enabled() and motion.length_squared()>.2 and player.is_on_floor():
			foot_time+=delta
			if foot_time>.50:
				foot_time=0.; feet.pitch_scale=rng.randf_range(.91,1.16);feet.play()

func _exit_tree()->void:
	for voice in [wind,feet,audio]:
		voice.stop()
		voice.stream=null
