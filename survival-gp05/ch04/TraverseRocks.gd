extends "res://ch03/env/Scree.gd"

const TEETH:=[Vector2(-5,-5),Vector2(0,-14)]
const WAYPOST=preload("res://Crossing.gd")

# A short index of nearby centreline segments. The baked wear mask can
# include 1.75 m of surface breakup, so it cannot measure obstacle clearance.
var segments:={}

func _index_paths()->void:
	for edge:Dictionary in stage.routes.edges:
		var pts:PackedVector2Array=edge.points
		for i in range(1,pts.size()):
			var a:=pts[i-1]
			var b:=pts[i]
			var lo:=((a.min(b)-Vector2.ONE*6.)/16.).floor()
			var hi:=((a.max(b)+Vector2.ONE*6.)/16.).floor()
			for z in range(int(lo.y),int(hi.y)+1):
				for x in range(int(lo.x),int(hi.x)+1):
					var cell:=Vector2i(x,z)
					if not segments.has(cell):segments[cell]=[]
					segments[cell].append([a,b])

func _gap(p:Vector2)->float:
	var d2:=36.
	var cell:=Vector2i((p/16.).floor())
	if segments.has(cell):
		for seg:Array in segments[cell]:
			d2=minf(d2,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,seg[0],seg[1])))
	return sqrt(d2)

func staged_geometry()->void:
	_index_paths()
	support.name="TraverseLandmarks"
	stage.add_child(support)
	rng.seed=46219
	blades=tuft()
	for i in 7:stones.append(jointed(i))
	var nodes:Dictionary=stage.routes.nodes
	for row in [["saddle",-6.,2.2],["scree",7.,3.],["upper",-6.,4.8],
			["lower",7.,2.6],["shoulder",-7.,4.],["view",-7.,3.7]]:
		var q:Vector2=nodes[row[0]]+Vector2(0,row[1])
		outcrop(q,Vector3(3.5,row[2],3.1),.27,1.26,.09)
	_teeth(nodes.teeth)
	flush(true)
	for key:String in ["sill","station"]:
		var p:Vector2=nodes[key]
		var dir:=Vector2(-4.,-4.) if key=="sill" else Vector2(0.,4.)
		WAYPOST.post(stage,p+dir,stage.routes.NAMES[key],-PI*.5)
	_inscription(nodes.inlet+Vector2(2.1,1.4),stage.routes.LAKE_NAME,"取水点",-.95,1.)
	_beacon(nodes.saddle+Vector2(-1.5,3.6))
	rng.seed=942215
	_cairn(nodes.sill+Vector2(3,-9),.85)
	_cairn(nodes.inlet+Vector2(-3.,-1.),.94)
	_cairn(nodes.view+Vector2(-4.,3.),1.1)
	_station(nodes.station)
	_summit(nodes.peak)
	flush(true)
	rng.seed=62874
	_heath(stage.routes.CAIRNS)
	flush()
	# Rock fans descend across the routes, independently of their centre lines.
	rng.seed=123028
	_fan(nodes.scree+Vector2(-21.,-122.),Vector2(.24,1.),144.,32.,35)
	_fan(nodes.scree+Vector2(-29.,-52.),Vector2(.49,1.),84.,23.,22)
	_fan(nodes.upper+Vector2(-92.,-39.),Vector2(.77,1.),62.,19.,15)
	_fan(nodes.view+Vector2(-26.,-33.),Vector2(-.24,1.),100.,17.,20)
	_fan(nodes.peak+Vector2(-37.,-18.),Vector2(.22,1.),79.,28.,18)
	flush(true)
	# The bank and slab field include solid blocks. The headless survey
	# must see the same collision shapes as the playable map.
	rng.seed=932778
	_bank(nodes.inlet)
	flush()
	var tongue_seed:=rng.state
	# The stone sea is split along flat joints. Keep the landmark, lake and
	# earlier chapters on their original meshes and independent random streams.
	var original:=stones
	stones=[]
	for id in 7:stones.append(_fracture(id))
	rng.seed=39627
	_slab_field(nodes.scree)
	if DisplayServer.get_name()=="headless" and "--full" not in OS.get_cmdline_user_args():return
	rng.state=tongue_seed
	_tongue(nodes.scree)
	flush()
	_scree_belts()
	_mantle(nodes.scree)
	_fracture_fields()
	stones=original
	_west_firs()
	_forest_edge(nodes.station)
	rng.seed=80452
	_sward(stage.routes.CAIRNS+Vector2(0,10),true)
	_sward(nodes.saddle,false)
	rng.seed=291367
	_verges()
	rig_grass()
	print("TRAVERSE ART tufts=",tufts," rocks=",fragments," solids=",support.get_child_count())

# 07. Wind-scoured timber wedged into a loose pile of plates.
func _beacon(p:Vector2)->void:
	rng.seed=7014
	var origin:Vector3=stage.at(p)
	var post:=MeshInstance3D.new()
	post.name="SaddleTimber"
	post.mesh=WAYPOST.stake(Vector3(.173,2.37,.136),.38)
	post.transform=Transform3D(Basis(Vector3.UP,.32)*Basis(Vector3.RIGHT,.034),origin+Vector3.UP*1.13)
	stage.add_child(post)
	var cord:=WAYPOST.painted("863f29",Vector3(.095,.011,.077))
	for i in 4:
		_remnant(post.transform*Vector3(0,.19+.032*i,0),Vector3(.192,.023,.154),post.basis*Basis(Vector3.FORWARD,.09*sin(i)),cord)
	for level in 6:
		var radius:=.81-.122*level
		var count:=15-2*level
		for i in count:
			var angle:=TAU*(float(i)/count+.051*level)
			var q:=Vector2.from_angle(angle)*radius*rng.randf_range(.78,1.08)
			var center:=origin+Vector3(q.x,.08+.155*level+rng.randf_range(-.044,.044),q.y)
			var tone:=rng.randf_range(.99,1.81)
			scatter(i%7,center,Vector3(rng.randf_range(.41,.69),.32,.65),-angle,Color(tone,tone*.97,tone*.95),rng.randf_range(-.29,.27))
	var hit:=CollisionShape3D.new()
	var pile:=CylinderShape3D.new()
	pile.radius=.59
	pile.height=1.
	hit.shape=pile
	hit.position=origin+Vector3.UP*.47
	support.add_child(hit)

