extends RefCounted

# Both maps sample this same 1.5 m grid at the abandoned shelter.
const SEAM:=Vector2(273,-94)

# The whole saddle is a crossing. The wings drop back on the forest side
# so walking around either shoulder cannot lead into the backdrop.
const PASS:=Vector2(490,-510)
const UPHILL:=Vector2(.4472135955,-.894427191)
const ACROSS_PASS:=Vector2(.894427191,.4472135955)
const HALF_WIDTH:=14.

# A landmark is not a loading boundary. Stations lie on the next section's
# actual tread, including the turn behind the rig and the first downhill bend.
const STATION:={1:Vector2(277.5,-117.),2:PASS+UPHILL*23.,3:Vector2(735.7082,-920.1243),5:Vector2(2001.4482,-974.6232)}
const AXIS:={1:Vector2(.6401844,-.7682213),2:UPHILL,3:Vector2(.8141087,-.5807125),5:Vector2(.9993629,-.0356915)}
const WIDTH:={1:6.,2:HALF_WIDTH,3:12.,5:11.}
const BACK:=4.

static func crossing(index:int,p:Vector2,reverse:=false)->bool:
	var axis:Vector2=AXIS[index]
	var delta:Vector2=p-STATION[index]
	if absf(delta.cross(axis))>WIDTH[index]:return false
	var along:=delta.dot(axis)
	return along<=-BACK and along>=-BACK-8. if reverse else along>=0. and along<=8.

static func pass_frame(p:Vector2)->Vector2:
	var d:=p-PASS
	return Vector2(d.dot(ACROSS_PASS),d.dot(UPHILL))

static func pass_edge(q:Vector2,reverse:bool)->float:
	return ( -q.y-1. if reverse else q.y)+maxf(0.,absf(q.x)-HALF_WIDTH)*.5

static func on_pass(q:Vector2,reverse:bool)->bool:
	return absf(q.x)<=HALF_WIDTH and pass_edge(q,reverse)>=0.

static func guard_pass(body:CharacterBody3D,reverse:bool,blocked:bool,extended:=false,previous:=Vector2.INF)->void:
	var q:=pass_frame(Vector2(body.position.x,body.position.z))
	if extended:q.y-=23.-(BACK-1. if reverse else 0.)
	if not blocked and absf(q.x)<=HALF_WIDTH:return
	var over:=pass_edge(q,reverse)
	# A direct start or restored save may already be on the old side of
	# this line. Block only the step, never push a casualty up the ridge.
	if blocked and previous.is_finite() and absf(q.x)<=HALF_WIDTH:
		var step:=(Vector2(body.position.x,body.position.z)-previous).dot(UPHILL)
		over=minf(over,-step if reverse else step)
	if over<=0.:return
	var correction:=UPHILL*(over if reverse else -over)
	body.position+=Vector3(correction.x,0.,correction.y)

# One gently crowned walking surface on both survey grids, feathered
# back to the original hillside outside the playable shoulder.
static func saddle(p:Vector2,h:float)->float:
	var q:=pass_frame(p)
	var blend:=(1.-smoothstep(16.,28.,absf(q.x)))*(1.-smoothstep(4.,17.,absf(q.y)))
	return lerpf(h,221.66+.045*q.y-.009*q.x*q.x,blend)

# Retained only as exclusion bands for the original seeded tree placement.
const SPUR:=[Vector2(363,-264),Vector2(369,-271),Vector2(381,-275),Vector2(377,-284),Vector2(384,-291),Vector2(392,-303)]
const CHUTE:=[Vector2(369,-271),Vector2(384,-291)]
const EXIT:=Vector2(392,-303)
const APPROACH:=[Vector2(244,-49),Vector2(264,-83)]
const MAIN:=[Vector2(268.4,-83),Vector2(271,-86),SEAM,Vector2(276,-106),Vector2(275,-114),Vector2(280,-120),Vector2(294,-126),Vector2(303,-141),Vector2(298,-152),Vector2(301,-163)]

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

static func forest_edge(p:Vector2)->float:
	return minf(p.distance_to(SEAM),p.distance_to(STATION[1])-12.)

