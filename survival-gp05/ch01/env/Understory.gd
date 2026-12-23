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

# Fold the broadleaf atlas over bent shoots. Keep the stem against the
# bank and vary the roll, reach and lightness of each spray.
func ground_herb(mat:Material)->ArrayMesh:
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(mat)
	for i in 17:
		var axis:=Vector3.FORWARD.rotated(Vector3.UP,i*2.4+rng.randf_range(-.54,.54))
		var side:=axis.cross(Vector3.UP).rotated(axis,rng.randf_range(-.69,.85))
		var rise:=rng.randf_range(.13,.49)
		var width:=rng.randf_range(.075,.182)
		var foot:=axis*rng.randf_range(.03,.13)-Vector3.UP*.05
		var reach:=axis*(.5-.57*rise)+Vector3.UP*rise
		var colour:=Color(.071,.153,.034).lerp(Color(.31,.41,.108),rng.randf())
		var tile:=Vector2(.506,.994) if i%3 else Vector2(.006,.494)
		for j in 8:
			var t:=float(j>>1)/3.
			var x:=float(j%2)
			var normal:=(axis*.57+Vector3.UP*(.53+t)+side*(x-.5)).normalized()
			var p:=foot+reach*t+Vector3.UP*(.4*t*(1.-t))+side*width*(x*2.-1.)
			tool.set_uv(tile+Vector2(x,-t)*.488)
			tool.set_uv2(Vector2(0.,.38+.69*t))
			tool.set_normal(normal)
			tool.set_color(colour*(.6+.4*t))
			tool.add_vertex(p)
		for j in [0,1,2,2,1,3,2,3,4,4,3,5,4,5,6,6,5,7]:tool.add_index(i*8+j)
	return tool.commit()

# Fine sedges occupy gaps below the taller blades. Vary bent tips within
# a tuft and merge the bases with a broken, low moss layer.
func sedge()->ArrayMesh:
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 42:
		var d:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)
		var side:=d.cross(Vector3.UP)*rng.randf_range(.002,.006)
		var a:=d*rng.randf_range(.01,.18)-Vector3.UP*.042
		var h:=rng.randf_range(.09,.31)
		var b:=a+d*h*.23+Vector3.UP*h*.76
		var tip:=a+d*rng.randf_range(.073,.26)+Vector3.UP*h
		var c:=Color(.073,.104,.018).lerp(Color(.44,.397,.11),rng.randf())
		vertex(a-side,c*.16,0.);vertex(a+side,c*.17,0.);vertex(b+side,c*.77,.28)
		vertex(a-side,c*.16,0.);vertex(b-side,c,.28);vertex(b+side,c*.77,.28)
		vertex(b+side,c*.77,.28);vertex(b-side,c,.28);vertex(tip,c*1.31,.66)
	return tool.commit()

func moss()->ArrayMesh:
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var axis:=Vector3.FORWARD.rotated(Vector3.UP,2.4*i)
		var foot:=axis*rng.randf_range(0.,.28)
		var radius:=rng.randf_range(.068,.21)
		var tint:=Color(.034,.062,.013).lerp(Color(.16,.183,.035),rng.randf())
		var peak:=foot+Vector3.UP*radius*.46
		for j in 7:
			var a:=axis.rotated(Vector3.UP,TAU*j/7.)
			var b:=axis.rotated(Vector3.UP,TAU*(j+1)/7.)
			for p in [peak,foot+a*radius-Vector3.UP*.064,foot+b*radius-Vector3.UP*.064]:
				tool.set_color(tint*(1. if p==peak else .24))
				tool.set_uv(Vector2(.0,-1.))
				tool.set_normal((Vector3.UP+a*.31).normalized())
				tool.add_vertex(p)
	return tool.commit()

