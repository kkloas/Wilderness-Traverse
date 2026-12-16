extends Node3D
const G=preload("res://characters/Hiker.gd")
const H=preload("res://characters/Hiker.tscn")
var turntable:Node3D

func _ready()->void:
	var e:=WorldEnvironment.new()
	e.environment=Environment.new()
	e.environment.background_mode=Environment.BG_COLOR
	e.environment.background_color=Color("#171f21")
	e.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color=Color("#adbbc5")
	e.environment.ambient_light_energy= .64
	add_child(e)
	light(Vector3(-46,32,-23),Color("#ffe2ad"),2.15,true)
	light(Vector3(-19,-146,15),Color("#94bad4"),1.15,false)
	G.box(self,G.mat(Color("#222e30")),Vector3(0,-.062,0),Vector3(80,.10,80))
	turntable=G.pivot(self,"Stage",Vector3.ZERO)
	# Uniform projection and rotation, no labels or menu hints. The minimalist
	# build is custom: the production "light" and "balanced" start with the same cart.
	var args:=OS.get_cmdline_user_args()
	var front:=args.has("--hiker-front")
	var lineup:=args.has("--hiker-lineup")
	var roster:=preload("res://survival/Hikers.gd").NAMES.keys() if lineup else ["light","balanced","heavy"]
	for i in roster.size():
		var model:=H.instantiate()
		turntable.add_child(model)
		model.position=Vector3((i-1.5)*.84 if lineup else i-1.,0,0)
		model.rotation.y=PI+.57 if front else -.65
		var kit:=1 if lineup else i
		var cfg:Dictionary={"outer":"shell"} if kit==0 else {"outer":"shell","mid":"fleece"}
		var inventory:Dictionary=[
			{"shell":1,"water":1},
			{"shell":1,"fleece":1,"bar":2,"water":2,"poles":1,"paper_map":1,"headlamp":1,"blanket":1,"first_aid":1},
			{"shell":1,"fleece":1,"water":2,"biscuit":2,"headlamp":1,"paper_map":1,"tent":1,"sleeping_bag":1}][kit]
		model.set_loadout("balanced" if args.has("--hiker-fixed-body") else roster[i],cfg,inventory)
	var c:=Camera3D.new()
	add_child(c)
	c.position=Vector3(0,1.67,5.35)
	c.projection=Camera3D.PROJECTION_ORTHOGONAL
	c.size=2.06 if lineup else 1.99
	c.look_at(Vector3(0,.87,0))
	c.current=true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hiker-shot="):
			for i in 7:await RenderingServer.frame_post_draw
			var error:=get_viewport().get_texture().get_image().save_png(a.trim_prefix("--hiker-shot="))
			print("HIKER PREVIEW ",error)
			get_tree().quit(0 if error==OK else 2)
			break

func light(r:Vector3,c:Color,p:float,s:bool)->void:
	var l:=DirectionalLight3D.new()
	add_child(l)
	l.rotation_degrees=r
	l.light_color=c
	l.light_energy=p
	l.shadow_enabled=s

