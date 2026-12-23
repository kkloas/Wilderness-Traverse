extends Node
const CORE=preload("res://survival/Core.gd")
const WX={"clear":"晴朗","overcast":"阴天","fog":"浓雾","wind":"强风","rain":"冷雨","snow":"雨夹雪"}
const STOPS=[
 {"id":"leeward","label":"背风岩","mark":452,"role":"shelter","side":2.5,"can_pitch":true,"radius":4.8},
 {"id":"relic_camp","label":"水洼子","mark":610,"role":"camp","side":-2.3},
 {"id":"evac","label":"撤离岔口","mark":687,"role":"evac","side":-2.5},
 {"id":"cloud_stone","label":"云口背风石","mark":718,"role":"shelter","side":2.5}
]
var core:Variant
var rescue:=preload("res://survival/Rescue.gd").new(self)
var discoveries:=preload("res://survival/Discoveries.gd").new(self)
var radio:=preload("res://survival/Reception.gd").new(self)
var trail:=preload("res://survival/Trail.gd").new(self)
var unstuck:=preload("res://survival/Unstuck.gd").new(self)
var scene:Node
var ui:Variant
var phase:="loading"
var qa:=""
var seed_value:=4817
var fixed_seed:=false
var weather_seed:Variant=null
var character:="balanced"
var overlay:=""
var using_light:=false
var light:SpotLight3D
var bag_timer:=0.
var mark_time:=0.
var data_env:Dictionary={}
var reading:Dictionary={}
var atmosphere:Dictionary={}
var cloud_target:=Vector2.ZERO
var progress:=0.
var qaa:=false
var rest_until:=0.
var tent_until:=0.
var paused_time:=0.
var message:=""
var msg_t:=0.
var sim_acc:=0.
var pending_m:=0.
var tested_pick:=false
var markers:Array[Dictionary]=[]
var camp_mesh:Node3D
var hands:Variant
var pace_control:=preload("res://survival/Pace.gd").new()
var bike:=preload("res://survival/Bicycle.gd").new()
var navigation:=false
var paper_mode:=false
var phone_lift:=0.
var cough_cd:=0.
var cough_sound:AudioStreamWAV
var cough_sound_f:AudioStreamWAV
var audio_mix:Node
var shot_dir:=""
var body_model:Node3D
var costume_hash:=0
var weather_override:=""
var opt_bob:=true
var opt_audio_pulse:=true
var opt_hide_progress:=false
var r1_stop_mark:=0.
var r1_shots_dir:=""
var item_shots_dir:=""
var sprint_needs_release:=false
var sim_displaced_m:=0.
var sim_push_t:=0.
var last_move_mode:="idle"
var landmark_name:=""
var landmark_alpha:=0.
var landmark_timer:=0.
var active_landmark_id:=""
var sights:Array=[]
var lookback_dwell:=0.
var lookback_done:=false
var r1_notified:=false
var intro_call:Variant=preload("res://survival/IntroCall.gd").new(self)
var breath_player:AudioStreamPlayer
var pulse_player:AudioStreamPlayer
var pole_stone_player:AudioStreamPlayer
var pole_dirt_player:AudioStreamPlayer
var breath_cd:=0.
var pulse_cd:=0.

var full_route:=true
var five:=false
var chapter_id:=1
var intro_camera:Camera3D
var trail_cycle:=0.
var stride_len:=1.60
var walk_dir:=Vector3.FORWARD
var previous_pos:=Vector3.ZERO
var last_surface:=""
var steps_played:=0
var taps_played:=0
var foot_sounds:={}
var last_sample:={}
var music:Variant
var trail_cues:={}
var queued_item:=""
var use_at:=0.
const CHAPTER_NAMES=["","入山","林线","天脊","迷脊","冰斗","归谷"]
# Centreline lengths from ch06/lines.json, including the shared summit courtyard.
const DESCENT:=1100.
const DETOUR:=150.
const CROSSING_BUDGET:=1100
const DISTANCES=[0.,719.,781.,920.]
const OFFSETS=[0.,0.,719.,1500.]

func first_chapter()->int:
	var legacy:=qaa or not shot_dir.is_empty() or not r1_shots_dir.is_empty() or not item_shots_dir.is_empty() or r1_stop_mark>0.
	return 1 if not legacy or qa=="through" else 3

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--survival-qa="):qa=arg.get_slice("=",1)
		if arg.begins_with("--seed="):
			seed_value=arg.get_slice("=",1).to_int()
			fixed_seed=true
		if arg.begins_with("--survival-shot="):shot_dir=arg.trim_prefix("--survival-shot=")
		if arg.begins_with("--r1-weather="):weather_override=arg.get_slice("=",1)
		if arg=="--hide-progress":opt_hide_progress=true
		if arg.begins_with("--r1-stop="):r1_stop_mark=arg.get_slice("=",1).to_float()
		if arg.begins_with("--r1-shots="):r1_shots_dir=arg.trim_prefix("--r1-shots=")
		if arg.begins_with("--item-shots="):item_shots_dir=arg.trim_prefix("--item-shots=")
	qaa=not qa.is_empty()
	five=qa=="through" and "--five" in OS.get_cmdline_user_args()
	if enabled():core=CORE.new()
	if enabled() and (OS.has_feature("android") or "--touch-test" in OS.get_cmdline_user_args()):
		var handheld:=preload("res://mobile/Handheld.gd").new()
		handheld.name="Handheld"
		add_child(handheld)
	if enabled() and not qaa:
		audio_mix=preload("res://sound/AudioMix.gd").new()
		audio_mix.sim=self
		add_child(audio_mix)
		music=preload("res://sound/TrailPlayer.gd").new()
		add_child(music)
		if DisplayServer.get_name()!="headless":audio_mix.load_settings(music)

func enabled()->bool:
	for a:String in OS.get_cmdline_user_args():
		if a=="--explore" or a=="--walk" or a=="--fork" or a.begins_with("--campaign-") or a.begins_with("--chapter="):return false
	return true

func bind_world(stage:Node,returning:=false,ridge_snow:Dictionary={},handoff:=false)->void:
	if not enabled():return
	var arrived:=phase in ["play","transfer"]
	if not handoff:
		pace_control.reset()
		stride_len=1.60;walk_dir=Vector3.FORWARD;trail_cycle=0.
	phone_lift=0.
	if arrived:end_rest()
	scene=stage
	chapter_id=int(get_node("/root/Campaign").chapter)
	sights=scene.SIGHTS if chapter_id<3 else []
	progress=0.;markers.clear();costume_hash=0;data_env={};rest_until=0.;tent_until=0.
	active_landmark_id="";landmark_timer=0.;landmark_alpha=0.;landmark_name=""
	previous_pos=stage.player.position
	mark_time=0.;queued_item="";use_at=0.
	if not arrived:
		trail_cues.clear()
		full_route=chapter_id==1
		phase="prep"
		var test_pack:=qa=="through" and "--heavy" in OS.get_cmdline_user_args()
		preset("heavy" if qa=="fork" or test_pack else "light")
		get_tree().paused=true
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	stage.prompt.hide()
	stage.wind.stop()
	if chapter_id==3:stage.ring.stop()
	light=SpotLight3D.new()
	light.position=Vector3(.02,.11,-.11)
	light.light_color=Color("fff3d3")
	light.light_energy=3.
	light.spot_range=29.
	light.spot_angle=29.
	light.visible=using_light
	stage.camera.add_child(light)
	if not qaa and not is_instance_valid(breath_player):
		_setup_bio_audio()
	if not qaa and is_instance_valid(audio_mix):
		if not handoff:audio_mix.stop_all()
		audio_mix.bind_scene(stage,chapter_id)
	if ResourceLoader.exists("res://characters/Hiker.tscn") and not qaa:
		body_model=load("res://characters/Hiker.tscn").instantiate()
		body_model.set("first_person",true)
		stage.player.add_child(body_model)
		body_model.position.z=.327
		body_model.hide()
		hands=preload("res://characters/TrailHands.gd").new()
		hands.terrain=stage
		stage.camera.add_child(hands)
	trail.enter(not arrived)
	unstuck.enter()
	radio.enter()
	discoveries.enter()
	intro_call.reset()
	if chapter_id>=3:
		if chapter_id==3:create_world_markers()
		elif chapter_id<6:
			markers.append({"id":"station","label":"闻公旧站撤离","role":"evac","at":scene.at(scene.routes.nodes.station),"radius":5.})
			markers.append({"id":"inlet","label":"湖岸取水点","role":"water","at":scene.at(scene.routes.nodes.inlet),"radius":3.5})
		scene.snowpack=preload("res://ch03/env/Snowpack.gd").new()
		scene.add_child(scene.snowpack)
		scene.snowpack.setup(scene,core,ridge_snow)
	elif chapter_id==1:
		markers.append({"id":"forest_hut","role":"camp","at":scene.at(Vector2(264,-83)),"radius":7.})
	else:
		markers.append({"id":"last_tree","role":"shelter","at":scene.at(scene.TREE),"radius":6.})
	if not arrived:rescue.reset()
	else:rescue.aid.clear()
	if arrived:
		bike.enter(self)
		phase="play"
		if returning:
			var p:Vector2=stage.p2(stage.player.position)
			progress=stage.closest(p).x if chapter_id>=3 else stage.field(p).z
		read_weather(progress,0.)
		if returning:hint("原路折返 / "+CHAPTER_NAMES[chapter_id])
		else:hint(["","沿林道上行, 找到旧营地","沿树岛上行, 穿过双裂岩门","沿脊线前进, 抵达导向架","越过飞航梁, 从上缺口或下缺口进入冰斗","前往回望台, 或从湖前石槛转向闻公旧站","越过天方台, 沿北坡下至棠峪林口"][chapter_id])
		core._event("chapter:"+str(chapter_id))
		if not returning:trail.introduction()
		ui.show_play()
		repaint()
		get_tree().paused=false
		if not qaa and not has_node("Handheld"):Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		print("PASSAGE chapter=",chapter_id," elapsed=",core.state.elapsed," weight=",core.weight()," energy=",core.state.energy)
		return
	if is_instance_valid(ui): ui.queue_free(); ui=null
	if ResourceLoader.exists("res://ui/SurvivalUI.gd"):
		ui=load("res://ui/SurvivalUI.gd").new()
		add_child(ui)
		ui.command.connect(command)
		if not qaa and chapter_id==1:
			intro_camera=Camera3D.new()
			scene.add_child(intro_camera)
			intro_camera.position=scene.at(Vector2(-1.2,74),1.53)
			intro_camera.look_at(scene.at(Vector2(.1,48),2.4))
			intro_camera.fov=51.
			intro_camera.make_current()
			front("title")
		else:ui.show_prep(view())
	else:
		push_warning("Survival UI unavailable")
	if not item_shots_dir.is_empty():capture_item_shots()
	elif not r1_shots_dir.is_empty():capture_r1_shots()
	elif not shot_dir.is_empty():capture_shots()
	if qaa:
		if qa=="fail":preset("empty")
		call_deferred("command","start",{})

func front(screen_id:String)->void:
	phase=screen_id
	get_tree().paused=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if phase=="prep":ui.show_prep(view())
	else:ui.show_front(screen_id,view())

