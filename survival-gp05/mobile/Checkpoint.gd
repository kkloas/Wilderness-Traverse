extends RefCounted

# One rolling checkpoint per mode. Never serialize nodes, resources or code.
const CORE:="expedition touring inventory equipped pole_count season sprint_seconds low_stamina_time depleted_time climb_spent tilt falls saves fall_time frost elevation_ref recent_gain fatal_reason state budget seed_value loot_seed persona camps plan log_events accumulator initial_load lowest_temp departed battery_backup_used cheap_backup_used carrying_bike outcome"
const PLAYER:="seed_value character five full_route using_light navigation paper_mode opt_bob opt_audio_pulse opt_hide_progress progress trail_cues sim_acc pending_m rest_until tent_until"
const BIKE:="mode chapter parked saved_poles heading yaw_offset winded"
const WEATHER:="season next_roll kind age duration"
const TRAIL:="season cues effects fall_count timer wx"
const RADIO:="calibrated_until line followed check_in last_weather cached_at"
const SKY:="mode phase wet drift"
const RESCUE:="reported found_hub detour_delay relay_left responded radio called cooldown incident"
const VERSION:=1
var slots:Dictionary={}
var sim:Variant
var restoring:=false
var directory:="user://"

func _init(game:Variant)->void:
	sim=game
	if "--touch-test" in OS.get_cmdline_user_args():directory="user://qa-"
	for mode in ["hike","bike"]:
		for ext in [".sav",".bak"]:
			var data:=read_file(directory+mode+ext)
			if not data.is_empty():
				slots[mode]=data
				break

func read_file(path:String)->Dictionary:
	if not FileAccess.file_exists(path):return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>2097152 or file.get_length()<36:return {}
	var checksum:=file.get_buffer(32)
	var bytes:=file.get_buffer(file.get_length()-32)
	if digest(bytes)!=checksum:return {}
	var data:Variant=bytes_to_var(bytes)
	if not data is Dictionary or data.get("version")!=VERSION:return {}
	if data.get("chapter",0) not in [1,2,3,4,5,6] or not data.get("position") is Vector3 or not data.position.is_finite():return {}
	for key in ["player","core","bike","sky","scene","trail","radio","weather","rescue"]:
		if not data.get(key) is Dictionary:return {}
	if not data.core.has_all(CORE.split(" ")) or not data.player.has_all(PLAYER.split(" ")):return {}
	return data

func digest(bytes:PackedByteArray)->PackedByteArray:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

func fields(source:Variant,names:String)->Dictionary:
	var state:Dictionary={}
	for key in names.split(" "):state[key]=source.get(key)
	return state

func apply(target:Variant,state:Dictionary,names:String)->void:
	for key in names.split(" "):
		if state.has(key):target.set(key,state[key])

func world_fields(ch:int)->String:
	var names:="cleared"
	if ch>=3:names+=" manual bank_t event_t bank_used event_count"
	if ch in [4,5]:names+=" entry"
	return names

func can_save()->bool:
	if restoring or sim.phase!="play" or not is_instance_valid(sim.scene) or sim.get_node("/root/Campaign").switching:return false
	if sim.busy() or sim.core.state.down or sim.rescue.stage!="" or sim.bike.hop.flying or sim.queued_item!="":return false
	return sim.scene.player.is_on_floor() and sim.core.state.hp>0.

