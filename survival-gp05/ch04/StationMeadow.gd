extends RefCounted

# Local planting for the old station. All instances are visual only.
# Tufts, heath and granite share the ridge's existing weather and snow inputs.
const BRANCHES=preload("res://ch01/landmarks/Foliage.gd")
const ORIGIN:=Vector2(1696.,-724.)
const SIZE:=Vector2i(512,384)
const SCALE:=4.
const FIR:=0
const SAPLING:=1
const SCRUB:=2
const SEDGE:=3
const HEATH:=4
const BLOOM:=5
const LEDGE:=6
const CHIP:=9

var random:=RandomNumberGenerator.new()
var batches:Dictionary={}
var shade:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
var stamps:Array[Image]=[]

func _init()->void:
	random.seed=75181
	shade.fill(Color.BLACK)
	# A reusable soft footprint. Its red channel records light lost at
	# ground level even on renderers without screen-space occlusion.
	for radius:int in [2,4,7,13]:
		var brush:=Image.create_empty(2*radius+1,2*radius+1,false,Image.FORMAT_RGBA8)
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var d:=float(x*x+y*y)/float(radius*radius)
				brush.set_pixel(x+radius,y+radius,Color(1.,0.,0.,.62*pow(maxf(0.,1.-d),3.)))
		stamps.append(brush)

func contact(p:Vector2,index:int)->void:
	var brush:=stamps[index]
	var center:=Vector2i(((p-ORIGIN)*SCALE).round())
	shade.blend_rect(brush,Rect2i(Vector2i.ZERO,brush.get_size()),center-brush.get_size()/2)

func plant(kind:int,tr:Transform3D,tint:Color)->void:
	var cell:=42. if kind<SEDGE or kind>=LEDGE else 23.
	var key:=Vector3i(floori(tr.origin.x/cell),floori(tr.origin.z/cell),kind)
	if not batches.has(key):batches[key]=[[],[]]
	batches[key][0].append(tr)
	batches[key][1].append(tint)

func pine(p:Vector2,tr:Transform3D,h:float,value:float,western:=false)->void:
	# Reserve full three-way branch fans for trees along the walk and glade.
	var cross_slope:=p.y+679.-(p.x-1781.)*.173
	var close:=western or absf(cross_slope)<15. or p.distance_to(Vector2(1767.,-660.))<23.
	var kind:=SCRUB if h<2.4 or not close else (FIR if h>7.3 else SAPLING)
	var tilt:=.094*sin(p.x*2.76+p.y*.52)
	tr.basis=Basis(Vector3.FORWARD,tilt)*tr.basis.scaled_local(Vector3(1.15,1.,1.04))
	var warm:=.5+.5*sin(p.x*.63+p.y*.43)
	var tint:=Color(.57,.76,.69).lerp(Color(.87,.89,.53),warm)*value
	plant(kind,tr,Color(tint.r,tint.g,tint.b))
	if not western:contact(p,3 if h>4. else 1)

# Short branched shoots, pairs of lance-shaped leaves and a few terminal flowers.
# Encode the linear leaf palette in UV.x and UV2. This bypasses the instance
# colour multiplier on WebGL, while UV.y controls wind along each shoot.
func _leaf(st:SurfaceTool,base:Vector3,axis:Vector3,side:Vector3,colour:Color)->void:
	var flower:=colour.r>.19
	var mid:=base+axis*(.65 if flower else .57)+Vector3.UP*side.length()*.55
	var normal:=(base+Vector3.UP*.42+axis*2.).normalized()
	var tip:=base+axis
	var rim:=mid+side
	var ridge:=mid+Vector3.UP*side.length()*(.41 if not flower else -.38)
	var points:PackedVector3Array
	if flower:
		# A cupped corolla with a wide lip and a darker throat.
		var a:=tip-side*.61
		var b:=tip+side*.61
		points=PackedVector3Array([base,mid-side,ridge,mid-side,a,ridge,a,b,ridge,ridge,b,rim,ridge,rim,base])
	else:
		points=PackedVector3Array([base,mid-side,tip,base,tip,rim])
	for pt in points:
		var tint:=colour.darkened(.58 if pt==base else (.21 if pt==rim or pt==ridge else 0.))
		# Mark the whole petal, including its dark base, with the sign of blue.
		st.set_uv2(Vector2(tint.g,-tint.b if flower else tint.b))
		st.set_normal((normal+(pt-mid)*4.).normalized())
		st.set_uv(Vector2(tint.r,clampf(pt.y,0.,1.)))
		st.add_vertex(pt)