func _make_wav(samples:PackedFloat32Array,rate:int=22050)->AudioStreamWAV:
	var bytes:=PackedByteArray()
	bytes.resize(samples.size()*2)
	for i in samples.size():
		var v:=clampi(roundi(samples[i]*32767.),-32768,32767)
		bytes.encode_s16(i*2,v)
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=rate
	wav.data=bytes
	return wav

func is_female()->bool:
	return CORE.Hikers.is_female(character)

func play_sfx(id:String,db:float=-12.,pitch:float=1.)->void:
	if not qaa and is_instance_valid(audio_mix):
		audio_mix.play_sfx(id,db,pitch)

func _item_sfx(id:String)->String:
	if id in ["water","maidong","thermos","pocari","cola","redbull","instant_coffee","seaweed_soup","huoxiang","electrolyte","glucose","water_filter"]:return "drink"
	if id=="baiyao_spray":return "spray"
	if id in ["first_aid","splint","bandage_kit","blister_plaster","painkiller","altitude_med","cold_med","fever_patch","oxygen_can","fengyoujing","warmer","foot_warmer","wool_socks"]:return "med"
	if id in ["bar","biscuit","energy_gel","jerky","hotpot","instant_noodles","freeze_dried_rice","snickers","zhacai","egg_sausage","trail_mix","naan","cherry_tomatoes","latiao","white_rabbit","laoganma","watermelon","toothpaste"]:return "eat"
	return "cloth"

func _setup_bio_audio()->void:
	if is_instance_valid(breath_player):breath_player.queue_free()
	if is_instance_valid(pulse_player):pulse_player.queue_free()
	if is_instance_valid(pole_stone_player):pole_stone_player.queue_free()
	if is_instance_valid(pole_dirt_player):pole_dirt_player.queue_free()
	for kind:String in ["path","leaf","stone","slush","tap","tip","breath","breath_f"]:
		foot_sounds[kind]=[]
		for i in 4:foot_sounds[kind].append(load("res://sound/%s%d.wav"%[kind,i]))
	for kind:String in ["cough","cough_f"]:
		foot_sounds[kind]=[]
		for i in 3:foot_sounds[kind].append(load("res://sound/%s%d.wav"%[kind,i]))
	breath_player=AudioStreamPlayer.new()
	breath_player.bus=&"Voice"
	add_child(breath_player)
	cough_sound=foot_sounds["cough"][0]
	cough_sound_f=foot_sounds["cough_f"][0]
	pulse_player=AudioStreamPlayer.new()
	pulse_player.bus=&"Voice"
	pulse_player.stream=load("res://sound/pulse.wav")
	pulse_player.volume_db=-24.
	add_child(pulse_player)
	pole_stone_player=AudioStreamPlayer.new()
	pole_dirt_player=AudioStreamPlayer.new()
	pole_stone_player.bus=&"Foley"
	pole_dirt_player.bus=&"Foley"
	add_child(pole_stone_player)
	add_child(pole_dirt_player)

func sample_voice(voice:AudioStreamPlayer,kind:String,db:float,pitch:float)->void:
	if not foot_sounds.has(kind):return
	var list:Array=foot_sounds[kind]
	var n:=list.size()
	if n==0:return
	var index:=0
	if n>1:
		index=randi_range(0,n-2)
		if index>=int(last_sample.get(kind,n-1)):index+=1
	last_sample[kind]=index
	voice.stream=list[index]
	voice.pitch_scale=pitch*randf_range(.95,1.06)
	voice.volume_db=db+randf_range(-1.7,1.)
	voice.play()

func play_pole_tap(stony:bool)->void:
	if qaa or get_tree().paused:return
	sample_voice(pole_stone_player if stony else pole_dirt_player,"tip" if stony else "tap",-22. if stony else -26.,1.)

func create_world_markers()->void:
	markers.clear()
	for spec in STOPS:
		var item:Dictionary=spec.duplicate()
		var p:Vector2=scene.shift(int(item.mark),float(item.side))
		item.at=scene.at(p)
		markers.append(item)
		if item.id=="leeward":
			discoveries.cairn("leeward",p)
			continue
		var root:=Node3D.new()
		scene.add_child(root)
		root.position=item.at
		var heading:Vector2=scene.tangent(int(item.mark))
		preload("res://Crossing.gd").post(scene,p,item.label,atan2(-heading.x,-heading.y))
		if item.id=="relic_camp":
			root.rotation=Vector3(.018,atan2(-heading.x,-heading.y),.028*sin(p.x))
			root.add_child(preload("res://ch03/env/LostCup.gd").new())

func hint(text:String)->void:
	message=text;msg_t=5.

func weather_read()->Dictionary:
	return reading if not reading.is_empty() else core.weather()

func view()->Dictionary:
	var w:Dictionary=weather_read().duplicate()
	w["label"]=w.get("alpine",WX.get(w.get("id",""),""))
	w["air_temperature"]=core.air_temperature(w)
	w["warning_label"]=w.get("alpine_warning",WX.get(w.get("warning",""),""))
	var report_wx:Dictionary=radio.report(w) if phase=="play" and is_instance_valid(scene) else w
	var local_hint:=nearby_text()
	var urgent:=trail.slide or trail.falling>0. or trail.ledge or (bike.mode=="ride" and bike.winded)
	var current:=chapter_id if phase in ["play","result","transfer"] else (1 if full_route else 3)
	var travelled:float=core.state.distance+pending_m
	var route_progress:=travelled
	var total:=3870.+DESCENT if five else (2420. if full_route else 920.)
	if current<=3:
		route_progress=(OFFSETS[current] if full_route else 0.)+clampf(progress,0.,DISTANCES[current])
		if current==3 and data_env.get("route_lee",false):
			total+=45.*clampf((400.-progress)/160.,0.,1.)
	elif is_instance_valid(scene):
		total=travelled+scene.routes.valley_remaining()
	var nav_ok:bool=core.state.battery>0.
	var digital:bool=nav_ok and navigation
	var paper:bool=core.inventory.has("paper_map") and (paper_mode or not nav_ok)
	return {"touring":core.touring,"season":trail.season,"tilt":core.tilt,"effects":trail.effects,"catalog":core.catalog,"pole_count":core.pole_count,"inventory":core.inventory,"equipped":core.equipped,"budget":core.budget,"state":core.state,"forecast":core.forecast(),"character":character,"weight":core.weight(),"weather":w,"phone_weather":report_wx,"seed":seed_value,"hint":message if msg_t>0. and not urgent else local_hint,"warning":("天气转变  /  "+str(w.warning_label)) if digital and not str(report_wx.warning_label).is_empty() else "脚下打滑, 减速或换路" if bike.mode!="ride" and float(core.state.risk)>55. else "体温正在下降, 找背风处或加衣" if float(core.state.temperature)<35.8 else "", "nav_ok":nav_ok,"paper_map":paper,"navigation":digital,"bike":bike.mode,"route_progress":route_progress,"five":five,"travelled":travelled,"route_length":total,"local_progress":maxf(progress,0.),"chapter":current,"chapter_name":CHAPTER_NAMES[current],"full_route":full_route,"route_lee":data_env.get("route_lee",null),"overlay":overlay,"shelter":bool(data_env.get("shelter",false)),"light":using_light,"resting":rest_until>0.,"landmark":landmark_name,"landmark_alpha":landmark_alpha,"hide_progress":opt_hide_progress,"opt_bob":opt_bob,"opt_audio_pulse":opt_audio_pulse}

func repaint()->void:
	if is_instance_valid(ui):ui.refresh(view())
	if is_instance_valid(body_model):
		var current:=hash([character,core.inventory,core.equipped,core.pole_count])
		if current!=costume_hash:
			hands.configure(core.equipped,core.inventory,core.pole_count)
			costume_hash=current;body_model.call("set_loadout",character,core.equipped,core.inventory)

func preset(id:String)->void:
	if phase!="prep":return
	core.begin(seed_value,character,weather_override)
	if five and id!="tour":core.budget=CROSSING_BUDGET
	core.set_route(full_route,weather_override)
	core.choose_season(trail.season,weather_override,weather_seed)
	if id=="tour":
		core.touring=true
		core.state.ride_distance=0.
		var kit:=["bike","shell","gloves","headlamp","pocket_camera"]
		if trail.season>=1:kit.append("fleece")
		if trail.season==2:kit.append_array(["down","beanie"])
		for item in kit:
			core.inventory[item]=1
			if core.catalog[item].category in CORE.WEAR_SLOTS:core.equip(item)
		return
	var list:Array=["shell","fleece","bar","bar","water","water","paper_map","headlamp","blanket","first_aid"]
	if id=="heavy":list=["shell","fleece","tent","sleeping_bag","water","water","biscuit","biscuit","headlamp","paper_map"]
	elif id=="shenmiyuan":list=["shell","fleece","paper_map","whistle","blanket","water_filter","warmer","warmer","zhacai","zhacai","biscuit","biscuit","fengyoujing","cold_med","water","water"]
	elif id=="shanxi":list=["fake_shell","sunglasses","buff_gaiter","cut_toothbrush","pocket_camera","camp_chair","cherry_tomatoes","cherry_tomatoes","cola","cola","instant_coffee","instant_coffee","hotpot","cheap_power_bank"]
	elif id=="budget200":list=["disposable_poncho","disposable_poncho","folding_umbrella","water","water","instant_noodles","instant_noodles","toothpaste","latiao"]
	elif id=="mengshe":list=["bike","shell","gloves","redbull","redbull","laoganma","watermelon","biscuit","biscuit","water","water","baiyao_spray","whistle"]
	if five and id in ["light","heavy"]:
		list.append_array(["water","biscuit"]) # Ridge and cirque
		list.append_array(["water","water","water","biscuit","biscuit"]) # North slope
	if id=="empty":list=[]
	for item:String in list:core.buy(item)

