extends "res://ch04/TraverseRocks.gd"

const BRANCHES=preload("res://ch01/landmarks/Foliage.gd")
const WOOD:="res://ch01/landmarks/"
var groups:Dictionary={}
var crowns:Dictionary={}
var trunk:=ShaderMaterial.new()
var leaves:=ShaderMaterial.new()
var riffles:=PackedVector3Array()

# The preview uses the actual descending trail's first two edges but
# publishes only the meshes. The courtyard is still in chapter 5 here.
func preview_bend(src)->void:
	stage=src.stage
	weather=src.weather
	stones=src.stones;blades=src.blades;verge=src.verge;alpine=src.alpine
	brushes=src.brushes;shade_map=src.shade_map;scale_px=src.scale_px
	patches.seed=370921
	_index_paths(stage.preview_edges)
	_ribs(stage.preview_edges)
	flush()
	_verge_cover(stage.preview_edges)
	support.free()

func staged_geometry()->void:
	_index_paths()
	support.name="NorthSlopeLandmarks"
	stage.add_child(support)
	rng.seed=46219
	blades=tuft()
	for i in 7:stones.append(jointed(i))
	var n:Dictionary=stage.routes.nodes
	_summit(n.peak)
	rng.seed=6815
	_inscription(n.sky+Vector2(1.3,2.35),"天方台","北坡",-1.18,1.5)
	_cairn(n.sky+Vector2(-3.,-2.),.95)
	# Put the timber in the wedge, not on either wheel line.
	var left:PackedVector2Array=stage.routes.path_between(["fork","slabs"])
	var right:PackedVector2Array=stage.routes.path_between(["fork","woods"])
	var bisector:Vector2=(left[0].direction_to(left[1])+right[0].direction_to(right[1])).normalized()
	var peg:Vector2=n.fork+bisector*3.65
	WAYPOST.fork(stage,peg,atan2(-bisector.x,-bisector.y))
	_footing(peg)
	for row in [["join",Vector2(-3.35,-.12),.08],["birch",Vector2(2.55,1.5),-.84]]:
		var p:Vector2=n[row[0]]+row[1]
		WAYPOST.post(stage,p,stage.routes.NAMES[row[0]],row[2])
		_footing(p)
	_landing(n.valley)
	_ribs()
	flush()
	_bedded_rock(n.slabs)
	_woodland()
	if DisplayServer.get_name()=="headless" and "--full" not in OS.get_cmdline_user_args():return
	_plates(n.slabs)
	_collectors(n)
	_fern_banks(n)
	_verge_cover()
	preload("res://ch06/Foothills.gd").new().build(stage,riffles)
	print("NORTH SLOPE tufts=",tufts," stones=",fragments," solids=",support.get_child_count())

func _plates(center:Vector2)->void:
	# Exposed, tilted beds with grass between them. Keep the centreline clear.
	rng.seed=61223
	for i in 4600:
		var z:=rng.randf_range(-55.,55.)
		var p:=center+Vector2(-.22*z+rng.randfn(0.,10.),z)
		var band:=sin(p.x*.55+p.y*.17+.7*cos(p.y*.73))
		if band<-.33 or stage.granite(p)<.53:continue
		var w:=rng.randf_range(.19,1.35)*(.81+.29*band)
		if _gap(p)<.56+w:continue
		var c:=rng.randf_range(1.09,1.83)
		scatter(i%7,stage.at(p,.043*w),Vector3(1.34,.43,.91)*w,1.14+.32*sin(i),Color(c,c*.97,c*.93),.21*band)
	flush()

