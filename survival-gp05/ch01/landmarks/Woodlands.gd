extends RefCounted
# Separate visual layer, no player, terrain, actuator, or collision code.
const P := "res://ch01/landmarks/"
var prefabs:Dictionary={}
var groups:Dictionary={}
var rng:=RandomNumberGenerator.new()
var shade:=ShaderMaterial.new()
var spray:=ShaderMaterial.new()
var grove:Node3D

func _init(g:Node3D)->void:
	grove=Node3D.new()
	grove.name="QinlingWoodlands"
	g.add_child(grove)
	rng.seed=97218
	shade.shader=preload("res://ch01/landmarks/timber.gdshader")
	shade.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
	spray.shader=preload("res://ch01/landmarks/bough.gdshader")
	spray.set_shader_parameter("sprays",preload("res://ch01/landmarks/sprays.png"))
	for id in ["rootplate","cup","ruin","roadwall"]:
		var item:=MeshInstance3D.new()
		item.mesh=asset(id)
		item.name=id
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		grove.add_child(item)

func asset(key:String)->ArrayMesh:
	if not prefabs.has(key):
		var m:=preload("res://ch01/landmarks/Foliage.gd").branch_mesh(load(P+key+".res") as ArrayMesh,key)
		m.surface_set_material(0,shade)
		if m.get_surface_count()>1:m.surface_set_material(1,spray)
		prefabs[key]=m
	return prefabs[key]

func group(id:String,t:Transform3D,tint:Color)->void:
	var pos:=t.origin
	if id.begins_with("far") or id.begins_with("tree"):
		var warm:=clampf(.5+.5*sin(pos.x*.077+sin(pos.z*.034)*2.),0.,1.)
		tint*=Color("cedfd8").lerp(Color("ffe2bd"),warm)
	if not id.begins_with("tree") and not id.begins_with("far"):
		var p:=Vector2(pos.x,pos.z)
		var a:=Vector2(79,2)
		var b:=Vector2(28,-48)
		var f:=Vector2(17,-39)
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<2.95 and p.distance_to(a)<16.:return
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,f,b))<1.35 and p.distance_to(f)<10.:return
		if id=="bramble" and p.distance_to(Vector2(264,-83))<6. and pos.x<267.2:return
	var key:=id+"_"+str(floori(pos.x/48.))+"_"+str(floori(pos.z/48.))
	if not groups.has(key):groups[key]=[id,[],[]]
	groups[key][1].append(t)
	groups[key][2].append(tint)

func plant(pos:Vector3,kind:int,height:float,width:float,yaw:float,near:bool,solid:=false)->void:
	# Change the crown after placement. Keep the same RNG stream and trunk proxies.
	var p:=Vector2(pos.x,pos.z)
	var patch:=sin(p.x*.097)+.63*cos(p.y*.169)+.46*sin(p.dot(Vector2(.36,.21)))
	if p.distance_to(Vector2(264,-83))>23.:
		if pos.y<47.+patch*6.:kind=0
		elif pos.y<89.+patch*11.:kind=1
		if kind!=2:
			height=minf(height,14.3)
			width*=1.08
	var value:=rng.randf_range(.69,1.22)
	var tint:=Color(value*rng.randf_range(.80,1.10),value*rng.randf_range(.90,1.08),value,1.)
	var id:=("tree"+str(kind)+str(rng.randi()%2)) if near else ("far"+str(kind)+"0")
	# The sunny clearing is fringed by young, uneven fir clumps. Leave
	# every solid trunk visible and consume the same random draws as before.
	var opening:=preload("res://ch01/env/Heath.gd").glade(p)
	if opening>.46:
		if not solid and patch<1.18:return
		var k:=lerpf(1.,.38 if solid else .23,opening)
		height*=k
		width*=maxf(.49 if solid else .22,k)
		kind=2
		id="tree20" if near else "far20"
		tint*=Color(.86,1.13,.74)
	elif p.distance_to(Vector2(49,-124))<51. and sin(p.x*.51+p.y*.12)+cos(p.x*.19-p.y*.57)>.12:
		# Irregular dark fir stands behind the brighter larch edge.
		kind=2
		id="tree21" if near else "far20"
		height*=1.18
		tint*=Color(.86,.97,.76)
	var sc:=Vector3(width/.69,height/float([11.,12.,16.][kind]),width/.69)
	group(id,Transform3D(Basis(Vector3.UP,yaw).scaled_local(sc),pos),tint)