func command(action:String,payload:Dictionary)->void:
	var id:=str(payload.get("id",""))
	match action:
		"season":
			if phase=="title":
				trail.season=clampi(int(id),0,2)
				trail.adjust_weather()
		"rescue":
			if phase=="play" and overlay=="profile" and not trail.slide and core.state.hp>0.:
				if trail.rescue_pending:
					ui.set_overlay("profile")
					rescue.request()
					return
				trail.rescue_pending=true
		"toggle_effects":trail.effects=not trail.effects
		"navigation":
			if overlay in ["map","bag"] and core.state.battery>0. and (overlay=="bag" or not paper_mode):
				navigation=not navigation
		"source":
			if core.inventory.has("paper_map"):
				paper_mode=id=="paper"
				if paper_mode:navigation=false
				elif overlay=="map":
					wake_phone()
					if core.state.battery<=0.:paper_mode=true
		"full","quick","five","tour":
			if phase!="title":return
			# Commit the forecast before the briefing. Changing packs must not reroll it.
			if not fixed_seed and not qaa and weather_override=="" and shot_dir=="" and r1_shots_dir=="" and item_shots_dir=="":
				weather_seed=RandomNumberGenerator.new().randi()
			# full and quick remain available to the original chapter test scripts.
			five=action in ["five","tour"]
			full_route=action!="quick"
			phase="prep"
			if action=="tour":
				preset("tour")
				navigation=true
				command("start",{})
				return
			preset("light")
			front("brief")
		"title","brief","prep","check":
			if phase in ["title","brief","prep","check"]:front(action)
		"exit":get_node("/root/Campaign").request_exit()
		"character":
			if phase=="prep" and core.profiles.has(id):
				character=id
				core.persona=core.profiles[id]
		"preset":preset(id)
		"buy":
			if phase=="prep" and not core.buy(id):hint("买不了：预算或携带数量已到上限")
		"sell":
			if phase=="prep":core.sell(id)
		"equip":
			if phase=="prep":core.equip(id)
			elif phase=="play":wear(id)
		"poles":
			if phase=="play":cycle_poles()
		"use":
			if phase=="play":use_item(id)
		"drop":
			if phase=="play" and id!="bike" and not busy() and core.discard(id):
				if id=="paper_map":paper_mode=false
				if chapter_id==2 and id!="toothpaste" and id in ui.screen.GROUPS[4]:
					var herd:Variant=scene.get_node_or_null("TakinHerd")
					if herd!=null:herd.register_food(scene.player.position,id)
				hint("已丢弃, 不会自动返还")
				if id=="headlamp":using_light=false;light.hide()
				if id in CORE.BEDDING:trail.bedding()
				if id=="tent" and tent_until>0.:end_rest()
		"start":
			if phase not in ["prep","check"]:return
			core.initial_load=core.weight()
			radio.last_weather.clear()
			if phase=="check" and Input.is_physical_key_pressed(KEY_R):rescue.drill=1.35
			if weather_seed!=null:
				# Roll supplies once per outing. Scripted runs keep the seed from Core.begin.
				var args:=OS.get_cmdline_args()
				if DisplayServer.get_name()!="headless" and "--script" not in args and "-s" not in args:
					core.loot_seed=int(Time.get_unix_time_from_system()*1000000.)
			if is_instance_valid(intro_camera):
				scene.camera.make_current()
				intro_camera.queue_free()
			if chapter_id==1 and not full_route:
				phase="transfer"
				ui.show_front("loading",view())
				get_tree().paused=false
				get_node("/root/Campaign").call_deferred("_open",3,{})
				return
			phase="play"
			bike.enter(self)
			get_tree().paused=false
			if not qaa and r1_shots_dir.is_empty() and item_shots_dir.is_empty() and not has_node("Handheld"):Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			overlay="";read_weather(0.,0.)
			if is_instance_valid(ui):ui.show_play()
			hint("B 上车 / E 推车 / V 扛车" if bike.nearby(self) else ("沿林道上行, 找到旧营地    /    M 路线" if chapter_id==1 else "穿过岩门, 抵达导向架"))
			if core.touring:bike.switch_mode(self,KEY_B)
			if core.inventory.has("cut_toothbrush") and (core.inventory.has("bike") or core.weight()>14.0 or core.inventory.has("camp_chair") or core.inventory.has("watermelon")):
				hint("牙刷锯了 3.5 克，包和车却沉得要命")
				core._event("ul_irony")
			trail.introduction()
			intro_call.start()
			print("SURVIVAL START seed=",seed_value," weather_seed=",core.state.get("weather_seed",seed_value)," character=",character," kg=",core.weight()," forecast=",core.forecast())
		"restart":
			if phase!="loading":
				intro_call.reset()
				if is_instance_valid(music):music.end_trip()
				if is_instance_valid(ui):ui.queue_free();ui=null
				phase="loading";costume_hash=0;overlay="";message="";msg_t=0.;reading={};data_env={};rest_until=0.;tent_until=0.;sim_acc=0.;pending_m=0.;progress=0.;using_light=false;sprint_needs_release=false;sim_displaced_m=0.;sim_push_t=0.;last_move_mode="idle";landmark_name="";landmark_alpha=0.;landmark_timer=0.;active_landmark_id="";lookback_dwell=0.;lookback_done=false;r1_notified=false;breath_cd=0.;pulse_cd=0.
				character="balanced";weather_seed=null;five=false
				if not fixed_seed:seed_value+=1
				get_tree().paused=false
				navigation=false;paper_mode=false;queued_item="";mark_time=0.
				bike=preload("res://survival/Bicycle.gd").new()
				cough_cd=0.
				get_node("/root/Campaign").call_deferred("_open",1,{})
		"overlay":
			if phase=="play":set_overlay(str(payload.get("name","")),bool(payload.get("open",true)))
		"toggle_bob":opt_bob=not opt_bob
		"toggle_pulse":opt_audio_pulse=not opt_audio_pulse
		"toggle_progress":opt_hide_progress=not opt_hide_progress
		"interact":interact()
		"rest":rest(false)
		"tent":rest(true)
		"evac":interact()
		"resume":set_overlay("",false)
		"unstuck":
			if phase=="play" and overlay=="pause":
				ui.set_overlay("pause")
				unstuck.requested=true
	repaint()

func wake_phone()->void:
	if core.state.battery<=0.:return
	var before:float=core.state.battery
	if core.freeze_phone():
		phone_warning(before)
		return
	# Reading pauses the simulation. Bill one wake-up, not time spent reading.
	core.drain_phone(.65)
	phone_warning(before)

func phone_warning(before:float)->void:
	if core.state.battery<=0.:
		navigation=false
		if before>0.:hint("手机冻关机 / 用暖宝宝或在帐篷, 棚屋内休整" if core.state.phone_frozen else "手机已关机 / Tab 充电或使用纸图")
	elif before>15. and core.state.battery<=15.:hint("手机电量不足 15% / M 可关闭持续导航")

func map_available()->bool:
	if not core.touring and bike.mode=="ride" and bike.speed>.1:
		hint("按住 S 停稳后再看地图")
	elif busy():hint("请先完成手上的动作")
	elif core.state.battery<=0. and not core.inventory.has("paper_map"):
		hint("低温保护 / 暖宝宝, 帐篷或棚屋回温" if core.state.phone_frozen else "手机已关机 / 未带纸图, Tab 查看充电宝")
	else:return true
	repaint()
	return false

func set_overlay(name:String,opened:bool)->void:
	overlay=name if opened else ""
	pace_control.reset()
	if bike.mode=="ride":bike.reset_controls()
	if opened:
		unstuck.hold=-1.
		discoveries.close()
		radio.raised=false
		radio.lift=0.
		radio.stable=0.
	if overlay=="map":
		if core.state.battery<=0. and core.inventory.has("paper_map"):paper_mode=true
		if not paper_mode:wake_phone()
		if core.state.battery<=0. and core.inventory.has("paper_map"):paper_mode=true
		if paper_mode:navigation=false
	trail.rescue_pending=false
	rescue.hold=-1.
	rescue.accelerated=false
	get_tree().paused=overlay in ["pause","bag","map","profile"]
	if overlay!="map" and is_instance_valid(ui):ui.screen.modulate.a=1.
	if overlay!="" and overlay!="map":phone_lift=0.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if get_tree().paused or has_node("Handheld") else Input.MOUSE_MODE_CAPTURED

func key(e:InputEvent)->bool:
	if phase!="play" or qaa or not (e is InputEventKey) or not e.pressed or e.echo:return false
	if trail.climb.active and e.keycode in [KEY_B,KEY_V,KEY_E,KEY_T,KEY_C]:return true
	var name:=""
	match e.keycode:
		KEY_BACKSPACE:
			if overlay.is_empty():
				unstuck.hold=0.
				hint("按住 Backspace 1.2 秒回到山路" if core.touring else "按住 Backspace 1.2 秒挤出障碍, 会擦伤手臂")
		KEY_P,KEY_N:
			if overlay in ["","pause"] and is_instance_valid(music):
				if e.keycode==KEY_P:music.toggle()
				else:music.advance(-1 if e.shift_pressed else 1)
				if overlay=="":hint(("随身听  /  "+str(music.titles[music.index]).left(24)) if music.active else "随身听已暂停")
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			if overlay in ["","pause"] and is_instance_valid(music):
				music.step_level(-.1 if e.keycode==KEY_BRACKETLEFT else .1)
				if overlay=="":hint("随身听音量  %d%%  (%s)"%[roundi(music.level*100.),"静音" if music.muted else "开启"])
		KEY_B,KEY_V:
			if overlay.is_empty():bike.switch_mode(self,e.keycode)
		KEY_U:
			if overlay.is_empty():
				if core.state.phone_frozen:hint("手机已冻关机, 先在帐篷或棚屋内休整")
				elif core.state.battery<=0.:hint("手机没电了, Tab 查看充电宝")
				elif bike.attached():hint("先按 E 停放自行车")
		KEY_SPACE:
			if overlay.is_empty() and bike.mode=="ride":bike.hop.start(self)
			elif overlay.is_empty() and bike.attached():hint("需要腾出双手, 按 E 停放自行车")
		KEY_G:
			if overlay.is_empty():cycle_poles()
		KEY_E:
			if overlay.is_empty():
				if intro_call.state==intro_call.State.RINGING:intro_call.answer()
				elif bike.attached() or _push_bike_here():bike.switch_mode(self,KEY_E)
				else:interact()
		KEY_X:
			if overlay.is_empty() and intro_call.state in [intro_call.State.RINGING,intro_call.State.ACTIVE]:
				intro_call.hangup()
			else:return false
		KEY_F:
			if overlay.is_empty():
				if core.inventory.has("headlamp"):using_light=not using_light;light.visible=using_light
				else:hint("没带头灯")
		KEY_1:
			if overlay.is_empty():
				var drink_id:="water"
				for did:String in ["water","maidong","pocari","thermos","cola","redbull","instant_coffee"]:
					if core.inventory.has(did):drink_id=did;break
				use_item(drink_id)
		KEY_2:
			if overlay.is_empty():
				var food_id:="bar"
				for fid:String in ["bar","snickers","jerky","egg_sausage","trail_mix","white_rabbit","energy_gel","biscuit","naan","cherry_tomatoes","zhacai","latiao","laoganma","seaweed_soup","instant_noodles","freeze_dried_rice","hotpot"]:
					if core.inventory.has(fid):food_id=fid;break
				use_item(food_id)
		KEY_3:
			if overlay.is_empty():
				if core.inventory.has("down"):wear("down")
				else:
					for oid:String in ["shell","hiking_poncho","disposable_poncho"]:
						if core.inventory.has(oid):wear(oid);break
		KEY_T:
			if overlay.is_empty():rest(true)
		KEY_C:
			if overlay.is_empty():rest(false)
		KEY_H:
			if overlay.is_empty():
				opt_hide_progress=not opt_hide_progress
				hint("已隐藏进度显示" if opt_hide_progress else "已显示进度")
		_:return false
	if not name.is_empty():
		set_overlay(name,overlay!=name and not (name=="pause" and not overlay.is_empty()))
		if is_instance_valid(ui) and ui.has_method("set_overlay"):ui.set_overlay(overlay)
	repaint()
	return true

