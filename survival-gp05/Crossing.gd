extends RefCounted

# Both maps sample this same 1.5 m grid at the abandoned shelter.
const SEAM:=Vector2(273,-94)
# Retained only as exclusion bands for the original seeded tree placement.
const SPUR:=[Vector2(363,-264),Vector2(369,-271),Vector2(381,-275),Vector2(377,-284),Vector2(384,-291),Vector2(392,-303)]
const CHUTE:=[Vector2(369,-271),Vector2(384,-291)]
const EXIT:=Vector2(392,-303)
const APPROACH:=[Vector2(244,-49),Vector2(264,-83)]
const MAIN:=[Vector2(268.4,-83),Vector2(271,-86),SEAM,Vector2(276,-106),Vector2(275,-114),Vector2(280,-120),Vector2(294,-126)]

const ACROSS:=Vector2(.8,.6)
const FALL_LINE:=Vector2(.6,-.8)

static func gully_frame(p:Vector2)->Vector2:
	var v:Vector2=p-CHUTE[0]
	return Vector2(v.dot(ACROSS),v.dot(FALL_LINE))

static func gully_point(x:float,s:float)->Vector2:
	return CHUTE[0]+ACROSS*x+FALL_LINE*s

static func in_gully(p:Vector2)->bool:
	if p.x<356. or p.x>405. or p.y> -260. or p.y< -313.:return false
	var q:=gully_frame(p)
	return q.y> -3.5 and q.y<42. and absf(q.x)<10.4

static func approach(p:Vector2,h:float)->float:
	if p.y< -83. or p.y> -44. or p.x<236. or p.x>270.:return h
	var q:=Geometry2D.get_closest_point_to_segment(p,APPROACH[0],APPROACH[1])
	var w:=(1.-smoothstep(2.9,9.,p.distance_to(q)))*smoothstep(-83.,-77.,p.y)*(1.-smoothstep(-51.,-44.,p.y))
	return lerpf(h,106.+2.*q.distance_to(APPROACH[0])/39.446,w)

static func gap(p:Vector2,line:Array)->float:
	var best:=INF
	for i in range(1,line.size()):
		best=minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i])))
	return sqrt(best)

static func on_spur(p:Vector2,width:float)->bool:
	return p.x>356. and p.x<400. and p.y< -257. and p.y> -310. and (gap(p,SPUR)<width or gap(p,CHUTE)<width)

static func join_woods(stage:Variant,art:Variant)->void:
	# The old lashings belong to the shared shelter, visible from both chapters.
	var rope:=TorusMesh.new()
	rope.inner_radius=.191
	rope.outer_radius=.221
	rope.rings=16
	rope.ring_segments=5
	var hemp:=StandardMaterial3D.new()
	hemp.albedo_color=Color("92704a")
	rope.material=hemp
	for j in 5:
		var loop:=MeshInstance3D.new()
		loop.mesh=rope
		loop.position=stage.at(Vector2(264,-83))+Vector3(-2.45,1.51+.036*j,1.42)
		loop.rotation.z=.09*sin(j*1.5)
		stage.add_child(loop)
	# Keep the same trunks in view when the next chapter takes over.
	var rng:=RandomNumberGenerator.new()
	rng.seed=76192
	for i in 174:
		var p:=SEAM+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(4.6,27.)
		if gap(p,MAIN)<3.95 or gap(p,APPROACH)<3.4 or p.distance_to(Vector2(264,-83))<6.1:continue
		var sz:=rng.randf_range(9.,15.)
		art.group("tree2"+str(i%2),Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(.77,sz/16.,.77)),stage.at(p,-.10)),Color("c8d6c6"))
		if gap(p,MAIN)<8.:stage.hit_box(stage.at(p,sz*.32),Vector3(.39,sz*.67,.39))
	# Break the straight boundary beyond the shelter when looking downhill.
	for i in 54:
		var p:=SEAM+Vector2(rng.randf_range(-32.,27.),rng.randf_range(17.,26.))
		if gap(p,APPROACH)<4.3 or p.x<264. and p.y> -79.:continue
		var k:=rng.randf_range(.77,1.25)
		art.group("tree2"+str(i%2),Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(k,k,k)),stage.at(p,-.19)),Color("bdccc1"))
	for i in 27:
		var p:=Vector2(272.5,-90.-i*.67)+Vector2(1. if i%2 else -1.,0.)*(3.6+sin(i)*.7)
		if gap(p,MAIN)>2.6:art.group("slab"+str(i%3),Transform3D(Basis(Vector3.UP,i*.72).scaled(Vector3(1.13,.71,.94)),stage.at(p,-.17)),Color("aaa290"))

