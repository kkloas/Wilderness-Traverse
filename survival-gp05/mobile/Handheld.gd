extends CanvasLayer

const PANEL=preload("res://mobile/TouchPanel.gd")
const BOOK=preload("res://mobile/Checkpoint.gd")
const KEYS:={"speed":KEY_SHIFT,"climb":KEY_SPACE,"brake":KEY_S,"use":KEY_E,"mount":KEY_B,
	"carry":KEY_V,"crouch":KEY_CTRL,"drink":KEY_1,"food":KEY_2,"coat":KEY_3,"lamp":KEY_F,
	"radio":KEY_U,"call":KEY_R,"wait":KEY_X,"tent":KEY_T,"sit":KEY_C,"pole":KEY_G}
const GRAPHICS:=["流畅","均衡","精细"]
var sim:Variant
var panel:Variant
var book:Variant
var fingers:Dictionary={}
var pressed:Dictionary={}
var stick:=Vector2.ZERO
var auto_walk:=false
var expanded:=false
var settings:=false:
	set(value):
		if value==settings:return
		settings=value
		sim.ui.screen.visible=not value
		if sim.phase=="title":sim.ui.veil.visible=value
var quality:=1
var fps:=30
var sensitivity:=1.
var context:=""
var elapsed:=0.
var redraw:=0.
var last_scene:=0
var notice:=""
var zoom:=1.
var original:=Transform2D()
var pinch:=0.
var paused_by_os:=false
var muted:=false
var toy:=OS.has_feature("web")

func _ready()->void:
	layer=30
	process_mode=Node.PROCESS_MODE_ALWAYS
	sim=get_parent()
	if not toy:
		RenderingServer.global_shader_parameter_set("handheld_output",true)
		book=BOOK.new(sim)
		get_tree().quit_on_go_back=false
		var profile:=ConfigFile.new()
		if profile.load("user://handheld.cfg")==OK:
			quality=clampi(int(profile.get_value("screen","grade",1)),0,2)
			fps=60 if profile.get_value("screen","fps",30)==60 else 30
			sensitivity=clampf(float(profile.get_value("screen","look",1.)),.6,1.6)
	else:quality=0
	panel=PANEL.new()
	panel.host=self
	add_child(panel)
	get_viewport().size_changed.connect(resize)
	resize()

func resize()->void:
	if not is_inside_tree() or not is_instance_valid(panel):return
	reset_touch()
	panel.layout()
	apply_quality()
	if zoom>1.:reset_zoom()

func apply_quality()->void:
	var view:=get_viewport()
	var size:Vector2=view.get_visible_rect().size
	if size.y<1.:return
	if not toy:
		Engine.max_fps=fps
		view.scaling_3d_scale=clampf(float([540,720,900][quality])/size.y,.25,1.)
		view.msaa_3d=Viewport.MSAA_2X if quality==2 else Viewport.MSAA_DISABLED
		RenderingServer.directional_shadow_atlas_set_size(1024 if quality==0 else 2048,true)
		view.mesh_lod_threshold=[3.,1.75,1.][quality]
	if not is_instance_valid(sim.scene):return
	var sun:Variant=sim.scene.sun
	if is_instance_valid(sun):
		if not sun.has_meta("original_range"):sun.set_meta("original_range",sun.directional_shadow_max_distance)
		sun.directional_shadow_max_distance=minf(float(sun.get_meta("original_range")),[38.,64.,105.][quality])
	# Only shorten small ground-cover batches. Distant tree masses and ridge meshes stay in view.
	for batch in sim.scene.find_children("*","MultiMeshInstance3D",true,false):
		var reach:float=batch.get_meta("original_range",batch.visibility_range_end)
		if reach>=30. and reach<=90.:
			batch.set_meta("original_range",reach)
			batch.visibility_range_end=reach*[.68,.86,1.][quality]

func preferences()->void:
	apply_quality()
	if toy:return
	var config:=ConfigFile.new()
	config.set_value("screen","grade",quality)
	config.set_value("screen","fps",fps)
	config.set_value("screen","look",sensitivity)
	config.save("user://handheld.cfg")