func _input(e:InputEvent)->void:
	if not enabled():return
	if phase=="play" and overlay.is_empty() and not bike.attached() and e is InputEventKey and e.physical_keycode==KEY_SHIFT and not e.echo:
		pace_control.shift(e.pressed)
	if phase=="play" and overlay.is_empty() and bike.mode=="ride" and e is InputEventKey and e.pressed and not e.echo:
		bike.stroke(e.physical_keycode if e.physical_keycode else e.keycode)
	var call_key:bool=phase=="play" and overlay.is_empty() and e is InputEventKey and intro_call.state in [intro_call.State.RINGING,intro_call.State.ACTIVE] and (e.keycode if e.keycode else e.physical_keycode) in [KEY_E,KEY_X]
	if (call_key and key(e)) or (not qaa and e is InputEventKey and rescue.input(e)) or key(e):get_viewport().set_input_as_handled()

func _physics_process(dt:float)->void:
	if phase=="play" and not qaa:unstuck.tick(dt)

func _process(dt:float)->void:
	if phase=="dying":rescue.death_frame(dt)
	# change_scene_to_file detaches the old hands a frame before freeing them.
	if phase!="play" or not is_instance_valid(hands) or not hands.is_inside_tree():return
	if intro_call.present_hand():
		phone_lift=0.
		return
	if overlay=="" and radio.lift>0. and core.state.battery>0. and not busy() and not bike.attached() and not core.state.down:
		hands.search_pose(radio.lift,radio.bars,core.state.battery,core.state.temperature)
		return
	var show_phone:bool=overlay=="map" and not paper_mode and core.state.battery>0.
	if show_phone or phone_lift>0. or hands.phone_visible():
		phone_lift=move_toward(phone_lift,1. if show_phone else 0.,dt*(2.15 if show_phone else 3.8))
		hands.phone_pose(phone_lift,core.state.battery,ui.screen.journal.preview)
		if overlay=="map":
			ui.screen.modulate.a=smoothstep(.79,1.,phone_lift) if show_phone else 1.
			ui.veil.visible=not show_phone or phone_lift>=1.
		if not show_phone:
			ui.screen.modulate.a=1.

func busy()->bool:
	return (trail.climb!=null and trail.climb.active) or rescue.stage=="contact" or trail.slide or trail.falling>0. or (is_instance_valid(hands) and not hands.action.is_empty())

func cycle_poles()->void:
	if bike.attached():hint("先按 E 停放自行车");return
	if busy() or rest_until>0.:
		hint("先完成手上的动作或结束休整")
		return
	if not core.cycle_poles():
		hint("未携带登山杖")
		return
	play_sfx("pole_click",-14.)
	if overlay=="bag":ui.set_overlay("bag")
	hint(["登山杖已收起  /  空手跑步","右手单杖  /  G 双杖","双杖  /  G 收起"][core.pole_count])

func wear(id:String)->void:
	if bike.attached():hint("先按 E 停放自行车");return
	if busy():return
	if core.equip(id):
		if overlay=="bag":ui.set_overlay("bag")
		if is_instance_valid(hands):hands.use_item(id)
		play_sfx("zip" if id in ["shell","fake_shell","fleece","down","disposable_poncho","hiking_poncho"] else "cloth",-13.)
		hint(("穿上 " if id in core.equipped.values() else "收起 ")+str(core.catalog[id].name))

func visited(id:String)->bool:
	return trail_cues.has("visit:"+id) or core.state.photos.has(id)

func _photo_spot()->Array:
	if chapter_id<3:
		if is_instance_valid(scene):
			var p:Vector2=scene.p2(scene.player.position)
			for site in sights:
				if p.distance_to(site[2])<site[3]:return [site[0],site[1]]
		return ["",""]
	var z:=_landmark_zone()
	var zid:=str(z[0])
	var zname:=str(z[1])
	if (chapter_id==3 and zid in ["pale_lookout","rig"]) or (chapter_id>=4 and not zid.is_empty()):
		return [zid,zname]
	return ["",""]

# An item can be committed several frames after the initial input.
func item_environment(id:String)->Dictionary:
	var env:=data_env.duplicate()
	if id=="water_filter":
		if chapter_id>=4:env["lake_source"]=here().get("role","")=="water"
		if discoveries.nearby().get("kind","")=="spring":env["spring_source"]=true
	elif id=="cheap_power_bank":
		env["tent"]=tent_until>0.
	elif id=="pocket_camera":
		var spot:=_photo_spot()
		env["photo_landmark_id"]=spot[0]
		env["photo_landmark_name"]=spot[1]
	return env

# A native crash can end the process before Godot flushes its log.
# Keep just the latest eating action on this PC, with no player data.
func _food_trace(id:String,step_name:String)->void:
	if OS.get_name()!="Windows" or qaa or _item_sfx(id)!="eat":return
	var log_file:=FileAccess.open("user://gp05_last_food.log",FileAccess.WRITE)
	if log_file:
		log_file.store_line("%s chapter=%d item=%s stage=%s"%[Time.get_datetime_string_from_system(),chapter_id,id,step_name])
		log_file.close()

func use_item(id:String)->void:
	if not is_instance_valid(scene) or not scene.is_inside_tree():return
	# Return to the trail even if the shutter is blocked or this site was visited.
	if id=="pocket_camera" and overlay=="bag":ui.set_overlay("bag")
	if bike.attached():
		hint("按 B 下车后再拍照" if core.touring and id=="pocket_camera" else "先按 E 停放自行车")
		return
	if id in CORE.BEDDING:
		toggle_bedding(id)
		return
	if busy():
		hint("请先完成手上的动作")
		return
	if not core.inventory.has(id):
		hint("背包中没有这件物品")
		return
	if rest_until>0. and id not in ["power_bank","cheap_power_bank"] and core.catalog[id].category not in ["consumable","medicine"]:
		hint("休整中可吃喝和用药, 移动起身后再用这件物品")
		return
	# The landmark is sampled at the shutter press. There is no consumable prop.
	if id=="pocket_camera":
		queued_item=id
		commit_item()
		return
	_food_trace(id,"validate")
	# Validate against an isolated snapshot. Commit only at the contact frame.
	var check:=CORE.new()
	check.catalog=core.catalog
	check.state=core.state.duplicate(true)
	check.plan=core.plan
	check.season=core.season
	check.mountain=core.mountain
	check.inventory=core.inventory.duplicate()
	check.equipped=core.equipped.duplicate()
	check.battery_backup_used=core.battery_backup_used
	check.cheap_backup_used=core.cheap_backup_used
	if not check.use(id,item_environment(id)):
		_food_trace(id,"declined")
		var note:=str(check.state.get("last_use_note",""))
		hint(note if note!="" else "目前无需使用这件物品")
		return
	if overlay=="bag":ui.set_overlay("bag")
	queued_item=id
	_food_trace(id,"sound_and_prop")
	play_sfx(_item_sfx(id),-12.)
	if is_instance_valid(hands):
		hold_item(id)
		use_at=hands.length_seconds()*.61
		_food_trace(id,"animation")
		hint("正在使用  /  "+str(core.catalog[id].name))
	else:commit_item()

func commit_item()->void:
	var id:=queued_item
	queued_item=""
	if id.is_empty():return
	var count_before:=int(core.state.lnt_count)
	_food_trace(id,"apply")
	var ok:bool=core.use(id,item_environment(id))
	_food_trace(id,"applied" if ok else "declined")
	if ok and id=="altitude_med" and rest_until>0. and core.state.altitude_stage>0:
		rest_until=maxf(rest_until,60.)
		if tent_until>0.:tent_until=rest_until
	var note:=str(core.state.get("last_use_note",""))
	core.state["last_use_note"]=""
	if note.is_empty():note="已使用 "+str(core.catalog[id].name) if ok else "使用条件已改变"
	if int(core.state.lnt_count)>count_before:note+="  /  已收好包装"
	hint(note)
	repaint()

func here()->Dictionary:
	if not is_instance_valid(scene):return {}
	var p:Vector3=scene.player.position
	for m in markers:
		var a:Vector3=m.at
		if Vector2(p.x,p.z).distance_to(Vector2(a.x,a.z))<float(m.get("radius",4.3)):return m
	return {}

func _push_bike_here()->bool:
	if core.touring or core.state.down or rest_until>0. or discoveries.card!="" or not bike.nearby(self) or not here().is_empty():return false
	return discoveries.nearby().get("kind","") not in ["litter","relic_tent","spring","berry","mushroom","lnt_trash","stash"]

func nearby_text()->String:
	if not enabled() or not is_instance_valid(scene):return ""
	var cue:=trail.prompt()
	if cue!="":return cue
	if core.touring and bike.mode=="ride":return ""
	if bike.mode=="ride":
		if core.state.injury>0 and bike.speed>.1:
			if not bike.can_ride(core.state):return "无法继续踩踏 / S 刹车停稳"
			if data_env.get("pedal",0.)>.35:return "带伤踩踏 / 生命下降, 伤势加重"
		if bike.winded:return "车上休息  /  体力回到 15 后松开 W 再踩"
		if core.state.risk>27.:return ""
		if data_env.get("up_grade",0.)>.18:return "上坡  /  连踩 W 发力, A / D 扶正"
		if data_env.get("down_grade",0.)>.18:return "下坡  /  连点 S 稳车, 按住刹停"
		return "S 刹车 / B 下车"
	if bike.attached():return "B 上车 / V 推扛切换 / E 停放"
	if rest_until>0. and core.state.phone_frozen and core.state.thaw>0.:
		return "休整中  /  手机回温 %d%%  /  1 喝水  2 进食"%floori(core.state.thaw*100.)
	if rest_until>0.:return "休整中  /  1 喝水  2 进食  Tab 背包  /  移动起身"
	if _push_bike_here():return "B 骑行 / E 推车 / V 扛车"
	var discovery:=discoveries.prompt()
	if discovery!="":return discovery
	var m:=here()
	var pspot:=_photo_spot()
	var can_photo:bool=core.inventory.has("pocket_camera") and pspot[0]!="" and not core.state.photos.has(pspot[0])
	if chapter_id<3 and pspot[0]!="" and not visited(pspot[0]) and not core.state.down and rescue.stage=="":
		return ("E 拍照打卡" if can_photo else "E 到访打卡")+"  /  "+str(pspot[1])
	match m.get("role",""):
		"camp":
			if not core.camps.has(m.id):return "E 搜索旧营地  /  C 休息  T 搭帐篷"
			if can_photo:return "E 咔嚓打卡  /  %s  /  C 休息  T 搭帐篷"%str(pspot[1])
			return "营地已搜过  /  C 休息  T 搭帐篷"
		"shelter":return "背风岩营位 · C 休息 · T 搭帐篷" if bool(m.get("can_pitch",false)) else "背风点 · C 休息"
		"water":
			if not core.inventory.has("water_filter"):return "湖岸取水点 / 需挤压滤水器"
			if core.state.filter_cd>0.:return "滤水器冷却中 / %d s"%ceili(core.state.filter_cd)
			return "E 使用挤压滤水器取水"
		"evac":return "E 确认撤离（离开本局）" if mark_time>0. else "E 选择撤离"
	if not core.state.down and core.state.injury>0:
		if last_move_mode in ["jog","fast"]:return "带伤奔跑 / 生命下降, 伤势加重"
		if core.state.injury==2 and core.state.buffs.painkiller>0.:return "止痛中 / 可短时慢跑或骑行, 伤势仍会加重"
		if core.state.injury>=2:return "跛行 / 停下休息, 按 I 查看伤势"
	if trail.season<2 and chapter_id==1 and progress>700.:return "沿旧棚后方小径前往林线"
	if can_photo:return "E 咔嚓打卡 · %s"%str(pspot[1])
	return ""