func _fern_banks(n:Dictionary)->void:
	# Clumps follow wet banks and broken wood. Keep the sight line above
	# the low young plants and leave space for pedals and handlebars.
	rng.seed=25083
	for site:Vector2 in [n.woods,stage.FIR_WINDOW,n.fork+Vector2(15.,-4.),stage.CULVERT+Vector2(18.,11.)]:
		for i in 145:
			var p:=site+Vector2(rng.randfn(0.,9.),rng.randfn(0.,6.))
			var d:=_gap(p)
			if d<1.4 or d>8. or p.x<n.fork.x+5.:continue
			if absf(p.y-stage.CULVERT.y)<33.:
				if absf(p.y-stage.CULVERT.y-stage.creek_offset(p.x-stage.CULVERT.x))<1.95:continue
			var spread:=rng.randf_range(.38,1.26)
			var tint:=rng.randf_range(.11,.34)
			for j in 10:
				var q:=p+Vector2.from_angle(j*2.38)*(.094*j*spread)
				var s:=spread*rng.randf_range(.46,1.13)
				if j==0 and d>1.95:
					scatter(i%7,stage.at(q,.04),Vector3(1.24,.51,.74)*s,i,Color(.62,.78,.49),.21)
				else:
					var shrub:=j%3==0
					scatter(-3 if shrub else -1,stage.at(q,-.028),Vector3(.94,.82,.92)*s,i+j,Color(.69,tint,.23,.24 if shrub else 1.))
		flush()

func _landing(p:Vector2)->void:
	# A break in the roadside fence marks the forest boundary. Leave a view
	# down the continuation of the track, with daylight between the crowns.
	var along:=Vector2.UP
	var side:=Vector2.RIGHT
	var pose:=Basis(Vector3.UP,-side.angle())
	var wood:=WAYPOST.wood(false,.81)
	_inscription(p+side*3.46-along*4.32,"棠峪林口","秦岭北麓",-.29,1.46)
	for sign_dir:float in [-1.,1.]:
		var last:=Vector3.ZERO
		for j in 6:
			var q:=p+side*(sign_dir*(4.86+1.92*j))-along*(3.23+.1*sin(j))
			var at:Vector3=stage.at(q)
			_remnant(at+Vector3.UP*.44,Vector3(.14,1.35,.14),pose,wood)
			if j>0:
				var rail:=at-last
				var axes:=Basis.looking_at(rail.normalized(),Vector3.UP)
				for y:float in [.47,.91]:
					var mid:=last+rail*.5+Vector3.UP*y
					_remnant(mid,Vector3(.11,.105,rail.length()+.1),axes,wood)
				_stone_volume(last+rail*.5+Vector3.UP*.47,axes,Vector3(.14,.99,rail.length()))
			last=at

func _ribs(preview:Array=[])->void:
	# Broken shelves frame the bare crest and the shorter, exposed traverse.
	# Centres are tied to route samples. Each rib falls away from the trail.
	rng.seed=11761
	for edge:Dictionary in (stage.routes.edges if preview.is_empty() else preview):
		if edge.a not in ["gate","sky","fork","slabs","woods","join"]:continue
		var path:PackedVector2Array=edge.points
		for i in range(1,path.size(),3):
			var tangent:=path[i-1].direction_to(path[i])
			var side:=tangent.orthogonal()*(1. if rng.randf()>.53 else -1.)
			var root:=path[i-1].lerp(path[i],.67)
			var high:bool=stage.ground_y(root)>221. or edge.kind=="high"
			if not high and i%2==0:continue
			for j in 10:
				var p:=root+side*(4.7+j*1.59)+tangent*(.75*j+rng.randf_range(-1.2,1.2))
				var size:=rng.randf_range(1.1,3.1)*(1. if high else .71)
				if _gap(p)<size*1.24 or p.distance_to(stage.routes.nodes.peak)<15.:continue
				if preview.is_empty() and (stage.opening(p)>.12 or p.distance_to(stage.routes.nodes.fork)<8.):continue
				outcrop(p,Vector3(1.41*size,size*(.40+.043*j),size),-side.angle()+.15,1.14+.36*rng.randf(),.22*cos(.31*j),j<3 and preview.is_empty())
			if high:
				for j in 165:
					var v:=rng.randf()
					var p:=root+side*(2.+19.*v)+tangent*rng.randfn(v*7.,1.9+v*2.7)
					var size:=rng.randf_range(.12,1.03)
					if _gap(p)<size+1. or (preview.is_empty() and p.distance_to(stage.routes.nodes.fork)<5.):continue
					var c:=rng.randf_range(1.12,1.84)
					scatter(j%7,stage.at(p,.03),Vector3(1.37,.64,.91)*size,-side.angle()+.38*sin(j),Color(c,c*.97,c*.91),.27)