func save()->bool:
	if not can_save():return false
	var stage:Variant=sim.scene
	var ch:int=sim.chapter_id
	var sky:Variant=stage.highland if ch<3 else stage.skyline
	var front:Variant=sim.core.mountain
	var mode:="bike" if sim.core.touring else "hike"
	var data:={"version":VERSION,"chapter":ch,"position":stage.player.position,"yaw":stage.player.rotation.y,
		"pitch":stage.camera.rotation.x,"player":fields(sim,PLAYER),"core":fields(sim.core,CORE),
		"bike":fields(sim.bike,BIKE),"scene":fields(stage,world_fields(ch)),"sky":fields(sky,SKY),
		"trail":fields(sim.trail,TRAIL),"radio":fields(sim.radio,RADIO),"weather":fields(front,WEATHER),
		"seed":front.rng.seed,"rng":front.rng.state,"snow":stage.snowpack.depth if ch>=3 else 0.,
		"rescue":fields(sim.rescue,RESCUE),"road":sim.unstuck.road}
	var bytes:=var_to_bytes(data)
	var path:=directory+mode
	var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null:return false
	file.store_buffer(digest(bytes))
	file.store_buffer(bytes)
	file.close()
	var checked:=read_file(path+".tmp")
	if checked.is_empty():return false
	if not read_file(path+".sav").is_empty():
		if DirAccess.rename_absolute(path+".sav",path+".bak")!=OK:return false
	if DirAccess.rename_absolute(path+".tmp",path+".sav")!=OK:return false
	slots[mode]=checked
	return true

func finish()->void:
	var mode:="bike" if sim.core.touring else "hike"
	slots.erase(mode)
	for ext in [".sav",".bak"]:
		var file:String=directory+mode+ext
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)

func resume(mode:String)->void:
	if restoring or sim.phase!="title" or not slots.has(mode):return
	restoring=true
	var data:Dictionary=slots[mode].duplicate(true)
	var route:Variant=sim.get_node("/root/Campaign")
	sim.phase="transfer"
	sim.ui.show_front("loading",sim.view())
	apply(sim,data.player,PLAYER)
	apply(sim.trail,data.trail,TRAIL)
	apply(sim.core,data.core,CORE)
	apply(sim.bike,data.bike,BIKE)
	route.switching=true
	await route._open(data.chapter,{})
	var stage:Variant=sim.scene
	stage.player.position=data.position
	var move_bike:=false
	# Some v0.6.3 checkpoints were standing on the removed stone foundation,
	# several metres above today's forest floor. Resume beside it on the trail.
	if data.chapter==1:
		var old:Vector2=stage.p2(data.position)
		if old.distance_to(Vector2(151.6,44.7))<6.5 and absf(data.position.y-stage.ground_y(old))>.45:
			var path:=Geometry2D.get_closest_point_to_segment(old,Vector2(141,39.4),Vector2(155,58))
			stage.player.position=stage.at(path,.06)
			move_bike=data.bike.mode=="parked" and data.bike.chapter==1 and data.bike.parked.distance_to(data.position)<2.7
	stage.player.velocity=Vector3.ZERO
	stage.player.rotation.y=data.yaw
	stage.camera.rotation.x=data.pitch
	stage.camera.make_current()
	apply(stage,data.scene,world_fields(data.chapter))
	apply(stage.highland if data.chapter<3 else stage.skyline,data.sky,SKY)
	if data.chapter>=3:stage.snowpack.depth=data.snow
	# bind_world initializes body, sky, discoveries and gear. Undo its fresh-entry counters.
	data=slots[mode].duplicate(true)
	apply(sim,data.player,PLAYER)
	apply(sim.core,data.core,CORE)
	apply(sim.trail,data.trail,TRAIL)
	apply(sim.radio,data.radio,RADIO)
	apply(sim.rescue,data.rescue,RESCUE)
	apply(sim.bike,data.bike,BIKE)
	apply(sim.core.mountain,data.weather,WEATHER)
	sim.core.mountain.rng.seed=data.seed
	sim.core.mountain.rng.state=data.rng
	sim.previous_pos=stage.player.position
	sim.unstuck.enter()
	sim.unstuck.road.assign(data.road)
	if sim.bike.attached():sim.bike.update_pose(sim,0.,0.)
	elif move_bike and is_instance_valid(sim.bike.model):
		sim.bike.parked=stage.player.position+stage.player.basis.x*.95
		sim.bike.place(sim)
	if sim.tent_until>0.:
		sim.camp_mesh=load("res://characters/Prop.gd").new()
		stage.add_child(sim.camp_mesh)
		sim.trail.pitch(sim.camp_mesh)
		sim.camp_mesh.setup("tent",true)
	sim.trail.guide_t=0.
	sim.read_weather(sim.progress,0.)
	sim.hint("已继续上次行程")
	sim.repaint()
	restoring=false
