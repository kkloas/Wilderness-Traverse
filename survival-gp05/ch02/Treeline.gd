extends Node3D
signal chapter_finished

const Cross=preload("res://Crossing.gd")
const Runout=preload("res://ch02/env/Runout.gd")
const PATH := [Vector3(273,109.66,-94),
	Vector3(276,111.7772,-106),
	Vector3(275,113.1573,-114),
	Vector3(280,114.4941,-120),
	Vector3(294,117.1013,-126),
	Vector3(303,120.0955,-141),
	Vector3(298,122.1638,-152),
	Vector3(301,124.1154,-163),
	Vector3(306,126.66,-177),
	Vector3(302,130.504,-191),
	Vector3(306,134.8582,-207),
	Vector3(324,140.4275,-218),
	Vector3(335,143.3315,-218),
	Vector3(344,146.1872,-224),
	Vector3(346,149.9209,-238),
	Vector3(349,153.9595,-253),
	Vector3(363,158.66,-264),
	Vector3(346,156.4637,-269),
	Vector3(330,154.386,-274),
	Vector3(310,151.8948,-272),
	Vector3(294,149.6777,-280),
	Vector3(278,147.66,-277),
	Vector3(281,151.4876,-295),
	Vector3(291,155.3258,-310),
	Vector3(291,160.1545,-332),
	Vector3(302,165.1816,-351),
	Vector3(302,170.1942,-372),
	Vector3(310,175.9766,-394),
	Vector3(315,181.66,-416),
	Vector3(340,182.8198,-414),
	Vector3(357,183.6886,-406),
	Vector3(368,184.5488,-391),
	Vector3(381,185.1778,-387),
	Vector3(395,185.9016,-380),
	Vector3(403,186.5686,-368),
	Vector3(414,187.1976,-360),
	Vector3(422,187.66,-354),
	Vector3(432,190.8214,-361),
	Vector3(437,194.6717,-375),
	Vector3(432,198.7667,-390),
	Vector3(449,204.6386,-405),
	Vector3(457,208.8147,-419),
	Vector3(455,212.9909,-435),
	Vector3(461,217.66,-452),
	Vector3(471,219.7482,-472),
	Vector3(480,220.6538,-490),
	Vector3(490,221.66,-510)]
const FORK := [Vector3(278,147.66,-277),
	Vector3(266,151.3404,-295),
	Vector3(249,154.9287,-307),
	Vector3(246,157.6208,-322),
	Vector3(254,160.8454,-338),
	Vector3(268,163.9297,-347),
	Vector3(266,167.3813,-365),
	Vector3(278,170.9918,-379),
	Vector3(293,175.8518,-398),
	Vector3(315,181.66,-416)]