# 08. Two overlapping tors, with deep horizontal joints, a sloping
# plinth and broken capstones. Keep their old line of sight from the spur.
func _teeth(p:Vector2)->void:
	rng.seed=8618
	for i in 2:
		var point:Vector2=p+TEETH[i]
		var width:=5.7+i*.74
		var rise:=5.3+i*2.2
		var center:Vector3=stage.at(point)
		var mid:=center+Vector3.UP*(rise*.34)
		scatter(2+i,mid,Vector3(width*.82,rise*1.09,width*.78),.34,Color(1.19,1.18,1.17),-.064,true)
		var beds:=5+i
		for k in beds:
			var t:=float(k)/beds
			var size:=width*(1.13-.55*t)
			var h:=rise/beds
			var offset:=Vector3(.53*t,h*(k+.25),-.48*t)
			var pale:=rng.randf_range(1.58,2.21)
			scatter((k+3*i)%7,center+offset,Vector3(size*1.15,h*1.51,size*1.18),.46+.15*sin(k),Color(pale,pale*.97,pale*.95),.063)
			for j in 5:
				var a:=TAU*j/5.+.04*k
				var ledge:=Vector3(sin(a),0.,cos(a))*size*rng.randf_range(.34,.46)
				var span:=rng.randf_range(.42,.78)
				scatter((j+k)%7,center+offset+ledge,Vector3(size*span,h*1.36,size*.38),a+.12*cos(j+k),Color(pale*.92,pale*.91,pale*.89),.11*sin(j+.42*k))
		for j in 20:
			var a:=.3*j
			var q:=point+Vector2.from_angle(a)*rng.randf_range(3.3,5.2)
			if _gap(q)<2.8:continue
			var size:=rng.randf_range(1.56,3.16)
			scatter(j%7,stage.at(q,size*.2),Vector3(size*1.38,size,size*.85),-a,Color(1.71,1.65,1.64),-.3,true)

func _cairn(p:Vector2,size:float)->void:
	var y:=-.063
	var count:=rng.randi_range(4,9)
	var center:Vector3=stage.at(p)
	for i in count:
		var half:=size*lerpf(.53,.135,float(i)/(count-1))*rng.randf_range(.86,1.14)
		var h:=size*rng.randf_range(.16,.215)
		var q:=Vector2.from_angle(i*2.4)*size*.056
		var tone:=rng.randf_range(1.03,1.72)
		scatter(rng.randi()%7,center+Vector3(q.x,y+h*.49,q.y),Vector3(2.*half,h,1.61*half),rng.randf()*PI,Color(tone,tone*.99,tone*.96),rng.randf_range(-.11,.11))
		y+=h*.76
	var hit:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=size*.32;shape.height=y
	hit.shape=shape;hit.position=stage.at(p,y*.5)
	support.add_child(hit)

func _inscription(p:Vector2,title:String,note:String,yaw:float,size:float)->void:
	# Split front face with chipped edges, shallow painted lettering and a
	# tapered back. Face the approach, never the camera.
	var face:=PackedVector2Array([Vector2(-.77,-.21),Vector2(.84,-.19),Vector2(.9,.37),
		Vector2(.68,.88),Vector2(.18,1.01),Vector2(-.54,.93),Vector2(-.79,.68)])
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in face.size():
		var a:=Vector3(face[i].x,face[i].y,.3)
		var j:=(i+1)%face.size()
		var b:=Vector3(face[j].x,face[j].y,.3)
		var u:=Vector3(a.x*1.22,a.y*1.1,.02+.086*sin(i*3.))
		var v:=Vector3(b.x*1.22,b.y*1.1,.02+.086*sin(j*3.))
		var back:=Vector3(.05,.42,-.62)
		tri(st,Vector3(0,.47,.3),b,a)
		tri(st,a,b,v)
		tri(st,a,v,u)
		tri(st,u,v,back)
	st.set_material(weather.rock)
	var rock:=MultiMesh.new()
	rock.transform_format=MultiMesh.TRANSFORM_3D
	rock.use_custom_data=true
	rock.mesh=st.commit()
	rock.instance_count=1
	rock.set_instance_transform(0,Transform3D.IDENTITY)
	rock.set_instance_custom_data(0,Color(1.92,1.89,1.81))
	var site:=MultiMeshInstance3D.new()
	site.name="Inscription"+title
	site.multimesh=rock
	site.transform=Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*size),stage.at(p))
	stage.add_child(site)
	for row in [[title,.53 if note.is_empty() else .62,.0056],[note,.27,.0028]]:
		if row[0]=="":continue
		var label:=Label3D.new()
		label.text=row[0]
		label.font_size=62
		label.pixel_size=row[2]
		label.modulate=Color("902e1b")
		label.shaded=true
		label.outline_size=0
		label.position=Vector3(0,row[1],.305)
		label.double_sided=false
		site.add_child(label)
	var hit:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.59,1.,.69)*size
	hit.shape=box
	hit.transform=Transform3D(Basis(Vector3.UP,yaw),stage.at(p,.44*size))
	support.add_child(hit)

func _heath(at:Vector2)->void:
	# 11. Low stacks on outcropping benches, with larger stretches of open
	# turf between the banks. The individual slate layers get thinner at the top.
	var placed:=PackedVector2Array()
	for i in 17:
		var center:=at+Vector2(rng.randf_range(-37.,37.),rng.randf_range(-11.,24.))
		for j in 17:
			var p:=center+Vector2(rng.randfn(0.,6.),rng.randfn(0.,4.))
			if _gap(p)<1.65:continue
			var slope:float=absf(stage.ground_y(p+Vector2.RIGHT)-stage.ground_y(p-Vector2.RIGHT))
			slope+=absf(stage.ground_y(p+Vector2.UP)-stage.ground_y(p-Vector2.UP))
			if slope>.94:continue
			var crowded:=false
			for other in placed:
				if p.distance_squared_to(other)<2.4:
					crowded=true
					break
			if crowded:continue
			placed.append(p)
			var size:=rng.randf_range(.52,1.09)
			var base:Vector3=stage.at(p)
			var span:=size*rng.randf_range(1.2,2.1)
			scatter(j%7,base,Vector3(span,size*.47,span*.8),rng.randf()*PI,Color(1.57,1.54,1.53))
			var count:=rng.randi_range(6,13)
			var y:=size*.175
			for k in count:
				var t:=float(k)/count
				var width:=(.65-.48*t)*size*rng.randf_range(.81,1.22)
				var rise:=size*rng.randf_range(.071,.132)
				var tint:=rng.randf_range(1.,1.71)
				var offset:=Vector3(.034*sin(k*2.),y,.04*cos(k*1.4))
				scatter(k%7,base+offset,Vector3(width,rise,width*.77),rng.randf()*PI,Color(tint,tint*.98,tint*.95),.07*sin(k))
				y+=rise*.8
			_stone_volume(base+Vector3.UP*y*.5,Basis.IDENTITY,Vector3(.37*size,y,.37*size))
			for k in rng.randi_range(6,17):
				var q:=p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.51,3.4)
				if _gap(q)<.61:continue
				var s:=rng.randf_range(.19,1.13)
				scatter(k%7,stage.at(q,s*.074),Vector3(s,s*.43,s*.81),rng.randf()*PI,Color(1.53,1.51,1.46),.31*sin(q.x))
	support.set_meta("cairns",placed.size())