# Under the same canopy both chapters use the first three understory meshes.
static func shared_floor(stage:Variant,cover:Variant)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=561788
	for i in 3150:
		var p:Vector2=STATION[1]+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*22.
		var d:=gap(p,MAIN)
		if d>8. or (d>3. and i%3==0):continue
		var s:=rng.randf_range(.49,1.24)*lerpf(.47,1.,smoothstep(.52,1.53,d))
		var kind:=1 if d<.66 else (2 if i%4==0 else 0)
		if kind==1 and (d<.36 or i%2==0):continue
		var pose:=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*s)
		cover.add(kind,stage.at(p,.0 if kind==1 else -.018),pose,Color(.84,.89,.72),true)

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
	# The second bend is now visible from both maps, including on a U-turn.
	for i in 375:
		var p:Vector2=STATION[1]+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*39.
		if p.distance_to(SEAM)<27. or gap(p,MAIN)<3.1 or gap(p,APPROACH)<3.7:continue
		var sz:=rng.randf_range(8.2,17.)
		var girth:=rng.randf_range(.52,.96)
		var pose:=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(girth,sz/16.,girth))
		art.group("tree2"+str(i%2),Transform3D(pose,stage.at(p,-.1)),Color("b8c9ae"))
		if gap(p,MAIN)<8.:stage.hit_box(stage.at(p,sz*.32),Vector3(.39,sz*.67,.39))
		if i%3==0:
			art.group("slab"+str((i/3)%3),Transform3D(pose,stage.at(p+Vector2(.37,-.49),-.07)),Color("867c6b"))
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

# Readable from the trail, with the fasteners and grain fixed to the board.
static func _piece(parent:Node3D,mesh:Mesh,at:Vector3)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.position=at
	parent.add_child(part)
	part.visibility_range_end=85.
	return part

static func _letter(parent:Node3D,title:String,pos:Vector3,height:float,ink:Color,reverse:=false)->void:
	var label:=Label3D.new()
	label.text=title
	label.font_size=72
	label.pixel_size=height/72.
	label.outline_size=0
	label.modulate=ink
	label.shaded=true
	label.double_sided=false
	label.position=pos
	label.visibility_range_end=38.
	if reverse:label.rotation.y=PI
	parent.add_child(label)

static func _fasten(parent:Node3D,x:float,y:float,depth:float)->void:
	var rust:=StandardMaterial3D.new()
	rust.albedo_color=Color("543e2d")
	rust.metallic=.46
	rust.roughness=.74
	var bolt:=CylinderMesh.new()
	bolt.top_radius=.008
	bolt.bottom_radius=.013
	bolt.height=.008
	bolt.radial_segments=8
	bolt.material=rust
	_piece(parent,bolt,Vector3(x,y,depth+.003)).rotation.x=PI*.5