func interact()->void:
	if phase!="play" or busy():return
	if discoveries.use():
		repaint()
		return
	var m:=here()
	var pspot:=_photo_spot()
	var can_photo:bool=core.inventory.has("pocket_camera") and pspot[0]!="" and not core.state.photos.has(pspot[0])
	if chapter_id<3 and pspot[0]!="" and not visited(pspot[0]) and not can_photo and not core.state.down and rescue.stage=="" and not bike.attached():
		trail_cues["visit:"+str(pspot[0])]=true
		hint("已打卡  /  "+str(pspot[1]))
		repaint()
		return
	match m.get("role",""):
		"water":
			if not core.inventory.has("water_filter"):hint("需要挤压滤水器才能在这里取水")
			else:use_item("water_filter")
		"evac":
			if mark_time>0.:finish("evacuated")
			else:mark_time=5.;hint("再次按 E 确认安全撤离")
		"camp":
			if core.camps.has(m.id):
				if can_photo:use_item("pocket_camera")
				else:hint("这里已搜过, 可避风休息")
				return
			var found: Dictionary=core.search_camp(m.id)
			var names:=PackedStringArray()
			for k in found:names.append(str(core.catalog[k].name)+" ×"+str(found[k]))
			if not found.is_empty():play_sfx("cloth",-15.)
			hint("找到  /  "+" + ".join(names) if not found.is_empty() else "营地已经空了, 仍可避风")
		"shelter":
			if can_photo:use_item("pocket_camera")
			else:rest(false)
		_:
			if can_photo:use_item("pocket_camera")
			else:
				var searched:=discoveries.prompt()
				hint(searched if searched!="" else "这里没有可交互地点. C 原地休息")

func end_rest()->void:
	rest_until=0.
	tent_until=0.
	if is_instance_valid(camp_mesh):camp_mesh.queue_free()
	camp_mesh=null
	core.state.bedding.clear()
	trail.clear_bedding()

func toggle_bedding(id:String)->void:
	if phase!="play" or not core.inventory.has(id):return
	if busy():
		hint("请先停稳并完成手上的动作")
		return
	var active:Dictionary=core.state.bedding
	if active.has(id):
		active.erase(id)
		hint("已收起  /  "+str(core.catalog[id].name))
	else:
		if rest_until<=0.:rest(false)
		if rest_until<=0.:return
		active[id]=true
		rest_until=maxf(10.,rest_until)
		if tent_until>0.:tent_until=rest_until
		hint("已铺开  /  "+str(core.catalog[id].name))
	trail.bedding()
	play_sfx("cloth",-14.)
	if overlay=="bag":ui.set_overlay("bag")

func rest(tent:bool)->void:
	if bike.attached():hint("先按 E 停放自行车");return
	if phase!="play" or busy():return
	if rest_until>0. and not tent:return
	if not qaa and not scene.player.is_on_floor():
		hint("请先在平地停稳")
		return
	if trail.slope_alert:
		hint("陡坡上无法坐稳, 先找平缓处")
		return
	if tent and not core.can_pitch(data_env):
		hint("需要有帐篷，并在平整的背风营地部署");return
	trail.crouch=false
	play_sfx("zip" if tent else "cloth",-13.)
	var needs_recovery:bool=not core.state.wounds.is_empty() or core.state.altitude_stage>0
	rest_until=60. if needs_recovery and not qaa else 10.
	tent_until=rest_until if tent else 0.
	if tent and ResourceLoader.exists("res://characters/Prop.gd"):
		if is_instance_valid(camp_mesh):camp_mesh.queue_free()
		camp_mesh=load("res://characters/Prop.gd").new()
		scene.add_child(camp_mesh)
		trail.pitch(camp_mesh)
		camp_mesh.setup("tent",true)
		var names:=PackedStringArray()
		for id:String in CORE.BEDDING:
			if not core.inventory.has(id):continue
			core.state.bedding[id]=true
			names.append(core.catalog[id].name)
		trail.bedding()
		hint("已扎营" if names.is_empty() else "帐内已铺开  /  "+" + ".join(names))
		core._event("camp_pitch")

func season_wet()->bool:
	return float(weather_read().get("rain",0.))>.21 or trail.season==2

func movement(dt:float,direction:Vector3, route:Vector3, grounded:bool)->float:
	var p:Vector3=scene.player.position
	progress=route.x
	var xy:=Vector2(p.x,p.z)
	var h:float=scene.ground_y(xy)
	var incline:=0.
	if bike.mode=="ride":direction=Vector3(-sin(bike.heading),0.,-cos(bike.heading))
	if direction.length_squared()>.01:
		var d:=Vector2(direction.x,direction.z).normalized()
		incline=clampf(atan((float(scene.ground_y(xy+d*1.15))-h)/1.15)/(.25*PI),-1.,1.)
	var kind:="trail" if route.y<2.6 else "grass"
	var gully:bool=chapter_id==2 and scene.Cross.in_gully(xy)
	if gully:kind="scree"
	if chapter_id<=2 and grounded and not bike.attached() and scene.shortcut.bounds.has_point(xy) and trail.climb.on_stone(p):
		kind="scree"
	if chapter_id==3 and (scene.granite(xy)>.66 or (scene.granite(xy)>.57 and (route.y>1.45 or route.x>=752.))):kind="scree"
	if chapter_id==3 and route.y>3.1 and scene.granite(xy)>.73:kind="boulder"
	if chapter_id>=4:
		var rock:float=scene.granite(xy)
		kind="boulder" if rock>.89 else ("scree" if rock>.52 else ("grass" if scene.footpath(xy)>1. else "trail"))
	var wx:=weather_read()
	var covered:bool=scene.snowpack.cover(xy)>=.38 if chapter_id>=3 else wx.snowing and float(wx.rain)>.3
	if kind!="boulder" and covered:kind="snow"
	elif kind=="scree" and float(wx.get("rain",0.))>.4:kind="wet_rock"
	var loose:=0.
	if chapter_id==1 and ((route.x>132. and route.x<165.) or (route.x>207. and route.x<268.) or (route.x>455. and route.x<502.)):loose=.32
	if chapter_id==2 and (route.x>203. and route.x<312. or route.x>520.):loose=.26
	if gully:loose=.52
	if chapter_id==3 and route.x>220. and not route.z>.5:loose=.15
	var m_here:=here()
	var in_shelter:=str(m_here.get("role","")) in ["shelter","camp"]
	var wind_mul:=.25 if in_shelter else .72
	if not in_shelter:
		if chapter_id==1:wind_mul=.32
		elif chapter_id==2:wind_mul=clampf(scene.wind_at(xy,route.x),.14,1.)
		elif chapter_id>=4:wind_mul=lerpf(1.36,.38,scene.shelter(xy))
		elif route.z>.5:wind_mul=.36
		elif route.x>=245. and route.x<395.:
			wind_mul=1.35 if ((route.x>=272. and route.x<=294.) or (route.x>=344. and route.x<=366.)) else 1.23
		elif route.x>=395. and route.x<465.:wind_mul=.41
		elif route.x>650.:wind_mul=1.23
	data_env={"terrain":kind,"offset":route.y,"route_lee":route.z>.5,"slope":maxf(incline,0.),"downhill":maxf(-incline,0.),"loose":loose,"counter":int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),"wind_multiplier":wind_mul,"rain_protection":.30 if in_shelter else 0.,"shelter":in_shelter,"can_pitch_tent":bool(m_here.get("can_pitch",false)) or str(m_here.get("role",""))=="camp","visibility":float(scene.skyline.visible_distance) if chapter_id==3 else float(wx.visibility)}
	data_env.hut=m_here.get("id","") in ["forest_hut","station"]
	if phase!="play":return 0.
	if not qaa:unstuck.remember(route.y,grounded)
	var mode:="idle"
	if radio.raised:pace_control.reset()
	var shift_held:=Input.is_physical_key_pressed(KEY_SHIFT)
	var ctrl_held:=Input.is_physical_key_pressed(KEY_CTRL)
	trail.crouch=ctrl_held and not bike.attached() and not core.state.down and rest_until<=0. and not trail.slide
	data_env["crouch"]=trail.crouch
	if gully:data_env["gully"]=true
	if chapter_id in [4,5] or (chapter_id==6 and scene.canopy(xy)<.35):data_env["open_terrain"]=true
	if trail.falling>0. or trail.slide or rescue.stage=="contact" or core.state.down:
		pace_control.reset()
		if bike.attached():bike.park(self,trail.slide or trail.falling>0.)
	if trail.falling>0. or trail.slide or rescue.stage=="contact":
		last_move_mode="idle"
		data_env.move_mode="idle"
		return 0.
	if not shift_held:sprint_needs_release=false
	if bike.mode=="ride":
		bike.ride(self,dt,data_env,shift_held)
		last_move_mode="ride" if bike.speed>0. else "idle"
		data_env.move_mode=last_move_mode
		return 0.
	var moving:=direction.length_squared()>.0001
	if moving and rest_until>0. and not qaa:end_rest();msg_t=0.
	if bike.attached() or ctrl_held or busy() or radio.raised or core.state.down or rest_until>0.:
		pace_control.reset()
		if moving:mode=bike.mode if bike.attached() else ("careful" if ctrl_held or radio.raised else "walk")
	else:
		var can_sprint:bool=not sprint_needs_release and core.movement_mode("fast")=="fast"
		mode=pace_control.advance(dt,moving,can_sprint)
		data_env.run_blend=pace_control.blend
		if qaa and qa=="fork" and moving:mode="walk"
	if rest_until>0.:mode="idle"
	if mode in ["jog","fast"] and core.movement_mode(mode) in ["walk","careful"]:pace_control.reset()
	mode=core.movement_mode(mode)
	last_move_mode=mode
	data_env["move_mode"]=mode
	return float(core.speed(mode,data_env))

func _landmark_zone()->Array:
	if not is_instance_valid(scene):return ["",""]
	var p:=Vector2(scene.player.position.x,scene.player.position.z)
	if chapter_id>=4:return scene.nearby(p)
	if chapter_id<3:
		if here().get("role","")=="evac":return ["gully","沟口下撤点"]
		var site:=_photo_spot()
		if site[0]!="":return site
		if not here().is_empty():return ["hut","冷杉旧营地" if chapter_id==1 else "最后一棵树"]
		if progress<26.:return ["trailhead","棠口林道" if chapter_id==1 else "林线下缘"]
		if chapter_id==1:
			if progress>=39. and progress<56.:return ["blaze","第一道橙标"]
			if progress>=86. and progress<105.:return ["turn","林道右弯"]
			if progress>=128. and progress<153.:return ["roots","倒木岔口"]
			if progress>=195. and progress<218.:return ["rise","折返陡坡"]
			if progress>=300. and progress<326.:return ["crest","林脊上沿"]
			if progress>=540. and progress<562.:return ["fir","冷杉林下"]
		if chapter_id==2:
			if p.distance_to(Vector2(278,-277))<12.:return ["island","盆景原岔口"]
		return ["",""]
	if p.distance_to(scene.shift(610,-2.3))<9.:return ["water","水洼子旧营地"]
	if p.distance_to(scene.shift(408,-7.5))<6.5:return ["pale_lookout","白裂石回望台"]
	if p.distance_to(scene.shift(452,2.5))<5.2:return ["leeward_452","背风岩营位"]
	if p.distance_to(scene.M)<10.:return ["rig","导向架"]
	if progress<=22.:return ["gate","敖山大梁"]
	if progress>=108. and progress<=134.:return ["lip","凸肩坡唇"]
	if progress>=225. and progress<=252.:return ["fork","鞍部分岔"]
	if progress>=390. and progress<=414.:return ["pale_cleft","白裂石"]
	return ["",""]