func _notification(what:int)->void:
	if not is_node_ready() or not is_instance_valid(sim):return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:back()
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		reset_touch()
		if sim.phase=="play" and not get_node("/root/Campaign").switching:
			if not toy:book.save()
			if sim.overlay=="":sim.ui.set_overlay("pause")
		if not paused_by_os:
			paused_by_os=true
			muted=AudioServer.is_bus_mute(0)
			AudioServer.set_bus_mute(0,true)
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		if paused_by_os:
			paused_by_os=false
			AudioServer.set_bus_mute(0,muted)

func back()->void:
	reset_touch()
	if settings:settings=false
	elif expanded:expanded=false
	elif zoom>1.:reset_zoom()
	elif sim.phase=="play":
		if sim.discoveries.card!="":sim.discoveries.close()
		else:sim.ui.set_overlay("pause" if sim.overlay=="" else sim.overlay)
	elif sim.phase in ["brief","prep","check"]:
		sim.command({"brief":"title","prep":"brief","check":"prep"}[sim.phase],{})
	elif sim.phase=="result":sim.command("restart",{})
	panel.queue_redraw()

func _process(dt:float)->void:
	if not is_instance_valid(sim.ui):return
	var identity:int=sim.scene.get_instance_id() if is_instance_valid(sim.scene) else 0
	if identity!=last_scene:
		last_scene=identity
		if identity:apply_quality()
	var state:String=sim.phase+"/"+sim.overlay+"/"+str(sim.chapter_id)+"/"+sim.bike.mode
	if state!=context:
		reset_touch()
		reset_zoom()
		settings=false
		panel.sound=false
		expanded=false
		notice=""
		panel.hits.clear()
		panel.queue_redraw()
		if not toy:
			if sim.phase=="result" and not context.begins_with("result/"):book.finish()
			if sim.phase=="play" and (not context.begins_with("play/") or context.get_slice("/",2)!=str(sim.chapter_id)):elapsed=18.
			if sim.overlay=="pause":save_now()
		context=state
	if sim.phase=="play" and sim.overlay=="" and not get_tree().paused:
		# A vault commits to a landing, not to walking over its far edge.
		# Keep a held stick live, but drop cruise before a high step ends.
		var climb:Variant=sim.trail.climb
		if auto_walk and (sim.trail.falling>0. or sim.trail.slide or sim.core.state.down or (climb!=null and climb.active and climb.height>.35)):
			auto_walk=false
			sync_keys()
		if not toy:
			elapsed+=dt
			if elapsed>=20.:
				if book.save():elapsed=0.
				else:elapsed=18.
		redraw+=dt
		if redraw>.05:
			panel.queue_redraw()
			redraw=0.
	if paused_by_os and sim.phase=="play" and sim.overlay=="":sim.ui.set_overlay("pause")
	if not toy and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func save_now()->bool:
	if book.save():
		notice="行程已保存"
		elapsed=0.
		return true
	notice="请在站稳并完成手上动作后保存"
	return false

func reset_touch()->void:
	fingers.clear()
	stick=Vector2.ZERO
	auto_walk=false
	pinch=0.
	sync_keys()