func _heath(flowering:bool)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 38:
		var axis:=Vector3.BACK.rotated(Vector3.UP,2.4*j)
		var r:=sqrt(random.randf())
		var root:=axis*r*.23-Vector3.UP*.075
		var stem:=axis*r*.36+Vector3.UP*random.randf_range(.56,.83)*(1.-.34*r)
		var tangent:=axis.cross(Vector3.UP)
		_leaf(st,root,stem,tangent*.014,Color(.071,.044,.022))
		for k in 11:
			var f:=float(k)/11.
			var tip:=root+stem*(.21+.79*f)
			var radial:=axis.rotated(Vector3.UP,k*2.4+.5*sin(j*7.))
			var reach:=radial*(.22-.083*f)+Vector3.UP*random.randf_range(.01,.14)
			var leaf:=Color(.016,.038,.017).lerp(Color(.144,.233,.073),f*(.23+.77*random.randf()))
			_leaf(st,tip,reach,radial.cross(Vector3.UP)*(.052-.02*f),leaf)
		if flowering and j%3==0:
			for k in 7:
				var petal:=axis.rotated(Vector3.UP,k*2.4)
				var pink:=Color(.32,.044,.105).lerp(Color(.87,.42,.69),random.randf())
				_leaf(st,root+stem,petal*.078+Vector3.UP*random.randf_range(.018,.071),petal.cross(Vector3.UP)*.039,pink)
	st.index()
	return st.commit()

func _bed(owner,p:Vector2,angle:float,scale:float)->void:
	# The exposed lip runs across the fall line. Broken plates spill downslope.
	for j in 19:
		var small:=j>=4
		var size:=scale*random.randf_range(.14,.6)*(1. if small else 2.6)
		var q:=p+Vector2(random.randfn(0.,1.22),random.randfn(.36,.55)).rotated(angle)*scale
		if owner._gap(q)<.6+size or owner.stage.water(q):continue
		var pale:=random.randf_range(1.05,1.85)
		var dim:=Vector3(1.35,random.randf_range(.64,1.21),.89)*size
		var basis:=Basis(Vector3.UP,-angle+random.randfn(0.,.49))*Basis(Vector3.FORWARD,random.randfn(.09,.29))
		var tr:=Transform3D(basis.scaled_local(dim),owner.stage.at(q,dim.y*.047))
		plant((CHIP if small else LEDGE)+j%3,tr,Color(pale,pale*.948,pale*.89))
		if size>.17:contact(q,2 if size>.85 else (1 if size>.46 else 0))

func _thicket(owner,p:Vector2,size:float,flowers:bool)->void:
	for j in 8:
		var q:=p+Vector2.from_angle(j*2.4)*random.randf_range(.13,1.36)*size
		var s:=size*random.randf_range(.47,1.19)
		if owner._gap(q)<.7+s*.64 or owner.stage.water(q):continue
		var basis:=Basis(Vector3.UP,random.randf()*TAU).scaled_local(Vector3(1.06,random.randf_range(.72,1.42),.87)*s)
		var kind:=BLOOM if flowers and j%3!=1 else HEATH
		plant(kind,Transform3D(basis,owner.stage.at(q,-.026)),Color(random.randf_range(.81,1.22),.4,.22,.35))
		contact(q,1 if s<.98 else 2)

func _plant_strip(owner,station:Vector2,strip:int)->void:
	# Thinning blades must not shift the stones or flower beds between platforms.
	var light:=OS.has_feature("web") or OS.has_feature("mobile")
	for i in 2300:
		var along:=-74.+(strip+random.randf())*5.
		var across:=random.randf_range(-15.,17.)
		var p:=station+Vector2(along,across+along*.173)
		var edge:=smoothstep(-74.,-55.,along)*(1.-smoothstep(5.,14.,along))
		edge*=1.-smoothstep(10.,17.,absf(across))
		var patch:=.48+.24*sin(.64*p.x+.87*p.y)+.21*cos(.37*p.x-.81*p.y)+.11*sin(p.x*2.5+p.y*.91)
		if random.randf()>edge*(.57+.57*patch):continue
		var gap:float=owner._gap(p)
		if gap<.21 or p.distance_to(station)<3.6 or owner.stage.water(p):continue
		var lift:=smoothstep(.24,.99,gap)
		var s:=random.randf_range(.82,1.42)
		var h:=(.31+.62*patch)*random.randf_range(.72,1.29)*(.29+.71*lift)
		var basis:=Basis(Vector3.UP,random.randf()*TAU).scaled_local(Vector3(s,h,s))
		var tint:=Color(random.randf_range(.63,.98),.23+.38*patch,.54,.72)
		if light and i%4==0:continue
		plant(SEDGE,Transform3D(basis,owner.stage.at(p,-.014)),tint)
	# Group sizes and colour follow the same bands as the outcrops.
	for i in 12:
		var x:=-66.+(strip+random.randf())*4.5
		var z:=random.randf_range(2.4,13.)*(1. if i%2==0 else -1.)
		var p:=station+Vector2(x,z+x*.173)
		if p.distance_to(station)<6.:continue
		var size:=random.randf_range(.53,1.22)
		if i%3==0:_bed(owner,p,random.randf_range(-.25,.48),size)
		else:_thicket(owner,p,size,sin(.46*p.x+.37*p.y)>.48)