func scatter(g)->void:
	# Local replanting avoids both trail surfaces, rootplate, and both sightlines.
	for i in 2800:
		var k:=rng.randi_range(0,g.PATH.size()-2)
		var a:Vector3=g.PATH[k]
		var b:Vector3=g.PATH[k+1]
		var axis:=Vector2(a.x-b.x,a.z-b.z).normalized()
		var p:=Vector2(a.x,a.z).lerp(Vector2(b.x,b.z),rng.randf())
		p+=axis.orthogonal()*rng.randf_range(3.1,21.0)*(-1. if i%2==0 else 1.)
		var q:Vector3=g.field(p)
		if q.y<3.35 or g.seg(p,g.CAMP,g.EXIT).x<4.4 or p.distance_to(g.CAMP)<6.6 or p.distance_to(g.LOG_P)<6.5 or p.distance_to(g.LOOK)<5.:continue
		if g.seg(p,g.LOOK,g.LOG_P).x<6.4 or g.seg(p,g.FORK_A,g.LOG_P).x<4.4:continue
		if g.terrain_noise.get_noise_2dv(p*.63)<-.42:continue
		var kind:=0 if q.x<21. else (1 if q.x<65. else 2)
		if q.x>32. and q.x<84. and rng.randf()<.46:kind=2
		if i%4!=0 and kind!=2:continue
		if i%2!=0 and kind==2:continue
		var h:=rng.randf_range(8.3,13.7) if kind!=2 else rng.randf_range(13.8,21.5)
		plant(g.at(p),kind,h,rng.randf_range(.42,.96),rng.randf()*TAU,q.y<13.)
	# Framing trunks and irregular dark fir grove, positioned against sampled shelf.
	for v in [Vector2(-4.2,-5.7),Vector2(-3.6,-7.6),Vector2(-1.3,-7.3),Vector2(.3,-8.7),Vector2(2.8,-7.),Vector2(4.2,-6.9),Vector2(-4.4,-1.1),Vector2(5.9,3.5),Vector2(-4.8,4.3),Vector2(7.,6.8)]:
		plant(g.at(g.CAMP+v),2,rng.randf_range(16.5,21.),rng.randf_range(.72,1.04),rng.randf()*TAU,true)
	plant(g.at(g.LOOK+Vector2(-4.5,.078)),1,16.,.87,1.2,true)
	plant(g.at(Vector2(24.5,-53.5)),1,14.,.74,1.7,true)
	for i in 24000:
		var k:=rng.randi_range(0,g.PATH.size()-2)
		var a:Vector3=g.PATH[k]
		var b:Vector3=g.PATH[k+1]
		var axis:=Vector2(a.x-b.x,a.z-b.z).normalized()
		var p:=Vector2(a.x,a.z).lerp(Vector2(b.x,b.z),rng.randf())
		p+=axis.orthogonal()*rng.randf_range(.1,11.)*(-1. if i%2==0 else 1.)
		if i%13==0:p=g.CAMP+Vector2(rng.randf_range(-6.,6.),rng.randf_range(-7.5,8.))
		if i%23==0:p=g.LOG_P+Vector2(rng.randf_range(-6.,6.),rng.randf_range(-7.,8.))
		var aux:Vector3=g.field(p)
		var d:=aux.y
		var dc:float=p.distance_to(g.CAMP)
		var at:Vector3=g.at(p)
		var dx:float=g.ground_y(p+Vector2(.17,0))-at.y
		var dz:float=g.ground_y(p+Vector2(0,.17))-at.y
		var up:=Vector3(-dx,.17,-dz).normalized()
		var rot:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng.randf()*TAU)
		var value:=rng.randf_range(.47,1.14)
		var tint:=Color(value,value,value*.96,1.)
		var s:=rng.randf_range(.26,1.12)
		var camp_lane:bool=(p.x>266.6 and p.x<271.6 and absf(p.y+83.)<5.45) or dc<3.2 or (p.x>=263. and p.x<270. and absf(p.y+83.)<1.5) or g.seg(p,g.CAMP_NE,g.EXIT).x<1.5
		if d<1.72 or camp_lane:
			if dc<5. and i%4==0 and up.y>.94:group("litter",Transform3D(rot.scaled_local(Vector3.ONE*s*.83),at),tint)
			if dc<5. and i%8==0:group("slab0",Transform3D(rot.scaled_local(Vector3.ONE*s*.16),at),tint)
			continue
		if d>2.65 and i%7==0:
			group("slab"+str(i%3),Transform3D(rot.scaled_local(Vector3.ONE*s*rng.randf_range(.6,2.4)),at-up*.087*s),tint)
		elif i%8==1 and d>2.75 and up.y>.55:
			group("bramble",Transform3D(rot.scaled_local(Vector3.ONE*s*1.55),at),tint)
		elif i%7==2 and up.y>.93:
			group("litter",Transform3D(rot.scaled_local(Vector3.ONE*s),at),tint)
		elif up.y>.5 and g.terrain_noise.get_noise_2dv(p*4.)>-.16:
			group("tuft",Transform3D(rot.scaled_local(Vector3.ONE*s*.96),at),tint)
	# Uneven patch edges: seedlings in groups on both sides of the opening.
	var young:=RandomNumberGenerator.new()
	young.seed=51699
	for centre:Vector2 in [Vector2(35,-122),Vector2(42,-130),Vector2(56,-141),Vector2(59,-136),Vector2(62,-125),Vector2(53,-113),Vector2(39,-107),Vector2(25,-104)]:
		for j in 13:
			var p:=centre+Vector2(young.randfn(0.,2.),young.randfn(0.,1.65))
			if g.field(p).y<3.84:continue
			var h:=young.randf_range(1.54,5.09)
			var s:=h/14.
			var pose:=Basis(Vector3.UP,young.randf()*TAU).scaled_local(Vector3(s*1.18,s,s*1.18))
			group("tree2"+str(j%2),Transform3D(pose,g.at(p,-.08)),Color(1.17,1.57,.84).darkened(young.randf()*.19))
	for key in groups:
		var batch:Array=groups[key]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=asset(batch[0])
		mm.instance_count=batch[1].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batch[1][i])
			mm.set_instance_color(i,batch[2][i])
		var node:=MultiMeshInstance3D.new()
		node.name=key
		node.multimesh=mm
		var is_tree:bool=batch[0].begins_with("tree") or batch[0].begins_with("far")
		node.visibility_range_end=225. if is_tree else 95.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if (is_tree and not batch[0].begins_with("far")) or batch[0].begins_with("slab") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grove.add_child(node)
	print("WOODLANDS groups=",groups.size()," prefab_count=",prefabs.size())
