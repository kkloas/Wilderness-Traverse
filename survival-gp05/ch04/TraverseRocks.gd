extends "res://ch03/env/Scree.gd"

const DryStone=preload("res://surfaces/DryStone.gd")
const TEETH:=[Vector2(-5,-5),Vector2(0,-14)]
const WAYPOST=preload("res://Crossing.gd")

# A short index of nearby centreline segments. The baked wear mask can
# include 1.75 m of surface breakup, so it cannot measure obstacle clearance.
var segments:={}
var meadow:=preload("res://ch04/StationMeadow.gd").new()

func _index_paths(edges:Array=[])->void:
	for edge:Dictionary in (stage.routes.edges if edges.is_empty() else edges):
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

func _scree_gap(p:Vector2)->float:
	return _gap(p)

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
	shelves(Vector2(1056,-806))
	shelves(Vector2(1614,-1042))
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
	_cirque_talus()
	_pass_channels(nodes.lower)
	_rock_slide(stage.routes.path_between(["saddle","teeth"]))
	# Seed debris at the lips of the new divide and headwall, off the trail.
	_chute_debris([Vector2(1150,-987),Vector2(1203,-1016),Vector2(1254,-1045),
			Vector2(1324,-1044),Vector2(1406,-1021)])
	_chute_debris([Vector2(1622,-948),Vector2(1663,-939),Vector2(1707,-904),
			Vector2(1708,-852),Vector2(1663,-827)])
	stones=original
	_west_firs()
	_forest_edge(nodes.station)
	rng.seed=80452
	_sward(stage.routes.CAIRNS+Vector2(0,10),true)
	_sward(nodes.saddle,false)
	rng.seed=291367
	_verges()
	# Render the same first rocky bend on both sides of the chapter boundary.
	# The shared gate and bend get a single set of verges from NorthSlope.
	load("res://ch06/NorthSlope.gd").new().preview_bend(self)
	rig_grass()
	print("TRAVERSE ART tufts=",tufts," rocks=",fragments," solids=",support.get_child_count())

# 07. Wind-scoured timber wedged into a loose pile of plates.
func _beacon(p:Vector2)->void:
	rng.seed=7014
	var origin:Vector3=stage.at(p)
	var post:=MeshInstance3D.new()
	post.name="SaddleTimber"
	post.mesh=WAYPOST.stake(Vector3(.173,2.37,.136),.38)
	(post.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("sapwood",true)
	WAYPOST.upright_text(post,stage.routes.NAMES.saddle,.947,.07)
	post.transform=Transform3D(Basis(Vector3.UP,.32)*Basis(Vector3.RIGHT,.034),origin+Vector3.UP*1.13)
	stage.add_child(post)
	var cord:=WAYPOST.painted("863f29",Vector3(.095,.011,.077))
	for i in 4:
		_remnant(post.transform*Vector3(0,.19+.032*i,0),Vector3(.192,.023,.154),post.basis*Basis(Vector3.FORWARD,.09*sin(i)),cord)
	var foot:=DryStone.new(weather.masonry,7041)
	for level in 6:
		var radius:=.81-.122*level
		var count:=15-2*level
		for i in count:
			var angle:=TAU*(float(i)/count+.051*level)
			var q:=Vector2.from_angle(angle)*radius*rng.randf_range(.78,1.08)
			var center:=origin+Vector3(q.x,.08+.155*level+rng.randf_range(-.044,.044),q.y)
			var tone:=rng.randf_range(.99,1.81)
			foot.stone(center,Vector3(rng.randf_range(.41,.69),.284,.55),-angle,tone,rng.randf_range(-.29,.27),.09*sin(angle))
			_contact(p+q,.58)
	foot.finish(stage,"PostFooting")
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
		# Expose two different fractured tips against the sky when turning
		# east. Their long faces still overlap on the return from the spur.
		var cap:=center+Vector3(.64,rise-.03,-.43)
		scatter(i+4,cap,Vector3(3.35,1.14+i*.65,3.19),.28,Color(1.63,1.58,1.51),.24-.5*i)
		scatter(i+1,cap+Vector3(.46,.48+.31*i,.49),Vector3(1.9,1.22+i*.68,2.51),-.33,Color(2.14,2.09,1.96),.42-.75*i)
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
	var mound:=DryStone.new(weather.masonry,hash(p))
	for i in count:
		var t:=float(i)/(count-1)
		var half:=size*lerpf(.53,.135,t)*rng.randf_range(.86,1.14)
		var h:=size*rng.randf_range(.16,.215)
		var q:=Vector2.from_angle(i*2.4)*size*.042
		var tone:=rng.randf_range(1.03,1.72)
		var profile:=rng.randi()%7
		var angle:=rng.randf()*PI
		var lean:=rng.randf_range(-.11,.11)
		var offset:=Vector3(q.x,y+h*.4,q.y)
		mound.stone(offset,Vector3(2.*half,h*.89,half*(1.17+.09*profile)),angle,tone,lean,.027*profile-.074,1.,.34+.06*profile)
		if i==1:
			mound.stone(offset+Vector3(half*.75,-h*.16,half*.41),Vector3(half*.87,h*.63,half*.59),-.44,tone*.82,-.27)
		y+=h*.76
	_contact(p,size)
	var marker:=mound.finish(stage,"PassCairn")
	marker.position=center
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
	var heaps:=DryStone.new(weather.masonry,18294)
	# Fallen flakes have their own stream so footsteps and solid piles stay put.
	var flakes:=DryStone.new(weather.masonry,62403)
	# Short rows on exposed shelves, separated by two bare grass hollows.
	# Reserve the scramble shelf as well as the walk and bike corridors.
	# Offsets from CAIRNS, heading, half span, scatter width, sample count.
	for patch in [
			[-34.,2.,-.27,6.,2.3,27],[-24.,-2.,.34,5.,2.2,25],
			[-15.,20.,-.28,8.,2.8,43],[-5.,17.,-.31,4.,2.1,23],
			[3.,-4.,.18,9.,2.6,40],[15.,-1.,.36,4.,1.5,15],
			[26.,23.,.41,8.,2.7,36],[35.,27.,.32,4.,1.8,17],
			[41.,7.,-.36,7.,1.95,19]]:
		var center:=at+Vector2(patch[0],patch[1])
		var axis:=Vector2.from_angle(patch[2])
		for j in int(patch[5]):
			var p:=center+axis*rng.randf_range(-patch[3],patch[3])+axis.orthogonal()*rng.randfn(0.,patch[4])
			if _gap(p)<1.93 or p.distance_to(Vector2(1614.,-1042.))<3.4:continue
			if p.distance_to(at+Vector2(-14.,8.))<5.2 or p.distance_to(at+Vector2(12.,19.))<6.1:continue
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
			var size:=rng.randf_range(.48,.92)+.34*(1.-smoothstep(0.,4.,center.distance_to(p)))
			var base:Vector3=stage.at(p)
			var span:=size*rng.randf_range(1.2,2.1)
			var shelf:=1.-smoothstep(-.72,.46,_turf_seam(p))
			span*=.73+.49*shelf
			scatter(j%7,base,Vector3(span,size*.47,span*.8),rng.randf()*PI,Color(1.57,1.54,1.53))
			var count:=rng.randi_range(4,12)+(2 if size>.91 else 0)
			var y:=size*.175
			var style:=placed.size()%4
			var oxide:=.5+.5*sin(p.x*.41+p.y*.59)
			for chip_idx in 3:
				var side:=Vector2.from_angle(chip_idx*2.36+.17*p.x)
				var at_chip:=p+side*span*.53
				if _gap(at_chip)<1.4:continue
				var r:=size*(.22+.09*chip_idx)
				flakes.stone(stage.at(at_chip,r*.11),Vector3(r,.36*r,.71*r),side.angle(),.82+.47*oxide,.24,.13,1.,.23)
			# A broad survivor, a tapered stack or a few shifted upper plates.
			# The collision core follows the stones on their new footing.
			var wear:=.5+.5*sin(p.x*3.71+p.y*1.29)
			var yaw:=sin(.9*p.x-.7*p.y)
			var bearing:=Vector3(cos(yaw),0.,-sin(yaw))
			var last_edge:=0.
			for k in count:
				var t:=float(k)/count
				var width:=(.72-.43*t+wear*(.32-.14*t))*size*rng.randf_range(.81,1.22)
				width*=(.81+.19*shelf)*(.92+.17*cos(k*2.41+p.y))
				var rise:=size*rng.randf_range(.071,.132)
				# Shift the joints inside the column. A thick footing and thin
				# shims share the original total rise and collision height.
				var advance:=rise*.8
				var edge:=0. if k==count-1 else .022*size*sin(2.73*k+p.x)
				rise+=(edge-last_edge)*1.25
				var tint:=rng.randf_range(.88,1.83)*(.69+.61*oxide)*(.84+.27*t)
				var angle:=lerpf(rng.randf()*PI,yaw,.66*wear)
				# Each surviving course has the same centre of pressure as the
				# original footing. Split a few wide lifts with a wedge of scree.
				var tilt:=.14*sin(k+.7*p.x)
				var off:=Vector3(.032*sin(k*2.)+.086*yaw*t,y+last_edge+.4*rise,.034*cos(k*1.4))
				off+=bearing*size*(.067*cos(1.33*k+p.y)+.085*yaw*t)
				last_edge=edge
				if style==1:width*=.81+.32*t
				if k==0:width*=1.14
				if (style==2 and k%3==1) or (k==0 and style==0):
					var side:=Vector3(cos(angle),0.,-sin(angle))*width
					heaps.stone(base+off-side*.24,Vector3(width*.56,rise*.95,width*.7),angle,tint,.08)
					heaps.stone(base+off+side*.27,Vector3(width*.55,rise*.95,width*.58),angle+.08,tint*.73,-.09)
				else:
					var shape:=Vector3(width,rise*1.06,width*lerpf(.82,.51,wear))
					heaps.stone(base+off,shape,angle,tint,tilt,.072*cos(k*1.67),1.,.21+.087*style)
				if style==3 and k==0:
					heaps.stone(base+Vector3(.42*size,.207*size,.092),Vector3(width*.75,rise*1.55,width*.68),.14,tint*.89,-.94)
				y+=advance
			_stone_volume(base+Vector3.UP*y*.5,Basis.IDENTITY,Vector3(.37*size,y,.37*size))
			for k in rng.randi_range(6,17):
				var q:=p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.51,3.4)
				if _gap(q)<.61:continue
				var s:=rng.randf_range(.19,1.13)
				s*=.26+.82*(1.-smoothstep(-.79,.33,_turf_seam(q)))
				scatter(k%7,stage.at(q,s*.074),Vector3(s,s*.43,s*.81),rng.randf()*PI,Color(1.53,1.51,1.46),.31*sin(q.x))
	heaps.finish(stage,"StoneField")
	flakes.finish(stage,"StoneFieldSkirt")
	support.set_meta("cairns",placed.size())