func _update_landmarks(dt:float)->void:
	if not sights.is_empty() and msg_t<=0. and not busy() and rescue.stage=="" and not core.state.down:
		var p:Vector2=scene.p2(scene.player.position)
		for site in sights:
			var key:="guide:"+str(site[0])
			if trail_cues.has(key) or visited(site[0]):continue
			var distance:float=p.distance_to(site[2])
			if distance>site[3] and distance<=36.:
				trail_cues[key]=true
				hint("%s  /  约 %d m  ·  %s"%[site[1],roundi(distance),site[4]])
				break
	var z:=_landmark_zone()
	var zid:String=z[0]
	if zid!="" and zid!=active_landmark_id:
		active_landmark_id=zid
		landmark_name=z[1]
		landmark_timer=3.6
		if chapter_id==1 and trail.season==0 and not trail_cues.has(zid):
			trail_cues[zid]=true
			var guide:={"blaze":"沿橙色路标前进    /    Shift 跑步    P 随身听","turn":"前方右转, 留意倒木","roots":"靠近倒木, W + 空格翻越 / 在岩沿按空格下行","rise":"这一段更陡, 放慢脚步能保留体力","window":"回望倒木 / 按住 U 举高手机找信号","fir":"穿过冷杉林, 到旧棚搜索补给"}
			if guide.has(zid) and msg_t<=0.:hint(guide[zid])
	elif zid=="":
		active_landmark_id=""
	if landmark_timer>0.:
		landmark_timer=maxf(0.,landmark_timer-dt)
		landmark_alpha=move_toward(landmark_alpha,1.,dt*3.2)
	else:
		landmark_alpha=move_toward(landmark_alpha,0.,dt*1.8)

func _update_lookback(dt:float)->void:
	if lookback_done or not is_instance_valid(scene):return
	var p:=Vector2(scene.player.position.x,scene.player.position.z)
	if p.distance_to(scene.shift(408,-7.5))>=6.5:
		lookback_dwell=0.;return
	if float(weather_read().get("visibility",100.))<35.:return
	var cam_pos:Vector3=scene.camera.global_position
	var cam_fwd:Vector3=-scene.camera.global_transform.basis.z
	cam_fwd.y=0.;if cam_fwd.length_squared()<.0001:return
	cam_fwd=cam_fwd.normalized()
	var look_tgt:Vector3=scene.at(scene.main(360).lerp(scene.lee[155],.5),1.)
	var to_tgt:=look_tgt-cam_pos;to_tgt.y=0.
	if to_tgt.length_squared()<.01:return
	if to_tgt.normalized().dot(cam_fwd)<=.55:
		lookback_dwell=maxf(0.,lookback_dwell-dt*.5);return
	var space:PhysicsDirectSpaceState3D=(scene as Node3D).get_world_3d().direct_space_state
	var clear:=true
	for pt:Vector2 in [scene.main(360),scene.lee[165]]:
		var ray:=PhysicsRayQueryParameters3D.create(cam_pos,scene.at(pt,1.),4294967295,[scene.player.get_rid()])
		if not space.intersect_ray(ray).is_empty():clear=false;break
	if clear:
		lookback_dwell+=dt
		if lookback_dwell>=1.:
			lookback_done=true
			core._event("lookback:pale_cleft")
			hint("已辨认来路：双路在白裂石下汇合")
	else:
		lookback_dwell=0.

func _update_bio_audio(dt:float)->void:
	if qaa or not opt_audio_pulse or get_tree().paused:return
	var hr:float=float(core.state.get("hr",72.))
	breath_cd-=dt;pulse_cd-=dt
	if (hr>=139. or core.state.down or core.state.altitude_stage>0 or (core.frost>.42 and trail.effects)) and breath_cd<=0.:
		var exertion:=maxf(smoothstep(139.,179.,hr),core.frost*.74 if trail.effects else 0.)
		exertion=maxf(exertion,.22*core.state.altitude_stage)
		if core.state.down:exertion=maxf(exertion,.68 if last_move_mode!="idle" else .39)
		breath_cd=lerpf(3.7,1.32,exertion)*randf_range(.91,1.12)
		sample_voice(breath_player,"breath_f" if is_female() else "breath",lerpf(-30.,-14.,exertion),lerpf(.87,1.08,exertion))
	if (hr>=161. or rescue.incident>0.) and pulse_cd<=0.:
		pulse_cd=60./hr
		var base_db:=-17. if rescue.incident>0. else lerpf(-31.,-21.,smoothstep(161.,185.,hr))
		pulse_player.volume_db=base_db+randf_range(-1.,.8)
		pulse_player.pitch_scale=randf_range(.96,1.04)
		pulse_player.play()

func _stride(dt:float,distance:float,grounded:bool)->void:
	var delta:Vector3=scene.player.position-previous_pos
	previous_pos=scene.player.position
	delta.y=0.
	if not grounded or distance>.42:distance=0.
	if trail.slide or trail.falling>0. or trail.sitting>.01:distance=0.
	var pace:=clampf(distance/maxf(dt,.001),0.,5.)
	if pace>.04 and delta.length_squared()>.000001:
		walk_dir=scene.player.basis.inverse()*delta.normalized()
	var fast:=last_move_mode in ["jog","fast"]
	var target:=1.16 if last_move_mode=="careful" else (lerpf(2.04,2.76,pace_control.blend) if fast else 1.60)
	stride_len=move_toward(stride_len,target,dt*5.)
	var old:=trail_cycle
	trail_cycle=fposmod(old+distance*TAU/stride_len,TAU)
	var camera:Camera3D=scene.camera
	var run:float=hands.run_pose
	var sway:float=hands.moving if opt_bob and bike.mode!="ride" else 0.
	camera.position=Vector3(cos(trail_cycle)*.010*sway,1.65-sway*(cos(trail_cycle*2.-.55)*(.009+.007*run)+run*.021),0)
	camera.rotation.z=-cos(trail_cycle)*.004*sway
	camera.fov=53.+5.2*run if opt_bob else 53.
	if float(core.state.get("buffs",{}).get("shroom_trip",0.))>0.:
		camera.rotation.z+=sin(float(core.state.elapsed)*2.4)*.045
		camera.fov+=sin(float(core.state.elapsed)*3.1)*2.5
	if opt_bob and core.state.injury>=2 and not core.state.down and not trail.slide and not trail.crouch:
		var limp:=sway*maxf(0.,sin(trail_cycle))
		camera.position.y-=limp*.032
		camera.rotation.z+=limp*.022
	trail.pose(dt,camera)
	if trail.climb.active and trail.climb.low_step:trail.climb.follow_step(camera)
	hands.heading=walk_dir
	hands.forward=clampf(-walk_dir.z,-1.,1.)
	hands.stride_length=stride_len
	var active_item:String=hands.action
	hands.update(dt,pace,camera.rotation.x,last_move_mode,trail_cycle)
	if active_item!="" and hands.action=="":_food_trace(active_item,"finished")
	if trail.climb.scrambling or (trail.climb.active and trail.climb.height>.35):
		trail.climb.pose(hands,camera)
		body_model.hide()
		return
	if bike.attached():
		bike.update_pose(self,dt,distance)
		if bike.mode=="ride":
			# Skip skinning and both leg solves while looking along the trail.
			body_model.visible=camera.rotation.x<-.20
			if body_model.visible:body_model.call("ride_pose",bike.model)
			return
	if rescue.stage=="contact":rescue.look_at_medic(dt,camera)
	if rescue.prone>.01:
		body_model.hide()
		rescue.crawling(dt,distance,camera)
		return
	if trail.sitting>.16 and hands.action.is_empty():
		hands.right.hide();hands.left.hide()
	body_model.visible=camera.rotation.x<-.50 or trail.sitting>.02 or trail.low>.02
	body_model.call("trail_pose",trail_cycle,hands.moving,hands.run_pose,walk_dir,stride_len,scene,dt,trail.sitting,trail.low,trail.slide)
	if distance<=.0001:return
	var ground:=str(data_env.get("terrain","trail"))
	var rocky:=ground in ["scree","wet_rock","boulder"]
	if int(old/PI)!=int(trail_cycle/PI):
		steps_played+=1
		play_footstep(ground,fast)
		if steps_played%2==0 and float(core.state.get("buffs",{}).get("plastic_wrap",0.))>0.:play_sfx("cloth",-25.)
		if chapter_id>=3 and ground=="snow" and grounded:scene.snowpack.stamp(scene.player,steps_played%2==0)
	var contact:=fposmod(trail_cycle-.06*TAU,TAU)
	if int(fposmod(old-.06*TAU,TAU)/PI)!=int(contact/PI):
		var side:=int(contact/PI)
		if core.pole_count>side and not busy() and not fast and run<.16 and hands.holding[side] and hands.blend[side]>.75:
			taps_played+=1
			play_pole_tap(rocky)

func play_footstep(ground:String,fast:bool)->void:
	var voice:AudioStreamPlayer=scene.feet
	var surface:="path"
	if ground in ["scree","boulder"]:surface="stone"
	elif ground in ["snow","wet_rock"] or (float(reading.get("rain",0.))>.35 and (chapter_id<3 or reading.get("id","")!="snow")):surface="slush"
	elif ground=="grass" or (chapter_id==1 and int(progress/7.)%4==2):surface="leaf"
	last_surface=surface
	sample_voice(voice,surface,-15. if fast else (-25. if last_move_mode=="careful" else -19.),1.08 if fast else .97)