func key(code:int,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func sync_keys()->void:
	var held:Dictionary={}
	if auto_walk:held[KEY_W]=true
	for finger in fingers.values():
		var action:String=finger.action
		if action=="stick":
			if stick.x>.34:held[KEY_D]=true
			if stick.x<-.34:held[KEY_A]=true
			if stick.y<-.23:held[KEY_W]=true
			if stick.y>.34:held[KEY_S]=true
		elif KEYS.has(action):held[KEYS[action]]=true
	if held.has(KEY_S):held.erase(KEY_W)
	for code in pressed:
		if not held.has(code):key(code,false)
	for code in held:
		if not pressed.has(code):key(code,true)
	pressed=held

func steer(point:Vector2)->void:
	var delta:Vector2=(point-panel.base)/113.
	stick=delta.limit_length()
	auto_walk=delta.y< -1.35 and absf(delta.x)<.65
	sync_keys()

func _input(event:InputEvent)->void:
	if not is_instance_valid(sim.ui):return
	if sim.phase=="result":
		if not toy and event is InputEventScreenTouch:
			get_viewport().set_input_as_handled()
			if event.pressed:
				for button in sim.ui.root.find_children("*","Button",true,false):
					var local:Vector2=button.get_global_transform_with_canvas().affine_inverse()*event.position
					if button.is_visible_in_tree() and Rect2(Vector2.ZERO,button.size).has_point(local):
						button.pressed.emit()
						break
		return
	if event is InputEventMouse and (event.device==InputEvent.DEVICE_ID_EMULATION or not toy):
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):return
	get_viewport().set_input_as_handled()
	var id:int=event.index
	var pos:Vector2=event.position
	var point:Vector2=panel.get_global_transform_with_canvas().affine_inverse()*pos
	if event is InputEventScreenTouch:
		if event.pressed:begin(id,point,pos)
		elif fingers.has(id):
			var finger:Dictionary=fingers[id]
			fingers.erase(id)
			if finger.action=="stick":stick=Vector2.ZERO
			if finger.action=="menu" and not event.canceled and not finger.moved and pinch==0.:
				var field:Variant=sim.ui.screen
				var local:Vector2=field.get_global_transform_with_canvas().affine_inverse()*pos
				var op:String=menu_target(field,local)
				if op!="" and op==finger.target and op!="rotate":field.select(op)
			if event.canceled:auto_walk=false
			if fingers.is_empty():pinch=0.
			sync_keys()
	elif fingers.has(id):drag(id,point,pos)
	panel.queue_redraw()

func menu_target(field:Variant,local:Vector2)->String:
	var exact:String=field.locate(local)
	if exact!="":return exact
	var best:=12.
	var closest:=""
	for hit in field.hits:
		var rect:Rect2=hit[0]
		var d:=local.distance_to(local.clamp(rect.position,rect.end))
		if d<best:
			best=d
			closest=hit[1]
	return closest

func begin(id:int,p:Vector2,pos:Vector2)->void:
	var action:String=panel.pick(p)
	var target:=""
	if action=="":
		if settings or sim.overlay=="pause":return
		if sim.phase=="play" and sim.overlay=="":
			if expanded:
				expanded=false
				return
			if sim.discoveries.card!="":
				sim.discoveries.close()
				return
			if p.distance_to(panel.base)<168. and not owns("stick"):action="stick"
			elif not owns("look"):action="look"
			else:return
		elif sim.phase in ["title","brief","prep","check"] or sim.overlay in ["bag","map","profile"]:
			var field:Variant=sim.ui.screen
			action="menu"
			target=menu_target(field,field.get_global_transform_with_canvas().affine_inverse()*pos)
		else:return
	if action=="stick" or action=="brake":auto_walk=false
	fingers[id]={"action":action,"at":p,"start":p,"moved":false,"target":target,"pos":pos}
	if action=="stick":steer(p)
	elif action=="menu" and fingers.size()==2:
		var pair:=fingers.values()
		pinch=maxf(10.,pair[0].pos.distance_to(pair[1].pos))
		for finger in pair:finger.moved=true
	elif KEYS.has(action):sync_keys()
	elif not action in ["menu","look"]:activate(action)

func owns(action:String)->bool:
	for finger in fingers.values():
		if finger.action==action:return true
	return false

