extends RefCounted
# Cosmetic groundcover clustered by small cells. Nothing collidable, no stage RNG.
var rng:=RandomNumberGenerator.new()
var tool:=SurfaceTool.new()
var buckets:Dictionary={}

func vertex(p:Vector3,c:Color,wind:float)->void:
	tool.set_color(c)
	tool.set_uv(Vector2(wind,0.))
	tool.set_normal(Vector3.UP)
	tool.add_vertex(p)

func leaf(x:Vector3,y:Vector3,w:Vector3,c:Color,wind:float)->void:
	var a:=x.lerp(y,.45)+Vector3.UP*minf(.015,w.length()*.28)
	var lo:=c.darkened(.46)
	var hi:=c.lerp(Color(.63,.53,.25),.065)
	vertex(x,lo,wind*.1);vertex(a+w,c,wind*.6);vertex(y,hi,wind)
	vertex(x,lo,wind*.1);vertex(y,hi,wind);vertex(a-w,c.darkened(.21),wind*.6)

func prototype(k:int)->ArrayMesh:
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if k==0:
		# Thin grass crescents; broken warmth instead of a yellow blanket.
		for i in 11:
			var d:=Vector3.FORWARD.rotated(Vector3.UP,2.4*i+rng.randf_range(-.35,.35))
			var side:=d.cross(Vector3.UP)*rng.randf_range(.004,.011)
			var a:=d*rng.randf_range(.01,.15)-Vector3.UP*.045
			var h:=rng.randf_range(.18,.44)
			var b:=a+d*h*.21+Vector3.UP*h*.69
			var tip:=a+d*h*rng.randf_range(.37,.87)+Vector3.UP*h
			var c:=Color(.13,.155,.043).lerp(Color(.52,.38,.127),rng.randf())
			var low:=c.darkened(.84)
			vertex(a-side,low,0.);vertex(b+side,c,.31);vertex(a+side,low,0.)
			vertex(a-side,low,0.);vertex(b-side,c,.31);vertex(b+side,c,.31)
			vertex(b+side,c,.31);vertex(b-side,c.darkened(.1),.31);vertex(tip,c.lightened(.07),1.)
	elif k==1:
		# Damp russet leaves. Aligned to the local triangle, not billboards.
		for i in 8:
			var a:=Vector3(rng.randf_range(-.18,.18),rng.randf_range(.007,.015),rng.randf_range(-.18,.18))
			var d:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)
			var c:=Color(.116,.048,.016).lerp(Color(.42,.212,.039),rng.randf())
			leaf(a,a+d*rng.randf_range(.061,.17),d.cross(Vector3.UP)*rng.randf_range(.018,.037),c,0.)
	else:
		for i in 6:
			var d:=Vector3.FORWARD.rotated(Vector3.UP,2.4*i+rng.randf_range(-.32,.32))
			var side:=d.cross(Vector3.UP)
			var rad:=rng.randf_range(.26,.46)
			var ht:=rng.randf_range(.11,.295)
			var c:=Color(.076,.114,.026).lerp(Color(.24,.29,.057),rng.randf())
			var prev:=-Vector3.UP*.03
			for j in range(1,8):
				var t:=j/7.
				var top:=d*rad*t+Vector3.UP*(ht*sin(t*2.3)-.015)
				var w:=.012*(1.-.69*t)
				vertex(prev-side*w,c,t*.53);vertex(top+side*w,c,t*.56);vertex(prev+side*w,c,t*.53)
				vertex(prev-side*w,c,t*.53);vertex(top-side*w,c,t*.56);vertex(top+side*w,c,t*.56)
				prev=top
				if j>1:
					var cut:=(.148-.083*t)*sin(t*2.8)
					for s in [-1.,1.]:
						leaf(top,top+(d*.51+side*float(s)+Vector3.UP*.26)*cut,d*.015,c,t*.65)
	return tool.commit()

var path:RefCounted
var hillside:Node