func step(dt:float,travelled:float,intended_move:bool=false,grounded:bool=true)->void:
	if phase!="play":return
	if rescue.drill>0.:
		rescue.drill-=dt
		if rescue.drill<=0.:core.impact(11.,0.,true,-1.)
	trail.tick(dt)
	radio.frame(dt)
	discoveries.tick(dt)
	intro_call.tick(dt)
	if bike.attached() and (trail.falling>0. or trail.slide or core.state.down):bike.park(self,true)
	if core.state.hp<=0.:
		finish("failed")
		return
	if not qaa:
		rescue.frame(dt,intended_move or bike.speed>.1)
		if phase!="play":return
	if is_instance_valid(body_model):
		_stride(dt,travelled,grounded)
		if not queued_item.is_empty() and (hands.clock>=use_at or hands.action.is_empty()):commit_item()
	if rescue.stage=="contact":return
	pending_m+=travelled
	if core.touring and bike.mode=="ride":core.state.ride_distance+=travelled
	if grounded:sim_displaced_m+=travelled
	if intended_move and (not grounded or travelled<.004):sim_push_t+=dt
	_update_landmarks(dt)
	if chapter_id==3:_update_lookback(dt)
	elif chapter_id==1 and active_landmark_id=="window" and not trail_cues.has("seen_log"):
		var target:Vector3=scene.look_target-scene.camera.global_position
		if -scene.camera.global_basis.z.dot(target.normalized())>.948 and float(reading.get("visibility",0.))>=target.length():
			lookback_dwell+=dt
			if lookback_dwell>.75:
				trail_cues["seen_log"]=true
				core._event("lookback:forest")
				hint("回望倒木岔口    /    已爬升约 70 m")
		else:lookback_dwell=0.
	elif chapter_id==1:lookback_dwell=0.
	_update_bio_audio(dt)
	if r1_stop_mark>0. and not r1_notified and progress>=r1_stop_mark:
		r1_notified=true
		hint("第一轮试玩段（0-535 m）已完成，可继续探索或按 Esc 查看")
	var elapsed:=dt*(8. if rescue.accelerated else 1.)
	sim_acc+=elapsed
	if qaa:
		if qa=="evac" and here().get("role","")=="evac":
			interact()
			if phase=="play":interact()
			return
		if qa=="fail" and float(core.state.elapsed)>5000.: push_error("Expected simulated failure did not happen");get_tree().quit(5);return
	while sim_acc>=.5 and phase=="play":
		sim_acc-=.5
		_survival_tick()
	_update_atmosphere(elapsed)

func _survival_tick()->void:
	var resting:=rest_until>0.
	var displaced:=sim_displaced_m>=.08 and not resting
	# The slide controller owns movement while the input mode is idle.
	# Do not give a fallen hiker rest recovery while slipping or airborne.
	var pushing:bool=rescue.unstable_crawl() or ((not displaced) and sim_push_t>=.15 and not resting)
	var before:float=core.state.battery
	core.tick(.5,data_env,{"mode":"idle" if resting else str(data_env.get("move_mode","idle")),"distance":pending_m,"displaced":displaced,"pushing":pushing,"resting":resting,"tent":tent_until>0.,"navigation":navigation or radio.raised,"flashlight":false,"hands_busy":busy()})
	var step_note:=str(core.state.get("last_use_note",""))
	if not step_note.is_empty():
		hint(step_note)
		core.state["last_use_note"]=""
	pending_m=0.;sim_displaced_m=0.;sim_push_t=0.
	if bool(core.state.get("sprint_locked",false)) and Input.is_physical_key_pressed(KEY_SHIFT):
		sprint_needs_release=true
	phone_warning(before)
	radio.track()
	cough_cd=maxf(0.,cough_cd-.5)
	if not qaa and opt_audio_pulse and core.state.illness>0 and cough_cd<=0.:
		sample_voice(breath_player,"cough_f" if is_female() else "cough",-14.,1.)
		breath_cd=maxf(.85,breath_cd)
		cough_cd=12. if core.state.illness==2 else 20.
	# Waiting advances the world clock, but a seated hiker keeps their shelter
	# until they move. Let an item animation finish before packing bedding.
	var warming:bool=core.state.phone_frozen and (tent_until>0. or data_env.get("hut",false) or (core.inventory.has("stove_kit") and data_env.get("shelter",false)))
	if rescue.stage=="" and not rescue.accelerated and not warming and queued_item.is_empty():
		rest_until=maxf(0.,rest_until-.5)
		tent_until=maxf(0.,tent_until-.5)
	if resting and rest_until<=0.:end_rest()
	msg_t=maxf(0.,msg_t-.5);mark_time=maxf(0.,mark_time-.5)
	read_weather(progress,scene.skyline.visible_distance if chapter_id==3 else 0.)
	if chapter_id>=3:scene.snowpack.tick(reading,.5)
	if qaa and is_equal_approx(fmod(float(core.state.elapsed),120.),0.):print("SURVIVAL PROGRESS ",qa," ",core.state.elapsed,"s route=",progress)
	if not str(core.outcome).is_empty():finish(str(core.outcome));return
	rescue.wait_step(.5)
	if qaa and qa!="fail":
		if float(core.state.hydration)<53.:core.use("water")
		if float(core.state.energy)<54.:core.use("bar" if core.inventory.has("bar") else "biscuit")
		if int(core.state.injury)>0 and core.state.hp<90.:core.use("first_aid")
		if float(core.state.stamina)<21. and rest_until<=0.:rest(false)
	repaint()

func read_weather(route_m:float,_visibility:float)->void:
	if reading.is_empty() or core.state.elapsed<=0.:atmosphere.clear()
	reading=core.weather()
	cloud_target=_cloud_cover()
	reading["regional_visibility"]=reading.visibility
	reading["local_wind"]=float(reading.wind)*float(data_env.get("wind_multiplier",1.))
	if atmosphere.is_empty():_update_atmosphere(0.)
	if chapter_id==3 and route_m>=693. and route_m<758.:
		reading["visibility"]=minf(float(reading.visibility),float(data_env.get("visibility",120.)))

# Move the leading edge of an incoming deck into the committed warning.
# No new draws. Alpine squalls already have their own leading clouds.
func _cloud_cover()->Vector2:
	var cover:=Vector2(reading.sky_density,reading.low_clouds)
	if not core.state.has("weather_seed"):return cover
	var next:int=core._weather_index()
	if next+1<core.plan.size() and core.plan[next+1][0]-core.state.elapsed<=CORE.Regional.WARNING:next+=1
	if next==0:return cover
	var age:=float(core.state.elapsed)-float(core.plan[next][0])
	if age>=CORE.Regional.BLEND:return cover
	var a:Dictionary=CORE.WX[core.plan[next-1][1]]
	var b:Dictionary=CORE.WX[core.plan[next][1]]
	var rise:=Vector2(b.sky_density-a.sky_density,b.low_clouds-a.low_clouds)
	var high:=smoothstep(-CORE.Regional.WARNING,CORE.Regional.BLEND,age)
	var low:=smoothstep(-CORE.Regional.WARNING*.62,CORE.Regional.BLEND,age)
	if rise.x>0.:cover.x=maxf(cover.x,a.sky_density+rise.x*high)
	if rise.y>0.:cover.y=maxf(cover.y,a.low_clouds+rise.y*low)
	return cover

# Only the renderer and rain loop read this state. Keep it across handoffs,
# including the point where route progress returns to zero on a new segment.
func _update_atmosphere(dt:float)->void:
	if reading.is_empty():return
	var first:=atmosphere.is_empty()
	var night:=float(reading.night)
	atmosphere["darkness"]=move_toward(atmosphere.get("darkness",night),night,dt/18.)
	# Fog and visibility track the hazard closely. Broken low cloud dissipates
	# more slowly, so there is still motion between the spurs after a shower.
	for key:String in ["sky_density","low_clouds","fog","rain","mountain_mist","regional_visibility","local_wind"]:
		var value:=float(reading.get(key,0.))
		if key=="sky_density":value=cloud_target.x
		if key=="low_clouds":value=cloud_target.y
		var old:=float(atmosphere.get(key,value))
		var rate:=3.
		if key=="sky_density":rate=.81 if old<value else .31
		if key=="low_clouds":rate=.64 if old<value else .14
		if key=="local_wind":rate=1.15
		if key=="rain":rate=1.6
		atmosphere[key]=lerpf(old,value,1. if first else 1.-exp(-dt*rate))
	# Keep the outgoing particle type until the last drops or flakes fade.
	if first or reading.id in ["rain","snow"]:
		var snow:=float(reading.snowing)
		var previous:=float(atmosphere.get("snowfall",snow))
		atmosphere["snowfall"]=snow if atmosphere.rain<.01 else move_toward(previous,snow,dt*.25)

func finish(outcome:String)->void:
	if phase!="play":return
	if outcome in ["success","evacuated"] and (rescue.stage!="" or core.state.down):return
	if bike.attached():bike.park(self)
	if outcome=="failed" and not qaa and is_instance_valid(ui):
		rescue.death()
		return
	complete(outcome)

func complete(outcome:String)->void:
	intro_call.reset()
	if is_instance_valid(rescue.voice):rescue.voice.stop()
	if is_instance_valid(breath_player):breath_player.stop()
	if is_instance_valid(pulse_player):pulse_player.stop()
	if is_instance_valid(pole_stone_player):pole_stone_player.stop()
	if is_instance_valid(pole_dirt_player):pole_dirt_player.stop()
	if is_instance_valid(audio_mix):audio_mix.stop_all()
	if is_instance_valid(music):music.end_trip()
	scene.wind.stop()
	scene.feet.stop()
	if chapter_id==3:scene.ring.stop()
	var snap:Dictionary=view()
	var extra:Dictionary={
		"route_ratio":1. if outcome=="success" and chapter_id==6 else clampf(float(snap.route_progress)/maxf(1.,float(snap.route_length)),0.,1.),
		"chapter":chapter_id,
		"chapter_name":CHAPTER_NAMES[chapter_id],
		"character":character,
		"season":trail.season
	}
	var report:Dictionary=core.finish(outcome,extra)
	if core.touring:report["ride_distance"]=core.state.ride_distance
	report["reason"]="穿越完成" if outcome=="success" else "已从指定岔口安全撤离" if outcome=="evacuated" else "跌落或身体状态恶化" if float(core.state.hp)>0. else "失温" if float(core.state.temperature)<35. else "补给耗尽"
	if outcome=="rescued":report.reason="救援队已抵达并协助你安全撤离"
	elif outcome=="failed" and core.fatal_reason!="":report.reason=core.fatal_reason+"  /  失去生命体征"
	phase="result"
	print("SURVIVAL RESULT ",JSON.stringify(report))
	if is_instance_valid(ui):ui.show_result(report)
	if qaa:
		var expected:="evacuated" if qa=="evac" else "failed" if qa=="fail" else "success"
		get_tree().quit(0 if outcome==expected else 6)
	else:
		get_tree().paused=true
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func hold_item(id:String)->void:
	if not is_instance_valid(hands):return
	hands.use_item(id)

func art_frame(file_name:String)->void:
	for i in range(6):await RenderingServer.frame_post_draw
	var path:=shot_dir.path_join(file_name)
	var error:=get_viewport().get_texture().get_image().save_png(path)
	print("SURVIVAL SHOT ",path," result=",error)