func _stone_volume(center:Vector3,pose:Basis,dim:Vector3)->void:
	var hit:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=dim
	hit.shape=box
	hit.transform=Transform3D(pose,center)
	support.add_child(hit)

# 12. Coordinates in the summit frame: +x to the right of the approach,
# +z back down the stair. A dark inner course closes the joints in the rubble.
func _dry_wall(frame:Transform3D,foot:Vector3,length:float,height:float,side:=false)->void:
	var pose:=frame.basis*Basis(Vector3.UP,PI*.5 if side else 0.)
	var origin:=frame*foot
	var core:=StandardMaterial3D.new()
	core.albedo_color=Color("3a3630")
	var mid:=origin+Vector3.UP*height*.5
	_remnant(mid,Vector3(length,height-.08,.39),pose,core)
	_stone_volume(mid,pose,Vector3(length,height,.53))
	var rows:=ceili(height/.205)
	var rise:=height/rows
	var yaw:=pose.get_euler().y
	for j in rows:
		var x:=-length*.5
		while x<length*.5-.015:
			var width:=minf(length*.5-x,rng.randf_range(.24,.67))
			var at:=origin+pose*Vector3(x+width*.5,(j+.48)*rise,rng.randf_range(-.033,.033))
			var tone:=rng.randf_range(1.21,1.93)
			var dim:=Vector3(width+.14,rise*rng.randf_range(1.21,1.65),rng.randf_range(.62,.87))
			scatter(rng.randi()%7,at,dim,yaw+rng.randf_range(-.13,.13),Color(tone,tone*.97,tone*.91),.17*sin(x*6.+j))
			x+=width

func _sod_roof(frame:Transform3D)->void:
	var timber:=StandardMaterial3D.new()
	timber.albedo_color=Color("473628")
	var turf:=StandardMaterial3D.new()
	turf.albedo_texture=preload("res://surfaces/aerial_grass_rock_Diffuse.jpg")
	turf.albedo_color=Color("aa835d")
	var ridge:=frame*Vector3(0.,3.27,-4.18)
	for sign_z:float in [-1.,1.]:
		var pose:=frame.basis*Basis(Vector3.RIGHT,sign_z*.398)
		var center:=ridge+pose.z*sign_z*1.54
		_remnant(center,Vector3(8.79,.28,3.23),pose,turf)
		_remnant(center+pose*Vector3(0.,-.21,sign_z*1.37),Vector3(8.83,.2,.21),pose,timber)
		for i in 22:
			_remnant(center+pose*Vector3(-4.23+i*.4,-.18,0.),Vector3(.136,.154,3.31),pose,timber)
		for i in 1060:
			var at:=center+pose*Vector3(rng.randf_range(-4.4,4.4),.134,rng.randf_range(-1.57,1.57))
			scatter(-1,at,Vector3(.56,rng.randf_range(.19,.36),.59),rng.randf()*PI,Color(.47,.7,.86))
	# The cloth is caught under the lintel and hangs slack between the nails.
	var cloth:=StandardMaterial3D.new()
	cloth.albedo_color=Color("a42435")
	cloth.cull_mode=BaseMaterial3D.CULL_DISABLED
	cloth.vertex_color_use_as_albedo=true
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for j in 39:
		var t:=j/38.
		var sag:=sin(t*PI)*.19+.032*sin(13.*t)
		var top:=Vector3(-3.94+3.26*t,1.63-sag,-1.42+.04*cos(28.*t))
		var fold:=.81+.17*cos(39.*t)+.06*sin(67.*t)
		st.set_color(Color(fold,fold,fold))
		st.set_normal(Vector3(.32*sin(28.*t),.13,1.).normalized())
		st.add_vertex(top)
		st.set_color(Color(.89,.81,.79))
		st.add_vertex(top+Vector3(-.073*sin(6.*t),-.64+.04*sin(10.*t)+.02*sin(108.*t),.083+.06*sin(31.*t)))
	var flag:=MeshInstance3D.new()
	st.set_material(cloth)
	flag.mesh=st.commit()
	flag.transform=frame
	stage.add_child(flag)