func _stone_volume(center:Vector3,pose:Basis,dim:Vector3)->void:
	var hit:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=dim
	hit.shape=box
	hit.transform=Transform3D(pose,center)
	hit.set_meta("scramble",true)
	support.add_child(hit)

# 12. Coordinates in the summit frame: +x to the right of the approach,
# +z back down the stair. A dark inner course closes the joints in the rubble.
# The enclosure has several thousand blocks. Instance twelve split granite
# profiles, batched independently of the walkable wall cores and openings.
var courses:Dictionary={}

func _dry_wall(frame:Transform3D,foot:Vector3,length:float,height:float,side:=false)->void:
	var pose:=frame.basis*Basis(Vector3.UP,PI*.5 if side else 0.)
	var origin:=frame*foot
	var core:=StandardMaterial3D.new()
	core.albedo_color=Color("48443e")
	core.roughness=1.
	var mid:=origin+Vector3.UP*height*.5
	_remnant(mid,Vector3(length-.15,height-.14,.36),pose,core)
	_stone_volume(mid,pose,Vector3(length,height,.53))
	var parapet:=foot.y< -3. or foot.y>3.
	var y:=0.
	while y<height-.01:
		var rise:=rng.randf_range(.135,.254)
		if height-y<rise+.12:rise=height-y
		var cap:=y+rise>height-.01 and parapet
		var x:=-length*.5
		while x<length*.5-.01:
			var width:=rng.randf_range(.225,.72)
			if length*.5-x<width+.16:width=length*.5-x
			var pieces:=2 if not cap and rise>.204 and rng.randf()<.21 else 1
			for j in pieces:
				var profile:=rng.randi_range(0,11)
				var h:=rise/pieces
				var uneven:=.023*sin(2.04*x+y)+.017*cos(4.1*x-.6*y)
				if cap:uneven+=rng.randf_range(-.04,.073)+.051*sin(x)
				var at:=origin+pose*Vector3(x+width*.5,y+(j+.5)*h+uneven,rng.randf_range(-.055,.055))
				var block:=pose*Basis.from_euler(Vector3(.06*cos(x),rng.randf_range(-.1,.1),rng.randf_range(-.108,.108)))
				var dims:=Vector3(width+.067,h*rng.randf_range(1.07,1.29),rng.randf_range(.56,.69))
				var tone:=rng.randf_range(.48,1.)
				if foot.z< -5. and not parapet:tone*=.29
				if not courses.has(profile):courses[profile]=[]
				courses[profile].append([Transform3D(block.scaled_local(dims/Vector3(.48,.20,.62)),at),Color(tone,tone,tone)])
			x+=width
		y+=rise

func _finish_walls()->void:
	var walls:=Node3D.new()
	walls.name="SummitWalls"
	stage.add_child(walls)
	for profile:int in courses:
		var rock:=DryStone.new(weather.masonry,9631+profile)
		rock.stone(Vector3.ZERO,Vector3(.48,.20,.62),0.,2.22,0.,0.,1.,.21+.024*profile)
		rock.tool.set_material(weather.masonry)
		var mm:=MultiMesh.new()
		mm.mesh=rock.tool.commit()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.instance_count=courses[profile].size()
		for j in mm.instance_count:
			var tile:Array=courses[profile][j]
			mm.set_instance_transform(j,tile[0])
			mm.set_instance_color(j,tile[1])
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=mm
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		walls.add_child(batch)
	courses.clear()

