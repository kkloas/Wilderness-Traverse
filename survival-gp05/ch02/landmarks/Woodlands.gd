extends RefCounted
# Separate visual layer, no player, terrain, actuator, or collision code.
const P := "res://ch02/landmarks/"
var prefabs:Dictionary={}
var groups:Dictionary={}
var rng:=RandomNumberGenerator.new()
var shade:=ShaderMaterial.new()
var spray:=ShaderMaterial.new()
var grove:Node3D
var shortcut:RefCounted
var enclosure:Vector2
var white_cairn:Vector2

func _init(g:Node3D)->void:
	shortcut=g.shortcut
	enclosure=g.ENCLOSURE
	white_cairn=g.WHITE_CAIRN
	grove=Node3D.new()
	grove.name="QinlingWoodlands"
	g.add_child(grove)
	rng.seed=97218
	shade.shader=preload("res://ch02/landmarks/timber.gdshader")
	g.highland.woodland_materials.append(shade)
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
	if shortcut.trim(id,Vector2(pos.x,pos.z)):return
	if id.begins_with("slab") or id=="bramble":
		var p:=Vector2(pos.x,pos.z)
		if p.distance_to(enclosure)<2.82 or p.distance_to(white_cairn)<.78:return
	if id.begins_with("far") or id.begins_with("tree"):
		var warm:=clampf(.5+.5*sin(pos.x*.077+sin(pos.z*.034)*2.),0.,1.)
		tint*=Color("cedfd8").lerp(Color("ffe2bd"),warm)
	if id=="bramble" and pos.z< -172.:
		# Wind shears the exposed shoots. Broad spreading branches are
		# interleaved with low mats instead of repeating upright plumes.
		var tip:=smoothstep(121.,172.,pos.y)
		var drift:=.5+.5*sin(pos.z*.71+sin(pos.x*.51)*1.87)
		var crown:=Vector3(.91+.27*drift,.69-.34*tip+.14*drift,.75+.14*drift)
		t.basis=t.basis.scaled_local(crown)
		t.basis.y+=Vector3(.15,0.,.09)*tip
		tint*=Color(.54,.71,.49).lerp(Color(.83,.74,.52),drift)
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

func bent_tree()->ArrayMesh:
	# The lone landmark has an exposed crown. Its buried bole and the smaller
	# copies used on distant outcrops retain the authored geometry.
	var tree:=asset("witness")
	var out:=ArrayMesh.new()
	for surface in tree.get_surface_count():
		var data:=tree.surface_get_arrays(surface)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var p:=vertices[i]
			var shear:=smoothstep(1.11,3.62,p.y)
			p.x+=shear*(.82+maxf(0.,p.x-.45)*.38)
			p.y+=shear*(.18+.13*sin(p.x*2.41))
			vertices[i]=p
		data[Mesh.ARRAY_VERTEX]=vertices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		out.surface_set_material(surface,tree.surface_get_material(surface))
	return out

func windward(g:Node3D)->void:
	# Only a few living crowns interrupt the low arc of the shrub shoulder.
	var local:=RandomNumberGenerator.new()
	local.seed=92078
	for centre:Vector2 in [Vector2(352,-245),Vector2(346,-254),Vector2(353,-260),Vector2(360,-257),Vector2(357,-267),Vector2(410,-347),Vector2(427,-348)]:
		for j in 9:
			var p:=centre+Vector2(local.randfn(0.,1.38),local.randfn(0.,.89))
			if g.fjord(p) or g.field(p,true).y<2.26:continue
			var s:=local.randf_range(.36,.94)
			var pose:=Basis(Vector3.UP,-.61+local.randf()*.78).scaled_local(Vector3(1.38*s,.62*s,s))
			group("bund"+str(j%3),Transform3D(pose,g.at(p,-.075)),Color(.84,1.08,.64))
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