const STEP := 1.5
const ORIGIN := Vector2(105,-1030)
const NX := 480
const NZ := 661
const CAMP := Vector2(264,-83)
const TREE := Vector2(419,-350)
const LOOK := Vector2(363,-264)
const LOG_P := Vector2(314,-273)
const EXIT := Cross.PASS
const FW := Cross.UPHILL
const RIGHT := Cross.ACROSS_PASS
const JUNCTION:=Vector2(278,-277)
const WIND_ISLAND:=Vector2(272,-300)
const WHITE:=Vector2(312,-418)
const ENCLOSURE:=Vector2(328,-420)
const SIGHTS:=[
	["edge","风口",LOOK,9.,"从风口看云海和群山"],
	["white_slope","白石坡",WHITE,9.,"在白石旁找垒起的石堆"],
	["baiqi","白起庙遗址",ENCLOSURE,6.5,"白石坡东侧, 残石墙的缺口挂着红布"],
	["hut","偏冠树",TREE,6.,"看看山风把树冠吹向了哪一边"],
]
const WHITE_CAIRN:=WHITE+Vector2(-3.7,2.)
const CREST:=Vector3(687,280.66,-905)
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
var highland := preload("res://ch02/env/Highland.gd").new()
var boot_pos := Vector3.ZERO
var foot_time := 0.0
var support := StaticBody3D.new()
var branch_lengths:=PackedFloat32Array([0.])
var shortcut:=preload("res://ch01/RootPath.gd").new()
var wind_exposure:=.10
var gust_seen:=false
var gust_clock:=-1.
var hold_timer:=0.
var wait_test:=false
var reverse_test:=false
var fast:=false
var held:=false
var out_and_back:=false
var travelled:=0.
var ascent:=0.
var descent:=0.
var old_pos:=Vector3.ZERO
var flags:=0
var nav_timer:=0.
var pine
var wind_bus_name: StringName
var wind_filter:=AudioEffectLowPassFilter.new()
func p2(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func seg(p:Vector2,a:Vector2,b:Vector2)->Vector2:
	var ab := b-a
	var t := clampf((p-a).dot(ab)/ab.length_squared(),0,1)
	return Vector2(p.distance_to(a+ab*t),t)


func lane(p:Vector2,route:Array,distances:PackedFloat32Array)->Vector3:
	var d:=INF
	var arc:=0.
	var py:=0.
	for i in range(1,route.size()):
		var a:Vector3=route[i-1]
		var b:Vector3=route[i]
		var q:=seg(p,p2(a),p2(b))
		if q.x<d:
			d=q.x
			arc=lerpf(distances[i-1],distances[i],q.y)
			py=lerpf(a.y,b.y,q.y)
	return Vector3(py,d,arc)

func field(p:Vector2,planting:=false)->Vector3:
	var a:=lane(p,PATH,length)
	if not planting and not ridge_line.is_empty() and p.distance_squared_to(EXIT)<1600.:
		a.y=minf(a.y,Cross.gap(p,ridge_line))
	if not planting and shortcut.bounds.has_point(p):return shortcut.field(p,a)
	if not planting and Cross.in_gully(p):return Vector3(ground_y(p),maxf(4.,a.y),length[16])
	if planting and Cross.on_spur(p,6.):
		var dist:=Cross.gap(p,Cross.SPUR)
		if dist<a.y:return Vector3(ground_y(p),dist,length[16])
	if p.x>340. or p.y> -250. or p.y< -435.:return a
	var b:=lane(p,FORK,branch_lengths)
	if b.y>=a.y:return a
	b.z=lerpf(length[21],length[28],b.z/branch_lengths[-1])
	return b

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

# Sample the same windward ribs and convergent gullies for tree silhouettes,
# low shrubs, understorey and ground tint. The 1.5 m grid extends to the crest.
func _woodland(i:int,p:Vector2,n:Vector3)->Color:
	var pocket:=(h[i-4]+h[i+4]+h[i-4*NX]+h[i+4*NX])*.25-h[i]
	var basin:=(h[i-13]+h[i+13]+h[i-13*NX]+h[i+13*NX])*.25-h[i]
	var lee:=clampf(.13*pocket+.047*basin,-.46,.54)
	var shade:=clampf(.51+lee-.27*n.z+.15*n.x,0.,1.)
	var drift:=terrain_noise.get_noise_2d((p.x+.35*p.y)*.61,(p.y-.35*p.x)*.31)
	var runnel:=smoothstep(.11,.93,pocket+.042*basin+.42*drift)*smoothstep(.025,.21,1.-n.y)
	var stone:=maxf(runnel,smoothstep(.39,.65,1.-n.y+.13*drift))
	var limit:=171.+(shade-.5)*41.+drift*29.
	var forest:=1.-smoothstep(limit-16.,limit+15.,h[i])
	# A wind scoured saddle separates the two bands of trees on the far spur.
	var gap:=absf(p.y+359.+.39*(p.x-330.)+drift*22.)
	var opening:=(1.-smoothstep(12.,39.,gap))*(1.-smoothstep(36.,89.,absf(p.x-298.)))
	forest*=(1.-.76*opening)*(1.-.91*stone)
	return Color(forest,stone,shade)

func woodland_at(p:Vector2)->Color:
	var cell:=Vector2i(((p-ORIGIN)/STEP).round())
	return col[cell.y*NX+cell.x]

# Beyond the saddle this mesh is scenery. Resample the actual northern
# survey into the forest grid, including the walkable overlap and trail mask.
const RIDGE_ROW:=360
const EAST_ROW:=422 # Last complete z strip (-397 m) before the alpine survey ends.
var ridge_line:=PackedVector2Array()
var ridge_path:Callable
var ridge_extent:Vector2

func ridge_view()->PackedVector2Array:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://ch03/env/lines.json"))
	var origin:=Vector2(data.x0,data.z0)
	var width:=int(data.nx)
	var count:=width*int(data.nz)
	var file:=FileAccess.open("res://ch03/env/relief.bin",FileAccess.READ)
	var heights:=file.get_buffer(count*4).to_float32_array()
	preload("res://ch03/Ridge.gd").carve_foothills(heights,width,origin)
	var masks:=file.get_buffer(count*2)
	ridge_extent=Vector2(width-1,int(data.nz)-1)*.5
	for point:Array in data.main:ridge_line.append(Vector2(point[0],point[1]))
	ridge_path=func(point:Vector2)->float:
		var cell:=(point-origin).round()
		return masks[int(cell.x+width*cell.y)]*(8./255.)
	var uv:=PackedVector2Array()
	uv.resize(NX*(EAST_ROW+1))
	uv.fill(Vector2(8.,0.))
	for z in range(EAST_ROW+1):
		for x in range(NX):
			var p:=ORIGIN+Vector2(x,z)*STEP
			var d:=p-origin
			if d.x<0. or d.x>=width-1 or d.y<0. or d.y>=int(data.nz)-1:continue
			var a:=floori(d.x)+floori(d.y)*width
			var t:=d-d.floor()
			var north:=lerpf(heights[a],heights[a+1],t.x)
			var south:=lerpf(heights[a+width],heights[a+width+1],t.x)
			# Keep the high eastern buttress on the same slope as chapter 3.
			# Fall back to the forest bed in the hollow below its last spur.
			var east:=smoothstep(530.,587.,p.x)
			var collar:=lerpf(smoothstep(-493.,-462.,p.y),smoothstep(-442.,-397.,p.y),east)
			var blend:=smoothstep(0.,52.,d.x)*(1.-collar)
			var i:=z*NX+x
			h[i]=Cross.saddle(p,lerpf(h[i],lerpf(north,south,t.y),blend))
			var sample:=roundi(d.x)+roundi(d.y)*width
			uv[i]=Vector2(masks[sample]*(8./255.),masks[sample+count]/255.)
	return uv

# Cut two oblique drainages below the open crest. The exposed ribs break
# into smaller shelves downhill, outside all trail and landmark buffers.
func _heath_relief()->void:
	for z in range(371,464):
		for x in range(110,279):
			var p:=ORIGIN+Vector2(x,z)*STEP
			var w:=smoothstep(-473.,-444.,p.y)*(1.-smoothstep(-378.,-336.,p.y))
			w*=smoothstep(270.,305.,p.x)*(1.-smoothstep(481.,523.,p.x))
			if w<=0.:continue
			w*=smoothstep(12.,29.,field(p,true).y)
			w*=smoothstep(16.,29.,p.distance_to(ENCLOSURE))*smoothstep(17.,33.,p.distance_to(TREE))
			w*=smoothstep(11.,23.,seg(p,JUNCTION,WHITE).x)
			if w<=0. or fjord(p):continue
			var v:=p.y+418.
			var broken:=terrain_noise.get_noise_2dv(p*1.36)
			var axis:=p.x-383.-.53*v+5.8*broken
			var chute:=minf(absf(axis),absf(axis-24.+.26*v))
			var cut:=1.-smoothstep(1.,10.+.03*v,chute)
			var ledge:=terrain_noise.get_noise_2d(axis*.98,v*.46)
			var lip:=1.-smoothstep(.04,.31,absf(ledge-.13))
			var grit:=terrain_noise.get_noise_2dv(p*3.44)
			h[z*NX+x]+=w*(2.2*broken+1.55*lip-5.3*cut+.67*grit)

# The legacy grid folded upwards at its last rows to mask an empty sky.
# Continue the eastern ravine onto the same DEM as the forest below. Only
# the terrain beyond the last crossing is changed, never the trail collar.
func _eastern_valley()->void:
	var data:=FileAccess.get_file_as_bytes("res://ch01/env/hills.bin").to_float32_array()
	for z in range(395,NZ):
		for x in range(228,NX):
			var p:=ORIGIN+Vector2(x,z)*STEP
			var weight:=smoothstep(504.,568.,p.x)*smoothstep(-437.,-332.,p.y)
			# Soften the upturned outer corners before joining the valley.
			weight=maxf(weight,smoothstep(447.,519.,p.x)*smoothstep(-109.,-61.,p.y))
			weight=maxf(weight,smoothstep(778.,816.,p.x)*smoothstep(-436.,-370.,p.y))
			var uv:=(p+Vector2(720.,859.))/6.
			var i:=int(uv.y)*322+int(uv.x)
			var f:=uv-uv.floor()
			var a:=lerpf(data[i],data[i+1],f.x)
			var b:=lerpf(data[i+322],data[i+323],f.x)
			var rough:=terrain_noise.get_noise_2dv(p*.63)
			var side:=p.x-633.-.42*(p.y+330.)+17.*rough
			var channel:=1.-smoothstep(3.,82.,absf(side))
			var scar:=1.-smoothstep(1.,19.,absf(side-49.-.36*(p.y+297.)))
			var bed:=lerpf(a,b,f.y)-channel*34.-scar*11.+rough*13.
			h[z*NX+x]=lerpf(h[z*NX+x],bed,weight)

func ground() -> void:
	h=FileAccess.get_file_as_bytes("res://ch02/env/treeline.bin").to_float32_array()
	assert(h.size()==NX*NZ)
	var ridge_uv:=ridge_view()
	_heath_relief()
	_eastern_valley()
	for z in range(631,NZ):
		for x in range(86,112):
			h[z*NX+x]=Cross.approach(ORIGIN+Vector2(x,z)*STEP,h[z*NX+x])
	# Use the same continuous surface for the slope, collision and contours.
	for z in range(472,520):
		for x in range(162,205):
			var p:=ORIGIN+Vector2(x,z)*STEP
			h[z*NX+x]=Runout.surface(p,h[z*NX+x])
	for z in range(536,575):
		for x in range(131,159):
			var p:=ORIGIN+Vector2(x,z)*STEP
			h[z*NX+x]=shortcut.bed.ground(shortcut,p,h[z*NX+x])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	vertices.resize(h.size()); normals.resize(h.size())
	col.resize(h.size())
	col.fill(Color(0.,0.,.5))
	triangles.resize((NX-1)*(NZ-1)*6)
	for z in NZ:
		for x in NX:
			var p:=ORIGIN+Vector2(x,z)*STEP
			var i:=z*NX+x
			vertices[i]=Vector3(p.x,h[i],p.y)
	for z in NZ:
		for x in NX:
			var i:=z*NX+x
			normals[i]=Vector3(h[i-1 if x>0 else i]-h[i+1 if x<NX-1 else i],2.*STEP,h[i-NX if z>0 else i]-h[i+NX if z<NZ-1 else i]).normalized()
			if x>=13 and x<NX-13 and z>=280 and z<NZ-13:
				col[i]=_woodland(i,Vector2(vertices[i].x,vertices[i].z),normals[i])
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
	arrays[Mesh.ARRAY_COLOR]=col
	var preview:=DisplayServer.get_name()!="headless" or "--full" in OS.get_cmdline_user_args()
	var alpine:=PackedInt32Array()
	if preview:
		# Follow the base of the eastern spur rather than cutting straight
		# across the exposed face. Each terrain triangle belongs to one side.
		var row:=(NX-1)*6
		alpine=triangles.slice(0,RIDGE_ROW*row)
		var trees:=PackedInt32Array()
		for z in range(RIDGE_ROW,EAST_ROW):
			var edge:=lerpf(526.,616.,smoothstep(RIDGE_ROW,EAST_ROW,z))
			var split:=z*row+roundi((edge-ORIGIN.x)/STEP)*6
			trees.append_array(triangles.slice(z*row,split))
			alpine.append_array(triangles.slice(split,(z+1)*row))
		trees.append_array(triangles.slice(EAST_ROW*row))
		arrays[Mesh.ARRAY_INDEX]=trees
	else:
		arrays[Mesh.ARRAY_INDEX]=triangles

	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,highland.surface(self))
	if preview:
		var ridge:=preload("res://ch03/env/Skyline.gd").alpine_material(highland.field_tex)
		if ridge.shader!=preload("res://mobile/Highland.gdshader"):
			ridge.set_shader_parameter("granite_normal",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
			ridge.set_shader_parameter("granite_arm",preload("res://surfaces/lichen_rock_arm.jpg"))
			ridge.set_shader_parameter("pass_origin",ORIGIN)
			ridge.set_shader_parameter("survey_step",STEP)
			var elevation:=Image.create_from_data(NX,NZ,false,Image.FORMAT_RF,h.to_byte_array())
			ridge.set_shader_parameter("pass_elevation",ImageTexture.create_from_image(elevation))
		arrays[Mesh.ARRAY_VERTEX]=vertices.slice(0,ridge_uv.size())
		arrays[Mesh.ARRAY_NORMAL]=normals.slice(0,ridge_uv.size())
		arrays[Mesh.ARRAY_COLOR]=null
		arrays[Mesh.ARRAY_TEX_UV]=ridge_uv
		arrays[Mesh.ARRAY_INDEX]=alpine
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(1,ridge)
		const Ridge=preload("res://ch03/Ridge.gd")
		var ranges:=Ridge.build_ranges(self,highland.field_tex,ridge_extent,Ridge.RANGE_CENTER,335.,Vector2.ZERO,true)
		highland.ridge_materials.assign([ridge,ranges])
		highland.woodland_materials.append_array(highland.ridge_materials)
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


func at(p:Vector2,dy:=0.)->Vector3:
	return Vector3(p.x,ground_y(p)+dy,p.y)

func rock(p:Vector2,size:Vector3,yaw:float,tint:float,kind:=1,solid:=true)->void:
	if shortcut.clear_lane(p,2.):return
	var b:=Basis(Vector3.UP,yaw)
	var c:=Color(tint,tint*.997,tint*.96)
	var pos:=at(p,size.y*.29)
	var scale1:=Vector3(size.x/1.16,size.y/.41,size.z/.94)
	pine.group("slab"+str(kind%3),Transform3D(b.scaled_local(scale1),pos),c)
	if solid:
		hit_box(at(p,size.y*.43),size*Vector3(.76,.94,.76),b)
		support.get_child(-1).set_meta("scramble",true)

func landmarks()->void:
	pine=preload("res://ch02/landmarks/Woodlands.gd").new(self)
	Cross.join_woods(self,pine)
	Cross.post(self,Vector2(271.1,-94.6),"林线   /   盆景原",-.15)
	Cross.post(self,Vector2(392.9,-304.),"沟口  /  下撤",-.56)
	var t:=MeshInstance3D.new()
	t.mesh=pine.bent_tree()
	t.name="LastPine"
	t.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	t.position=at(TREE);t.rotation.y=-.57
	add_child(t)
	var bearing:=Basis(Vector3.UP,-.57)
	for p in [Vector3(-.4,.33,0),Vector3(.64,.55,-.1),Vector3(2.32,.52,.3)]:
		hit_box(t.position+bearing*p,Vector3(1.03,1.04,.78),bearing)
	for x in [-2.45,2.45]:
		for z in [-1.42,1.42]:hit_box(at(CAMP,1.08)+Vector3(x,0,z),Vector3(.29,2.15,.29))
	hit_box(at(CAMP,.75)+Vector3(0,0,-1.44),Vector3(4.9,1.57,.14))
	rock(Vector2(275.4,-93.3),Vector3(1.45,1.08,.95),-.21,1.97)
	rock(Vector2(276.5,-93.5),Vector3(.91,.72,.73),.06,1.75,0)
	rock(LOOK+Vector2(0.,5.6),Vector3(2.24,.87,1.93),.09,1.57,2)
	rock(WHITE,Vector3(3.72,3.9,2.),.23,2.3,2)
	rock(WHITE+Vector2(2.6,-.4),Vector3(1.77,2.42,1.48),-.13,1.86,0)
	preload("res://surfaces/RidgeRelics.gd").new(highland.masonry,48112).ruin(self,ENCLOSURE)
	preload("res://ch02/env/Threshold.gd").new().build(self,highland)
	ridge_path=Callable()
	ridge_line.resize(70)
	var surveyor:=preload("res://ch03/env/SurveyRig.gd").new()
	add_child(surveyor)
	surveyor.build()

func fjord(p:Vector2)->bool:
	var c:=seg(p,LOOK,TREE)
	if Cross.on_spur(p,3.6):return true
	if c.x<4.3+c.y*2. and c.y>.0 and c.y<1.:return true
	if p.distance_to(TREE)<7.:return true
	if p.distance_to(WHITE)<3.:return true
	if seg(p,JUNCTION,WHITE).x<2.1:return true
	return p.distance_to(EXIT)<6.2

func _wind_island()->void:
	# Dwarf crowns and a fractured cap above the fork. Keep the sightline
	# between the lookout and the solitary bent pine completely open.
	var island:=WIND_ISLAND
	var local:=RandomNumberGenerator.new()
	local.seed=8235
	# A low apron supports two broken courses and an offset cap. Keep
	# the top wider than the joints are high when seen from the fork.
	for i in 26:
		var angle:=i*2.4
		var p:=island+Vector2(cos(angle)*3.76,sin(angle)*2.83)
		if field(p,true).y<2.2:continue
		var s:=.99+.39*sin(i*1.72)
		rock(p,Vector3(1.68*s,.83*s,1.21*s),angle,1.94,i,s>1.)
	for i in 11:
		var tier:=floori(float(i)/5.)
		var col:=i%5
		var p:=island+Vector2((col-2)*1.54+.34*tier,.56*sin(i*3.6)-.5*tier)
		if tier==2:p=island+Vector2(.57,-.43)
		var size:=Vector3(2.31+.49*cos(i*2.),1.95+.41*sin(i*1.66),3.3-tier*.53)
		if tier==2:size=Vector3(3.07,.93,2.18)
		var pose:=Basis(Vector3.UP,.26*sin(i*1.37))*Basis(Vector3.BACK,-.19+.22*cos(i))
		var base:=at(p,.52+1.24*tier-.14*absf(col-2) if tier<2 else 3.04)
		pine.group("slab"+str(i%3),Transform3D(pose.scaled_local(size/Vector3(1.16,.41,.94)),base),Color(2.12,2.11,2.17))
		hit_box(base,size*Vector3(.77,.86,.78),pose)
		support.get_child(-1).set_meta("scramble",true)
	for i in 46:
		var p:=island+Vector2.from_angle(local.randf()*TAU)*local.randf_range(3.7,12.)
		if field(p,true).y<2.45 or fjord(p):continue
		var k:=local.randf_range(.42,.79)
		var scale_tree:=Vector3(k,.23+k*.44,k*.87)
		var bearing:=Basis(Vector3.UP,local.randf_range(-.8,-.38)).scaled_local(scale_tree)
		pine.group("bund"+str(i%3),Transform3D(bearing,at(p,-.04)),Color(.78,.91,.74))
		if i%4==0:
			pine.group("witness",Transform3D(bearing,at(p,-.04)),Color(.81,.95,.83))
			hit_box(at(p,.43),Vector3(.47,.9,.51))

	# Broken pale granite and scree, seated against the existing outcrop.
	for i in 134:
		var angle:=i*2.4
		var radius:=local.randf_range(.75,1.39)
		var p:=island+Vector2(cos(angle)*3.8,sin(angle)*2.49)*radius
		if field(p,true).y<1.36:continue
		var s:=local.randf_range(.33,1.03)
		var height:=s*(1. if radius>.96 else 2.46)
		var pose:=Basis(Vector3.UP,angle+.14)*Basis(Vector3.RIGHT,local.randf_range(-.4,.51))
		var size:=Vector3(s,height,.76*s)
		var base:=at(p,height*.34)
		pine.group("slab"+str(i%3),Transform3D(pose.scaled_local(size/Vector3(1.16,.41,.94)),base),Color.WHITE)
	var peak:=at(island+Vector2(.57,-.43),3.43)
	for i in 24:
		var offset:=Vector3(local.randf_range(-2.33,1.63),0.,local.randf_range(-1.16,1.03))
		offset.y=-.22*absf(offset.x)-.17*absf(offset.z)-.16
		var pose:=Basis(Vector3.UP,local.randf_range(-.65,.5))*Basis(Vector3.BACK,local.randf_range(-.34,.17))
		pine.group("slab"+str(i%3),Transform3D(pose.scaled_local(Vector3(1.2,1.16,.98)),peak+offset),Color.WHITE)
	for base:Vector3 in [peak+Vector3(-1.56,-.28,.44),peak+Vector3(.96,-.11,.51)]:
		for i in 5:
			var k:=.49-.069*i
			var pose:=Basis(Vector3.UP,i*2.3).scaled_local(Vector3(k,k*.67,k))
			pine.group("slab"+str(i%3),Transform3D(pose,base),Color.WHITE)
			base+=Vector3(.018*sin(i*2.4),k*.22,.013)
	# Short broken ledges at the exposed northern edge of the crown.
	for i in 29:
		var x:=local.randf_range(-3.05,2.78)
		var lip:=peak+Vector3(x,-.46-.29*absf(x)-local.randf_range(.03,1.28),-1.27-.42*sin(i*.62))
		var pose:=Basis(Vector3.UP,local.randf_range(-.29,.27))*Basis(Vector3.BACK,local.randf_range(-.53,.42))
		var k:=local.randf_range(.49,1.26)
		pine.group("slab"+str(i%3),Transform3D(pose.scaled_local(Vector3(1.42,.92,1.16)*k),lip),Color.WHITE)
	# The brush cuts live in the wood. Small wedges brace it on the existing cap.
	var timber:=Cross.stake(Vector3(.267,1.86,.154),.67)
	var grain:=timber.material as ShaderMaterial
	grain.set_shader_parameter("carved",true)
	grain.set_shader_parameter("inscription",preload("res://ch02/landmarks/aoshan.svg"))
	var base:=peak+Vector3(-.28,.04,-.1)
	make_instance(timber,grain,base+Vector3(0.,.59,0.),Basis(Vector3.UP,-.34)*Basis(Vector3.BACK,.047))
	for i in 9:
		var a:=i*2.40
		var k:=.17+.096*(1.+sin(4.1*i))
		var wedge:=Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,.24+.44*sin(i*3.5))
		var foot:=base+Vector3(cos(a)*.222,.304+.044*sin(a),sin(a)*.163)
		pine.group("slab"+str(i%3),Transform3D(wedge.scaled_local(Vector3(k,k*1.28,k*.73)),foot),Color(.87,.86,.85))
	pine.windward(self)