func _sod_roof(frame:Transform3D,trim:DryStone)->void:
	var timber:=WAYPOST.wood(false,.63)
	var turf:=StandardMaterial3D.new()
	turf.albedo_texture=preload("res://surfaces/aerial_grass_rock_Diffuse.jpg")
	turf.albedo_color=Color("907857")
	turf.roughness=1.
	var ridge:=frame*Vector3(0.,3.32,-4.18)
	for sign_z:float in [-1.,1.]:
		var pose:=frame.basis*Basis(Vector3.RIGHT,sign_z*.398)
		var center:=ridge+pose.z*sign_z*1.54
		_remnant(center,Vector3(8.59,.26,3.14),pose,turf)
		_remnant(center-pose.y*.158,Vector3(8.49,.098,3.05),pose,timber)
		for i in 23:
			var x:=-4.17+i*.38+rng.randf_range(-.032,.032)
			var tip:=center+pose*Vector3(x,-.203,sign_z*rng.randf_range(1.47,1.68))
			var root:=center+pose*Vector3(x+.028,-.194,-sign_z*1.49)
			trim.tube(PackedVector3Array([root,root.lerp(tip,.54)-pose.y*.037,tip]),rng.randf_range(.061,.093),Color(.21,.144,.086),true)
		# Thick clods over the rafter ends, with grass trailing over the lip.
		for j in 79:
			var x:=-4.31+j*.11
			var lip:=center+pose*Vector3(x,.018+.035*sin(1.93*x),sign_z*(1.535+.042*cos(3.47*x)))
			trim.tube(PackedVector3Array([lip-pose.z*sign_z*.39,lip,lip+pose.z*sign_z*.094-Vector3.UP*rng.randf_range(.021,.139)]),rng.randf_range(.107,.169),Color(.159,.107,.052),true)
			scatter(-1,lip+pose.y*.076,Vector3(.51,.24+.081*cos(x*4.),.49),rng.randf()*PI,Color(.61,.65,.51))
			# Wind-combed grass and roots break up the cut ends of the sod.
			trim.tool.set_uv2(Vector2(3.,0.))
			for blade in 16:
				var base:=lip+pose.y*.138+pose.x*rng.randf_range(-.091,.091)
				var bend:=base+pose.z*sign_z*rng.randf_range(.167,.302)-Vector3.UP*rng.randf_range(.027,.098)
				var end:=bend+pose.x*rng.randf_range(-.063,.111)-Vector3.UP*rng.randf_range(.107,.321)
				var edge:=pose.x*rng.randf_range(.004,.018)
				trim.tool.set_color(Color(.23,.171,.077)*rng.randf_range(.47,1.31))
				trim.face(base-edge,base+edge,bend-edge,Vector3(.47,.54,.81),.53)
				trim.face(base+edge,bend+edge,bend-edge,Vector3(.54,.9,.81),.5)
				trim.face(bend-edge,bend+edge,end,Vector3(.81,.9,.51),.18)
		for i in 1470:
			var x:=rng.randf_range(-4.34,4.34)
			var z:=rng.randf_range(-1.57,1.6)
			var at:=center+pose*Vector3(x,.15+.035*sin(1.93*x),z)
			var hue:=.61+.21*sin(x*2.1+z)+.14*cos(6.2*z)
			scatter(-1,at,Vector3(.58,rng.randf_range(.21,.41),.59),rng.randf()*PI,Color(.68*hue,.71*hue,.52*hue))
	# A tether under each end tensions the top edge. Folds fan out from the knots.
	trim.tool.set_uv2(Vector2(1.,0.))
	trim.tool.set_color(Color(.59,.027,.043))
	var last:=PackedVector3Array()
	for i in 65:
		var t:=i/64.
		var row:=PackedVector3Array()
		for j in 9:
			var u:=j/8.
			var fold:=sin(t*37.+u*3.)+.44*cos(t*79.-u*4.)
			var x:=-3.99+3.24*t+.055*u*sin(t*8.)
			var y:=1.61-.195*sin(t*PI)-.63*u+.041*sin(t*9.+u)+.017*fold
			if j==8:y+=rng.randf_range(-.024,.025)
			row.append(frame*Vector3(x,y,-1.487+.041*fold+.098*u+.045*sin(12.*t)))
		if i>0:
			for j in 8:
				var light:=.69+.20*sin(37.*t+j*.38)+.076*cos(79.*t)
				trim.face(last[j],row[j],last[j+1],Vector3(light,light+.046,light-.08),.061)
				trim.face(row[j],row[j+1],last[j+1],Vector3(light+.046,light-.03,light-.08),.061)
		last=row
	for x:float in [-3.99,-.75]:
		var peg:=frame*Vector3(x,1.628,-1.452)
		trim.tube(PackedVector3Array([peg+frame.basis.z*.013,peg+Vector3.UP*.17-frame.basis.z*.32]),.014,Color(.43,.33,.21))
		trim.cloth(peg,.052,.39,-1.081)

# The stone terrace rests on one fractured spur. Return height in the hut
# frame, depth of the nearest joint and exposure of the fresh fracture.
func _summit_bed(x:float,z:float,field:FastNoiseLite)->Vector3:
	var grain:=field.get_noise_2d(x,z)
	var strike:=z-.43*x+.31*grain
	var seam:=absf(sin(1.28*strike+.62*cos(strike*.86)+.12*x))
	var back:=absf(sin(1.76*x+.68*z+.41*grain))
	var cleft:=1.-smoothstep(.03,.56,minf(seam,back*1.44))
	# A short headwall steps out into a slanting shoulder below the terrace.
	var rim:=maxf(maxf(-9.34-x,-12.72-z),(-20.36-x-z)*.71)
	var run:=maxf(0.,rim+.53*grain+.33*sin(.88*strike))
	var top:=5.03-.17*maxf(0.,x+3.)-5.42*smoothstep(-8.4,-2.4,z)
	top-=3.97*smoothstep(3.2,9.5,z)+1.07*smoothstep(1.2,5.8,x)
	var rib:=smoothstep(-.92,1.45,rim)
	var y:=top-1.11*run-2.21*minf(2.05,run)
	y+=(.44+1.21*rib)*grain-(.26+.82*rim/(1.+absf(rim)))*cleft*rib
	y-=.31*cleft+.19*sin(3.6*x-1.3*z)
	return Vector3(y,cleft,grain)

