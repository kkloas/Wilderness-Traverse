extends SceneTree
func _initialize():
	for path in ["Trek","Grip"]:
		var model=load("res://characters/rig/"+path+".glb").instantiate()
		root.add_child(model)
		model.print_tree()
		for n in model.find_children("*","MeshInstance3D",true,false):
			print(n.name," ",n.transform," mesh ",n.mesh.get_aabb()," ",n.mesh.get_surface_count()," ",n.get_surface_override_material(0)," ",n.mesh.surface_get_material(0)," ",n.get_blend_shape_count())
			for i in n.get_blend_shape_count():print(n.mesh.get_blend_shape_name(i))
		for n in model.find_children("*","Skeleton3D",true,false):
			print(n.transform,n.get_parent().transform)
			for i in n.get_bone_count():
				if n.get_bone_name(i) in ["Head","Hips","RightArm"]:print(n.get_bone_name(i)," ",n.get_bone_global_rest(i)," ",n.get_bone_pose(i))
		for n in model.find_children("*","AnimationPlayer",true,false):print(n.get_animation_list())
	quit()