# Keep the existing trunks and their independent collision proxies. Above the
# old stand, sheltered folds support dark fingers of fir, then only krummholz.
# Timber advances as broken fingers on the two sides of each drainage.
# The high stand on the west shoulder frames the grassy opening beyond it.
func _sheltered_firs(local:RandomNumberGenerator)->void:
	for axis:Vector4 in [
			Vector4(380,-330,383,-351),Vector4(382,-339,393,-347),
			Vector4(394,-323,399,-346),Vector4(427,-307,435,-328),
			Vector4(447,-296,450,-320),Vector4(442,-313,455,-343),
			Vector4(464,-320,465,-357),Vector4(481,-300,491,-318),
			Vector4(360,-315,340,-308),Vector4(363,-318,329,-330),
			Vector4(359,-342,338,-354),Vector4(354,-347,343,-374),
			Vector4(374,-335,363,-361),Vector4(334,-378,324,-365),
			Vector4(324,-446,344,-451),Vector4(307,-443,303,-427)]:
		var start:=Vector2(axis.x,axis.y)
		var end:=Vector2(axis.z,axis.w)
		var side:=start.direction_to(end).orthogonal()
		for j in 117:
			var t:=local.randf_range(-.21,1.18)
			var reach:=local.randfn(.0,6.-3.2*t)
			var q:=start.lerp(end,t)+side*(reach+2.2*sin(t*4.3+axis.x))
			if fjord(q) or Cross.in_gully(q) or q.distance_to(TREE)<12.5 or field(q,true).y<6.6:continue
			var fit:=woodland_at(q)
			if fit.g>.83 and local.randf()>.13:continue
			var fringe:=smoothstep(.0,1.,.93-.63*t+.62*(fit.b-.5)-.029*absf(reach))
			var size:=local.randf_range(.7,1.21)
			var hue:=local.randf_range(.54,.95)
			var pose:=Basis(Vector3.UP,local.randf()*TAU)
			if fringe<.26 and j%4==0:
				var young:=Vector3(1.36,.56,1.11)*size
				pine.group("bund"+str(j%3),Transform3D(pose.scaled_local(young),at(q,-.12)),Color(.71,.89,.59)*hue)
			else:
				var height:=(3.2+8.4*fringe)*size
				var width:=size*(.57+.68*fringe)
				pose.y+=Vector3(.23,0.,.1)*(1.-fringe)
				var bulk:=Vector3(width,height/16.,width*.86)
				pine.group("far20",Transform3D(pose.scaled_local(bulk),at(q,-.27)),Color(.64,.86,.72)*hue)