func _summit_face(frame:Transform3D,field:FastNoiseLite)->void:
	var rock:=DryStone.new(weather.masonry,45126)
	var st:=rock.tool
	var exposed:=PackedByteArray()
	# Irregular stations avoid a square lattice in grazing light. Both maps
	# use the same survey, rim and seed. Sink the last row below the hillside.
	const STRIDE:=94
	for row in 106:
		for col in STRIDE:
			var x:=-24.+col/3.+rock.rng.randf_range(-.073,.073)
			var z:=-24.+row/3.+rock.rng.randf_range(-.073,.073)
			var v:=_summit_bed(x,z,field)
			var point:=frame*Vector3(x,v.x,z)
			var ground:float=stage.ground_y(stage.p2(point))
			var slip:=smoothstep(-23.75,-16.5,minf(x,z))*(1.-smoothstep(5.3,6.87,x))
			slip*=1.-smoothstep(7.5,10.81,z)
			# Keep the apron out of the doorway, stairs and exit. The upper
			# terrace and both returns of the parapet bear on solid rock.
			var ledge:=(1.-smoothstep(-6.41,-4.25,x))*(1.68+.69*v.z)
			slip*=1.-smoothstep(-8.4,-6.31,x)*smoothstep(-7.14,-6.44,z-ledge)
			point.y=lerpf(ground-.88,maxf(ground-.88,point.y),slip)
			exposed.append(int(point.y>ground-.18))
			var dark:=smoothstep(.33,.97,v.y)*smoothstep(-.71,.24,v.z)
			var tone:=Color(.48,.49,.48).lerp(Color(.035,.081,.023),dark)
			var clear:=smoothstep(-.26,1.58,point.y-ground)
			st.set_color(tone*(1.+.54*v.z)*lerpf(.53,1.,clear))
			st.set_uv(Vector2(1.13-.56*v.y,.48+.49*clear))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(point)
			if row==0 or col==0:continue
			var i:=row*STRIDE+col
			if exposed[i]+exposed[i-1]+exposed[i-STRIDE]+exposed[i-STRIDE-1]==0:continue
			for j in [i-STRIDE-1,i-STRIDE,i-1,i-STRIDE,i,i-1]:st.add_index(j)
	st.generate_normals()
	var face:=rock.finish(stage,"SummitSpur")
	var hit:=CollisionShape3D.new()
	hit.name="SummitSpurCollision"
	hit.shape=face.mesh.create_trimesh_shape()
	hit.set_meta("scramble",true)
	support.add_child(hit)

func _summit(p:Vector2)->void:
	flush(true)
	rng.seed=61516
	var frame:=Transform3D(Basis(Vector3.UP,-1.081),stage.at(p))
	var trim:=DryStone.new(weather.masonry,24138)
	weather.rain_mat.set_shader_parameter("hut_center",frame*Vector3(0.,0.,-4.18))
	weather.rain_mat.set_shader_parameter("hut_right",Vector2(frame.basis.x.x,frame.basis.x.z))
	var field:=FastNoiseLite.new()
	field.seed=91022
	field.frequency=.51
	_summit_face(frame,field)
	var slabs:=DryStone.new(weather.masonry,401247)
	# A wide, broken stone platform behind the low turf-roofed shelter.
	for j in 112:
		var x:=rng.randf_range(-8.6,5.)
		var z:=rng.randf_range(-12.6,-7.29 if x> -5.7 else -6.72)
		var size:=rng.randf_range(.42,1.24)
		var pale:=rng.randf_range(1.04,1.58)
		var lip:=frame*Vector3(x,_summit_bed(x,z,field).x,z)
		slabs.stone(lip,Vector3(1.33,.69,.64)*size,rng.randf()*PI,pale,.15*cos(x),.18*cos(z))
		slabs.stone(lip+frame.basis.x*.52,Vector3(.58,.47,.74),rng.randf()*PI,pale,.18*cos(z))
	# The pale slab faces dip under the dark cross joints, with small splinters
	# attached to each break rather than a row of boulders along the sky.
	for i in 218:
		var u:=slabs.rng.randf_range(-17.4,-8.68)
		var v:=slabs.rng.randf_range(-16.1,2.8)
		var bed:=_summit_bed(u,v,field)
		var pos:=frame*Vector3(u,bed.x,v)
		if pos.y<stage.ground_y(stage.p2(pos)):continue
		var dip:=slabs.rng.randf_range(-.71,-.18)
		var scale:=slabs.rng.randf_range(.28,1.16)
		slabs.stone(pos+frame.basis.x*.13,Vector3(.52,1.91,1.07)*scale,-1.14+.19*bed.z,1.54-.54*bed.y,dip,.19*bed.z,1.,.32)
	# Run spalls down the angled ribs. Retain the original number of draws
	# per bed so the adjoining masonry and worn treads keep their profiles.
	for j in 64:
		var z:=rng.randf_range(-11.,9.)
		var t:=smoothstep(-10.,3.,z)
		var x:=-7.99-rng.randf_range(.1,2.1)
		var at:=frame*Vector3(x,4.68-5.74*t+rng.randf_range(-.94,.17),z)
		var h:=maxf(1.1,at.y-stage.ground_y(stage.p2(at)))
		var beds:=ceili(h/2.8)
		for k in beds:
			var angle:=rng.randf()
			var u:=x-1.09*k
			var v:=z-.45*k
			var bed:=_summit_bed(u,v,field)
			var block:=frame*Vector3(u,bed.x,v)
			if block.y<stage.ground_y(stage.p2(block)) or v>7.5:continue
			var size:=.34+.72*angle
			slabs.stone(block+frame.basis.x*.136,Vector3(.52,1.79,1.04)*size,-1.24+angle*.41,1.41+.33*bed.z,-.33,.11,1.,.32)
	# The last ribs break up into embedded flakes on the steep return.
	# Keep them clear of the stone stair and all marked approaches.
	for i in 176:
		var u:=slabs.rng.randf_range(-17.8,-8.6)
		var v:=slabs.rng.randf_range(-2.9,10.1)+.32*(u+11.)
		var block:=frame*Vector3(u,0.,v)
		var site:Vector2=stage.p2(block)
		var ground:float=stage.ground_y(site)
		if _gap(site)<3. or ground>frame.origin.y-3.:continue
		var size:=slabs.rng.randf_range(.24,.91)
		block.y=ground-.09*size
		slabs.stone(block,Vector3(.78,1.32,1.13)*size,-1.18+.21*sin(v),1.01+.29*cos(u),-.51,.18,1.,.34)
	slabs.finish(stage,"SummitSlabs")
	flush(true)
	_dry_wall(frame,Vector3(-3.1,3.85,-7.15),8.6,1.46)
	_dry_wall(frame,Vector3(-3.7,4.35,-10.84),8.7,2.34)
	_dry_wall(frame,Vector3(-7.6,3.22,-9.16),4.07,3.15,true)
	_dry_wall(frame,Vector3(-3.32,4.77,-9.11),7.71,1.16)
	for i in 13:
		var q:=frame*Vector3(rng.randf_range(-7.56,.35),6.69,-10.84+rng.randf_range(-.1,.1))
		for k in rng.randi_range(1,6):
			var w:=.56-.077*k
			trim.stone(q+Vector3.UP*(k*.133+.039),Vector3(w,.154,w),rng.randf()*PI,1.69,.081*sin(k))
	# The near wall returns around an open courtyard, with gaps on the stair.
	for side:float in [-1.,1.]:
		_dry_wall(frame,Vector3(side*4.35,-4.26,7.6),6.73,4.79 if side<0. else 4.41)
		if side<0.:
			_dry_wall(frame,Vector3(side*7.52,-4.21,2.3),10.26,4.99,true)
		else:
			# Both the rubble and its solid core stop at the descent opening.
			_dry_wall(frame,Vector3(7.52,-4.21,-2.4),1.06,4.99,true)
			_dry_wall(frame,Vector3(7.52,-4.21,4.66),5.58,4.94,true)
		_dry_wall(frame,Vector3(side*2.3,-.71,-2.),3.38,2.97)
		_dry_wall(frame,Vector3(side*3.83,-.88,-4.16),4.31,3.51,true)
	_dry_wall(frame,Vector3(0.,-.81,-6.15),7.78,3.77)
	_dry_wall(frame,Vector3(0.,1.89,-2.),1.3,.42)
	_finish_walls()
	# Open jambs and a second, recessed lintel reveal the actual back wall.
	for z:float in [-1.75,-2.31]:
		_remnant(frame*Vector3(0,1.94,z),Vector3(1.81,.217,.258),frame.basis,WAYPOST.wood(false,.37+z))
		for side:float in [-1.,1.]:
			_remnant(frame*Vector3(side*.602,.86,z),Vector3(.12,2.,.29),frame.basis,WAYPOST.wood(true,side+z))
	for z:float in [-2.93,-4.88]:
		trim.tube(PackedVector3Array([frame*Vector3(-3.71,2.12,z),frame*Vector3(0.,2.074,z),frame*Vector3(3.69,2.12,z)]),.109,Color(.115,.072,.043),true)
	_sod_roof(frame,trim)
	# Shallow banks of broken stone on both sides of the entry.
	for i in 1170:
		var x:=rng.randf_range(-11.,11.)
		if absf(x)<1.2:continue
		var z:=rng.randf_range(-5.8,17.)
		if z<-.9 and absf(x)<4.18:continue
		var pt:Vector2=stage.p2(frame*Vector3(x,0.,z))
		var scale:=rng.randf_range(.16,1.04)*smoothstep(.76,5.,absf(x))
		if z<7.4 and absf(x)<7.3:scale*=.52
		if x>0.:scale*=smoothstep(.56,1.8,absf(z))
		var angle:=rng.randf()*TAU
		# Soil-bound courtyard rubble stops where the exposed spur takes over.
		if x< -7.78 and z<7.48:continue
		scatter(i%7,stage.at(pt,.12*scale),Vector3(1.17,.75,1.)*scale,angle,Color(1.48,1.43,1.39),.32*sin(x))
	for i in 39:
		var q:Vector2=stage.p2(frame*Vector3(.054*sin(i),0.,.41*i-.83))
		var width:=rng.randf_range(1.15,1.79)
		var treads:=1 if i%4==2 else 2
		var split:=rng.randf_range(.24,.69) if treads==2 else 1.
		for j in treads:
			var span:=width*(split if j==0 else 1.-split)
			var offset:=(width-span)*(-.5 if j==0 else .5)
			var tread:Vector3=stage.at(q,rng.randf_range(-.127,-.075))+frame.basis.x*offset
			trim.stone(tread,Vector3(span+.03,.259,.55),-1.081+.045*sin(i),rng.randf_range(.94,1.57),.055*sin(i),.054,1.,.32)
		for side:float in [-1.,1.]:
			if rng.randf()<.35:continue
			var border:Vector2=stage.p2(frame*Vector3(side*rng.randf_range(.79,1.63),0.,.41*i-.83))
			var size:=rng.randf_range(.14,.46)
			trim.stone(stage.at(border,-.026),Vector3(size,.168,size*.72),i*1.33,1.25,.24*sin(i))
			if rng.randf()<.58:scatter(-1,stage.at(border),Vector3(.59,.21,.58),i*1.85,Color(.76,.78,.72))
	flush()

	var turn:Vector2=stage.p2(frame*Vector3(6.3,0.,2.05))
	WAYPOST.post(stage,turn,"归谷下山口",-1.081-PI*.5)
	# A few worn treads carry the eye through the opening to the first turn.
	for i in 24:
		var step:Vector2=stage.p2(frame*Vector3(4.3+i*.57,0.,.11*sin(i*.63)))
		var span:=1.56+.24*cos(i*2.1)
		trim.stone(stage.at(step,-.086),Vector3(span,.26,.68),.49+.071*sin(i),1.68,.04*cos(i),.046,1.,.29)
	trim.finish(stage,"SummitShelter")