func _summit(p:Vector2)->void:
	flush(true)
	rng.seed=61516
	var frame:=Transform3D(Basis(Vector3.UP,-1.081),stage.at(p))
	# A wide, broken stone platform behind the low turf-roofed shelter.
	for j in 112:
		var x:=rng.randf_range(-7.5,6.)
		var z:=rng.randf_range(-12.6,-6.72)
		var top:=frame*Vector3(x,5.15-.27*absf(x+3.8)+rng.randf_range(-.47,.37),z)
		var h:=maxf(.82,top.y-stage.ground_y(stage.p2(top)))
		var pale:=rng.randf_range(1.04,1.58)
		var cover:=Color(pale,pale*.98,pale*.94)
		scatter(j%7,top-Vector3.UP*h*.68,Vector3(3.43,h*.92,3.02),rng.randf()*PI,cover,.15*cos(x))
		scatter((j+1)%7,top-Vector3.UP*.75,Vector3(2.55,2.43,2.55),rng.randf()*PI,cover,.18*cos(z))
	_stone_volume(frame*Vector3(-1.,1.63,-9.4),frame.basis,Vector3(12.2,4.3,5.3))
	# Split buttresses on the exposed cliff, sweeping down from the upper terrace.
	for j in 64:
		var z:=rng.randf_range(-11.,9.)
		var t:=smoothstep(-10.,3.,z)
		var x:=-7.99-rng.randf_range(.1,2.1)
		var at:=frame*Vector3(x,4.68-5.74*t+rng.randf_range(-.94,.17),z)
		var h:=maxf(1.1,at.y-stage.ground_y(stage.p2(at)))
		var beds:=ceili(h/2.8)
		var dh:=h/beds
		for k in beds:
			var block:=at-Vector3.UP*dh*(k+.58)-frame.basis.x*k*.24
			scatter((j+k)%7,block,Vector3(2.46,dh*1.57,2.81),-.42+rng.randf()*.59,Color(1.39,1.37,1.32),-.18)
		# A talus apron connects the lower beds to the steeply receding ground.
		var toe:Vector2=stage.p2(at-frame.basis.x*(.65+beds*.24))
		var foot:Vector3=stage.at(toe)
		var depth:=maxf(2.4,at.y-h-foot.y+2.6)
		scatter(j%7,foot+Vector3.UP*depth*.29,Vector3(4.67,depth*1.72,4.2),-.21,Color(1.36,1.34,1.28),.31)
	flush(true)
	_dry_wall(frame,Vector3(-3.1,3.85,-7.15),8.6,1.46)
	_dry_wall(frame,Vector3(-3.7,4.35,-10.84),8.7,1.52)
	_dry_wall(frame,Vector3(-7.6,3.22,-9.16),4.07,2.63,true)
	for i in 13:
		var q:=frame*Vector3(rng.randf_range(-7.56,.35),5.87,-10.84)
		for k in rng.randi_range(1,6):
			var w:=.56-.077*k
			scatter(k,q+Vector3.UP*k*.122,Vector3(w,.165,w),rng.randf()*PI,Color(1.29,1.26,1.23))
	# The near wall returns around an open courtyard, with gaps on the stair.
	for side:float in [-1.,1.]:
		_dry_wall(frame,Vector3(side*4.35,-4.26,7.6),6.73,4.79 if side<0. else 4.41)
		_dry_wall(frame,Vector3(side*7.52,-4.21,2.3),10.26,4.99,true)
		_dry_wall(frame,Vector3(side*2.3,-.71,-2.),3.38,2.97)
		_dry_wall(frame,Vector3(side*3.83,-.88,-4.16),4.31,3.51,true)
	_dry_wall(frame,Vector3(0.,-.81,-6.15),7.78,3.77)
	_dry_wall(frame,Vector3(0.,1.89,-2.),1.3,.42)
	var timber:=StandardMaterial3D.new()
	timber.albedo_color=Color("493429")
	_remnant(frame*Vector3(0,1.93,-1.86),Vector3(1.73,.22,.56),frame.basis,timber)
	var shade:=StandardMaterial3D.new()
	shade.albedo_color=Color("151211")
	_remnant(frame*Vector3(0,.85,-2.77),Vector3(2.1,2.25,.07),frame.basis,shade)
	for side:float in [-1.,1.]:
		_remnant(frame*Vector3(side*.584,.86,-1.84),Vector3(.12,2.,.47),frame.basis,timber)
	_sod_roof(frame)
	# Shallow banks of broken stone on both sides of the entry.
	for i in 1170:
		var x:=rng.randf_range(-11.,11.)
		if absf(x)<1.2:continue
		var z:=rng.randf_range(-5.8,17.)
		if z<-.9 and absf(x)<4.18:continue
		var pt:Vector2=stage.p2(frame*Vector3(x,0.,z))
		var scale:=rng.randf_range(.16,1.04)*smoothstep(.76,5.,absf(x))
		if z<7.4 and absf(x)<7.3:scale*=.52
		scatter(i%7,stage.at(pt,.12*scale),Vector3(1.17,.75,1.)*scale,rng.randf()*TAU,Color(1.48,1.43,1.39),.32*sin(x))
	for i in 39:
		var q:Vector2=stage.p2(frame*Vector3(.054*sin(i),0.,.41*i-.83))
		var width:=rng.randf_range(1.37,1.76)
		scatter(i%7,stage.at(q,-.035),Vector3(width,.31,.68),-1.081+.043*sin(i),Color(1.62,1.51,1.39),.03*sin(i))
	flush()

# 13. Trees use the same branch cards as the lower forest. Duplicate the
# meshes before assigning materials so that chapter 2 keeps its own season.
func _pines(points:PackedVector2Array,height:float,near:=false)->void:
	if points.is_empty():return
	var bark:=StandardMaterial3D.new()
	bark.albedo_color=Color("302c25")
	var needles:=ShaderMaterial.new()
	needles.shader=preload("res://ch01/landmarks/bough.gdshader")
	needles.set_shader_parameter("sprays",preload("res://ch02/landmarks/sprays.png"))
	needles.set_shader_parameter("season_tint",-.62)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	var source:=preload("res://ch02/landmarks/tree21.res") if near else preload("res://ch02/landmarks/far20.res")
	var pine:=source.duplicate() as ArrayMesh
	pine.surface_set_material(0,bark)
	pine.surface_set_material(1,needles)
	batch.mesh=pine
	batch.instance_count=points.size()
	for i in points.size():
		var p:=points[i]
		var h:=height*rng.randf_range(.6,1.3)
		# The meadow broadens towards the old station. Low whorls of
		# young fir frame the opening, with full crowns on the uphill side.
		var opening:=(p-Vector2(1778.,-643.))*Vector2(.82,1.23)
		var border:=smoothstep(13.,28.,opening.length()+2.4*sin(.27*p.x+.4*p.y))
		h*=lerpf(.095,1.,border)
		var pruned:=1.-smoothstep(1.5,6.,height)
		var s:=h/16.*rng.randf_range(.85,1.26)*(1.27+pruned*1.74)
		var basis:=Basis(Vector3.RIGHT,.19*pruned)*Basis(Vector3.UP,rng.randf()*TAU)
		basis=basis.scaled_local(Vector3(s,h/16.,s))
		batch.set_instance_transform(i,Transform3D(basis,stage.at(p,-minf(h*.23,.59))))
		var v:=rng.randf_range(.55,1.14)
		batch.set_instance_color(i,Color(v*(.69+.46*pruned),v*(.91+.63*pruned),v*.62))
	var grove:=MultiMeshInstance3D.new()
	grove.multimesh=batch
	grove.visibility_range_end=320. if height>2. else 123.
	grove.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(grove)