func add(k:int,p:Vector3,b:Basis,tint:Color,shared:=false)->void:
	if not shared and Vector2(p.x,p.z).distance_squared_to(preload("res://Crossing.gd").STATION[1])<22.*22.:return
	# The interior is trampled, but small tufts survive between the fallen stones.
	var point:=Vector2(p.x,p.z)
	if point.distance_squared_to(hillside.EXIT)<22.*22. or point.distance_squared_to(preload("res://Crossing.gd").STATION[2])<24.*24.:return
	if point.distance_squared_to(hillside.WHITE_CAIRN)<.39:return
	var d:=point.distance_to(hillside.ENCLOSURE)
	if d<1.18:return
	if d<3.1:b=b.scaled_local(Vector3(1.,lerpf(.16,1.,smoothstep(1.87,3.1,d)),1.))
	if path.clear_lane(Vector2(p.x,p.z),.42 if k in [1,4] else .93):return
	if k==3 or k==5:
		# Keep the woody mound and its leafy tips in the same footprint.
		var site:Color=hillside.woodland_at(Vector2(p.x,p.z))
		var patch:float=hillside.terrain_noise.get_noise_2d(p.x*1.7,p.z*1.1)
		var cushion:=smoothstep(-.31,.26,patch+.31*(site.b-.5)-.53*site.g)
		if cushion<.11:return
		b=b.scaled_local(Vector3(.64+.46*cushion,.35+.56*cushion,.48+.38*cushion))
		tint*=Color(.77,.84,.67).lerp(Color(.52,.72,.56),site.r)
	var width:=12. if k==5 else 30.
	var cell:=Vector3i(floori(p.x/width),floori(p.z/width),k)
	if not buckets.has(cell):buckets[cell]=[[],[]]
	buckets[cell][0].append(Transform3D(b,p))
	buckets[cell][1].append(tint)