func _woodland()->void:
	rng.seed=60272
	# Jitter single trees inside a stand. Trunk positions, size and the
	# physics proxies use the same random sequence in rendered/headless runs.
	for z in range(0,stage.nz-4,4):
		for x in range(0,stage.nx-4,4):
			var p:Vector2=stage.offset+Vector2(x+rng.randf()*4.,z+rng.randf()*4.)
			var cover:float=stage.canopy(p)
			if cover<.035 or rng.randf()>cover*.95:continue
			if p.distance_to(stage.routes.nodes.fork)<6.2:continue
			var gap:=_gap(p)
			if gap<2.48 or p.distance_to(stage.routes.nodes.valley)<8.:continue
			var lip:Vector2=p-stage.routes.nodes.join
			var glade:=lip.length()<49.
			if stage.footpath(p)>7.96 and rng.randf()>(.86 if glade else .32):continue
			var at:Vector3=stage.at(p)
			var patch:=sin(.081*p.x)+.6*cos(.053*p.y)
			var zone:=at.y+patch*9.+rng.randf_range(-13.,13.)
			var kind:=2 if glade or zone>146. else (1 if zone>85. else 0)
			var h:=rng.randf_range(8.5,16.)*(.48+.59*cover)
			h*=1.-.74*smoothstep(199.,241.,at.y)
			if gap<3.35:h*=.69
			if glade:h*=.69+.26*smoothstep(16.,36.,lip.length())
			if p.distance_to(stage.routes.nodes.woods)<41.:h*=1.32
			if p.distance_to(stage.FIR_WINDOW)<34.:h*=1.23
			var approach:Vector2=p-stage.routes.nodes.fork
			if approach.x>6. and approach.length()<32.:h*=1.26
			var radius:=h/float([11.,12.,16.][kind])
			var w:=radius*rng.randf_range(.76,1.14)*(1.35 if glade else 1.)
			var yaw:=rng.randf()*TAU
			var v:=rng.randf_range(.77,1.11)
			# Leave the sunward side of the marker open. Avoid a wall of
			# low branches across the two exits when looking over the bars.
			if approach.length()<17. and (approach.x<0. or gap<4.2):continue
			if p.distance_squared_to(stage.routes.nodes.slabs)<27600.:
				var nodes:Dictionary=stage.routes.nodes
				if _in_window(p,nodes.woods,nodes.slabs) or _in_window(p,nodes.slabs,nodes.join):continue
				if _in_window(p,stage.FIR_WINDOW,nodes.slabs):continue
			var exit:Vector2=p-stage.routes.nodes.valley
			if exit.y>0. and exit.y<77. and absf(exit.x+.9-.166*exit.y)<5.4:continue
			# Keep the tops below the actual sight line to the bend. Short
			# trees along the gully soften the opening without a bare strip.
			var depth:float=lip.y/(stage.ROAD_BEND.y-stage.routes.nodes.join.y)
			if depth>0. and depth<1.04:
				var lateral:float=lip.x-depth*(stage.ROAD_BEND.x-stage.routes.nodes.join.x-9.)
				var blend:=1.-smoothstep(3.+depth*24.,6.+depth*32.,absf(lateral))
				if blend>0.:
					var view_y:=lerpf(stage.ground_y(stage.routes.nodes.join)+1.55,stage.ground_y(stage.ROAD_BEND),depth)
					var scale_h:=lerpf(1.,clampf((view_y-at.y-.57)/h,0.,1.),blend)
					if scale_h<.16:continue
					radius*=scale_h
					w*=sqrt(scale_h)
			var front:bool=stage.footpath(p)<5.85
			if gap<5.95:
				var hit:=CollisionShape3D.new()
				var cylinder:=CylinderShape3D.new()
				cylinder.radius=clampf(.168*w,.08,.24)
				cylinder.height=minf(h*.77,4.4)
				hit.shape=cylinder
				hit.position=at+Vector3.UP*(cylinder.height*.5-.15)
				support.add_child(hit)
			if shade_map==null:continue
			var id:=("tree" if front else "far")+str(kind)+("1" if front and yaw>PI else "0")
			var key:=id+"_"+str(floori(p.x/92.))+"_"+str(floori(p.y/92.))
			if not groups.has(key):groups[key]=[id,[],[]]
			var tint:=Color(.69,.88,.78) if kind==2 else (Color(1.17,1.01,.71) if kind==1 else Color(.89,.99,.83))
			var tr:=Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(w,radius,w)),at-Vector3.UP*.24)
			groups[key][1].append(tr)
			groups[key][2].append(Color(tint.r*v,tint.g*v,tint.b*v))
			_contact(p,3.1*w)
	if shade_map==null:return
	_orchards()
	trunk.shader=preload("res://ch01/landmarks/timber.gdshader")
	trunk.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
	leaves.shader=preload("res://ch01/landmarks/bough.gdshader")
	leaves.set_shader_parameter("sprays",preload("res://ch01/landmarks/sprays.png"))
	weather.fir_material(leaves,float(Scenario.trail.season-1))
	for group:Array in groups.values():
		var id:String=group[0]
		var near:=id.begins_with("tree")
		if not crowns.has(id):
			var source:=load(WOOD+id+".res") as ArrayMesh
			var mesh:=BRANCHES.branch_mesh(source,id) if near else source.duplicate() as ArrayMesh
			mesh.surface_set_material(0,trunk)
			mesh.surface_set_material(1,leaves)
			crowns[id]=mesh
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=crowns[id]
		batch.instance_count=group[1].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,group[1][i])
			batch.set_instance_color(i,group[2][i])
		var stand:=MultiMeshInstance3D.new()
		stand.multimesh=batch
		stand.visibility_range_end=155. if near else 421.
		stand.visibility_range_end_margin=23.
		stand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(stand)