# Fingers of young conifers meet the open glade. Taller trees occupy the
# far shoulder, while isolated wind-pruned crowns spread across the margin.
func _forest_edge(station:Vector2)->void:
	rng.seed=52781
	for side:float in [-1.,1.]:
		var timber:=PackedVector2Array()
		var saplings:=PackedVector2Array()
		var bushes:=PackedVector2Array()
		for i in 2360:
			var z:=rng.randf_range(-94.,114.)
			var edge:=9.+3.1*sin(z*.17)+4.1*cos(z*.086)+.16*absf(z)
			var spread:=rng.randf_range(.0,74.)
			var x:=side*(edge+spread)-sin(z*.14)*4.4
			var p:=station+Vector2(x-15.,z)
			if _gap(p)<3. or p.distance_to(station)<10. or stage.water(p):continue
			if z<4. and absf(x)<30.:continue
			if spread<9. or i%4==0:
				saplings.append(p)
				for k in 3:
					bushes.append(p+Vector2.from_angle(k*2.4+x)*rng.randf_range(1.,3.))
			else:timber.append(p)
		_pines(timber,10.2)
		_pines(saplings,5.8)
		_pines(bushes,1.73)
	# The skyline behind the clearing rises into a densely wooded shoulder.
	var ridge:=PackedVector2Array()
	for i in 2700:
		var z:=rng.randf_range(-99.,-4.)
		var x:=rng.randf_range(-41.,95.)
		if x<-.35*z-26.+8.*sin(z*.19):continue
		var q:=station+Vector2(x,z)
		if q.distance_to(station)>14. and _gap(q)>4.:ridge.append(q)
	_pines(ridge,9.2)
	var fringe:=PackedVector2Array()
	for i in 580:
		var z:=rng.randf_range(7.,51.)
		var x:=(1. if i%2 else -1.)*(6.+1.3*sin(.45*z)+rng.randf_range(1.,8.))
		fringe.append(station+Vector2(x-15.,z))
	_pines(fringe,1.27)

func _descent(p:Vector2)->void:
	rng.seed=86893
	var grove:=PackedVector2Array()
	var edge:=PackedVector2Array()
	var low:=PackedVector2Array()
	for i in 2600:
		var x:=rng.randf_range(-66.,64.)
		var z:=rng.randf_range(-8.,118.)
		var gap:=7.+.12*z+4.*sin(z*.16)
		if absf(x+sin(z*.14)*5.)<gap or z<6. and absf(x)<27.:continue
		var q:=p+Vector2(x,z)
		if _gap(q)<3.:continue
		if absf(x)<29. and z<36.:
			edge.append(q)
			if i%2:low.append(q+Vector2.from_angle(x)*1.6)
		else:grove.append(q)
	_pines(grove,9.3)
	_pines(edge,8.6,true)
	_pines(low,3.43)
	for i in 5320:
		var q:=p+Vector2(rng.randf_range(-15.,14.),rng.randf_range(-3.,25.))
		var growth:=.66+.36*sin(q.x*.83)*cos(q.y*.93)
		var size:=rng.randf_range(.51,1.18)
		scatter(-1,stage.at(q,-.017),Vector3(size,size*growth,size),rng.randf()*PI,Color(.95,.23,.68))
	flush()

func _station(p:Vector2)->void:
	_descent(p+Vector2(-15.,7.))
	# Two broken courses of the old station frame the evacuation marker.
	for leg in 2:
		var side:=Vector2.LEFT if leg else Vector2.DOWN
		for j in (5 if leg else 9):
			var q:=p+Vector2(5,-4)+side*(j*.98)
			var count:=clampi(6-floori(j*.5)+rng.randi_range(-1,1),1,6)
			for i in count:
				var pt:=q+side*(.16 if i%2 else 0.)
				var yaw:=rng.randf_range(-.08,.08)+(0. if leg else PI*.5)
				scatter(rng.randi()%7,stage.at(pt,.06+i*.31),Vector3(1.22,.43,.75),yaw,Color(1.1,1.04,.92),0.,true)

	# The door is behind the interaction pad. A lintel, two surviving
	# rafters and a short patch of sheet roof distinguish it from a cairn.
	var doorway:=p+Vector2(1.38,0.)
	var floor_y:float=stage.ground_y(doorway)
	for side:float in [-1.,1.]:
		for j in 4:
			var q:=doorway+Vector2(0.,side*(1.08+j*.91))
			var courses:=7 if j==0 else rng.randi_range(2,5)
			var dh:float=(floor_y+1.94-stage.ground_y(q))/7.
			for i in courses:
				scatter(rng.randi()%7,stage.at(q,(i+.4)*dh),Vector3(1.19,dh*1.38,.84),PI*.5+.05*sin(i),Color(1.31,1.28,1.22),.026,true)
	scatter(4,stage.at(doorway,2.03),Vector3(3.17,.48,.82),PI*.5,Color(1.57,1.5,1.36),-.02,true)
	var timber:=WAYPOST.wood(false,.73)
	var sheet:=StandardMaterial3D.new()
	sheet.albedo_color=Color("694639")
	sheet.metallic=.26
	sheet.roughness=.87
	var roof:=Basis(Vector3.BACK,-.17)
	for z in [-1.28,.96]:
		_remnant(stage.at(doorway,1.97)+Vector3(1.72,0,z),Vector3(4.38,.17,.16),roof,timber)
	for i in 6:
		var point:Vector3=stage.at(doorway,2.1)+Vector3(1.64,0,-1.44+i*.23)
		_remnant(point,Vector3(4.28-.28*absf(sin(i*1.72)),.057,.24),roof*Basis(Vector3.RIGHT,.19 if i%2 else -.19),sheet)
	for j in 26:
		var q:=doorway+Vector2(rng.randf_range(-2.4,2.),rng.randf_range(1.4,3.74))
		var s:=rng.randf_range(.25,.92)
		scatter(j%7,stage.at(q,s*.08),Vector3(s,s*.51,s*.8),rng.randf()*PI,Color(1.14,1.08,.98),rng.randf_range(-.5,.5))

func _remnant(p:Vector3,dim:Vector3,pose:Basis,material:Material)->void:
	var part:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.material=material
	mesh.size=dim
	part.mesh=mesh
	part.transform=Transform3D(pose,p)
	stage.add_child(part)