func scatter(stage,area)->void:
	path=stage.shortcut
	hillside=stage
	rng.seed=68731
	var meshes:Array[ArrayMesh]=[prototype(0),prototype(1),prototype(2)]
	var side:=[]
	for x in stage.FORK:side.append(stage.p2(x))
	var traces:Array=[area.lines,side]
	var count:=0
	# Wind combing tawny, dry grass beyond edges of the sunny paths.
	for j in 72000:
		var p:=Vector2(rng.randf_range(348.,529.),rng.randf_range(-548.,-282.))
		var q:float=stage.ground_y(p)
		var uv:Vector2=(p-area.ORIGIN)*area.MASK_SCALE
		var idx:int=floori(uv.y)*area.MASK_W+floori(uv.x)
		var d:float=area.mask[idx]/255.*area.MASK_SPAN
		var patch:float=stage.terrain_noise.get_noise_2dv(p*3.)
		if q<126. or d<.83 or patch<-.39 or p.distance_to(stage.TREE)<1.39:continue
		var a:=Vector3(p.x,q-.025,p.y)
		var sc:=rng.randf_range(.72,1.37)*clampf(.91+patch*.5,.55,1.3)
		var habitat:Color=stage.woodland_at(p)
		sc*=1.-.52*habitat.g-.32*habitat.r
		var rot:=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*sc)
		var stem:=Color(1.18,.91,.58).lerp(Color(.58,.75,.42),habitat.r)
		add(0,a,rot,stem.darkened(.21-.21*patch))
		count+=1
	for j in 3200:
		var p:Vector2=[stage.EXIT,stage.TREE,stage.LOOK][j%3]
		p+=Vector2(rng.randfn(0.,4.85),rng.randfn(0.,4.85))
		var q:float=stage.ground_y(p)
		var uv:Vector2=(p-area.ORIGIN)*area.MASK_SCALE
		var idx:int=floori(uv.y)*area.MASK_W+floori(uv.x)
		var d:float=area.mask[idx]/255.*area.MASK_SPAN
		if d<.94 or p.distance_to(stage.TREE)<.94:continue
		var a:=Vector3(p.x,q-.016,p.y)
		var sc:=rng.randf_range(.42,1.54)
		add(0,a,Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*sc),Color(1.09,.87,.69).darkened(rng.randf()*.39))
		count+=1
	for line in traces:
		for j in range(1,line.size()):
			var a:Vector2=line[j-1]
			var b:Vector2=line[j]
			var tangent:Vector2=(b-a).normalized()
			var right:=Vector2(tangent.y,-tangent.x)
			var samples:=roundi(a.distance_to(b)*76.)
			for n in samples:
				var t:=rng.randf()
				var lateral:=pow(rng.randf(),1.85)*10.
				var p:Vector2=a.lerp(b,t)+right*(lateral if rng.randf()>.5 else -lateral)
				var texel:Vector2=(p-area.ORIGIN)*area.MASK_SCALE
				var idx:int=floori(texel.y)*area.MASK_W+floori(texel.x)
				var dist:float=area.mask[idx]/255.*area.MASK_SPAN
				if dist<.32 and rng.randf()<.91:continue
				var g:float=stage.ground_y(p)
				var habitat:Color=stage.woodland_at(p)
				var high:=smoothstep(134.,186.,g)*(1.-.83*habitat.r)
				var patch:float=stage.terrain_noise.get_noise_2d(p.x*4.,p.y*4.)
				var k:=0
				if dist<.89 or rng.randf()<.29-.255*high:k=1
				elif patch<-.24 and rng.randf()<.76:continue
				elif dist>1.35 and rng.randf()<.27-high*.22:k=2
				if p.distance_to(stage.CAMP)<3.56 and k!=1:continue
				if p.distance_to(stage.TREE)<1.64:k=1
				var px:float=stage.ground_y(p+Vector2(.08,0))-g
				var pz:float=stage.ground_y(p+Vector2(0,.08))-g
				var up:=Vector3(-px,.08,-pz).normalized()
				if up.y<.52:continue
				if k!=1:up=up.lerp(Vector3.UP,.68).normalized()
				var xx:=up.cross(Vector3.FORWARD).normalized()
				var bb:=Basis(xx,up,xx.cross(up))*Basis(Vector3.UP,rng.randf()*TAU)
				var s:=rng.randf_range(.57,1.32)
				# Keep the seeded scatter, let pressed, short shoots break the dirt edge.
				if k==1 and dist>.28 and dist<.92 and patch>-.15 and g>9. and p.distance_to(stage.CAMP)>4.:k=0
				if k!=1:s*=lerpf(.25,1.+.29*high,smoothstep(.3,1.42,dist))
				var tint:=Color(.67,.76,.68).lerp(Color(1.13,.91,.74),high).darkened(rng.randf_range(.02,.36))
				# Grass bends away from the exposed edge of a step.
				add(k,Vector3(p.x,g,p.y),bb.scaled(Vector3.ONE*s),tint)
				count+=1
	count+=preload("res://ch01/env/Heath.gd").new().scatter(stage,area,self,meshes,true)
	# Short, wind-combed turf between the forest and the first low cushions.
	rng.seed=658244
	for i in 1600:
		var p:=Vector2(349.,-249.)+Vector2(rng.randfn(0.,5.),rng.randfn(0.,8.))
		var q:float=stage.terrain_noise.get_noise_2dv(p*3.3)
		if q<-.22 or stage.field(p,true).y<.73 or stage.fjord(p):continue
		var s:=rng.randf_range(.56,1.24)
		var pose:=Basis(Vector3.UP,rng.randf()*.75).scaled_local(Vector3(1.5*s,s*.86,s))
		add(4,stage.at(p,-.013),pose,Color(1.31,1.18,.71).darkened(.14-.22*q))
		count+=1
	preload("res://Crossing.gd").shared_floor(stage,self)
	var display_colors:=bool(stage.get_meta("handheld",false) if not stage.is_inside_tree() else Scenario.has_node("Handheld")) and RenderingServer.get_current_rendering_method()=="gl_compatibility"
	# Leaflets share this material with the low herbs. Match the MultiMesh channel.
	meshes[5].surface_get_material(0).set_shader_parameter("instance_color_tint",display_colors)
	for key in buckets:
		var list:Array=buckets[key]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=display_colors
		mm.use_custom_data=not display_colors
		mm.mesh=meshes[key.z]
		mm.instance_count=list[0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,list[0][i])
			if display_colors:
				var tint:Color=list[1][i]
				tint.a=1. if key.z==1 else 0.
				mm.set_instance_color(i,tint)
			else:mm.set_instance_custom_data(i,list[1][i])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		if key.z!=5:node.material_override=area.cover_mat
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if key.z==3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=120. if key.z==3 else (29. if key.z==5 else 63.)
		area.add_child(node)
	print("UNDERSTORY patches=",count," groups=",buckets.size())
	buckets.clear()
	hillside=null