func _scree(owner,station:Vector2)->void:
	# Shallow chips break up the worn verge. Nothing here has a collider.
	for j in 170:
		var x:=random.randf_range(-63.,-4.)
		var center:=station+Vector2(x,x*.173+random.randfn(0.,1.23))
		if center.distance_to(station)<4.4:continue
		for i in 8:
			var p:=center+Vector2(random.randfn(0.,.35),random.randfn(0.,.21))
			var s:=random.randf_range(.04,.22)*lerpf(.39,1.,smoothstep(.13,.71,owner._gap(p)))
			var axis:=Basis(Vector3.UP,random.randf()*TAU)
			var tr:=Transform3D(axis.scaled_local(Vector3(1.16,.48,.72)*s),owner.stage.at(p,.019*s))
			var v:=random.randf_range(.92,1.63)
			plant(CHIP+j%3,tr,Color(v,v*.92,v*.86))

func build(owner,station:Vector2)->void:
	for strip in 18:
		_plant_strip(owner,station,strip)
	_scree(owner,station)
	var bark:=ShaderMaterial.new()
	bark.shader=preload("res://ch02/landmarks/timber.gdshader")
	bark.set_shader_parameter("grain",preload("res://ch02/landmarks/grain.png"))
	var needles:=ShaderMaterial.new()
	needles.shader=preload("res://ch01/landmarks/bough.gdshader")
	needles.set_shader_parameter("sprays",preload("res://ch02/landmarks/sprays.png"))
	owner.weather.fir_material(needles,-.54)
	owner.weather.fir_material(bark,0.)
	var meshes:Array[ArrayMesh]=[]
	for key:String in ["tree20","tree21","far20"]:
		var tree:=BRANCHES.branch_mesh(load("res://ch02/landmarks/"+key+".res"),key)
		tree.surface_set_material(0,bark)
		tree.surface_set_material(1,needles)
		meshes.append(tree)
	meshes.append(owner.blades)
	for flowering:bool in [false,true]:
		var shrub:=_heath(flowering)
		shrub.surface_set_material(0,owner.weather.grass)
		meshes.append(shrub)
	for i in 3:meshes.append(owner.crags[i])
	for i in 3:meshes.append(owner.stones[i])
	for key:Vector3i in batches:
		var items:Array=batches[key]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=meshes[key.z]
		mm.use_colors=key.z<SEDGE
		mm.use_custom_data=not mm.use_colors
		mm.instance_count=items[0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,items[0][i])
			if mm.use_colors:mm.set_instance_color(i,items[1][i])
			else:mm.set_instance_custom_data(i,items[1][i])
		var cluster:=MultiMeshInstance3D.new()
		cluster.multimesh=mm
		if key.z in [SCRUB,SEDGE,HEATH] or key.z>=CHIP:
			cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		var reach:=320.
		if key.z==SEDGE:reach=44.
		elif key.z==HEATH or key.z==BLOOM:reach=59.
		elif key.z>=LEDGE:reach=85. if key.z>=CHIP else 180.
		cluster.visibility_range_end=reach+mm.get_aabb().size.length()*.5
		owner.stage.add_child(cluster)
	shade.generate_mipmaps()
	var map:=ImageTexture.create_from_image(shade)
	for mat:ShaderMaterial in [owner.weather.grass,owner.weather.terrain]:
		mat.set_shader_parameter("station_shade",map)
		mat.set_shader_parameter("station_bounds",Vector4(ORIGIN.x,ORIGIN.y,SCALE/SIZE.x,SCALE/SIZE.y))