func _fan(origin:Vector2,axis:Vector2,length:float,width:float,count:int)->void:
	var down:=axis.normalized()
	var across:=down.orthogonal()
	for i in count:
		var t:=rng.randf()
		var q:=origin+down*t*length+across*rng.randf_range(-1.,1.)*width*(.24+t*.76)
		var size:=rng.randf_range(1.45,4.4)*(1.2-.61*t)
		if _gap(q)<1.26+size*.76 or stage.water(q):continue
		var angle:=-across.angle()+rng.randf_range(-.39,.39)
		var tone:=rng.randf_range(1.17,1.73)
		scatter(i%7,stage.at(q,size*.16),Vector3(size*1.26,size*.87,size),angle,Color(tone,tone,tone*.96),.17,true)
		for j in 8:
			var pt:=q+down*rng.randf_range(.4,4.6)+across*rng.randf_range(-2.,2.)
			if _gap(pt)<1.89 or stage.water(pt):continue
			var r:=rng.randf_range(.38,1.44)
			scatter(j%7,stage.at(pt,r*.08),Vector3(r,r*.68,r*.84),angle+rng.randf(),Color(1.21,1.2,1.15),-.21,r>1.)

func _tongue(p:Vector2)->void:
	# Broken slabs thin towards the toe. Even in the densest part of the
	# stream, keep the worn tops across the tread below ankle height.
	for j in 60:
		var t:=rng.randf()
		var center:=p+Vector2(-22.+t*31.+rng.randf_range(-11.,11.),-47.+t*66.)
		for i in 43:
			var pt:=center+Vector2(rng.randfn(0.,3.8),rng.randfn(0.,6.2))
			var size:=rng.randf_range(.35,1.49)*(1.15-.31*t)
			var h:=.14+smoothstep(.44+size*.4,1.9,_gap(pt))*.54*size
			var hue:=rng.randf_range(1.17,1.83)
			scatter(i%7,stage.at(pt,h*.14),Vector3(size,h,size*.74),rng.randf_range(-.71,.5),Color(hue,hue,hue*1.04),-.17*sin(pt.x))

# 07-11. Each ribbon follows a geological seam, independent of the trail.
# Elongated gaps of turf in the debris share their phase with the ground shader.
func _scree_belts()->void:
	rng.seed=75118
	for row in [
			[Vector2(822,-906),Vector2(.91,-.41),37.,7.,695,.95],
			[Vector2(846,-958),Vector2(.71,-.7),33.,11.,1900,1.16],
			[Vector2(1040,-1024),Vector2(.84,-.54),28.,16.,1960,1.12],
			[Vector2(1239,-1037),Vector2(.96,-.28),69.,6.,1050,1.06],
			[Vector2(1604,-1034),Vector2(.98,.21),73.,42.,3290,.65],
			[Vector2(1940,-1006),Vector2(.88,-.47),23.,16.,1270,1.26]]:
		var axis:Vector2=row[1]
		var across:=axis.orthogonal()
		for i in int(row[4]):
			var u:=rng.randf_range(-1.,1.)
			var width:float=row[3]
			var v:=rng.randfn(.0,.43)
			var q:Vector2=row[0]+axis*(u*float(row[2]))+across*width*(v+.21*sin(u*6.))
			if absf(v)>.95 or (q.x>1900. and q.distance_to(stage.routes.nodes.peak)<9.):continue
			var r:=float(row[5])*rng.randf_range(.26,1.31)*(.96-.37*absf(u))
			var gap:=_gap(q)
			if gap<r*.65+.24:
				if q.x>900. or gap<.22:continue
				# Small, flush fragments across the saddle fan.
				r=minf(.66,r)
				scatter(i%7,stage.at(q,.022),Vector3(r,.126,r*.67),rng.randf()*PI,Color(1.91,1.89,1.84))
				continue
			var hue:=rng.randf_range(1.61,2.49)
			var h:=r*rng.randf_range(.34,.78)
			if q.x>1500. and q.x<1800.:h*=.53
			scatter(i%7,stage.at(q,h*.09),Vector3(r*1.17,h,r*.76),-axis.angle()+rng.randf_range(-1.,1.),Color(hue,hue*.975,hue*.99),rng.randf_range(-.66,.59))
		flush()

# A broken slab has a long cut face, a chipped return and a tilted top.
# Flat normals keep the dark joints readable even on the smallest wedges.
func _fracture(id:int)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut:=RandomNumberGenerator.new()
	cut.seed=1982+id
	var base:=PackedVector3Array()
	var edge:=PackedVector3Array()
	var crown:=PackedVector3Array()
	var dip:=cut.randf_range(-.42,.37)
	var count:=5+id%3
	for k in count:
		var theta:=k*TAU/count+id*.39+cut.randf_range(-.19,.19)
		var pt:=Vector3(cos(theta),0.,sin(theta))
		pt/=maxf(absf(pt.x),absf(pt.z))
		pt*=cut.randf_range(.41,.56)
		base.append(pt*.79+Vector3.DOWN*.54)
		edge.append(pt+Vector3.UP*cut.randf_range(-.21,.19))
		var offset:=Vector3(.076*sin(id*2.4),.39+dip*pt.x-.12*pt.z,.09*cos(id))
		crown.append(pt*cut.randf_range(.55,.91)+offset)
	for i in count:
		var j:=(i+1)%count
		_facet(st,base[i],edge[i],edge[j])
		_facet(st,base[i],edge[j],base[j])
		_facet(st,edge[i],crown[i],crown[j])
		_facet(st,edge[i],crown[j],edge[j])
		if i>0 and j>0:
			_facet(st,crown[0],crown[i],crown[j])
			_facet(st,base[0],base[j],base[i])
	st.set_material(weather.rock)
	return st.commit()