# A cut timber panel at the forest entrance. The profile is a closed curve
# through three unequal summits. Model the edge so the board also reads on return.
static func trailhead(stage:Variant,at:Vector2,yaw:float)->void:
	var root:=_root(stage,at,yaw,.276,1.51)
	var shape:=PackedVector2Array([Vector2(-.927,-.28),Vector2(-.92,.016),Vector2(-.71,.376),
			Vector2(-.495,.319),Vector2(-.183,.601),Vector2(.076,.424),Vector2(.441,.745),
			Vector2(.66,.673),Vector2(.928,.09),Vector2(.862,-.204),Vector2(.463,-.364),
			Vector2(-.08,-.33),Vector2(-.696,-.391)])
	var edge:=PackedVector2Array()
	var n:=shape.size()
	for i in n:
		for j in 6:
			edge.append(shape[i].cubic_interpolate(shape[(i+1)%n],shape[(i+n-1)%n],shape[(i+2)%n],j/6.))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index:=Geometry2D.triangulate_polygon(edge)
	for ix in index:
		var p:=edge[ix]
		st.add_vertex(Vector3(p.x,p.y,-.052))
	index.reverse()
	for ix in index:
		var p:=edge[ix]
		st.add_vertex(Vector3(.988*p.x,.988*p.y,.052))
	for i in edge.size():
		var a:=edge[i]
		var b:=edge[(i+1)%edge.size()]
		var start:=Vector3(a.x,a.y,.041)
		var end:=Vector3(b.x,b.y,.041)
		var bottom:=Vector3(0,0,-.093)
		var u:=Vector3(a.x*.988,a.y*.988,.052)
		var v:=Vector3(b.x*.988,b.y*.988,.052)
		for point in [start,end,end+bottom,start,end+bottom,start+bottom,u,v,end,u,end,start]:
			st.add_vertex(point)
	st.generate_normals()
	var timber:=wood(true,.24)
	timber.set_shader_parameter("panel",true)
	st.set_material(timber)
	var board:=_piece(root,st.commit(),Vector3(0.,1.24,.096))
	if stage.has_method("hit_box"):
		stage.hit_box(root.transform*board.position,Vector3(1.75,.68,.104),Basis(Vector3.UP,yaw))
	var light:=Color("f4e9cd")
	_letter(board,"棠口林道",Vector3(.116,.166,.054),.177,light)
	_letter(board,"秦 岭 北 麓",Vector3(.11,-.023,.054),.062,Color("d2c8ab"))
	_letter(board,"保护区边界    请勿越界",Vector3(.114,-.183,.054),.058,light)
	for y:float in [.008,.275]:
		for x:float in [-.43,.661]:_fasten(board,x,y,.054)
	# Use the chapter's own bends for the small engraved trace.
	var trace:=PackedVector2Array()
	for p:Vector3 in stage.PATH:
		trace.append(Vector2(-.808+p.x*.00114,.049-p.z*.00152))
	var strokes:=SurfaceTool.new()
	strokes.begin(Mesh.PRIMITIVE_TRIANGLES)
	_engrave(strokes,trace,.004)
	_engrave(strokes,PackedVector2Array([Vector2(.321,.448),Vector2(.405,.571),Vector2(.493,.448)]),.011)
	_engrave(strokes,PackedVector2Array([Vector2(.461,.494),Vector2(.508,.544),Vector2(.58,.448)]),.009)
	_engrave(strokes,PackedVector2Array([Vector2(-.267,-.094),Vector2(.486,-.094)]),.0016)
	strokes.generate_normals()
	var ink:=StandardMaterial3D.new()
	ink.albedo_color=Color("c5d6b9")
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	strokes.set_material(ink)
	_piece(board,strokes.commit(),Vector3(0.,0.,.054))

static func _engrave(st:SurfaceTool,line:PackedVector2Array,width:float)->void:
	for i in range(1,line.size()):
		var a:=line[i-1]
		var b:=line[i]
		var e:=a.direction_to(b)*width
		var off:=e.orthogonal()
		for p:Vector2 in [a-e-off,b+e-off,b+e+off,a-e-off,b+e+off,a-e+off]:
			st.add_vertex(Vector3(p.x,p.y,0.))

static func _root(stage:Variant,at:Vector2,yaw:float,width:float,height:float)->Node3D:
	var root:=Node3D.new()
	stage.add_child(root)
	root.position=stage.at(at)
	root.rotation=Vector3(.018,yaw,.028*sin(at.x))
	var peg:=stake(Vector3(width,height+.28,.081),at.y*.037)
	_piece(root,peg,Vector3(0,height*.5-.14,0))
	if stage.has_method("hit_box"):stage.hit_box(stage.at(at,height*.5),Vector3(width,height,.085))
	return root

static func _plank(root:Node3D,size:Vector3,offset:Vector3,seed_value:float)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var grain:=wood(false,seed_value)
	grain.set_shader_parameter("waymark",true)
	mesh.material=grain
	return _piece(root,mesh,offset)