func drag(id:int,p:Vector2,pos:Vector2)->void:
	var finger:Dictionary=fingers[id]
	var delta:Vector2=p-finger.at
	var motion:Vector2=pos-finger.pos
	finger.at=p
	finger.pos=pos
	if finger.start.distance_to(p)>15.:finger.moved=true
	match finger.action:
		"stick":steer(p)
		"look":
			if sim.phase!="play" or sim.overlay!="" or not is_instance_valid(sim.scene):return
			var stage:Variant=sim.scene
			stage.player.rotation.y-=delta.x*.0035*sensitivity
			stage.camera.rotation.x=clampf(stage.camera.rotation.x-delta.y*.003*sensitivity,-1.38,1.38)
		"menu":
			if sim.overlay=="map" or sim.phase in ["prep","brief","check"] or sim.overlay in ["bag","profile"]:
				if fingers.size()==2 and pinch>0.:
					var pair:=fingers.values()
					var dist:=maxf(10.,pair[0].pos.distance_to(pair[1].pos))
					magnify((pair[0].pos+pair[1].pos)*.5,dist/pinch,motion*.5)
					pinch=dist
				elif zoom>1. and finger.moved:magnify(pos,1.,motion)
				elif finger.target=="rotate" and sim.phase=="prep":sim.ui.hiker.rotation.y+=delta.x*.011

func magnify(center:Vector2,factor:float,motion:Vector2)->void:
	var field:Variant=sim.ui.screen
	if zoom==1.:original=field.get_transform()
	var next:=clampf(zoom*factor,1.,2.8)
	var anchor:Vector2=center+(field.position-center)*(next/zoom)+motion
	zoom=next
	if zoom<=1.01:
		reset_zoom()
		return
	field.scale=original.get_scale()*zoom
	var extent:Vector2=get_viewport().get_visible_rect().size
	var span:Vector2=extent-field.size*field.scale
	field.position=anchor.clamp(span.min(span*.5),span.max(span*.5))

func reset_zoom()->void:
	if zoom!=1. and is_instance_valid(sim.ui):sim.ui.screen.layout()
	zoom=1.

func activate(op:String)->void:
	match op:
		"bag","map","profile","pause":
			reset_touch()
			sim.ui.set_overlay(op)
		"back":back()
		"more":expanded=not expanded
		"options":
			panel.sound=false
			settings=not settings
		"display_tab","sound_tab":panel.sound=op=="sound_tab"
		"zoom":reset_zoom()
		"auto":
			auto_walk=not auto_walk
			sync_keys()
		"grade":
			quality=(quality+1)%3
			preferences()
		"fps":
			fps=30 if fps==60 else 60
			preferences()
		"lookspeed":
			sensitivity=.6 if sensitivity>=1.59 else sensitivity+.2
			preferences()
		"music":sim.music.toggle()
		"next":sim.music.advance(1)
		"volume":sim.music.set_level(0. if sim.music.level>=.99 else minf(1.,sim.music.level+.2))
		"foley","ambience","voice":
			var mix:Variant=sim.audio_mix
			var value:float=mix.channel_levels[op]
			mix.set_channel_level(op,0. if value>=.99 else minf(1.,value+.2))
		"save":save_now()
		"hike","bike":
			reset_touch()
			book.resume(op)
		"exit":
			if not toy:save_now()
			sim.command("restart",{})
		"unstuck","toggle_effects","toggle_bob","toggle_progress","toggle_pulse":sim.command(op,{})

func brief()->Array:
	return [
		["移动与平衡",[[["左摇杆"],"前后移动 / 左右纠偏"],[["右侧滑动"],"转向与俯仰"],[["上推越界"],"持续前行 / 轻触摇杆停止"],[["上推","攀爬"],"按住翻越 / 岩沿按住下行"]]],
		["随行与查图",[[["背包"],"装备与护理"],[["状态"],"伤情与求救"],[["双指缩放"],"放大地图与行装 / 单指平移"],[["更多"],"喝水 / 进食 / 换装 / 手杖"]]],
		["营地与随身工具",[[["互动"],"搜寻与拾取"],[["加速"],"轻按慢跑 / 长按冲刺"],[["更多","扎营"],"搭帐篷或休整"],[["更多","信号"],"按住举高手机"],[["更多","呼救"],"点按喊话 / 长按求救"],[["暂停"],"画面与音量 / 脱困"]]]
	]