func _facet(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var n:=(c-a).cross(b-a).normalized()
	if n.dot(a+b+c)<0.:n=-n
	for p:Vector3 in [a,b,c]:
		put(st,p,n.lerp(p.normalized(),.12).normalized(),p.y*2.,.8+.28*p.y)

# The cells follow the long axis of each debris tongue. Broad plates read
# from the opposing ridge. Chips only draw nearby and do not cast shadows.
func _turf_seam(q:Vector2)->float:
	var bend:=1.25*sin(q.y*.15)+.64*sin(q.x*.37+q.y*.29)
	var ledge:=sin(q.x*.34-q.y*.117+bend)
	return ledge+.41*cos(q.y*.19+q.x*.16)+.53*sin(.091*q.x-.058*q.y)+.21*sin(.64*q.x+.51*q.y)

func _fracture_fields()->void:
	rng.seed=27198
	# Centre, run, half length/width, samples per m2, threshold for exposed turf.
	for field in [
			[Vector2(845,-954),Vector2(.71,-.7),40.,12.,11.7,2.1],
			[Vector2(1041,-1023),Vector2(.84,-.54),37.,19.,5.9,.37],
			[Vector2(1239,-1037),Vector2(.96,-.28),72.,6.,2.5,.14],
			[Vector2(1041,-883),Vector2(.21,1.),113.,71.,5.8,.74],
			[Vector2(1611,-1038),Vector2(.98,.21),84.,44.,3.5,-.24]]:
		var axis:Vector2=field[1].normalized()
		var length:float=field[2]
		var width:float=field[3]
		var apron:bool=field[0]==Vector2(1041,-883)
		var bands:=ceili(length/17.)
		for band in bands:
			var plates:=[[],[]]
			var tints:=[[],[]]
			var turf:=PackedVector2Array()
			var n:=ceili(4.*length*width*float(field[4])/bands)
			for i in n:
				var u:=2.*(band+rng.randf())/bands-1.
				var v:=rng.randf_range(-1.,1.)
				var q:Vector2=field[0]+axis*(u*length)+axis.orthogonal()*(v+.1*sin(u*7.))*width
				var seam:=_turf_seam(q)
				var edge:=maxf(absf(v),absf(u))
				var weight:=smoothstep(.58,1.,edge)
				if rng.randf()<weight:continue
				if seam+rng.randf_range(-.21,.29)>float(field[5]):
					if i%14==0 and _gap(q)>1.:turf.append(q)
					continue
				var fine:=i%3==1
				var r:=rng.randf_range(.11,.38) if fine else rng.randf_range(.3,.94)
				r*=1.-.32*weight
				if q.x<900.:r*=1.19
				if apron:r*=.84 if fine else .73
				var gap:=_gap(q)
				var relief:=smoothstep(.14,1.27,gap+.37*sin(q.y*1.76))
				var h:=r*rng.randf_range(.32,.73)*(.24+.76*relief)
				if q.x>1500.:h*=.44
				var pose:=Basis(Vector3.UP,-axis.angle()+rng.randf_range(-1.3,1.5))
				pose*=Basis(Vector3.RIGHT,rng.randf_range(-.77,.68)*relief*(.41 if q.x>1500. else 1.))
				var dim:=Vector3(r,h,r*rng.randf_range(.37,.95))
				var hue:=rng.randf_range(1.51,2.36)*(1.17 if q.x<900. else 1.)
				var tier:=int(fine)
				plates[tier].append(Transform3D(pose.scaled_local(dim),stage.at(q,.14*h)))
				# Alpha labels the chip size for the shader. Draw distance blends
				# per fragment of debris, before its entire band leaves the view.
				tints[tier].append(Color(hue,hue*.98,hue*.97,.25 if fine else .5))
			for tier in 2:
				var batch:=MultiMesh.new()
				batch.transform_format=MultiMesh.TRANSFORM_3D
				batch.use_custom_data=true
				batch.mesh=stones[(band+tier*3)%7]
				batch.instance_count=plates[tier].size()
				for j in batch.instance_count:
					batch.set_instance_transform(j,plates[tier][j])
					batch.set_instance_custom_data(j,tints[tier][j])
				var cell:=MultiMeshInstance3D.new()
				cell.multimesh=batch
				# Account for the radius of the cell, culled from its centre.
				cell.visibility_range_end=(113. if tier else 236.)+width+18.
				cell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				stage.add_child(cell)
				fragments+=batch.instance_count
			# Broad mottled tufts leave the upper margins of the rock lobes open.
			for p in turf:
				var amber:=rng.randf_range(.64,.96) if p.x>1500. else rng.randf_range(.09,.43)
				for k in 6:
					var q:=p+Vector2.from_angle(k*2.4)*rng.randf_range(.11,.56)
					var s:=rng.randf_range(.69,1.53)
					scatter(-1,stage.at(q,-.018),Vector3(s,s*.63,s),rng.randf()*PI,Color(.77,amber,.74))
			flush()

# Low plates spread beyond the older solid boulders. Keep their random
# stream independent so changing the surface cannot move standing rocks.
func _mantle(p:Vector2)->void:
	rng.seed=41268
	for band in 6:
		for i in 1900:
			var z:=band*32.+rng.randf_range(-145.,-111.)
			var x:=rng.randf_range(-1.,1.)*lerpf(35.,66.,smoothstep(-150.,-8.,z))
			var q:=p+Vector2(.21*z+x+4.*sin(.083*z),z)
			var seam:=_turf_seam(q)
			if seam>.86 or _gap(q)<.89:continue
			var r:=rng.randf_range(.29,.99)
			var hue:=rng.randf_range(1.72,2.58)
			scatter(i%7,stage.at(q,.052*r),Vector3(r*1.22,r*.43,r),rng.randf_range(-1.3,.76),Color(hue,hue*.98,hue*.99),rng.randf_range(-.36,.44))
		flush()

# The forest retreats from the saddle in uneven fingers. The last wind-
# pruned crowns are barely visible above the blocks on the divide.
func _west_firs()->void:
	rng.seed=920
	for tier in 3:
		var points:=PackedVector2Array()
		var saddle:=PackedVector2Array()
		for i in 360:
			var along:=rng.randf_range(-55.,51.)
			var edge:=16.+6.*cos(.14*along)+3.*sin(.067*along)
			var cross_dist:=edge+float(tier)*9.+rng.randf_range(-2.,11.)
			var q:=Vector2(841,-954)+Vector2(.71,-.7)*along-Vector2(.7,.71)*cross_dist
			if _gap(q)>3.1:saddle.append(q)
		_pines(saddle,2.5+tier*1.7)
		for i in 1530:
			var x:=rng.randf_range(-92.,82.)
			var edge:=9.+8.*sin(x*.097)+4.*cos(x*.28)
			var z:=float(tier)*14.+rng.randf_range(.0,14.)+edge
			var q:=Vector2(1242.+x,-1035.-.23*x-z)
			if i%4==0:q.y+=z*2.15+7.
			if _gap(q)>2.7:points.append(q)
		_pines(points,2.55+tier*1.34)
		var scrub:=PackedVector2Array()
		for p in points:
			for j in 2:
				scrub.append(p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.65,2.4))
		_pines(scrub,1.55)