# Scatter angular flakes on the actual talus cuts. Follow the local grade,
# avoid the living trees' sight lines, and keep all loose stones off the tread.
func _wash(local:RandomNumberGenerator)->void:
	for i in 9200:
		var p:=Vector2(local.randf_range(309.,468.),local.randf_range(-450.,-304.))
		var scree:=woodland_at(p).g
		if scree<.39 or local.randf()>scree or field(p,true).y<3.7:continue
		if Cross.in_gully(p) or p.distance_to(TREE)<6.8 or p.distance_to(WHITE)<7.1:continue
		var fall:=Vector2(ground_y(p-Vector2.RIGHT)-ground_y(p+Vector2.RIGHT),
				ground_y(p-Vector2.DOWN)-ground_y(p+Vector2.DOWN))*.5
		var yaw:=-fall.angle()+local.randfn(0.,.42)
		var t:=Basis(Vector3.UP,yaw)*Basis(Vector3.FORWARD,atan(fall.length())+local.randfn(0.,.19))
		var r:=local.randf_range(.31,1.57)*(.62+.47*scree)
		var size:=Vector3(1.17,local.randf_range(.51,1.12),.84)*r
		var hue:=local.randf_range(.77,1.56)
		pine.group("slab"+str(i%3),Transform3D(t.scaled_local(size),at(p,-.046*r)),Color(hue,hue*.96,hue*.88))

	# The lee sides of the cuts hold small fans of broken flakes. Lower,
	# sheltered fringes alternate stones with spreading scrub and stunted fir.
	for i in 197:
		var p:=Vector2(local.randf_range(328.,440.),local.randf_range(-458.,-377.))
		var fall:=Vector2(ground_y(p-Vector2.RIGHT)-ground_y(p+Vector2.RIGHT),
				ground_y(p-Vector2.DOWN)-ground_y(p+Vector2.DOWN))*.5
		if fall.length()<.29 or field(p,true).y<9. or p.distance_to(ENCLOSURE)<15.:continue
		var along:=fall.normalized()
		var side:=along.orthogonal()
		var normal:=Vector3(fall.x,1.,fall.y).normalized()
		var bed:=Basis(Quaternion(Vector3.UP,normal))
		var scree:=woodland_at(p).g>.38 or fall.length()>.83
		for j in 11:
			var reach:=local.randf_range(-1.,5.)
			var q:=p+along*reach+side*local.randfn(0.,1.24+.16*reach)
			if field(q,true).y<5.4 or fjord(q) or q.distance_to(ENCLOSURE)<10.:continue
			var turn:=Basis(Vector3.UP,-side.angle()+local.randfn(0.,.55))
			var k:=local.randf_range(.38,1.38)
			if scree and j%4!=1:
				var r:=(1.-.13*reach)*k
				var size:=Vector3(1.27,1.11,.91)*r
				pine.group("slab"+str(i%3),Transform3D((bed*turn).scaled_local(size),at(q,-.09*r)),Color(1.78,1.81,1.84))
			elif not scree and j==0 and ground_y(q)<194.:
				turn.y+=Vector3(.33,0.,.14)
				pine.group("far20",Transform3D(turn.scaled_local(Vector3(.44,.23,.39)*k),at(q,-.16)),Color(.62,.81,.74))
			else:
				var size:=Vector3(1.61,1.51,1.35)*k
				pine.group("bramble",Transform3D(turn.scaled_local(size),at(q,-.06)),Color(.82,.98,.75))