func _in_window(p:Vector2,eye:Vector2,target:Vector2)->bool:
	var v:=target-eye
	var t:=(p-eye).dot(v)/v.length_squared()
	if t<0. or t>1.:return false
	var side:=(p-eye).dot(v.normalized().orthogonal())
	var width:=3.4+6.2*t+1.6*sin(t*13.)
	if absf(side)>width:return false
	var top:=lerpf(stage.ground_y(eye)+1.6,stage.ground_y(target)+2.,t)
	return stage.ground_y(p)+14.>top

func _orchards()->void:
	# Loose groups of fruit trees between yards, rather than a continuous
	# fringe across the road. Keep the central gap aligned with the lane.
	rng.seed=22107
	var base:Vector2=stage.routes.nodes.valley
	var group:=["far00",[],[]]
	for loc in [Vector2(-26,-15),Vector2(-18,-26),Vector2(-6,-31),Vector2(7,-21),Vector2(15,-34),Vector2(26,-23),Vector2(3,-62),Vector2(37,-39),Vector2(-35,-40)]:
		for i in 7:
			var p:Vector2=base+loc+Vector2(rng.randfn(0.,3.2),rng.randfn(0.,2.45))
			if absf(p.x-base.x)<2.8 or stage.roadside(p)<6.:continue
			var size:=rng.randf_range(.27,.74)
			var frame:=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(1.27,1.,1.31)*size)
			group[1].append(Transform3D(frame,stage.at(p,-.18)))
			group[2].append(Color(.78,.81,.63)*rng.randf_range(.72,1.03))
			_contact(p,4.)
	groups["roadside"]=group

func _in_brook(p:Vector2,margin:float)->bool:
	var u:float=p.x-stage.CULVERT.x
	return u>=-22. and u<=43. and absf(p.y-stage.CULVERT.y-stage.creek_offset(u))<margin