# 13. Trees use the same branch cards as the lower forest. Duplicate the
# meshes before assigning materials so that chapter 2 keeps its own season.
func _pines(points:PackedVector2Array,height:float,near:=false)->void:
	if points.is_empty():return
	var bark:=StandardMaterial3D.new()
	bark.albedo_color=Color("302c25")
	var needles:=ShaderMaterial.new()
	needles.shader=preload("res://ch01/landmarks/bough.gdshader")
	needles.set_shader_parameter("sprays",preload("res://ch02/landmarks/sprays.png"))
	weather.fir_material(needles,-.62)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	var source:=preload("res://ch02/landmarks/tree21.res") if near else preload("res://ch02/landmarks/far20.res")
	var pine:=source.duplicate() as ArrayMesh
	pine.surface_set_material(0,bark)
	pine.surface_set_material(1,needles)
	batch.mesh=pine
	batch.instance_count=points.size()
	var kept:=0
	for i in points.size():
		var p:=points[i]
		var h:=height*rng.randf_range(.6,1.3)
		# The meadow broadens towards the old station. Low whorls of
		# young fir frame the opening, with full crowns on the uphill side.
		var opening:=(p-Vector2(1778.,-643.))*Vector2(.82,1.23)
		var border:=smoothstep(13.,28.,opening.length()+2.4*sin(.27*p.x+.4*p.y))
		h*=lerpf(.095,1.,border)
		var margin:=1.-smoothstep(64.,115.,p.distance_to(stage.routes.nodes.station)) if p.x>1500. else 0.
		var gap:=_gap(p) if margin>0. else 6.
		var fringe:=margin*(1.-smoothstep(3.,6.,gap))
		h*=1.-fringe*(.27+.14*sin(p.x*.54+p.y*.28))
		# On the last high saddle the exposed crowns lie downwind. Retain
		# the surveyed roots and all four random draws per tree.
		var notch:=p.x>1130. and p.x<1360.
		var wind:=0.
		var grove:=0.
		if notch:
			var island:=sin(.117*p.x+.23*p.y)+.61*cos(.32*p.x-.113*p.y)+.37*sin(.54*p.y)
			wind=smoothstep(250.,270.,stage.ground_y(p))
			# The fir stand follows the lower side of the shoulder. Retain
			# open sightlines through the wind-pruned islands on the crest.
			var edge:=p.y+1032.-.1*(p.x-1272.)-1.8*sin(.26*p.x)
			grove=smoothstep(1274.,1284.,p.x)*(1.-smoothstep(1312.,1325.,p.x))*smoothstep(-2.,2.,edge)
			var roots:=smoothstep(-1.2,.84,island)
			h*=lerpf(lerpf(.28,.94,roots)*(1.-.36*wind),.84+.36*roots,grove)
		var pruned:=1.-smoothstep(1.5,6.,height)
		var s:=h/16.*rng.randf_range(.85,1.26)*(1.27+pruned*1.74)
		var basis:=Basis(Vector3.RIGHT,.19*pruned)*Basis(Vector3.UP,rng.randf()*TAU)
		s*=1.-.19*margin*(1.-pruned)
		if notch:
			s*=1.+.26*grove
			basis=Basis(Vector3.FORWARD,.14+.24*wind+.095*sin(p.x+p.y))*basis
		basis=basis.scaled_local(Vector3(s,h/16.,s))
		var tr:=Transform3D(basis,stage.at(p,-minf(h*.23,.59)))
		var v:=rng.randf_range(.55,1.14)
		# Upgrade the front row in the western fir islands. The shaded
		# interior stays on the inexpensive distant mesh.
		if Rect2(1708.,-707.,97.,67.).has_point(p):
			meadow.pine(p,tr,h,v)
			continue
		if p.x<1390.:
			# Above the tree islands keep close clumps of leafy heath. The
			# distant fir cards have exposed stems and catch snow in flat tiers.
			if notch:
				if h>1.8 and (grove>.36 or sin(p.x*2.76+p.y*.52)>.14):
					meadow.plant(meadow.SAPLING,tr,Color(.62,.81,.58)*v*(1.-.14*grove))
					_contact(p,h*.62)
				elif h>.42 and (i%13==0 or (grove>.5 and i%5==0)):
					h=minf(h,1.1)
					var bush:=Basis(Vector3.UP,p.x+p.y).scaled_local(Vector3(1.67,.94,1.23)*h)
					meadow.plant(meadow.HEATH,Transform3D(bush,stage.at(p,-.035)),Color(.81+.19*v,.4,.22,.35))
					_contact(p,h*.72)
				continue
			_contact(p,minf(2.85,h*.62))
			if h>2.3 and stage.has_method("shelter") and (_gap(p)<5.9 or (p.x<915. and i%3==0)):
				meadow.pine(p,tr,h,v,true)
				continue
		batch.set_instance_transform(kept,tr)
		batch.set_instance_color(kept,Color(v*(.69+.46*pruned),v*(.91+.63*pruned),v*.62))
		kept+=1
	if kept==0:return
	batch.visible_instance_count=kept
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
	# Broken groups of low branches below the tall trunks on the uphill side.
	var understory:=PackedVector2Array()
	for p in ridge:
		var gap:=_gap(p)
		if gap<4.4 or gap>=6. or p.distance_to(station)<14.:continue
		if sin(.33*p.x+.49*p.y)+cos(.18*p.y-.27*p.x)<.27:continue
		understory.append(p+Vector2(.41,1.1))
		understory.append(p+Vector2(-.73,.54))
	_pines(understory,1.36)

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
			if row[0]==Vector2(846,-958):
				# Broken ledges on the high pass leave irregular pockets of turf.
				# Scale after the clearance decision to preserve each random draw.
				var bed:=1.-smoothstep(-.8,1.17,_turf_seam(q)+.36*sin(q.y*1.37))
				h*=lerpf(.18,.94,bed)*lerpf(.46,1.,smoothstep(.52,2.87,gap))
				r*=lerpf(.57,.95,bed)
				hue*=.64+.18*bed
			if q.x>1500. and q.x<1800.:h*=.53
			scatter(i%7,stage.at(q,h*.09),Vector3(r*1.17,h,r*.76),-axis.angle()+rng.randf_range(-1.,1.),Color(hue,hue*.975,hue*.99),rng.randf_range(-.66,.59))
		flush()