func _timberline()->void:
	var local:=RandomNumberGenerator.new()
	local.seed=860011
	for i in 9600:
		var p:=Vector2(local.randf_range(191.,562.),local.randf_range(-510.,-215.))
		var habitat:=woodland_at(p)
		var pockets:=habitat.r
		var density:=pockets*(.52+.48*habitat.b)
		var fringe:=smoothstep(174.,192.,p.x)*(1.-smoothstep(507.,562.,p.x))
		fringe*=smoothstep(-510.,-455.,p.y)*(1.-smoothstep(-267.,-215.,p.y))
		# Interlock with the original stand instead of doubling its density.
		var overlap:=(1.-smoothstep(-324.,-287.,p.y))+smoothstep(406.,461.,p.x)
		density*=fringe*clampf(overlap,.18,1.)
		if local.randf()>.62*density or fjord(p) or Cross.in_gully(p):continue
		if field(p,true).y<8.5 or p.distance_to(TREE)<14. or p.distance_to(WIND_ISLAND)<9.:continue
		var crown:=local.randf_range(.72,1.24)
		var yaw:=local.randf_range(-.94,.36)
		var tone:=local.randf_range(.53,.94)
		if pockets>.54 and habitat.g<.51:
			var height:=lerpf(3.7,12.7,smoothstep(.34,1.,pockets))*crown
			var width:=clampf(.61*sqrt(height/10.),.28,.78)
			var pose:=Basis(Vector3.UP,yaw+float(i%5)*1.09)
			pose.y+=Vector3(.19,0.,.08)*(1.-pockets)
			var scale_tree:=Vector3(width/.69,height/16.,width/.69)
			pine.group("far20",Transform3D(pose.scaled_local(scale_tree),at(p,-.18)),Color(.79,.93,.89)*tone)
		else:
			var pose:=Basis(Vector3.UP,yaw).scaled_local(Vector3(1.38,.47+pockets,.74)*crown)
			pine.group("bund"+str(i%3),Transform3D(pose,at(p,-.11)),Color(.81,.89,.65)*tone)

