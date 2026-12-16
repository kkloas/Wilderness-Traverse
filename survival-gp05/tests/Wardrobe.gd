extends SceneTree

# Run with -- --hiker-preview. Add --outfits=<folder> for rendered comparisons.
const Hiker=preload("res://characters/Hiker.tscn")
const Outfit=preload("res://characters/Outfit.gd")
const SETS:=[{},{"mid":"fleece"},{"insulation":"down"},{"outer":"shell"},
	{"outer":"disposable_poncho"},{"outer":"hiking_poncho"}]
const LAYERS:=[{"outer":"shell"},{"outer":"shell","mid":"fleece"},
	{"outer":"shell","mid":"fleece","insulation":"down"}]
var shots:=""
var failures:=0

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--outfits="):shots=arg.trim_prefix("--outfits=")
	if DisplayServer.get_name()=="headless":shots=""
	call_deferred("run")

func check(ok:bool,what:String)->void:
	if not ok:
		failures+=1
		push_error(what)

func capture(tag:String)->void:
	for i in 4:await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,tag)

func check_layers(model:Variant)->void:
	var near_body:Variant=Hiker.instantiate()
	near_body.first_person=true
	root.add_child(near_body)
	var hands:=preload("res://characters/TrailHands.gd").new()
	root.get_camera_3d().add_child(hands)
	for id:String in ["balanced","nimble","heavy","light"]:
		for outer in ["","shell","hiking_poncho","disposable_poncho"]:
			for layers in 4:
				var worn:={}
				if outer!="":worn.outer=outer
				if layers&1:worn.mid="fleece"
				if layers&2:worn.insulation="down"
				var inventory:={"headlamp":1,"tent":1,"sleeping_bag":1}
				model.set_loadout(id,worn,inventory)
				near_body.set_loadout(id,worn,inventory)
				hands.configure(worn,inventory)
				var rain:bool=outer.ends_with("poncho")
				check(model.gear.raincoat.visible==rain and model.gear.rain_hood.visible==rain,"rainwear")
				check(near_body.gear.belt.visible!=rain,"waist")
				check(model.gear.high_neck.visible==(outer=="" and layers==1),"fleece collar")
				if rain:
					var bounds:AABB=model.gear.raincoat.mesh.get_aabb()
					check((bounds.size.x>.72)==(outer=="hiking_poncho"),"rainwear width")
					check((bounds.position.y<.58)==(outer=="hiking_poncho"),"rainwear hem")
				if id=="nimble":
					check((model.skin.get_surface_override_material(1)!=null)==rain,"hood covers braids")
				for prop in ["loft","cut","dye"]:
					var expected:Variant=model.textile.get_shader_parameter(prop)
					check(near_body.jacket.get_shader_parameter(prop)==expected,"waist "+prop)
					check(hands.cloth.get_shader_parameter(prop)==expected,"sleeves "+prop)
	near_body.queue_free()
	hands.queue_free()

func run()->void:
	var preview:=preload("res://characters/HikerPreview.tscn").instantiate()
	root.add_child(preview)
	var stage:Node3D=preview.turntable
	while stage.get_child_count()<SETS.size():stage.add_child(Hiker.instantiate())
	var cam:=root.get_camera_3d()
	check_layers(stage.get_child(0))
	cam.size=maxf(2.12,5.46/root.get_visible_rect().size.aspect())
	cam.position=Vector3(0,1.19,6.)
	cam.look_at(Vector3(0,.903,0))
	for id:String in ["balanced","nimble","heavy","light"]:
		for i in SETS.size():
			var h:Variant=stage.get_child(i)
			h.position.x=(i-2.5)*.884
			h.rotation.y=PI+.39
			h.set_loadout(id,SETS[i],{"water":1,"headlamp":1})
			check(h.textile.get_shader_parameter("cut")==i,id+" cut "+str(i))
		if not shots.is_empty():await capture("outfit-"+id)
	for i in SETS.size():
		var h:Variant=stage.get_child(i)
		h.rotation.y=-.55
		h.set_loadout("balanced",SETS[i],{"water":1,"headlamp":1,"tent":1,"sleeping_bag":1})
		h.set_motion(1.6,true)
	for k in 32:await process_frame
	if not shots.is_empty():await capture("outfit-back")
	var last:=-1.
	for i in SETS.size():
		var h:Variant=stage.get_child(i)
		h.set_motion(0.,true)
		h.rotation.y=PI+(.75 if i<3 else 1.48)
		h.set_loadout("balanced",LAYERS[i%3],{"water":1,"headlamp":1})
		var loft:float=h.textile.get_shader_parameter("loft")
		if i%3!=0:check(loft>last,"additional insulation")
		last=loft
	for k in 20:await process_frame
	if not shots.is_empty():await capture("outfit-layers")
	print("WARDROBE failures=",failures)
	quit(1 if failures else 0)