func _slab_field(p:Vector2)->void:
	# Overlapping boulder lobes. Use the small meshes here, cluster by
	# elevation for culling and reserve physics for the standing blocks.
	for band in 7:
		for j in 1260:
			var z:float=-142.+band*25.+rng.randf_range(-4.,27.)
			var reach:=lerpf(18.,42.,smoothstep(-142.,0.,z))
			var x:=rng.randf_range(-reach,reach)
			var q:=p+Vector2(.21*z+x+4.*sin(.083*z),z)
			if stage.granite(q)<.71 and absf(x)>.54*reach:continue
			var r:=rng.randf_range(.45,1.61)
			var gap:=_gap(q)
			var exposed:=smoothstep(.57+.54*r,1.95+.48*r,gap)
			var h:=.14+exposed*r*rng.randf_range(.44,.92)
			var hue:=rng.randf_range(1.58,2.39)
			var orient:=rng.randf_range(-.72,.33)+.21*sin(z*.4)
			var lean:=rng.randf_range(-.46,.45)*exposed
			var solid:=h>1.02
			# Small loose plates thin at the same turf seams as the ground.
			# Standing blocks retain both their surveyed mesh and collision.
			if not solid:
				var cover:=.85-.56*smoothstep(.55,1.37,_turf_seam(q))
				r*=cover
				h*=cover
			scatter(j%7,stage.at(q,h*.165),Vector3(r*1.26,h,r*.91),orient,Color(hue,hue*.99,hue*1.02),lean,solid)
		flush()

func _bank(inlet:Vector2)->void:
	# Follow the actual water mask rather than an ellipse approximating the bank.
	for z in range(-946,-820,2):
		for x in range(1530,1696,2):
			var p:=Vector2(x,z)
			if stage.water(p):continue
			if not (stage.water(p+Vector2(2,0)) or stage.water(p-Vector2(2,0)) or stage.water(p+Vector2(0,2)) or stage.water(p-Vector2(0,2))):continue
			var shingle:=.48+.37*sin(x*.19+z*.11)+.15*sin(z*.42)
			for i in (13 if p.distance_to(inlet)<22. else 5):
				var q:=p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.2,4.7)
				if stage.water(q) or q.distance_to(inlet)<1.35:continue
				var r:float=.1+pow(rng.randf(),2.)*shingle*1.34
				scatter(i%7,stage.at(q,r*.06),Vector3(r,.51*r,.88*r),rng.randf()*PI,Color(.79,.86,.89),-.08)
	# Weathered headwall blocks break the outline across the water.
	for i in 460:
		var a:=rng.randf_range(-1.33,1.48)
		var scale_bank:=rng.randf_range(1.03,1.34)
		var p:=Vector2(1612,-884)+Vector2(73.*cos(a),54.*sin(a))*scale_bank
		if stage.water(p) or _gap(p)<4.:continue
		var s:=rng.randf_range(.36,3.39)
		scatter(i%7,stage.at(p,.09*s),Vector3(1.47,.86,1.)*s,-a+.24,Color(1.47,1.45,1.46),-.28,s>1.7)
	for i in 420:
		var q:=inlet+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.6,7.)
		if stage.water(q):continue
		var r:=rng.randf_range(.08,.33)
		scatter(i%7,stage.at(q,.007),Vector3(r,r*.39,r*.91),rng.randf()*PI,Color(1.14,1.16,1.07))

func _sward(center:Vector2,heath:bool)->void:
	# Scattered crowns of turf and low shelves of rock. Keep gaps in the
	# cover across the whole slope, including between the cairns.
	for band in range(-2,2):
		for j in 2150:
			var q:=center+Vector2((band+rng.randf())*24.,rng.randf_range(-22.,22.))
			var gap:=_gap(q)
			var patch:=sin(q.x*.74+q.y*.49)+.68*cos(q.y*1.17-q.x*.24)
			var stone:float=stage.granite(q)
			if (patch>1.15 or stone>.69) and gap>.66:
				if j%2==0:continue
				var r:=rng.randf_range(.15,1.06)*smoothstep(.58,1.34,gap)
				if r<.14:continue
				scatter(j%7,stage.at(q,.053*r),Vector3(r,.34*r,.72*r),rng.randf()*PI,Color(1.58,1.52,1.49),.18*sin(q.x))
			elif gap>.11 and patch>-.97:
				var width:=rng.randf_range(.48,1.01)
				var h:=width*(.55 if heath else .78)*lerpf(.29,1.,smoothstep(.16,.64,gap))
				var gold:=rng.randf_range(.52,.93) if heath else rng.randf_range(.24,.82)
				for k in 3:
					var p:=q+Vector2.from_angle(rng.randf()*TAU)*(.14*k)
					scatter(-1,stage.at(p,-.006),Vector3(width,h,width),rng.randf()*PI,Color(.83,gold,1.12))
		if band in [-1,1]:flush()

func _verges()->void:
	for edge:Dictionary in stage.routes.edges:
		var path:PackedVector2Array=edge.points
		for i in range(1,path.size()):
			var tangent:=path[i-1].direction_to(path[i])
			var lateral:=tangent.orthogonal()
			for j in ceili(path[i-1].distance_to(path[i])):
				var center:=path[i-1]+tangent*j
				for k in 10:
					var side:=rng.randf_range(-1.,1.)
					var p:=center+tangent*rng.randf()+lateral*side*absf(side)*22.
					if stage.water(p) or p.distance_to(stage.M)<12.:continue
					var near:=_gap(p)
					var stone:float=stage.granite(p)
					var size:=rng.randf_range(.22,.84)
					if rng.randf()>stone:
						if near<.15:continue
						var lee:float=stage.shelter(p)
						var gold:=rng.randf_range(.34,.87)
						for n in 3:
							var q:=p+Vector2.from_angle(rng.randf()*TAU)*(.13*n)
							var s:=size*(1.+.43*lee)*lerpf(.28,1.,smoothstep(.19,.83,near))
							scatter(-1,stage.at(q,-.008),Vector3(s,s*(.55+lee*.34),s),rng.randf()*TAU,Color(.89,gold,1.2-lee*.77))
					else:
						# Expose slab edges in the tread and larger groups in the verge.
						size*=lerpf(.39,1.,smoothstep(.15,1.17,near))
						var h:=.063+smoothstep(.48,2.03,near)*size*.64
						var tone:=rng.randf_range(1.,1.54)
						scatter(rng.randi()%7,stage.at(p,h*.085),Vector3(size,h,size*.76),rng.randf()*PI,Color(tone,tone*.98,tone*.94),.18*sin(p.y))
			if i%8==0 or i==path.size()-1:flush()
