extends RefCounted
# Separate visual layer, no player, terrain, actuator, or collision code.
const P := "res://ch02/landmarks/"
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
	shade.shader=preload("res://ch02/landmarks/timber.gdshader")
	shade.set_shader_parameter("grain",preload("res://ch02/landmarks/grain.png"))
	shade.set_shader_parameter("granite",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	shade.set_shader_parameter("stone_norm",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
	spray.shader=preload("res://ch01/landmarks/bough.gdshader")
	spray.set_shader_parameter("sprays",preload("res://ch02/landmarks/sprays.png"))
	for id in ["cup","ruin","roadwall"]:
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
	if id=="bramble" and pos.z< -401. and pos.x<365.:
		# Tuck the broad leaves into the exposed cushion tops.
		t.basis=t.basis.scaled(Vector3(.64,.47,.65))
		tint*=Color(.66,.78,.61)
	var key:=id+"_"+str(floori(pos.x/48.))+"_"+str(floori(pos.z/48.))
	if not groups.has(key):groups[key]=[id,[],[]]
	groups[key][1].append(t)
	groups[key][2].append(tint)

func plant(pos:Vector3,kind:int,height:float,width:float,yaw:float,near:bool)->void:
	var value:=rng.randf_range(.69,1.22)
	var tint:=Color(value*rng.randf_range(.80,1.10),value*rng.randf_range(.90,1.08),value,1.)
	var id:=("tree"+str(kind)+str(rng.randi()%2)) if near else ("far"+str(kind)+"0")
	var sc:=Vector3(width/.69,height/float([11.,12.,16.][kind]),width/.69)
	group(id,Transform3D(Basis(Vector3.UP,yaw).scaled_local(sc),pos),tint)

func windward(g:Node3D)->void:
	# Only a few living crowns interrupt the low arc of the shrub shoulder.
	var local:=RandomNumberGenerator.new()
	local.seed=182595
	for centre:Vector2 in [Vector2(319,-426),Vector2(340,-427),Vector2(349,-430),Vector2(329,-434)]:
		for j in 5:
			var p:=centre+Vector2(local.randfn(0.,1.18),local.randfn(0.,1.22))
			var s:=local.randf_range(.43,.96)
			var pose:=Basis(Vector3.UP,local.randf_range(-.92,-.24)).scaled_local(Vector3(s,s*.86,s))
			group("witness" if j==0 else "bund"+str(j%3),Transform3D(pose,g.at(p,-.12)),Color(.77,1.,.69))
	# Keep the granite face open and build up the dark wind-pruned margins.
	for j in 142:
		var angle:=local.randf_range(-.66,PI+.66)
		var p:Vector2=g.WIND_ISLAND+Vector2.from_angle(angle)*local.randf_range(4.3,12.5)
		if g.field(p,true).y<2.38 or g.fjord(p):continue
		var s:=local.randf_range(.57,1.04)
		var pose:=Basis(Vector3.UP,local.randf_range(-.99,-.18)).scaled_local(Vector3(s,s*.82,s*.91))
		group("bund"+str(j%3),Transform3D(pose,g.at(p,-.1)),Color(.84,1.12,.71))

func flush()->void:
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
		node.visibility_range_end=247. if is_tree else (190. if batch[0].begins_with("bund") or batch[0].begins_with("slab") else 60.)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if (is_tree and not batch[0].begins_with("far")) or batch[0].begins_with("slab") or batch[0].begins_with("bund") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grove.add_child(node)
	print("WOODLANDS groups=",groups.size()," prefab_count=",prefabs.size())