func woods()->void:
	# Correlated stands on the shady flank. Leave the B window and C re-entry dark/light contrast untouched.
	var n:=0
	for j in 8300:
		var p:=Vector2(rng.randf_range(173.,443.),rng.randf_range(-404.,-46.))
		var y:=ground_y(p)
		if y>164. or y<26. or p.distance_to(CAMP)<5.44 or fjord(p):continue
		if p.y< -301. and p.x>220.:continue
		if p.x>349. and p.y< -237. and p.distance_to(LOOK)<20.:
			if absf((p-LOOK).normalized().dot((TREE-LOOK).normalized()))>.952:continue
		var info:=field(p,true)
		if (p.distance_to(JUNCTION)<12. and info.y<5.9) or (p.distance_to(Vector2(320,-273))<9. and info.y<4.7):continue
		if info.y<2.85 or (p.y< -230. and info.z<222. and info.y<4.9):continue
		if p.y< -252. and info.z>285. and p.distance_to(JUNCTION)<10.:continue
		var sample:=terrain_noise.get_noise_2dv(p)
		if sample<-.25 and info.y>7.7:continue
		var size:=rng.randf_range(7.4,15.5)*lerpf(1.,.44,smoothstep(112.,160.,y))
		var kind:=1 if info.z>121. and info.z<212. and j%7==0 else 2
		if p.distance_to(LOOK)<16.:size*=.57
		# Lower wind-pruned crowns at the outcrop, keeping the same trunks.
		size*=lerpf(.24,1.,smoothstep(5.,10.,p.distance_to(WIND_ISLAND)))
		var near:=info.y<26.
		var girth:=rng.randf_range(.47,.86)*pow(size/12.,.59)
		var angle:=rng.randf()*TAU
		if Cross.forest_edge(p)<27. or Cross.gap(p,Cross.APPROACH)<3.7 or Cross.in_gully(p):continue
		# Sample a 12 m cross-slope profile, independently of collision size.
		var west:=ground_y(p-Vector2(6.,0.));var east:=ground_y(p+Vector2(6.,0.))
		var north:=ground_y(p-Vector2(0.,6.));var south:=ground_y(p+Vector2(0.,6.))
		var hollow:=clampf(((west+east+north+south)*.25-y)*.22,-.23,.22)
		var aspect:=clampf((north-south+west-east)*.012,-.09,.09)
		var crown:=clampf(1.+hollow+aspect-.09*smoothstep(123.,161.,y),.72,1.19)
		var habitat:=woodland_at(p)
		var exposure:=smoothstep(122.,166.,y)*(1.-habitat.r)
		crown*=1.-.33*exposure
		# Copper birch in mixed woods and dark, irregular fir clumps above.
		if y<132.+sample*11.-7.*habitat.b:kind=1
		elif habitat.r>.54 and habitat.b>.55:kind=2
		# Young trees under two breaks in the canopy. Leave their trunks
		# collidable and reduce both mesh and collision height together.
		if shortcut.bounds.has_point(p):
			var sunlight:=minf(p.distance_to(Vector2(309,-187)),p.distance_to(Vector2(321,-205)))
			var clearing:=1.-smoothstep(4.,9.,sunlight)
			if clearing>.26:kind=1
			size*=1.-clearing*.49
			girth*=1.-clearing*.53
		pine.plant(at(p,-.08),kind,size*crown,girth*lerpf(1.14,1.,crown-.6),angle,near)
		if near and not shortcut.clear_lane(p,2.):hit_box(at(p,size*.31),Vector3(.43,size*.67,.43))
		n+=1
	# Broken islands, with three distinct windswept silhouettes on each flank of D2.
	for core in [Vector2(267,-305),Vector2(250,-319),Vector2(262,-358),Vector2(282,-369),Vector2(286,-391),Vector2(295,-337),Vector2(319,-367),Vector2(331,-399),Vector2(364,-381),Vector2(378,-402),Vector2(391,-372),Vector2(320,-298),Vector2(339,-279),Vector2(289,-280),Vector2(305,-421),Vector2(229,-342)]:
		for j in 61:
			var p:Vector2=core+Vector2(rng.randfn(0.,6.7),rng.randfn(0.,6.9))
			if fjord(p) or field(p,true).y<3.58 or p.x>406.:continue
			var s:=rng.randf_range(.64,1.5)
			if j%6==0:
				rock(p,Vector3(1.8,.92,1.26)*s,rng.randf()*TAU,rng.randf_range(.69,1.46),j)
				continue
			var b:=Basis(Vector3.UP,rng.randf_range(-.65,.25)).scaled_local(Vector3(s,s*rng.randf_range(.7,1.3),s))
			var crown_h:=lerpf(.34,1.,smoothstep(5.,9.,p.distance_to(WIND_ISLAND)))
			var cover:=woodland_at(p)
			var top:=.64+.57*cover.r+.22*cover.b
			b=b.scaled(Vector3(1.08,crown_h*top,.92))
			var bronze:=Color(.85,.78,.53).lerp(Color(.68,.83,.72),cover.r)
			pine.group("bund"+str(j%3),Transform3D(b,at(p,-.06)),bronze.darkened(rng.randf()*.3))
			hit_box(at(p,.56*s*crown_h),Vector3(.64,1.13*crown_h,.67)*s)
	for j in 16300:
		var route:Array=FORK if j%6==0 else PATH
		var i:=rng.randi_range(1,route.size()-1)
		var a:=p2(route[i-1]);var b:=p2(route[i])
		var p:=a.lerp(b,rng.randf())+(a-b).normalized().orthogonal()*rng.randfn(0.,8.)
		var dist:=field(p,true).y
		if Cross.on_spur(p,2.):continue
		var eu:=p.distance_to(TREE)
		var rot:=Basis(Vector3.UP,rng.randf()*TAU)
		var s:=rng.randf_range(.42,1.34)
		var tint:=Color(1.,.93,.79).darkened(rng.randf()*.3)
		# The canopy, litter and rocks at the old camp turn come from
		# Crossing on both maps. Keep later scatter on the same seed.
		var shared:=p.distance_squared_to(Cross.STATION[1])<22.*22.
		if eu<2.8 or (dist<.9 and j%4==3):
			if shared:continue
			pine.group("litter",Transform3D(rot.scaled_local(Vector3.ONE*s*.63),at(p,.016)),tint)
		elif dist>.85 and j%4==0:
			var w:=minf(s*rng.randf_range(.13,1.65),dist-.72)
			if w>1.4 and dist>3.4 and not fjord(p):
				var angle:=rng.randf()*TAU
				var shade:=rng.randf_range(.75,1.5)
				if not shared:rock(p,Vector3(.94,.47,.83)*w,angle,shade,j)
			elif not shared:pine.group("slab"+str(j%3),Transform3D(rot.scaled_local(Vector3(w,w*.73,w)),at(p,-.084*w)),tint)
		elif shared:continue
		elif dist>2.25 and j%9==2 and p.x<406.:
			pine.group("bramble",Transform3D(rot.scaled_local(Vector3.ONE*s*1.74),at(p)),tint)
		elif dist>.89:
			pine.group("tuft",Transform3D(rot.scaled_local(Vector3.ONE*s*1.23),at(p)),tint)
	_timberline()
	var seedling:=RandomNumberGenerator.new()
	seedling.seed=4811
	_sheltered_firs(seedling)
	_wash(seedling)
	# Natural proscenium: a pair of evergreen trunks and a lower bronze birch
	# bracketing the same tree across the hollow; no screen-space arrow or camera trick.
	var view:=(TREE-LOOK).normalized()
	var side:=Vector2(-view.y,view.x)
	for cluster in [Vector4(-4.5,5.0,10.2,.62),Vector4(-3.94,8.4,7.8,.45),Vector4(-4.4,11.6,8.2,.41),Vector4(4.5,6.8,9.7,.47),Vector4(3.6,9.5,7.9,.42),Vector4(5.0,12.,11.5,.54)]:
		var p:Vector2=LOOK+view*cluster.y+side*cluster.x
		var yaw:=rng.randf()*TAU
		if Cross.on_spur(p,3.2) or Cross.in_gully(p):continue
		pine.plant(at(p,-.13),1 if cluster.z==8.2 else 2,cluster.z,cluster.w,yaw,true)
		hit_box(at(p,2.8),Vector3(.33,5.8,.33))
	for j in 23:
		var p:=LOOK+view*rng.randf_range(6.9,16.4)+side*rng.randf_range(-2.7,2.8)
		var sc:=rng.randf_range(.27,.71)
		if Cross.on_spur(p,2.8) or Cross.in_gully(p):continue
		pine.group("bund"+str(j%3),Transform3D(Basis(Vector3.UP,-.51).scaled_local(Vector3.ONE*sc),at(p)),Color(.8,.86,.76))
	Runout.scatter(self)
	_wind_island()
	pine.flush()
	print("TREELINE stands=",n," colliders=",support.get_child_count())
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
	camera.far=2250.
	player.add_child(camera)
	add_child(player)
	boot_pos=at(p2(PATH[0])-Vector2(2,-8).normalized()*6.,.10)
	reset()