# Damp fern and herb patches follow small hollows. Leave islands of bare
# humus, open gaps at the signs and low shoots on the falling side of the path.
func _woodland_floor(stage,area,meshes:Array)->int:
	rng.seed=629003
	var herb:=meshes.size()
	meshes.append(ground_herb(meshes[5].surface_get_material(0)))
	meshes.append(sedge())
	meshes.append(moss())
	var count:=0
	for j in range(1,area.lines.size()):
		var a:Vector2=area.lines[j-1]
		var b:Vector2=area.lines[j]
		if a.distance_to(stage.CAMP)<23.:continue
		var axis:=a.direction_to(b)
		var side:=axis.orthogonal()
		var entry:=a.y> -45. and a.x<25.
		for i in roundi(a.distance_to(b)*(6.2 if entry else 1.05)):
			var bank:=side*(1. if rng.randf()>.5 else -1.)
			var centre:=a.lerp(b,rng.randf())+bank*(1.13+pow(rng.randf(),1.46)*5.9)
			if centre.distance_to(stage.LOG_P)<3. or centre.distance_to(stage.LOOK)<6.:continue
			if centre.distance_to(stage.CAMP)<23.:continue
			var sign:=centre.x> -2.5 and centre.x<6.3 and absf(centre.y-54.)<4.
			var fold:=0.
			for step in [bank,axis]:
				fold+=stage.ground_y(centre+step*2.)+stage.ground_y(centre-step*2.)
			fold-=4.*stage.ground_y(centre)
			var wet:=smoothstep(-.68,.83,fold+.92*stage.terrain_noise.get_noise_2dv(centre*3.))
			if rng.randf()>.52+.48*wet:continue
			var tone:=Color(.96,.82,.62).lerp(Color(.61,1.04,.81),wet)
			for k in rng.randi_range(5,13):
				var p:=centre+axis*rng.randfn(0.,.84)+bank*rng.randfn(0.,.46)
				var gap:float=stage.main_field(p).y
				if gap<.9 or path.clear_lane(p,1.):continue
				var pos:Vector3=stage.at(p)
				var up:=Vector3(pos.y-stage.ground_y(p+Vector2(.25,0.)),.25,pos.y-stage.ground_y(p+Vector2(0.,.25))).normalized()
				if up.y<.61:continue
				var size:=rng.randf_range(.62,1.54)*smoothstep(.54,1.64,gap)
				var lean:=Basis(Quaternion(Vector3.UP,up.lerp(Vector3.UP,.53).normalized()))
				var pose:=lean*Basis(Vector3.UP,rng.randf()*TAU)
				var shape:=Vector3(size,size*rng.randf_range(.81,1.43),size)
				var species:=2 if wet>.33 and k%5==1 else (7 if wet<.18 else herb)
				if sign:species=7
				var tint:=tone.darkened(rng.randf_range(.02,.34))
				if entry and species==herb:
					# Break up the bank at the exposed beds. Keep old, broad
					# shoots in damp seams and short fronds over the lip.
					var patch:float=stage.terrain_noise.get_noise_2dv(p*3.2)
					var growth:=smoothstep(-.42,.48,.76*patch+.24*sin(p.x*.52+p.y*.87)+.47*wet-.19)
					var exposure:=minf(absf(p.y-89.),minf(absf(p.y-75.),absf(p.y-66.)))
					if bank.x>0.:growth*=.2+.8*smoothstep(.74,3.18,exposure)
					var reach:=lerpf(.6,1.33,growth)*lerpf(.76,1.,smoothstep(1.,2.1,gap))
					shape*=Vector3(reach,reach*(.64+.43*growth),reach*.87)
					tint*=Color(.89,1.,1.06).darkened(.31*wet*(1.-growth*.7))
					if growth<.22:species=7 if k%3==1 else 2
				add(species,pos,pose.scaled_local(shape),tint)
				count+=1
		# The wet turf follows the tread but breaks up along the slope.
		# The first bend is dense. Dry patches further up show through.
		for i in roundi(a.distance_to(b)*(54. if entry else 6.4)):
			var flank:=side*(1. if rng.randf()>.5 else -1.)
			var p:=a.lerp(b,rng.randf())+flank*(.52+pow(rng.randf(),1.23)*3.54)
			var gap:float=stage.main_field(p).y
			if gap<.45 or p.distance_to(stage.LOOK)<4.:continue
			var cluster:float=stage.terrain_noise.get_noise_2dv(p*6.5)
			if rng.randf()>.81+cluster:continue
			var at:Vector3=stage.at(p)
			var up:=Vector3(at.y-stage.ground_y(p+Vector2(.24,0.)),.24,at.y-stage.ground_y(p+Vector2(0.,.24))).normalized()
			if up.y<.44:continue
			var root:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng.randf()*TAU)
			var scale:=rng.randf_range(.46,1.39)*smoothstep(.42,1.21,gap)
			var colour:=Color(.81,.63,.49).lerp(Color(.51,1.16,.72),smoothstep(-.47,.68,cluster))
			if cluster>.05:
				add(8,at,root.scaled_local(Vector3.ONE*scale),colour)
				count+=1
			add(7,at,root.scaled_local(Vector3(scale,scale*(.96+.72*cluster),scale)),colour)
			count+=1
	return count