# The cells follow the long axis of each debris tongue. Broad plates read
# from the opposing ridge. Chips only draw nearby and do not cast shadows.
func _turf_seam(q:Vector2)->float:
	var bend:=1.25*sin(q.y*.15)+.64*sin(q.x*.37+q.y*.29)
	var ledge:=sin(q.x*.34-q.y*.117+bend)
	# Long splits between stone rivers. Shared with the ground material.
	var fan:=1.-smoothstep(65.,109.,absf(q.x-1046.))
	fan*=1.-smoothstep(88.,118.,absf(q.y+878.))
	var moor:=1.-smoothstep(41.,81.,absf(q.x-1606.))
	moor*=1.-smoothstep(26.,49.,absf(q.y+1035.))
	ledge+=1.43*fan*sin(.119*(q.x-.23*q.y)+1.53*sin(.066*q.y))
	ledge+=moor*(.52+1.47*sin(.26*q.y-.12*q.x+.76*cos(q.x*.23)))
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
		# One measured dip per small patch, rather than four height queries
		# for every chip. Long plates align with the debris run.
		var dips:Dictionary[Vector2i,Basis]={}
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
				if q.x<900.:
					r*=lerpf(.52,1.14,1.-smoothstep(-.77,1.24,seam+.29*sin(q.y*1.37)))
				if apron:r*=.84 if fine else .73
				var gap:=_gap(q)
				var relief:=smoothstep(.14,1.27,gap+.37*sin(q.y*1.76))
				var h:=r*rng.randf_range(.32,.73)*(.24+.76*relief)
				if q.x>1500.:h*=.44
				var cell:=Vector2i((q/3.).floor())
				if not dips.has(cell):
					var fall:=_downslope(Vector2(cell)*3.+Vector2(1.5,1.5)).limit_length(.89)
					var up:=Vector3(fall.x,1.,fall.y).normalized()
					var along:=axis if fall.dot(axis)>=0. else -axis
					var flow:Vector2=(along*.74+fall).normalized()
					dips[cell]=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,-flow.angle())
				var skew:=rng.randf_range(-1.3,1.5)*(.85 if fine else .39)+.17*seam
				var pose:Basis=dips[cell]*Basis(Vector3.UP,skew)
				pose*=Basis(Vector3.RIGHT,rng.randf_range(-.69,.64)*relief*(.41 if q.x>1500. else 1.))
				var dim:=Vector3(r,h,r*rng.randf_range(.41,.97))
				var hue:=rng.randf_range(1.47,2.41)*(.98 if q.x<900. else .91)
				var tier:=int(fine)
				if not fine:_contact(q,r)
				plates[tier].append(Transform3D(pose.scaled_local(dim),stage.at(q,.097*h)))
				# Alpha labels the chip size for the shader. Draw distance blends
				# per fragment of debris, before its entire band leaves the view.
				tints[tier].append(Color(hue*.97,hue*.99,hue,.25 if fine else .5))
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
# From the rig the next saddle is already visible. Reuse its western
# stand on the shared survey, omitting the distant islands behind the crest.
func preview_saddle(src:Variant)->void:
	stage=src.stage
	weather=src.weather
	_west_firs(true)
	support.free()

func _west_firs(preview:=false)->void:
	rng.seed=920
	for tier in 3:
		var points:=PackedVector2Array()
		var saddle:=PackedVector2Array()
		for i in 360:
			var along:=rng.randf_range(-55.,51.)
			var edge:=16.+6.*cos(.14*along)+3.*sin(.067*along)
			var cross_dist:=edge+float(tier)*9.+rng.randf_range(-2.,11.)
			var q:=Vector2(841,-954)+Vector2(.71,-.7)*along-Vector2(.7,.71)*cross_dist
			if preview:
				if q.x<847. and stage.footpath(q)>3.1:saddle.append(q)
			elif _gap(q)>3.1:saddle.append(q)
		_pines(saddle,2.5+tier*1.7)
		if preview:continue
		if tier==0:
			# Wind-pruned turf fills sheltered seams just below the rock lip.
			for i in range(0,saddle.size(),2):
				var ledge:=saddle[i]+Vector2(.7,.71)*patches.randf_range(.2,6.7)
				if _gap(ledge)>1.8:_pocket(ledge,.86)
			flush()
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