func reset()->void:
	player.position=boot_pos
	player.velocity=Vector3.ZERO
	player.rotation=Vector3(0.,-.24498,0.)
	camera.rotation=Vector3.ZERO
	fog_started=false
	fog_timer=-1.
	cleared=false
	gust_seen=false;gust_clock=-1.;wind_exposure=.1;nav_timer=0.
	prompt.text="02 / 林线\nWASD 行走 · 鼠标观察 · R 回到入口 · Esc 释放鼠标"

func media()->void:
	add_child(audio);audio.position=at(LOG_P)
	audio.max_distance=66.;audio.unit_size=10.;audio.volume_db=-23
	audio.stream=preload("res://sound/stone.wav")
	add_child(feet);feet.stream=preload("res://sound/tread.wav");feet.volume_db=-20.
	add_child(wind);wind.stream=preload("res://sound/treeline_wind.wav");wind.volume_db=-32.
	var layer:=CanvasLayer.new()
	add_child(layer);layer.add_child(prompt)
	prompt.position=Vector2(18,17)
	prompt.add_theme_color_override("font_shadow_color",Color(.02,.027,.022,.96))
	prompt.add_theme_constant_override("shadow_offset_x",2)
	prompt.add_theme_constant_override("shadow_offset_y",2)


func _exit_tree()->void:
	for voice in [audio,wind,feet]:
		voice.stop()
		voice.stream=null
	if not wind_bus_name.is_empty():
		var idx:=AudioServer.get_bus_index(wind_bus_name)
		if idx>0:AudioServer.remove_bus(idx)

func accept_handoff(state:Dictionary)->void:
	player.position=state.get("position",boot_pos)
	player.velocity=state.get("velocity",Vector3.ZERO)
	player.rotation.y=float(state.get("yaw",-.24498))
	camera.rotation.x=float(state.get("pitch",0.))
	var w=state.get("weather",{})
	if w is Dictionary:
		highland.mode=int(w.get("mode",highland.mode))
		highland.phase=float(w.get("phase",highland.phase))
		highland.wet=float(w.get("wet",highland.wet))
		highland.drift=float(w.get("drift",highland.drift))
		highland.manual=bool(w.get("manual",false))
	elif w is int:highland.mode=clampi(w,0,3)
	nav_timer=3.
	highland.flow(0.,-1.)

func prepare_terrain()->void:
	terrain_noise.seed=43217;terrain_noise.frequency=.044
	rng.seed=197746
	length.append(0.)
	for i in range(1,PATH.size()):length.append(length[-1]+PATH[i].distance_to(PATH[i-1]))
	for i in range(1,FORK.size()):branch_lengths.append(branch_lengths[-1]+FORK[i].distance_to(FORK[i-1]))
	shortcut.setup(self,true)
	add_child(support)
	ground();lighting();landmarks();woods();media();setup_player()
	shortcut.build(self)

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	timed=Scenario.qa=="through" or "--walk" in args or "--fork" in args or Array(args).any(func(s:String)->bool:return s.begins_with("--shots="))
	auto_branch="--fork" in args
	fast="--run" in args
	wait_test="--hold" in args
	reverse_test="--reverse" in args
	if h.is_empty():prepare_terrain()
	# One bus per active chapter, released on transition; shielding rolls off treble as well as gain.
	wind_bus_name=StringName("TreeWind_"+str(get_instance_id()))
	AudioServer.add_bus()
	var bus:=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,wind_bus_name)
	if AudioServer.get_bus_index(&"Ambience")!=-1:AudioServer.set_bus_send(bus,&"Ambience")
	wind_filter.cutoff_hz=1100.
	AudioServer.add_bus_effect(bus,wind_filter)
	wind.bus=wind_bus_name
	highland.flow(0.,-1.)
	if not timed and not Scenario.enabled():wind.play()
	if Scenario.enabled() and not timed:
		var herd:=preload("res://ch02/landmarks/TakinHerd.gd").new()
		herd.name="TakinHerd"
		add_child(herd)
	print("CH02 READY centreline=",length[-1]," D1=",length[28]-length[21]," D2=",branch_lengths[-1]," terrain=",h.size()," apron=",ground_y(EXIT)," origin=",ground_y(p2(PATH[0])))
	if timed:
		auto_idx=0
		for i in PATH.size():
			if auto_branch and i==22:
				for j in range(1,FORK.size()-1):auto_route.append(at(p2(FORK[j])))
			if auto_branch and i>=22 and i<28:continue
			auto_route.append(at(p2(PATH[i])))
		auto_route.append(at(EXIT+FW*2.))
		if reverse_test:
			for j in range(auto_route.size()-2,-1,-1):
				auto_route.append(auto_route[j])
				if p2(auto_route[j]).distance_to(JUNCTION)<.1:break
		old_pos=player.position
	for arg in args:
		if arg.begins_with("--shots="):capture(arg.trim_prefix("--shots="));return
	if not timed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func capture(dir:String)->void:
	timed=true
	set_physics_process(false)
	prompt.hide()
	var poses:Array=[LOOK,Vector2(417.9,-355.1),Vector2(429,-358.9),EXIT-FW*7.,JUNCTION+Vector2(.8,1.3),Vector2(273.,-94.),Vector2(413.7,-360.2),Vector2(445,-401),Vector2(320,-273),Vector2(246,-322),Vector2(302,-351),Vector2(445,-401),Vector2(421.1,-352.6)]
	var targets:Array=[at(TREE,1.7),at(TREE,1.24),at(TREE,1.38),CREST+Vector3.UP,at(Vector2(277,-292),2.3),at(CAMP,1.6),at(TREE,1.16),Vector3(406.,172.,-324.),at(Vector2(305,-274),2.1),at(Vector2(254,-338),1.5),at(Vector2(302,-372),1.4),Vector3(406.,172.,-324.),at(TREE,.86)]
	for i in poses.size():
		player.position=at(poses[i],.04);player.rotation.y=0.
		camera.look_at(targets[i])
		highland.exposure=wind_at(poses[i],field(poses[i]).z)
		highland.flow(0.,14. if i==7 else -1.)
		for j in 5: await RenderingServer.frame_post_draw
		print("SHOT ",i," save=",get_viewport().get_texture().get_image().save_png(dir.path_join("%02d" % (i+1)+".png")))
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