static func wood(upright:bool,seed_value:float)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://surfaces/trailwood.gdshader")
	mat.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
	mat.set_shader_parameter("upright",upright)
	mat.set_shader_parameter("seed",seed_value)
	return mat

# Chip the exposed end, leaving the survey footprint and label faces intact.
static func stake(size:Vector3,seed_value:float)->BoxMesh:
	var beam:=BoxMesh.new()
	beam.size=size
	beam.subdivide_width=15
	beam.subdivide_depth=5
	beam.subdivide_height=5
	var mat:=wood(true,seed_value)
	mat.set_shader_parameter("half_size",size*.5)
	beam.material=mat
	return beam

static func painted(tint:String,half_size:Vector3)->ShaderMaterial:
	var mat:=wood(false,.26)
	mat.set_shader_parameter("paint",Color(tint))
	mat.set_shader_parameter("half_size",half_size)
	return mat

static func post(stage:Variant,at:Vector2,title:String,yaw:float)->void:
	var root:=Node3D.new()
	stage.add_child(root)
	root.position=stage.at(at)
	root.rotation=Vector3(.018,yaw,.028*sin(at.x))
	var peg:=MeshInstance3D.new()
	peg.mesh=stake(Vector3(.073,1.29,.064),at.y*.037)
	root.add_child(peg)
	peg.position=Vector3(0,.456,-.059)
	var board:=MeshInstance3D.new()
	var outline:=[Vector2(-.398,-.078),Vector2(-.384,-.086),Vector2(.372,-.083),Vector2(.391,-.068),Vector2(.392,-.035),Vector2(.368,-.03),Vector2(.393,-.028),Vector2(.393,.074),Vector2(.384,.087),Vector2(.12,.085),Vector2(-.107,.083),Vector2(-.19,.078),Vector2(-.38,.087),Vector2(-.392,.08),Vector2(-.399,.062)]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a:Vector2=outline[i]
		var b:Vector2=outline[(i+1)%outline.size()]
		var u:=Vector3(a.x,a.y,.021)
		var v:=Vector3(b.x,b.y,.021)
		var back:=Vector3(0,0,.042)
		# Shallow bevel catches a narrow rim of light on both faces.
		var a1:=u*Vector3(.988,.947,1.)
		var b1:=v*Vector3(.988,.947,1.)
		u.z=.017
		v.z=.017
		var side:=Vector3(0,0,.034)
		for point in [back*.5,b1,a1,-back*.5,a1-back,b1-back,
				a1,b1,v,v,u,a1,u,v,v-side,v-side,u-side,u,
				u-side,v-side,b1-back,b1-back,a1-back,u-side]:st.add_vertex(point)
	st.generate_normals()
	board.mesh=st.commit()
	var face_wood:=wood(false,at.x*.123)
	face_wood.set_shader_parameter("waymark",true)
	board.material_override=face_wood
	root.add_child(board)
	board.position.y=.987
	board.rotation.z=-.018
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("573d29");metal.metallic=.22;metal.roughness=.86
	var bolt:=CylinderMesh.new()
	bolt.top_radius=.009;bolt.bottom_radius=.012;bolt.height=.052;bolt.radial_segments=8;bolt.material=metal
	for x:float in [-.293,.312]:
		var pin:=MeshInstance3D.new()
		pin.mesh=bolt
		board.add_child(pin)
		pin.rotation.x=PI*.5
		pin.position.x=x
	for face:float in [-1.,1.]:
		var label:=Label3D.new()
		label.text=title.replace("   /   ","   ").replace("  /  ","   ")
		label.font_size=54
		label.pixel_size=.00116
		label.outline_size=1
		label.outline_modulate=Color("3c2c22")
		label.modulate=Color("f5e1b6")
		label.shaded=true
		label.position=Vector3(.012,.003,.022*face)
		label.double_sided=false
		if face<0.:label.rotation.y=PI
		board.add_child(label)
	if stage.has_method("hit_box"):stage.hit_box(stage.at(at,.52),Vector3(.085,1.11,.084))