func capture_shots()->void:
	await art_frame("01-preparation.png")
	ui.screen.select("gait")
	ui.hiker.rotation.y=-.96
	ui.hiker.stride=1.
	ui.hiker.phase=.22
	await art_frame("14-walk.png")
	ui.screen.select("gait")
	ui.hiker.stride=0.
	ui.hiker.rotation.y=-.49
	if ui.has_method("_compare"):
		ui.call("_compare","shell","sell")
		await art_frame("09-compare.png")
		ui.call("_default_compare")
	command("character",{"id":"heavy"})
	await art_frame("03-heavy-kit.png")
	for i in 6:ui.screen.select("right")
	await art_frame("08-pack-detail.png")
	command("character",{"id":"balanced"})
	command("start",{})
	var q:Vector2=scene.main(709)
	# Screenshot fixture: seed-12 photos use a representative mid-route reading.
	progress=709.
	core.state.distance=709.
	core.state.elapsed=540.
	read_weather(709.,0.)
	repaint()
	scene.player.position=scene.at(q,.08)
	scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.main(755),1.6))
	scene.weather(.016,709.,.3,false)
	await art_frame("02-ridge.png")
	ui.set_overlay("bag")
	await art_frame("04-backpack.png")
	ui.set_overlay("bag")
	ui.set_overlay("map")
	await art_frame("05-route.png")
	ui.set_overlay("map")
	scene.player.rotation.y=scene.camera.global_rotation.y
	scene.camera.rotation=Vector3(-.8,0.,0.)
	for i in range(6):await RenderingServer.frame_post_draw
	await art_frame("06-first-person.png")
	scene.camera.rotation=Vector3(-.1,0.,0.)
	for shot in [["water",.28,"10-water"],["water",.55,"11-drink"],["bar",.54,"12-snack"],["first_aid",.32,"13-aid"]]:
		hold_item(shot[0])
		hands.clock=hands.length_seconds()*float(shot[1])
		hands.update(0.,0.,0.)
		get_tree().paused=true
		await art_frame(shot[2]+".png")
		get_tree().paused=false
	hands.update(5.,0.,0.)
	scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.main(755),1.6))
	var audit_source:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--survival-report-fixture="):
			audit_source=arg.trim_prefix("--survival-report-fixture=")
	var report:Variant=null
	if not audit_source.is_empty() and FileAccess.file_exists(audit_source):
		report=JSON.parse_string(FileAccess.get_file_as_string(audit_source))
	if report is Dictionary:
		phase="result"
		get_tree().paused=true
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		ui.show_result(report)
	else:
		finish("evacuated")
	await art_frame("07-report.png")
	light.visible=false
	scene.wind.stop()
	scene.ring.stop()
	await get_tree().create_timer(.30).timeout
	get_tree().quit()

func _exit_tree()->void:
	if is_instance_valid(music):music.end_trip()
	if is_instance_valid(breath_player):breath_player.stop()
	if is_instance_valid(pulse_player):pulse_player.stop()
	if is_instance_valid(pole_stone_player):pole_stone_player.stop()
	if is_instance_valid(pole_dirt_player):pole_dirt_player.stop()

func _r1_snap(dir:String,file_name:String)->void:
	for i in range(6):await RenderingServer.frame_post_draw
	var path:=dir.path_join(file_name)
	var err:=get_viewport().get_texture().get_image().save_png(path)
	print("R1 SHOT ",path," result=",err)

func capture_r1_shots()->void:
	command("buy",{"id":"poles"})
	command("start",{})
	command("poles",{})
	command("poles",{})
	await get_tree().process_frame
	await get_tree().process_frame
	var p0:Vector2=scene.GATE-scene.FWD*6.
	progress=0.;core.state.distance=0.;core.state.hr=118.;core.state.hr_trend=0;core.state.exertion_strained=false
	active_landmark_id="gate";landmark_name="双裂岩门";landmark_alpha=1.;landmark_timer=3.
	read_weather(0.,0.);repaint()
	scene.player.position=scene.at(p0,.08);scene.player.rotation.y=0.
	scene.camera.look_at(Vector3(687.,285.9,-905.))
	scene.weather(.016,0.,.3,false)
	await _r1_snap(r1_shots_dir,"01-gate.png")

	var p_fork:Vector2=scene.main(226)
	progress=226.;core.state.distance=226.;core.state.hr=126.;core.state.hr_trend=0;core.state.exertion_strained=false
	active_landmark_id="fork";landmark_name="鞍部分岔";landmark_alpha=1.;landmark_timer=3.
	read_weather(226.,0.);repaint()
	scene.player.position=scene.at(p_fork,.08);scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.main(270).lerp(scene.lee[25],.45),1.5))
	scene.weather(.016,226.,.4,false)
	await _r1_snap(r1_shots_dir,"02-fork.png")

	var p_c1:Vector2=scene.main(282)
	progress=282.;core.state.distance=282.;core.state.hr=164.;core.state.hr_trend=1;core.state.exertion_strained=true
	data_env={"terrain":"scree","route_lee":false,"slope":.22,"wind_multiplier":1.35,"shelter":false,"can_pitch_tent":false,"visibility":180.,"move_mode":"fast"}
	landmark_alpha=0.;landmark_timer=0.
	read_weather(282.,0.);repaint()
	scene.player.position=scene.at(p_c1,.08);scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.main(315),1.5))
	scene.weather(.016,282.,.3,false)
	await _r1_snap(r1_shots_dir,"03-c1-scree.png")

	var p_c2:Vector2=scene.lee[100]
	progress=318.;core.state.distance=318.;core.state.hr=119.;core.state.hr_trend=-1;core.state.exertion_strained=false
	data_env={"terrain":"trail","route_lee":true,"slope":.10,"wind_multiplier":.36,"shelter":false,"can_pitch_tent":false,"visibility":180.,"move_mode":"walk"}
	read_weather(318.,0.);repaint()
	scene.player.position=scene.at(p_c2,.08);scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.lee[138],1.5))
	scene.weather(.016,318.,.3,true)
	await _r1_snap(r1_shots_dir,"04-c2-lee.png")

	var p_look:Vector2=scene.shift(408,-7.5)
	progress=408.;core.state.distance=408.;core.state.hr=104.;core.state.hr_trend=-1;core.state.exertion_strained=false
	active_landmark_id="pale_lookout";landmark_name="白裂石回望台";landmark_alpha=1.;landmark_timer=3.
	data_env={"terrain":"trail","route_lee":false,"slope":0.,"wind_multiplier":.41,"shelter":false,"can_pitch_tent":false,"visibility":180.,"move_mode":"idle"}
	read_weather(408.,0.);repaint()
	scene.player.position=scene.at(p_look,.08);scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.main(375).lerp(scene.lee[175],.5),1.0))
	scene.weather(.016,408.,7.5,false)
	await _r1_snap(r1_shots_dir,"05-lookback.png")

	var p_camp:Vector2=scene.shift(452,-1.0)
	progress=452.;core.state.distance=452.;core.state.hr=88.;core.state.hr_trend=-1;core.state.exertion_strained=false
	active_landmark_id="leeward_452";landmark_name="背风岩营位";landmark_alpha=1.;landmark_timer=3.
	data_env={"terrain":"trail","route_lee":false,"slope":0.,"wind_multiplier":.25,"shelter":true,"can_pitch_tent":true,"visibility":180.,"move_mode":"idle"}
	message="背风岩营位 · C 休息 · T 搭帐篷";msg_t=4.
	read_weather(452.,0.);repaint()
	scene.player.position=scene.at(p_camp,.08);scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.shift(455,5.2),1.3))
	scene.weather(.016,452.,2.5,false)
	await _r1_snap(r1_shots_dir,"06-shelter452.png")

	ui.set_overlay("pause")
	await _r1_snap(r1_shots_dir,"07-pause-opts.png")
	ui.set_overlay("pause")

	# 08: Looking down cleanly (boots + ground, zero jacket/pant clipping, both poles planted)
	scene.player.position=scene.at(scene.main(16),.08);scene.player.rotation.y=0.
	scene.camera.look_at(scene.at(scene.main(95),1.6))
	scene.camera.rotation=Vector3(-1.18,0.,0.)
	scene.camera.fov=53.
	if is_instance_valid(body_model):
		body_model.visible=true
		body_model.call("set_motion",0.,true)
	if is_instance_valid(hands):
		hands.lift=1.;hands.run_pose=0.;hands.moving=0.
		hands.update(.1,0.,-1.18,"idle",0.)
	get_tree().paused=true
	await _r1_snap(r1_shots_dir,"08-lookdown-clean.png")
	get_tree().paused=false

	# 09: Walking with dual trekking poles (left pushing back, right reaching forward to plant)
	if is_instance_valid(body_model):body_model.visible=false
	scene.camera.rotation=Vector3(-.10,0.,0.)
	scene.camera.fov=53.
	if is_instance_valid(hands):
		hands.lift=1.;hands.run_pose=0.;hands.moving=1.
		hands.update(.4,1.35,-.10,"walk",.65)
	get_tree().paused=true
	await _r1_snap(r1_shots_dir,"09-dual-poles-walk.png")
	get_tree().paused=false

	# 10: Running with Shift (both poles tucked back cleanly in trail-running pump pose)
	scene.camera.rotation=Vector3(-.06,0.,0.)
	scene.camera.fov=56.2
	if is_instance_valid(hands):
		hands.lift=1.;hands.run_pose=1.;hands.moving=1.
		hands.update(.4,2.05,-.06,"fast",1.2)
	get_tree().paused=true
	await _r1_snap(r1_shots_dir,"10-dual-poles-run.png")
	get_tree().paused=false

	light.visible=false
	scene.wind.stop();scene.ring.stop()
	if is_instance_valid(breath_player):breath_player.stop()
	if is_instance_valid(pulse_player):pulse_player.stop()
	if is_instance_valid(pole_stone_player):pole_stone_player.stop()
	if is_instance_valid(pole_dirt_player):pole_dirt_player.stop()
	await get_tree().create_timer(.25).timeout
	get_tree().quit()

func capture_item_shots()->void:
	ui.screen.select("full")
	ui.screen.select("prep")
	for extra:String in ["beanie","gloves","buff_gaiter","sunglasses","gaiters"]:
		core.buy(extra)
	repaint()
	await _r1_snap(item_shots_dir,"shop-apparel-8slots.png")
	ui.screen.select("group/2")
	await _r1_snap(item_shots_dir,"shop-camp.png")
	ui.screen.select("group/3")
	await _r1_snap(item_shots_dir,"shop-gear.png")
	ui.screen.select("group/4")
	await _r1_snap(item_shots_dir,"shop-meals-p1.png")
	ui.screen.select("page/next")
	await _r1_snap(item_shots_dir,"shop-meals-p2.png")
	ui.screen.select("group/5")
	await _r1_snap(item_shots_dir,"shop-drinks.png")
	ui.screen.select("group/6")
	await _r1_snap(item_shots_dir,"shop-medicine-p1.png")
	ui.screen.select("page/next")
	await _r1_snap(item_shots_dir,"shop-medicine-p2.png")
	ui.screen.select("group/0")
	for extra:String in ["stove_kit","sit_pad","whistle","pack_cover","cold_med","fever_patch","oxygen_can","fengyoujing","splint","huoxiang","maidong","instant_coffee","seaweed_soup","latiao","white_rabbit","laoganma"]:
		core.buy(extra)
	repaint()
	ui.screen.select("check")
	ui.screen.select("start")
	ui.set_overlay("bag")
	await _r1_snap(item_shots_dir,"backpack-expanded.png")
	ui.set_overlay("bag")
	light.visible=false
	scene.wind.stop();scene.ring.stop()
	if is_instance_valid(breath_player):breath_player.stop()
	if is_instance_valid(pulse_player):pulse_player.stop()
	if is_instance_valid(pole_stone_player):pole_stone_player.stop()
	if is_instance_valid(pole_dirt_player):pole_dirt_player.stop()
	await get_tree().create_timer(.25).timeout
	get_tree().quit()