# Loose chips and the ground beneath them share a downhill flow map.
# Keep the random stream separate from the western pass and solid blocks.
func _chute_debris(lip:PackedVector2Array)->void:
	var local:=RandomNumberGenerator.new()
	local.seed=hash(lip[0])
	var spine:=Curve2D.new()
	for p in lip:spine.add_point(p)
	var slide:=_runout(spine,local)
	var area:=slide.get_used_rect()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cover:=slide.get_pixel(x,y).a
			if cover<.04:continue
			var p:=Vector2(x+.5,y+.5)+Vector2(stage.offset)
			if stage.water(p) or _gap(p)<1.9:continue
			var fall:=_downslope(p)
			var grade:=fall.length()
			# On a cliff face only the stained bedrock remains.
			var deposit:=cover*(1.-smoothstep(.71,1.49,grade))
			if deposit<.03:continue
			runout.set_pixel(x,y,Color(1.,1.,1.,deposit))
			var toe:=1.-smoothstep(.14,.72,grade)
			for i in int(deposit*(1.2+1.75*toe)+local.randf()):
				var q:=p+Vector2(local.randf()-.5,local.randf()-.5)
				if stage.water(q):continue
				var r:=.18+pow(local.randf(),1.6)*(.42+.37*toe+.34*deposit)
				var dim:=Vector3(r,r*local.randf_range(.28,.61),r*local.randf_range(.58,1.19))
				var hue:=local.randf_range(.84,1.42)*(.84+.28*deposit)
				var tint:=Color(hue,hue*.98,hue*.94,.25 if r<.36 else .5)
				var yaw:=-fall.angle()+local.randfn(0.,.23+.51*toe)
				scatter(local.randi()%7,stage.at(q,.03*dim.y),dim,yaw,tint,atan(grade)+local.randfn(0.,.12))
	flush()

func _cirque_talus()->void:
	# Fans start at separate joints above the north and east banks.
	# Only low flakes lie on the ground between the surveyed solid blocks.
	var local:=RandomNumberGenerator.new()
	local.seed=71399
	for a:float in [-2.46,-1.82,-1.36,-.96,-.72,-.18,.22,.39,.89]:
		var radial:=Vector2.from_angle(a)*Vector2(73.,54.)
		var foot:=Vector2(1612,-884)+radial
		var up:=radial.normalized()
		var reach:=local.randf_range(17.,33.)
		var spread:=local.randf_range(3.4,8.2)
		for i in 430:
			var t:=local.randf()
			var width:=local.randfn(0.,spread*(1.-.71*t))
			var p:=foot+up*(reach*t-2.)+up.orthogonal()*(width+1.7*sin(6.*t+a))
			if stage.water(p) or _gap(p)<2.5:continue
			var size:=local.randf_range(.22,1.18)*(.84+.44*t)
			var tilt:=atan(.5*(stage.ground_y(p-up)-stage.ground_y(p+up)))
			var pale:=local.randf_range(.84,1.53)*(1.-.32*smoothstep(.35,1.12,absf(tilt)))
			scatter(i%7,stage.at(p,-.03),Vector3(size,.55*size,1.43*size),-up.angle()+local.randf_range(-.39,.39),Color(pale,pale*.98,pale*.95),tilt)
	flush()

# Run the open fractures down the two surveyed faces. The scar widens
# into a fan at the toe. The crossing itself only exposes flush chips.
func _pass_channels(lower:Vector2)->void:
	var local:=RandomNumberGenerator.new()
	local.seed=973284
	for source:float in [1281.,1307.,1353.]:
		var low:=source==1353.
		for j in range(-29 if low else -13,30 if low else 18):
			var t:=smoothstep(-29. if low else -13.,28. if low else 16.,j)
			var half_width:=lerpf(1.45,5.8,t) if low else lerpf(.35,1.29,t)
			var density:=(1.-smoothstep(.78,1.,t))*smoothstep(.0,.12,t)
			for k in ceili((126. if low else 18.)*density):
				var v:=j+local.randf()
				var center:=source-.49*v-2.15*sin(.16*v) if low else source+.52*v+1.22*sin(.22*v)
				var d:=local.randfn(0.,half_width)
				var p:=Vector2(center+d,v+(-818. if low else -1042.))
				var gap:=_gap(p)
				if gap<.47:continue
				var size:=local.randf_range(.19,1.51 if low else .62)
				size*=1.-.65*smoothstep(.88,2.47,absf(d)/half_width)
				size*=lerpf(.27,1.,smoothstep(.6,2.25,gap))
				var h:=size*local.randf_range(.33,.73)*smoothstep(.32,1.58,gap)
				var pale:=local.randf_range(1.21,2.13) if low else local.randf_range(.79,1.43)
				var yaw:=(.52 if low else -.57)+local.randf_range(-.61,.47)
				scatter(k%7,stage.at(p,h*.08),Vector3(size*1.28,h,.87*size),yaw,Color(pale,pale*.98,pale*.94),.22*sin(p.x))
		flush()
	# Tilted caps exposed above the toe. The lower pass stays below them.
	for row:Vector2 in [Vector2(9.,-24.),Vector2(25.,-26.),Vector2(42.,-18.)]:
		for k in 22:
			var p:=lower+row+Vector2(local.randfn(0.,3.7),local.randfn(0.,2.9))
			if _gap(p)<5.:continue
			var s:=local.randf_range(1.31,3.8)
			var tint:=local.randf_range(1.,1.56)
			scatter(k%7,stage.at(p,-.17*s),Vector3(1.54,1.19,.89)*s,-.31+.3*sin(k),Color(tint,tint*.98,tint*.96),.4)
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
		var face:float=stage.ground_y(p)-stage.ground_y(p-Vector2.from_angle(a)*1.7)
		# Joined strata darken up the headwall. Pale chips gather at its foot.
		var hue:=lerpf(1.21,.63,smoothstep(.32,2.38,face))*(.93+.15*sin(19.*a+scale_bank*13.))
		var granite:=Color(hue,hue*.99,hue*.97)
		if face>1.45:
			# A steep wall exposes continuous strata. Keep the standing
			# blocks but sink the loose chips and connect the joints.
			if s<=1.7:continue
			var platform:Vector3=stage.at(p,.09*s)
			var ledge:=Vector2.from_angle(a).orthogonal()
			for k in range(-2,3):
				var q:=p+ledge*s*.68*k
				var dip:float=stage.ground_y(q)-platform.y
				if absf(dip)>s*.91:continue
				var pos:=Vector3(q.x,platform.y+dip*.55,q.y)
				scatter((i+k+7)%7,pos,Vector3(.89,.68,1.35)*s,-a+.11,granite,-.11)
		scatter(i%7,stage.at(p,.09*s),Vector3(1.47,.86,1.)*s,-a+.24,granite,-.28,s>1.7)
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
				if heath:r*=1.-.75*smoothstep(-.61,.41,_turf_seam(q))
				scatter(j%7,stage.at(q,.053*r),Vector3(r,.34*r,.72*r),rng.randf()*PI,Color(1.58,1.52,1.49),.18*sin(q.x))
			elif gap>.11 and patch>-.97:
				var width:=rng.randf_range(.48,1.01)
				var h:=width*(.55 if heath else .78)*lerpf(.29,1.,smoothstep(.16,.64,gap))
				var gold:=rng.randf_range(.52,.93) if heath else rng.randf_range(.24,.82)
				for k in 3:
					var p:=q+Vector2.from_angle(rng.randf()*TAU)*(.14*k)
					scatter(-1,stage.at(p,-.006),Vector3(width,h,width),rng.randf()*PI,Color(.83,gold,1.12))
		if band in [-1,1]:flush()