func _verge_cover(preview:Array=[])->void:
	rng.seed=28554
	for edge:Dictionary in (stage.routes.edges if preview.is_empty() else preview):
		if edge.a=="peak":continue
		var path:PackedVector2Array=edge.points
		var metres:=0.
		for i in range(1,path.size()):
			var tangent:=path[i-1].direction_to(path[i])
			var length:=path[i-1].distance_to(path[i])
			for j in ceili(length):
				var center:=path[i-1]+tangent*j
				if center.distance_to(stage.routes.nodes.peak)<10.:continue
				var high:=smoothstep(172.,253.,stage.ground_y(center))
				var broad:=1.-smoothstep(28.,65.,stage.ground_y(center))
				if preview.is_empty() and stage.roadside(center)<4.3:continue
				var bedrock:=preview.is_empty() and center.distance_squared_to(stage.routes.nodes.slabs)<42.*42.
				if j%3==0 and not bedrock:
					var pocket:=center+tangent.orthogonal()*rng.randf_range(-10.,10.)
					if preview.is_empty() and broad>0. and _in_brook(pocket,2.7):
						var v:float=pocket.y-stage.CULVERT.y-stage.creek_offset(pocket.x-stage.CULVERT.x)
						pocket.y+=(-2.7 if v<0. else 2.7)-v
					_pocket(pocket,high)
				for k in 47:
					var d:=rng.randf_range(-1.,1.)
					var p:=center+tangent*rng.randf()+tangent.orthogonal()*d*absf(d)*13.
					if preview.is_empty() and stage.roadside(p)<3.02:continue
					var side:=_gap(p)
					if bedrock and side<3.8 and absf(sin(.58*p.x+.8*p.y))>.09:continue
					if preview.is_empty():
						var sight:Vector2=p-stage.routes.nodes.join
						if sight.length_squared()<210. and sight.y<0. and absf(sight.x+sight.y*.35)<2.:continue
					var edge_width:=.37+.76*broad-.19*high
					if side<edge_width or rng.randf()<.2+.18*cos(.9*p.x+.52*p.y):continue
					var rise:=smoothstep(edge_width,edge_width+1.21,side)
					var yaw:=rng.randf()*TAU
					var size:=rng.randf_range(.47,1.33)*(.38+.62*rise)
					if rng.randf()<.09+high*.39:
						var s:=size*rng.randf_range(.085,.54)
						var c:=1.03+.54*high
						scatter(k%7,stage.at(p,s*.04),Vector3(1.3,.56,.84)*s,yaw,Color(c,c*.96,c*.90),.26*sin(yaw))
					else:
						if preview.is_empty() and broad>0. and _in_brook(p,1.39):continue
						var gold:=.21+.4*high+.16*cos(.26*p.x+.47*p.y)
						scatter(-2 if side<2.6 else -1,stage.at(p,-.025),Vector3(1.32,.92-.23*high,1.)*size,yaw,Color(.84,gold,.24+high))
			metres+=length
			if metres>65.:
				flush()
				metres=0.
		flush()

func _footing(p:Vector2)->void:
	for i in 14:
		var a:=i*2.4
		var q:=p+Vector2.from_angle(a)*(.16+.014*i)
		var k:=rng.randf_range(.22,.45)
		scatter(i%7,stage.at(q,k*.22),Vector3(1.04,.69,.76)*k,-a,Color(1.47,1.38,1.29),.29*sin(a))

func _bedded_rock(slabs:Vector2)->void:
	rng.seed=4126
	# Longer, split sheets angle out of the hillside. The open passage
	# between their narrow ends is visible from the forest switchback.
	for i in 18:
		var center:=slabs+Vector2.from_angle(-.48)*(i-8.)*3.1
		for j in 13:
			var p:=center+Vector2(.39,.92)*(j-6.)*1.66+Vector2(rng.randf(),rng.randf())
			if _gap(p)<3.2:continue
			var c:=rng.randf_range(1.42,2.01)
			var s:=rng.randf_range(.74,1.3)
			scatter((i+j)%7,stage.at(p,.14),Vector3(3.22,.79,2.13)*s,.5+.12*sin(i),Color(c,c*.99,c*.98),.21+.07*cos(j),true)
	# The same courses break the skyline of the left arm before the split.
	var start:Vector2=stage.routes.nodes.fork
	var axis:=Vector2(-22.,-26.).normalized()
	for i in 13:
		var core:=start+axis*(6.3+1.61*i)
		for j in 6:
			var p:=core+axis.orthogonal()*(2.26+1.1*j)+axis*rng.randf_range(-.65,.65)
			var s:=rng.randf_range(.69,1.14)
			if _gap(p)<1.45*s+1.:continue
			scatter((i+j)%7,stage.at(p,.015),Vector3(2.6,.56+.08*j,1.98)*s,.39+.11*cos(i),Color(1.76,1.73,1.64),.2,true)
	flush(true)