func wind_at(p:Vector2,m:float)->float:
	var e:=.14+.61*smoothstep(125.,222.,m)*(1.-smoothstep(229.,255.,m))+.71*smoothstep(304.,335.,m)
	if m>316. and m<467.:
		e-=.64*(1.-smoothstep(4.,16.,p.distance_to(Vector2(246,-322))))
		e-=.61*(1.-smoothstep(5.,17.,p.distance_to(Vector2(266,-365))))
		e-=.56*(1.-smoothstep(3.,10.,p.distance_to(Vector2(302,-351))))
	e-=.74*(1.-smoothstep(3.7,9.,p.distance_to(Vector2(421,-352))))
	return clampf(e+.15*smoothstep(601.,648.,m),.08,1.)

func checklook(where:Vector2,what:Vector3)->void:
	var a:=at(where,1.65)
	var ray:=PhysicsRayQueryParameters3D.create(a,what,4294967295,[player.get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	print("SIGHT ",where," -> ",what," clear=",hit.is_empty()," hit=",hit.get("position",Vector3.ZERO))

func _physics_process(delta:float)->void:
	var motion:=Vector3.ZERO
	var speed:=4.6 if (fast if timed else Input.is_key_pressed(KEY_SHIFT)) else 2.3
	if timed:
		if flags==0:
			checklook(LOOK,at(TREE,2.22));checklook(Vector2(330,-274),at(TREE,2.22))
			checklook(Vector2(429,-358.9),at(TREE,2.22));checklook(EXIT-FW*6.,CREST+Vector3.UP*5.)
			checklook(JUNCTION,at(WHITE,3.8))
			flags=1
		auto_elapsed+=delta
		var d:=p2(player.position).distance_to(p2(auto_route[auto_idx]))
		if wait_test and d<.28 and p2(auto_route[auto_idx]).distance_to(Vector2(422,-354))<.1 and not held:
			hold_timer+=delta
			if hold_timer<60.:
				speed=0.
			else:
				held=true
				print("WAIT sim_seconds=",hold_timer," exposure=",wind_exposure)
		# A loaded survival walker can take a timed rest on the final climb.
		# Count only unplanned stops against the traversal watchdog.
		var resting:=Scenario.qaa and Scenario.rest_until>0.
		auto_stall=auto_stall+delta if not resting and d>=last_dist-.003 and speed>.01 else 0.
		last_dist=d
		if d<.26 and speed>.01:
			print("WP ",auto_idx," t=",snappedf(auto_elapsed,.01)," pos=",player.position," exposure=",snappedf(wind_exposure,.01))
			if p2(auto_route[auto_idx]).distance_to(EXIT+FW*2.)<.1:out_and_back=true
			auto_idx+=1
			last_dist=INF
			if auto_idx>=auto_route.size():
				print("CHAPTER02 TRAVERSED fork=",auto_branch," run=",fast," hold=",held," reverse=",reverse_test," elapsed=",auto_elapsed," physical_m=",travelled," +",ascent," -",descent," completed=",cleared," event=",fog_started," cleared_timer=",fog_timer)
				if cleared and (held or not wait_test) and fog_started and ("--campaign-walk" in OS.get_cmdline_user_args() or Scenario.qa=="through"): Campaign.advance(self,2)
				else: get_tree().quit(0 if cleared and (held or not wait_test) and fog_started else 3)
				return
		if auto_stall>3. or auto_elapsed>(1400. if Scenario.qaa else 695.) or player.position.y<23.:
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
	if not timed:
		Cross.guard_pass(player,false,Scenario.enabled() and (Scenario.rescue.stage!="" or Scenario.core.state.down),Scenario.full_route,from_point)
	if Scenario.enabled():Scenario.trail.resolve(delta)
	var p:=p2(player.position)
	if Scenario.enabled():
		Scenario.step(delta,p.distance_to(from_point),motion.length_squared()>.001,player.is_on_floor())
		if Scenario.phase!="play":return
		var wx:Dictionary=Scenario.weather_read()
		highland.mode=int({"clear":0,"overcast":1,"fog":2,"rain":3,"wind":1,"snow":3}.get(wx.get("background",wx.id),0))
	var state:=field(p);var m:=state.z
	if timed:
		travelled+=player.position.distance_to(old_pos)
		ascent+=maxf(player.position.y-old_pos.y,0.)
		descent+=maxf(old_pos.y-player.position.y,0.)
		old_pos=player.position
	nav_timer+=delta
	if not gust_seen and p.distance_to(LOOK)<12.:
		gust_seen=true;gust_clock=0.
	if gust_seen:gust_clock+=delta
	if not Scenario.enabled() and m>601. and m<711. and not fog_started and state.y<13.:
		fog_started=true;fog_timer=0.
	if fog_timer>=0.:fog_timer+=delta
	var target:=wind_at(p,m)
	highland.exposure=target
	if gust_seen and gust_clock<3.:target*=.48
	wind_exposure=lerpf(wind_exposure,target,1.-exp(-delta*2.7))
	highland.clear_view=smoothstep(691.,726.,m)
	highland.flow(delta,fog_timer)
	var gate_open:=true
	if Scenario.enabled():
		prompt.hide()
		if not timed:Campaign.check_return(self,from_point,p)
		# Do not consume the one-shot gate signal while transfers are blocked.
		gate_open=Scenario.rescue.stage=="" and not Scenario.core.state.down
	var pass_pos:=Cross.pass_frame(p)
	var crossed:=Cross.crossing(2,p) if Scenario.full_route and not timed else Cross.on_pass(pass_pos,false)
	if gate_open and not cleared and crossed:
		cleared=true;nav_timer=0.
		prompt.text="02 / 双裂岩门 · 林线走完了。"
		chapter_finished.emit()
	if nav_timer>5.:prompt.text=""
	if not timed:
		var near_log:=not Scenario.enabled() and p.distance_to(LOG_P)<48.
		if near_log and not audio.playing:audio.play()
		elif not near_log and audio.playing:audio.stop()
		if not wind.playing:wind.play()
		var gust:=smoothstep(0.,6.,fog_timer)*(1.-smoothstep(18.,26.,fog_timer)) if not highland.manual else 0.
		wind_filter.cutoff_hz=lerpf(770.,14600.,wind_exposure*wind_exposure)
		wind.volume_db=lerpf(-39.,-16.,wind_exposure)+gust*3.
		if not Scenario.enabled() and motion.length_squared()>.2 and player.is_on_floor():
			foot_time+=delta
			if foot_time>(.34 if speed>3. else .50):
				foot_time=0.; feet.pitch_scale=rng.randf_range(.91,1.16);feet.play()
