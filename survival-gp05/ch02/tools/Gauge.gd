extends SceneTree

func _init()->void:
	call_deferred("inspect")

func inspect()->void:
	var scene=load("res://ch02/Treeline.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	await physics_frame
	var exclude:Array[RID]=[scene.player.get_rid()]
	for body in scene.get_children():
		if body is StaticBody3D and body.get_child_count()==1 and body.get_child(0) is CollisionShape3D and body.get_child(0).shape is HeightMapShape3D:
			exclude.append(body.get_rid())
	var space:PhysicsDirectSpaceState3D=scene.get_world_3d().direct_space_state
	var shape:=CylinderShape3D.new()
	shape.height=1.72
	shape.radius=.80
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.exclude=exclude
	var fail:=0
	for spec:Array in [["D1+main",scene.PATH],["D2",scene.FORK],["lee",[scene.at(Vector2(422,-354)),scene.at(Vector2(421.1,-352.6))]]]:
		var line:Array=spec[1]
		var checks:=0
		var blocked:=0
		for i in range(1,line.size()):
			var a:Vector2=scene.p2(line[i-1])
			var b:Vector2=scene.p2(line[i])
			var samples:=ceili(a.distance_to(b)/.20)
			for j in range(samples+1):
				var p:=a.lerp(b,float(j)/samples)
				query.transform=Transform3D(Basis.IDENTITY,scene.at(p,.94))
				var hits:=space.intersect_shape(query,1)
				checks+=1
				if not hits.is_empty():
					blocked+=1
					if blocked<4:print("BLOCKED ",spec[0]," ",p," hit=",hits[0].collider.name," shape=",hits[0].shape)
		print("WIDTH ",spec[0]," centreline samples=",checks," blocked_by_static=",blocked," radius_m=",shape.radius," floor_excluded=",exclude.size()==2)
		fail+=blocked
	scene.queue_free()
	await process_frame
	await process_frame
	call_deferred("quit",0 if fail==0 else 1)