func _collectors(n:Dictionary)->void:
	# A broken seam of stone and bilberry crosses the view under the firs.
	# Interrupt the sight line at ground level so it cannot read as a road.
	rng.seed=9608
	for i in 640:
		var t:=rng.randf()
		var p:Vector2=n.woods.lerp(n.slabs,.053+.51*t)
		p.y+=rng.randfn(2.7*sin(t*13.),2.4+.8*t)
		if _gap(p)<2.:continue
		if i%3==0:
			var k:=rng.randf_range(.21,1.28)
			scatter(i%7,stage.at(p,.054*k),Vector3(1.23,.62,1.)*k,-.47+.22*sin(i),Color(.91,.96,.88),.21)
		else:
			var k:=rng.randf_range(.51,1.62)
			scatter(-3,stage.at(p,-.03),Vector3(.91,.88,1.27)*k,i*.64,Color(.81,.31,.27,.32))
	flush()
	# Stone retaining courses follow the slope beside the trail.
	rng.seed=17765
	for place:String in ["sky","woods"]:
		var high:=place=="sky"
		var route:PackedVector2Array=stage.routes.path_between([place,"fork" if high else "join"])
		var axis:=route[0].direction_to(route[1])
		for i in (28 if high else 18):
			var center:Vector2=n[place]+axis*(4.+i*.47)+axis.orthogonal()*(2.3+.11*sin(i*.43))
			if _gap(center)<1.42:continue
			var base:Vector3=stage.at(center)
			for k in (3 if high else 4):
				if i>22 and k>1:continue
				var width:=rng.randf_range(.58,.83)
				var at:=base+Vector3(axis.x*.17*(k%2),.04+.154*k,axis.y*.17*(k%2))
				var c:=rng.randf_range(1.05,1.64) if high else rng.randf_range(.72,1.14)
				scatter((i+k)%7,at,Vector3(width,.246,.53),-axis.angle()+.13*sin(i),Color(c,c*.99,c*.88),rng.randf_range(-.12,.13))
	flush()
	for i in 5200:
		var p:Vector2=n.join+Vector2(rng.randf_range(-20.,20.),rng.randf_range(-17.,12.))
		var gap:=_gap(p)
		if gap<.77 or stage.opening(p)<.11:continue
		var edge:=smoothstep(.8,5.3,gap)
		var k:=rng.randf_range(.53,1.45)*(.46+.79*edge)
		var sight:Vector2=Geometry2D.get_closest_point_to_segment(p,n.join,stage.ROAD_BEND)
		k*=.11+.89*smoothstep(2.,4.5,sight.distance_to(p))
		var dry:=.46+.29*edge+.15*sin(.7*p.x+.32*p.y)
		scatter(-1,stage.at(p,-.027),Vector3(1.,1.18,1.)*k,rng.randf()*TAU,Color(.95,dry,.75))
	flush()
	for side:float in [-1.,1.]:
		for i in 2:
			var at:Vector2=stage.CULVERT+Vector2(side*1.82,0.)
			for j in 9:
				var p:=at+Vector2(0.,(j-4)*.463)
				var c:=rng.randf_range(.95,1.4)
				scatter((i+j)%7,stage.at(p,i*.142+.035),Vector3(.61,.243,.43),PI*.5,Color(c,c*.98,c*.94),.11*sin(j))
		for j in (420 if side>0. else 200):
			var u:=side*rng.randf_range(2.12,41. if side>0. else 19.)
			var p:Vector2=stage.CULVERT+Vector2(u,stage.creek_offset(u)+rng.randfn(0.,1.23))
			if _gap(p)<1.83:continue
			var w:=rng.randf_range(.19,.79)
			var v:float=p.y-stage.CULVERT.y-stage.creek_offset(u)
			# Leave a thread of open water. Partly bury stream stones and
			# pass their actual positions to the surface for white water.
			var bar:=smoothstep(.12,1.08,absf(v-.46*sin(.83*u)))
			w*=.56+.48*bar
			var pale:=.83+.49*bar+.18*cos(j*.47)
			scatter(j%7,stage.at(p,w*.094),Vector3(1.16,.69,.91)*w,j*.53,Color(pale,pale*.98,pale*.87),.23*cos(j))
			if absf(v)<1.55 and w>.31:riffles.append(Vector3(u,v,w))
	_brook_banks()
	flush()
	# The plots end in untidy grass banks and low stacked stone. Keep the
	# crossroad, the saddle above the ford and the final tyre strip clear.
	for i in 4100:
		var x:=rng.randf_range(-29.,29.)
		if absf(x)<2.6:continue
		var far_edge:float=-6.1-.14*x+sin(.38*x)
		var z:=rng.randfn(far_edge,1.34) if i%3 else rng.randf_range(-26.,-4.)
		var p:Vector2=n.valley+Vector2(x,minf(-3.34,z))
		var s:=rng.randf_range(.52,1.33)
		if i%9==0:
			scatter(-3,stage.at(p,-.025),Vector3(1.4,1.6,1.18)*s,x,Color(.81,.35,.26,.37))
		else:
			scatter(-1,stage.at(p,-.03),Vector3(1.28,1.,1.1)*s,x*3.,Color(.97,.37+.25*sin(x),.32))
	for i in 93:
		var x:float=i*.54-25.
		if absf(x)<3.6:continue
		var p:Vector2=n.valley+Vector2(x,-9.3-.15*x)
		for row in (2 if i%8==0 else 3):
			var c:=rng.randf_range(.81,1.27)
			scatter((i+row)%7,stage.at(p,row*.142+.04),Vector3(.85,.27,.47),.125,Color(c,c*.95,c*.89),.08*sin(i))
	flush()

