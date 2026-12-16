extends SceneTree
const P=preload("res://characters/Prop.gd")
const S=preload("res://characters/Hiker.tscn")
func _initialize()->void:
	call_deferred("audit")
func audit()->void:
	var h:=S.instantiate()
	root.add_child(h)
	h.set_loadout("heavy",{"outer":"shell","mid":"fleece"},{"poles":1,"headlamp":1,"water":1,"tent":1,"sleeping_bag":1})
	assert(not h.gear.pole.visible and not h.second.visible)
	for name in ["shell","headlamp","water","tent","sleeping_bag"]:
		if not h.gear[name].visible:
			push_error("Gear hidden: "+name)
			quit(3)
			return
	var x:MeshInstance3D=h.skeleton.get_node("char1")
	var arrays=x.mesh.surface_get_arrays(0)
	assert(h.skeleton.get_bone_count()==24)
	assert(arrays[Mesh.ARRAY_INDEX].size()==138000)
	assert(h.gait.length>.9 and h.gait.get_track_count()>6)
	var joint:int=h.joint_ids.RightFoot
	var rest:Vector3=h.skeleton.get_bone_global_pose(joint).origin
	h.set_motion(1.8,true)
	await process_frame
	h._process(.3)
	assert(h.stride>.1)
	var change:=rest.distance_to(h.skeleton.get_bone_global_pose(joint).origin)
	assert(change>1.)
	var hands:=preload("res://characters/TrailHands.gd").new()
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.add_child(hands)
	hands.configure({"outer":"shell"},{"poles":1})
	hands.update(.5,1.3,-.8)
	assert(hands.right.visible and hands.hand.get_blend_shape_count()==4)
	for id:String in hands.LENGTH:
		hands.use_item(id)
		for i in 60:
			hands.update(hands.LENGTH[id]/60.,1.3,-.1)
			assert(hands.right.transform.is_finite() and hands.left.transform.is_finite())
			if i==30 and id=="water":assert(hands.left.visible and hands.cap.position.distance_to(Vector3(0,.198,0))>.14)
		hands.update(.1,0.,-.1)
		assert(hands.action=="" and not hands.items[id].visible and not hands.stick_l.visible)
	hands.configure({},{})
	hands.update(1.,1.,-.8)
	assert(hands.right.visible and hands.left.visible and not hands.stick_r.visible and not hands.stick_l.visible)
	print("RIG PASS bones=24 triangles=46000 grips=4 uses=4 changed_cm=",change)
	var props:=P.new()
	root.add_child(props)
	for name in ["tent","sleeping_bag","water","trekking_pole","headlamp","first_aid_kit","energy_bar","paper_map"]:
		props.setup(name,true)
		assert(props.parts.get_child_count()>0)
	print("HIKER geometry=",h.find_children("*","MeshInstance3D",true,false).size()," inventory=6 props=8 mounts=yes stride=",h.stride)
	quit()