var path:RefCounted

func add(k:int,p:Vector3,b:Basis,tint:Color,shared:=false)->void:
	if not shared and Vector2(p.x,p.z).distance_squared_to(preload("res://Crossing.gd").STATION[1])<22.*22.:return
	if path.clear_lane(Vector2(p.x,p.z),.42 if k in [1,4] else .93):return
	var width:=12. if k in [5,6] else 30.
	var cell:=Vector3i(floori(p.x/width),floori(p.z/width),k)
	if not buckets.has(cell):buckets[cell]=[[],[]]
	buckets[cell][0].append(Transform3D(b,p))
	buckets[cell][1].append(tint)

func scatter(stage,area)->void:
	path=stage.shortcut
	rng.seed=68731
	var meshes:Array[ArrayMesh]=[prototype(0),prototype(1),prototype(2)]
	var traces:Array=[area.lines,[stage.FORK_A,stage.FORK_M,stage.FORK_C]]
	var count:=0
	for line in traces:
		for j in range(1,line.size()):
			var a:Vector2=line[j-1]
			var b:Vector2=line[j]
			var tangent:Vector2=(b-a).normalized()
			var right:=Vector2(tangent.y,-tangent.x)
			var samples:=roundi(a.distance_to(b)*36.)
			for n in samples:
				var t:=rng.randf()
				var lateral:=pow(rng.randf(),1.85)*10.
				var p:Vector2=a.lerp(b,t)+right*(lateral if rng.randf()>.5 else -lateral)
				var texel:Vector2=(p-area.ORIGIN)*area.MASK_SCALE
				var idx:int=floori(texel.y)*area.MASK_W+floori(texel.x)
				var dist:float=area.mask[idx]/255.*area.MASK_SPAN
				if dist<.32 and rng.randf()<.91:continue
				var g:float=stage.ground_y(p)
				var high:=smoothstep(52.,105.,g)
				var patch:float=stage.terrain_noise.get_noise_2d(p.x*4.,p.y*4.)
				var k:=0
				if dist<.89 or rng.randf()<.29:k=1
				elif patch<-.24 and rng.randf()<.76:continue
				elif dist>1.35 and rng.randf()<.28+high*.11:k=2
				if p.distance_to(stage.CAMP)<3.56 and k!=1:continue
				if p.distance_to(stage.LOG_P)<2.6:continue
				var px:float=stage.ground_y(p+Vector2(.08,0))-g
				var pz:float=stage.ground_y(p+Vector2(0,.08))-g
				var up:=Vector3(-px,.08,-pz).normalized()
				if up.y<.52:continue
				if k!=1:up=up.lerp(Vector3.UP,.68).normalized()
				var xx:=up.cross(Vector3.FORWARD).normalized()
				var bb:=Basis(xx,up,xx.cross(up))*Basis(Vector3.UP,rng.randf()*TAU)
				var s:=rng.randf_range(.57,1.32)
				# Keep the seeded scatter, let pressed, short shoots break the dirt edge.
				if k==1 and dist>.42 and dist<.92 and patch>-.15 and g>9. and p.distance_to(stage.CAMP)>4. and p.distance_to(stage.LOOK)>=7.:k=0
				if k!=1:s*=lerpf(.25,1.,smoothstep(.3,1.42,dist))
				var tint:=Color.WHITE.lerp(Color(.56,.69,.66),high).darkened(rng.randf_range(.02,.36))
				if k!=1 and dist<.42:continue
				# Keep the first eye-level view of the double fork unobstructed.
				if k!=1 and p.distance_to(stage.LOOK)<7. and stage.seg(p,stage.LOOK,stage.LOG_P).x<2.55:continue
				add(k,Vector3(p.x,g,p.y),bb.scaled(Vector3.ONE*s),tint)
				count+=1
	count+=preload("res://ch01/env/Heath.gd").new().scatter(stage,area,self,meshes,false)
	count+=_woodland_floor(stage,area,meshes)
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
		if key.z not in [5,6]:node.material_override=area.cover_mat
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if key.z==3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=120. if key.z==3 else (29. if key.z in [5,6] else 63.)
		area.add_child(node)
	print("UNDERSTORY patches=",count," groups=",buckets.size())
	buckets.clear()