# Each finger is one thin, split board with a sawn point and a light-catching bevel.
static func _finger(root:Node3D,title:String,side:float,y:float,twist:float)->void:
	var outline:=PackedVector2Array([Vector2(-.086,-.082),Vector2(.31,-.088),Vector2(.532,-.083),
			Vector2(.656,.001),Vector2(.526,.084),Vector2(.266,.089),Vector2(-.089,.083),
			Vector2(-.086,.038),Vector2(-.069,.033),Vector2(-.087,.031)])
	if side<0.:outline.reverse()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var depth:=Vector3(0,0,.014)
	var mid:=Vector3(.26*side,0,0)
	for i in outline.size():
		var a:=Vector3(outline[i].x*side,outline[i].y,0)
		var b:=Vector3(outline[(i+1)%outline.size()].x*side,outline[(i+1)%outline.size()].y,0)
		var u:=a.lerp(mid,.021)+depth
		var v:=b.lerp(mid,.021)+depth
		var back:=depth*2.
		var l:=a+depth*.72
		var r:=b+depth*.72
		for q in [mid+depth,v,u,mid-depth,u-back,v-back,u,v,r,r,l,u,l,r,b-depth,b-depth,a-depth,l,a-depth,b-depth,v-back,v-back,u-back,a-depth]:
			st.add_vertex(q)
	st.generate_normals()
	var mat:=wood(false,y)
	mat.set_shader_parameter("waymark",true)
	st.set_material(mat)
	var board:=_piece(root,st.commit(),Vector3(0,y,.056))
	board.rotation=Vector3(0,twist,.048*side)
	_letter(board,title,Vector3(.303*side,0,.0155),.113,Color("fff0cf"))
	for h:float in [-.039,.04]:_fasten(board,0.,h,.014)

static func fork(stage:Variant,at:Vector2,yaw:float)->void:
	var root:=_root(stage,at,yaw,.124,1.84)
	_finger(root,"板石坡",-1.,1.57,-.14)
	_finger(root,"冷杉弯",1.,1.304,.115)
	# The branches approach almost side-on. A single flat rear plaque
	# disappears edge-on from the woods. Fold two slats around a rear brace.
	_piece(root,stake(Vector3(.074,.13,.51),.83),Vector3(0,1.072,-.274))
	for side:float in [-1.,1.]:
		var back:=_plank(root,Vector3(.503,.169,.024),Vector3(.118*side,1.085,-.299),.79)
		back.rotation.y=-side*1.162
		_letter(back,"天方台",Vector3(0,0,-.014),.119,Color("f7ecd2"),true)
		for x:float in [-.216,.216]:
			_fasten(back,x,0.,-.018)
	for i in 2:
		var band:=BoxMesh.new()
		band.size=Vector3(.128,.028,.085)
		band.material=painted("ab4524",band.size*.5)
		_piece(root,band,Vector3(0,1.746+i*.043,0))

static func upright_text(root:Node3D,title:String,start:float,z:float)->void:
	for back:bool in [false,true]:
		for j in title.length():
			_letter(root,title[j],Vector3(.003*sin(j*2.5),start-.159*j,-z if back else z),.141,Color("992d19"),back)

static func post(stage:Variant,at:Vector2,title:String,yaw:float)->void:
	if title.contains("/") or title=="闻公旧站":
		# Two staggered slats, with the return destination on the downhill face.
		var root:=_root(stage,at,yaw,.103,1.59)
		var names:=title.split("/",false)
		var upper:=names[0].strip_edges()
		var lower:=names[1].strip_edges() if names.size()>1 else "撤离点"
		var home:="棠口林道" if upper=="林线" else ("盆景原" if upper=="沟口" else "湖前石槛")
		for i in 2:
			var plank:=_plank(root,Vector3(.711,.146,.025),Vector3(0,1.334-.15*i,.053),.49+.42*i)
			plank.rotation.z=.014-.019*i
			_letter(plank,upper if i==0 else lower,Vector3(0,0,.014),.117 if i==0 else .102,Color("fbf1dc"))
			for side:float in [-1.,1.]:
				_fasten(plank,side*.31,0,.013)
				if i==0:
					var rail:=_piece(root,stake(Vector3(.045,.467,.067),.64+.12*side),Vector3(side*.362,1.25,.042))
					rail.rotation.z=.018*side
		var rear:=_plank(root,Vector3(.56,.143,.024),Vector3(0,1.24,-.053),.314)
		_letter(rear,home,Vector3(0,0,-.014),.108,Color("f3e2be"),true)
		return
	var root:=_root(stage,at,yaw,.192,1.56)
	var beam:=root.get_child(0) as MeshInstance3D
	(beam.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("sapwood",true)
	upright_text(root,title,1.355,.042)
	var stripe:=BoxMesh.new()
	stripe.size=Vector3(.194,.032,.083)
	stripe.material=painted("903428",stripe.size*.5)
	_piece(root,stripe,Vector3(0,.448,0))
