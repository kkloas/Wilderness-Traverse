extends SceneTree
func _initialize()->void:
	call_deferred("sample")

func sample()->void:
	var h:Variant=preload("res://characters/Hiker.tscn").instantiate()
	h.first_person=true
	root.add_child(h)
	var skin:MeshInstance3D=h.skeleton.get_node("char1")
	var arrays:=skin.mesh.surface_get_arrays(0)
	print("SKIN ",skin.mesh.get_aabb()," ",skin.global_transform," ",skin.mesh.surface_get_format(0)," ",arrays[0].size()," ",arrays[3].size())
	for i in 9:
		h.phase=i/8.
		h.stride=0. if i==8 else 1.
		h._pose()
		var positions:=[]
		for bone in ["Hips","LeftUpLeg","LeftLeg","LeftFoot","LeftToeBase","RightFoot","RightHand"]:
			positions.append((h.skeleton.get_bone_global_pose(h.joint_ids[bone]).origin*.01).snapped(Vector3.ONE*.01))
		print(i," ",positions)
	quit()