func _brook_banks()->void:
	# Broken patches of gravel grade into sedge and low shingle bars.
	# Use the same mesh batches but never advance the orchard RNG.
	var gravel:=RandomNumberGenerator.new()
	gravel.seed=285921
	# The brook emerges from a split ledge before it reaches the pitched
	# channel, then sinks behind a smaller pile beyond the culvert.
	for mouth:float in [-21.4,42.07]:
		for i in 38:
			var u:=mouth+gravel.randfn(.0,1.04)
			var v:=gravel.randfn(.11,1.56)
			var p:Vector2=stage.CULVERT+Vector2(u,stage.creek_offset(u)+v)
			if _gap(p)<2.12:continue
			var size:=gravel.randf_range(.53,1.72)
			var rock:=Color(.88,1.,.76) if i%3==0 else Color(1.16,1.11,.97)
			scatter(i%7,stage.at(p,.078*size),Vector3(1.51,.91,.9)*size,1.37+.32*cos(i),rock,.29*sin(i))
			if absf(v)<1.5:riffles.append(Vector3(u,v,size*.74))
	for i in 376:
		var center:=gravel.randf_range(-21.,42.)
		var bank:=-1. if i%2 else 1.
		var offset:=gravel.randf_range(.69,2.37)
		for j in 8:
			var u:=center+gravel.randfn(.0,.61)
			var v:=bank*(offset+gravel.randfn(.0,.24))
			var p:Vector2=stage.CULVERT+Vector2(u,stage.creek_offset(u)+v)
			if absf(u)<3.2 or _gap(p)<1.53:continue
			if absf(v)>1.62 and j%3!=0:
				var size:=gravel.randf_range(.41,1.19)
				scatter(-1,stage.at(p,-.02),Vector3(.87,.77,.91)*size,3.74*j,Color(.68,.17+.13*cos(i),.17))
			else:
				var size:=gravel.randf_range(.047,.25)
				var c:=gravel.randf_range(.83,1.96)
				scatter(j%7,stage.at(p,.018*size),Vector3(1.39,.56,.81)*size,2.49*j,Color(c,c*.94,c*.81),.24*sin(i+j))