func label(txt:String)->String:
	if txt.begins_with("靠近金圈按 E 打卡"):return "靠近金圈点互动打卡, 带微单可拍照减压."
	if txt.begins_with("失衡时松开 Shift"):return "按箭头推摇杆, 或停步, 骑行时可按住刹车. 滑落时按住撑住并左右纠偏."
	if txt.contains("Enter"):return txt.replace("Enter","").strip_edges()
	if txt=="山地车  B 上下车 / S 刹车 / V 推车与扛车 / E 停放":return "山地车  上推骑行 / 左右转向 / 轻点小跳 / 长按抬轮"
	if txt=="按住 R 确认出发可演练救援":return "双指缩放可查看行装细节"
	if txt.begins_with("B 下车"):return "点骑行召回, 点下车步行"
	if txt.begins_with("B 上下车"):return "互动推车或停放 / 更多可扛车"
	if txt.begins_with("返回穿越"):return "返回穿越"
	if txt.begins_with("Space "):return ""
	if txt.contains("Tab") or txt.contains("Shift") or txt.contains("WASD") or txt.contains("按 R") or txt.contains(" U") or txt.contains(" X") or txt.begins_with("R ") or txt.contains("按 F") or txt.contains("按 T"):
		return txt.replace("WASD","摇杆").replace("Shift","加速").replace("Tab","").replace("按 R ","按呼救 ").replace("R  ","呼救  ").replace(" U "," 信号 ").replace(" X "," 等待 ").replace("按 F","点头灯").replace("按 T","点扎营").replace("按住 S","下推摇杆").replace("A / D","左右").replace("按  打开","点开")
	return txt

func instruction(txt:String)->String:
	if txt.begins_with("W 踩踏"):return "上推摇杆踩踏 / 长按加速 / 按住刹车减速"
	if txt=="S 刹车 / B 下车":return "按住刹车减速 / 轻点下车"
	if txt.begins_with("下坡  /  连点 S"):return "下坡  /  轻点刹车稳车, 按住刹停"
	if txt.begins_with("上坡  /  连踩 W"):return "上坡  /  连续上推摇杆发力, 左右轻推扶正"
	if txt.begins_with("车上休息  /"):return "车上休息  /  体力回到 15 后松开摇杆再上推"
	if txt.begins_with("无法继续踩踏"):return "无法继续踩踏 / 按住刹车停稳"
	if txt.begins_with("轻点反侧"):return "按箭头轻推摇杆扶正, 也可以按住刹车减速."
	if txt.begins_with("松开 Shift, 停下"):return "按箭头横推摇杆, 或停下站稳. 直下湿坡前先蹲行."
	if txt.begins_with("失足滑坠"):return "正在滑落  /  按住撑住减速, 左右推摇杆纠偏"
	if txt.contains("空格 + W"):return "上推并按住攀爬 / 手脚并用"
	if txt.begins_with("M 导航"):return "左侧移动 / 右侧滑动看路 / 摇杆上推越过箭头可持续前行"
	if txt.begins_with("沿路看风景"):return "上推骑行, 左右转向. 轻点小跳, 按住抬轮. 下车后可召回."
	if txt.begins_with("B 上车"):return "轻点骑行上车, 互动推车, 更多可扛车"
	if txt.begins_with("B 召回"):return "轻点骑行召回单车 / 上推并按住攀爬可攀岩"
	for pair in [["W + 空格","上推并按住攀爬"],["W+空格","上推并按住攀爬"],["按两次 E","点两次互动"],["Backspace","暂停页脱困"],["空格","攀爬"],["Ctrl","蹲行"],["Shift","加速"],["Tab","背包"],["Esc","暂停"],["A / D","左右"],["A D","左右"],[" E"," 互动"],[" F"," 灯"],[" U"," 信号"],[" B"," 骑行"],[" M"," 地图"],[" I"," 状态"],[" S"," 刹车"],[" R"," 呼救"]]:
		txt=txt.replace(pair[0],pair[1])
	if txt.length()>=2 and txt[1]==" " and txt[0] in ["E","M","B","R","C","T","G","V","U","I","F"]:
		txt=txt.substr(2)
	return txt