# Follow the old high line from the last fir islands to the lake overlook.
# Flatten short blades along the tread and cluster sedges in sheltered folds.
func _wind_grass(center:Vector2,tangent:Vector2,local:RandomNumberGenerator)->void:
	var weight:=smoothstep(1194.,1236.,center.x)*(1.-smoothstep(1528.,1560.,center.x))
	# Darken the compressed centres of the sedges along the actual worn
	# line. The baked material mask alone loses the path on stony patches.
	var swale:=smoothstep(1243.,1269.,center.x)*(1.-smoothstep(1309.,1341.,center.x))
	if swale>.0:
		var wear:=swale*(.72+.26*sin(.57*center.x)+.16*cos(2.*center.y))
		var track:=center+tangent.orthogonal()*(.13*sin(.73*center.x))
		_contact(track,.59*wear)
		_contact(track+tangent*.53,.53*wear)
	for i in 68:
		var side:=local.randf_range(-1.,1.)
		var p:=center+tangent*local.randf()+tangent.orthogonal()*side*absf(side)*18.
		var gap:=_gap(p)
		var seam:=_turf_seam(p)
		var tuft_band:=smoothstep(-.98,.86,seam+.53*sin(.39*p.x+1.18*p.y))
		if local.randf()>weight*(.15+.83*tuft_band) or gap<.11:continue
		var upright:=smoothstep(.28,.96,gap)
		var width:=local.randf_range(.45,1.03)*(.74+.26*tuft_band)
		var h:=width*lerpf(.21,.69,upright)
		var gold:=.39+.27*tuft_band+.17*sin(.47*p.x-.28*p.y)
		var shoulder:=swale*upright*(.3+.7*tuft_band)
		h*=1.+.83*shoulder
		width*=1.+.47*shoulder
		gold+=.16*shoulder
		var yaw:=-tangent.angle()+local.randf_range(-.48,.48)
		for k in 3:
			var q:=p+Vector2.from_angle(yaw+2.4*k)*(.094*k*upright)
			scatter(-2 if gap<1.7 else -1,stage.at(q,-.02),Vector3(width,h,width*.78),yaw,Color(.87,gold,1.24),.62-.41*upright)

func _verges()->void:
	var local:=RandomNumberGenerator.new()
	local.seed=66209
	for edge:Dictionary in stage.routes.edges:
		if edge.a in ["peak","gate"]:continue
		var path:PackedVector2Array=edge.points
		for i in range(1,path.size()):
			var tangent:=path[i-1].direction_to(path[i])
			var lateral:=tangent.orthogonal()
			for j in ceili(path[i-1].distance_to(path[i])):
				var center:=path[i-1]+tangent*j
				if edge.kind=="high" and center.x>1194. and center.x<1560.:
					_wind_grass(center,tangent,local)
				if center.distance_to(stage.routes.nodes.station)>95.:
					var pocket:=center+lateral*patches.randf_range(2.2,10.)*(1. if patches.randf()<.5 else -1.)
					if _gap(pocket)>1.6 and not stage.water(pocket) and sin(pocket.x*.62+pocket.y*.38)>.08:
						_pocket(pocket,.92)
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
						var apron:=0.
						if edge.kind=="high" and p.x>1194. and p.x<1560.:
							# Set lone stones into the sod. Show their edges together
							# where the same rock seam breaks through the turf.
							var band:=smoothstep(-.34,1.,-_turf_seam(p))
							size*=lerpf(.24,1.08,band)
							h*=lerpf(.14,.74,band)
							tone*=lerpf(.79,1.17,band)
							if size>.47 and near>1.1:
								# Downwind yellow blades and a pocket of moss under
								# the sheltered, slightly damp face of the boulder.
								var lee_side:=p+Vector2(.64,.19)*size
								_contact(lee_side,size)
								for n in 4:
									var tuft:=lee_side+Vector2.from_angle(n*2.4)*(.31*size)
									var scale:=size*(1.26+.53*sin(p.y+n))
									scatter(-1,stage.at(tuft,-.018),Vector3(1.09,.93,.87)*scale,-tangent.angle()+.41*n,Color(.97,.81,1.3),.19)
						if edge.kind=="exit":
							apron=1.-smoothstep(62.,113.,p.distance_to(stage.routes.nodes.station))
							var band:=sin(.57*p.x+.36*p.y)+.68*cos(.29*p.x-.87*p.y)
							var exposed:=smoothstep(.36,1.42,band)*smoothstep(.28,1.28,near)
							size*=lerpf(1.,.43+.55*exposed,apron)
							h*=lerpf(1.,.32+.58*exposed,apron)
							tone=lerpf(tone,.79+.24*exposed,apron)
						var variant_id:=rng.randi()%7
						var yaw:=rng.randf()*PI
						# Drop the isolated chips on the open turf. These two
						# patches now collect their loose debris in _pass_channels.
						if p.x>1256. and p.x<1329. and p.y<-1017. and p.y>-1068. and size<.62:continue
						if p.x>1301. and p.x<1391. and p.y>-845. and p.y<-775. and size<.56:continue
						scatter(variant_id,stage.at(p,h*(.085-.19*apron)),Vector3(size,h,size*.76),yaw,Color(tone,tone*.98,tone*.94),.18*sin(p.y))
			if i%8==0 or i==path.size()-1:flush()
	_station_grass(stage.routes.nodes.station)
	meadow.build(self,stage.routes.nodes.station)

func _station_grass(station:Vector2)->void:
	# Keep the original placement stream for the next landmark.
	var local:=RandomNumberGenerator.new()
	local.seed=48395
	for band in 4:
		for i in 1180:
			var x:=local.randf_range(-21.,1.)-band*21.
			var z:=local.randf_range(-15.,13.)+.17*x
			var p:=station+Vector2(x,z)
			var gap:=_gap(p)
			if gap<.26 or p.distance_to(station)<4.:continue
			var patch:=.5+.27*sin(.53*p.x+.31*p.y)+.23*cos(.49*p.y-.33*p.x)
			if local.randf()>smoothstep(-.12,.73,patch)*(1.-smoothstep(56.,85.,-x)):continue
			var scale:=local.randf_range(.47,.91)*lerpf(.25,1.,smoothstep(.25,1.36,gap))
			var tint:=Color(.81,.41+.34*patch,.65)
			for k in 3:
				var q:=p+Vector2.from_angle(k*2.4+x)*(.16*k)
				scatter(-1,stage.at(q,-.012),Vector3(scale,scale*(.53+.44*patch),scale),local.randf()*TAU,tint)
		flush()
