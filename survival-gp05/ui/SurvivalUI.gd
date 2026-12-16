extends CanvasLayer
signal command(action:String,payload:Dictionary)
var view:Dictionary={}
var phase:="prep"
var overlay:=""
var root:Control
var panel:VBoxContainer
const WEATHER_CN={"clear":"晴","cloudy":"阴","overcast":"阴","fog":"雾","wind":"强风","rain":"雨","snow":"雪","sunny":"晴"}
var hiker:Node3D
var palette:=Color("#f3efe2")
var ui_font:=SystemFont.new()
var ui_bold:=SystemFont.new()
var ui_serif:=SystemFont.new()
var tex_light:Texture2D
var tex_amber:Texture2D
var tex_div:Texture2D

var screen:Variant
var veil:ColorRect

func _style(bg:Color,border:Color,edge:int=1)->StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=bg
	st.border_color=border
	st.set_border_width_all(edge)
	st.set_corner_radius_all(5)
	st.content_margin_left=12
	st.content_margin_right=12
	return st

func _brush_style(tex:Texture2D,tint:Color=Color.WHITE)->StyleBoxTexture:
	var st:=StyleBoxTexture.new()
	st.texture=tex
	st.modulate_color=tint
	st.content_margin_left=16
	st.content_margin_right=16
	st.content_margin_top=8
	st.content_margin_bottom=8
	return st

func _ghost_style(edge_bottom:Color=Color.TRANSPARENT)->StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=Color.TRANSPARENT
	st.border_color=edge_bottom
	st.border_width_bottom=1 if edge_bottom.a>0.01 else 0
	st.content_margin_left=12
	st.content_margin_right=12
	st.content_margin_top=6
	st.content_margin_bottom=6
	return st

func _kicker(box:Container,copy:String)->Label:
	var l:=_label(box,copy,13)
	l.add_theme_color_override("font_color",Color("#d8a657"))
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _rule(box:Container)->void:
	if tex_div!=null:
		var tr:=TextureRect.new()
		tr.texture=tex_div
		tr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode=TextureRect.STRETCH_SCALE
		tr.custom_minimum_size=Vector2(0,4)
		tr.modulate=Color("#e7e1cc66")
		tr.mouse_filter=Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)
		return
	var line:=ColorRect.new()
	line.color=Color("#e7e1cc28")
	line.custom_minimum_size.y=1.
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(line)

func _dress_button(button:Button,primary:bool=false)->void:
	if primary and tex_amber!=null:
		button.add_theme_stylebox_override("normal",_brush_style(tex_amber,Color(1.,1.,1.,.90)))
		button.add_theme_stylebox_override("hover",_brush_style(tex_amber,Color(1.12,1.06,1.,1.)))
		button.add_theme_stylebox_override("pressed",_brush_style(tex_amber,Color(.85,.82,.78,1.)))
		button.add_theme_stylebox_override("disabled",_brush_style(tex_amber,Color(1.,1.,1.,.32)))
		button.add_theme_stylebox_override("focus",_brush_style(tex_amber,Color(1.08,1.04,1.,1.)))
		button.add_theme_color_override("font_color",Color("#f3efe2"))
		button.add_theme_color_override("font_hover_color",Color("#ffffff"))
		button.add_theme_color_override("font_focus_color",Color("#ffffff"))
		button.add_theme_color_override("font_pressed_color",Color("#ffe7cc"))
		button.add_theme_color_override("font_disabled_color",Color("#7a8688"))
		button.add_theme_font_override("font",ui_serif)
		button.custom_minimum_size.y=48
		return
	button.add_theme_stylebox_override("normal",_ghost_style(Color("#e7e1cc38")))
	if tex_light!=null:
		button.add_theme_stylebox_override("hover",_brush_style(tex_light,Color(1.,1.,1.,.88)))
		button.add_theme_stylebox_override("pressed",_brush_style(tex_light,Color(.92,.88,.82,.95)))
		button.add_theme_stylebox_override("focus",_brush_style(tex_light,Color(1.,1.,1.,.78)))
		button.add_theme_color_override("font_hover_color",Color("#111b1e"))
		button.add_theme_color_override("font_focus_color",Color("#111b1e"))
		button.add_theme_color_override("font_pressed_color",Color("#111b1e"))
	else:
		button.add_theme_stylebox_override("hover",_style(Color("#e7e1cc22"),Color("#d8a657")))
		button.add_theme_color_override("font_hover_color",Color("#f3efe2"))
	button.add_theme_stylebox_override("disabled",_ghost_style(Color.TRANSPARENT))
	button.add_theme_color_override("font_color",Color("#f3efe2"))
	button.add_theme_color_override("font_disabled_color",Color("#6b7c7e"))
	button.add_theme_font_override("font",ui_serif if primary else ui_bold)
	button.custom_minimum_size.y=38


func _ready()->void:
	for f in [ui_font,ui_bold]:
		f.font_names=["Noto Sans SC","MiSans","DengXian","Microsoft YaHei UI","Arial"]
		f.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	ui_bold.font_weight=700
	ui_serif.font_names=["Noto Serif SC","STZhongsong","STSong","SimSun"]
	ui_serif.font_weight=600
	ui_serif.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	tex_light=load("res://ui/assets/brush_focus_light.png")
	tex_amber=load("res://ui/assets/brush_focus_amber.png")
	tex_div=load("res://ui/assets/brush_divider.png")
	layer=12
	process_mode=Node.PROCESS_MODE_ALWAYS
	veil=ColorRect.new()
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader:=Shader.new()
	shader.code="""
shader_type canvas_item;
uniform sampler2D scene_tex : hint_screen_texture, filter_linear_mipmap;
uniform float darkness = 0.0;
void fragment(){
	vec3 sky = textureLod(scene_tex,SCREEN_UV,3.4).rgb;
	float lum = dot(sky,vec3(0.299,0.587,0.114));
	vec3 cool = mix(sky,vec3(lum),0.62)*vec3(.84,.96,1.02);
	cool = mix(cool,vec3(.42,.50,.52),.20);
	float vig = smoothstep(0.28, 1.05, length(SCREEN_UV - vec2(0.5)) * 1.35);
	float grain = (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.022;
	vec3 base = mix(cool, vec3(.024,.044,.052), clamp(darkness + vig * 0.24, 0.0, 0.94));
	COLOR = vec4(base + grain, 1.0);
}
"""
	var sm:=ShaderMaterial.new()
	sm.shader=shader
	veil.material=sm
	screen=preload("res://ui/Field.gd").new()
	screen.ui=self
	add_child(screen)
	root=Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _screen(mode:String)->void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	panel=null
	veil.visible=mode!="hud"
	veil.material.set_shader_parameter("darkness",0. if mode=="prep" else .69)
	screen.set_screen(mode)

func _ghost_card(area:Vector4)->VBoxContainer:
	var shell:=PanelContainer.new()
	root.add_child(shell)
	shell.anchor_left=area.x; shell.anchor_top=area.y
	shell.anchor_right=area.z; shell.anchor_bottom=area.w
	var st:=StyleBoxEmpty.new()
	st.content_margin_left=12.0; st.content_margin_top=10.0
	st.content_margin_right=12.0; st.content_margin_bottom=10.0
	shell.add_theme_stylebox_override("panel",st)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",11)
	shell.add_child(box)
	return box

func _card(area:Vector4)->VBoxContainer:
	return _ghost_card(area)

func _label(box:Container,caption:String,size:int=20)->Label:
	var lbl:=Label.new()
	lbl.text=caption
	lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font",ui_serif if size>22 else (ui_bold if size>20 else ui_font))
	lbl.add_theme_font_size_override("font_size",size)
	lbl.add_theme_color_override("font_color",palette if size>20 else Color("#d7e0dc"))
	lbl.add_theme_color_override("font_shadow_color",Color("#050a0ca0"))
	lbl.add_theme_constant_override("shadow_offset_x",1)
	lbl.add_theme_constant_override("shadow_offset_y",2)
	box.add_child(lbl)
	return lbl

func _btn(box:Container,caption:String,action:String,payload:Dictionary={})->Button:
	var button:=Button.new()
	button.text=caption
	button.add_theme_font_size_override("font_size",16)
	_dress_button(button,action=="start")
	box.add_child(button)
	button.pressed.connect(func()->void:command.emit(action,payload))
	return button

func _list(parent:VBoxContainer)->VBoxContainer:
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	parent.add_child(scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func show_front(page:String,data:Dictionary)->void:
	phase=page;view=data;overlay=""
	_screen(page)
	veil.visible=false

func show_prep(data:Dictionary)->void:
	phase="prep"
	view=data
	_screen("prep")
	refresh(view)

func studio(host:Node)->SubViewport:
	var vp:=SubViewport.new()
	vp.size=Vector2i(990,1080)
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_4X
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	hiker=preload("res://characters/Hiker.gd").new()
	vp.add_child(hiker)
	hiker.rotation.y=-.49
	var camera:=Camera3D.new()
	vp.add_child(camera)
	camera.position=Vector3(0,1.24,-3.9)
	camera.fov=31.5
	camera.look_at(Vector3(0,.93,0))
	camera.make_current()
	var atmosphere:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#46504b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#cbd7cf")
	env.ambient_light_energy=.67
	atmosphere.environment=env
	vp.add_child(atmosphere)
	var shadow:=MeshInstance3D.new()
	var shadow_plane:=PlaneMesh.new()
	shadow_plane.size=Vector2(1.6,1.55)
	shadow.mesh=shadow_plane
	shadow.position=Vector3(0,.012,0)
	var shadow_shader:=Shader.new()
	shadow_shader.code="shader_type spatial; render_mode unshaded, cull_disabled, blend_mix, depth_draw_never; void fragment() { float r=length((UV-vec2(0.5))*vec2(2.0,2.45)); ALBEDO=vec3(0.001,0.003,0.002); ALPHA=(1.0-smoothstep(0.08,0.89,r))*0.74; }"
	var contact:=ShaderMaterial.new()
	contact.shader=shadow_shader
	shadow.material_override=contact
	vp.add_child(shadow)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-38,142,0)
	light.light_energy=1.15
	light.shadow_enabled=true
	light.directional_shadow_max_distance=6.
	light.shadow_bias=.024
	light.shadow_normal_bias=.42
	light.light_color=Color("#efe2c8")
	vp.add_child(light)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-21,-46,0)
	fill.light_energy=2.05
	fill.light_color=Color("#b4cbd3")
	vp.add_child(fill)

	return vp

func _preview(box:VBoxContainer)->void:
	var container:=SubViewportContainer.new()
	container.stretch=true
	container.size_flags_vertical=Control.SIZE_EXPAND_FILL
	container.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(container)
	studio(container)
	refresh(view)
	var turnbar:=HBoxContainer.new()
	turnbar.alignment=BoxContainer.ALIGNMENT_CENTER
	box.add_child(turnbar)
	for side:int in [-1,1]:
		var b:=Button.new()
		b.text="向左转" if side<0 else "向右转"
		b.tooltip_text="旋转预览, 查看背包与装备"
		_dress_button(b)
		turnbar.add_child(b)
		b.pressed.connect(_rotate_preview.bind(weakref(hiker),side))

func _rotate_preview(ref:WeakRef,side:int)->void:
	var subject:Variant=ref.get_ref()
	if is_instance_valid(subject):subject.rotation.y+=float(side)*PI/6.


func show_play()->void:
	phase="play"
	overlay=""
	_screen("hud")

func _compare(id:String,action:String)->void:
	screen.select("pick/"+id)
	screen.hover=action
	screen.select("zoom")

func _default_compare()->void:
	screen.hover=""
	if screen.zoom:screen.select("zoom")

func _protection(worn:Dictionary)->Vector3:
	var p:=Vector3(.30,0.,0.)
	var wind_bonus:=0.
	var catalog:Dictionary=view.get("catalog",{})
	for id in worn.values():
		var effects:Dictionary=catalog.get(id,{}).get("effects",{})
		p.x+=float(effects.get("heat",0.))
		p.y=maxf(p.y,float(effects.get("wind",0.)))
		wind_bonus+=float(effects.get("wind_bonus",0.))
		p.z=maxf(p.z,float(effects.get("rain",0.)))
	p.y=minf(.92,p.y+wind_bonus)
	return p

func _benefit(item:Dictionary)->String:
	var e:Dictionary=item.get("effects",{})
	var parts:=PackedStringArray()
	if e.has("heat"):parts.append("保暖 +%.2f"%float(e.heat))
	if e.has("wind"):parts.append("防风 %.0f%%"%(float(e.wind)*100.))
	if e.has("wind_bonus"):parts.append("防风累加 +%.0f%%"%(float(e.wind_bonus)*100.))
	if e.has("grip_bonus"):parts.append("抓持稳度 +%.0f%%"%(float(e.grip_bonus)*100.))
	if e.has("rain"):parts.append("防雨 %.0f%%"%(float(e.rain)*100.))
	if e.has("fragile_wind"):parts.append("风≥%.0fm/s易吹破"%float(e.fragile_wind))
	if e.has("wind_drag"):parts.append("强风降速 %.0f%%"%(float(e.wind_drag)*100.))
	if e.has("glare_shield"):parts.append("强光大风减乏10%/减压20%")
	if e.has("rest_heat"):parts.append("铺开后休息保暖 +%.2f"%float(e.rest_heat))
	if e.has("energy"):parts.append("能量 +%d"%int(e.energy))
	if e.has("hydration"):parts.append("水分 +%d"%int(e.hydration))
	if e.has("hydration_cost"):parts.append("水分 -%d"%int(e.hydration_cost))
	if e.has("stamina_boost"):parts.append("体力 +%d"%int(e.stamina_boost))
	if e.has("fatigue_relief"):parts.append("疲劳 -%d"%int(e.fatigue_relief))
	if e.has("warm_instant"):parts.append("体温 +%.1f°C"%float(e.warm_instant))
	if e.has("stress_relief"):parts.append("压力 -%d"%int(e.stress_relief))
	if e.has("satiety_sec"):parts.append("耐饿降耗 %d分"%roundi(float(e.satiety_sec)/60.))
	if e.has("electrolyte_sec"):parts.append("加速恢复 %d分"%roundi(float(e.electrolyte_sec)/60.))
	if e.has("painkiller_sec"):parts.append("止痛减惩 %d分"%roundi(float(e.painkiller_sec)/60.))
	if e.has("warmer_sec"):parts.append("贴身保暖/护电 %d分"%roundi(float(e.warmer_sec)/60.))
	if e.has("foot_warmer_sec"):parts.append("足底保暖/抗湿冷 %d分"%roundi(float(e.foot_warmer_sec)/60.))
	if e.has("caffeine_sec"):parts.append("提神但拉高心率 %d分"%roundi(float(e.caffeine_sec)/60.))
	if e.has("altitude_sec"):parts.append("压制高反心率 %d分"%roundi(float(e.altitude_sec)/60.))
	if e.has("fever_sec"):parts.append("退热护水稳恢复 %d分"%roundi(float(e.fever_sec)/60.))
	if e.has("blister_sec"):parts.append("防磨护足 %d分"%roundi(float(e.blister_sec)/60.))
	if e.has("cold_relief"):parts.append("寒症缓解 -%d"%int(e.cold_relief))
	if e.has("fever_relief"):parts.append("速压退热 -%d"%int(e.fever_relief))
	if e.has("oxygen_dizzy"):parts.append("急降高反眩晕 -%d"%int(e.oxygen_dizzy))
	if e.has("dizzy_relief"):parts.append("缓解眩晕 -%d"%int(e.dizzy_relief))
	if e.has("splint_fix"):parts.append("骨折/扭伤稳固 · 休整加速恢复")
	if e.has("noodle_hot"):parts.append("配保温杯/炉头热泡+42能+0.55°C")
	if e.has("rice_hot"):parts.append("配保温杯/炉头热水可焖熟热吃")
	if e.has("soup_hot"):parts.append("配热水冲出热汤+0.4°C")
	if e.has("coffee_hot"):parts.append("配热水冲服更醒脑暖胃")
	if e.has("chili_sauce"):parts.append("配面/馕/干粮自动增温解压")
	if e.has("freeze_temp"):parts.append("低于%.0f°C冻硬减效"%float(e.freeze_temp))
	if e.has("never_freezes"):parts.append("低温不冻硬")
	if e.has("fragile_crush"):parts.append("滑倒会压烂")
	if e.has("cold_chill"):parts.append("低温饮用微凉胃")
	if e.has("stove"):parts.append("营地/背风处煮热食 · 休整保暖")
	if e.has("rescue_boost"):parts.append("呼救定位时长 -%.0f%%"%(float(e.rescue_boost)*100.))
	if e.has("pack_rain_cut"):parts.append("防雨-25% · 护电防压烂圣女果")
	if e.has("filter_water"):parts.append("水源处/雨雪天可滤水+28水分")
	if e.has("lnt_pack"):parts.append("防雨护电 · 带走垃圾结算加分")
	if e.has("sprain_spray"):parts.append("镇痛并加快休息恢复 / 失足风险 -%d"%int(e.get("risk_relief",0)))
	if e.has("light_heal"):parts.append("临时固定 / 生命 +8")
	if e.has("dry_wetness"):parts.append("湿度 -%d%%"%roundi(float(e.dry_wetness)*100.))
	if e.has("slope_relief"):parts.append("上坡负担 -%.0f%%"%(float(e.slope_relief)*100.))
	if e.has("ice_grip"):parts.append("雪/湿岩防滑 -%.0f%%"%(float(e.ice_grip)*100.))
	if e.has("wet_cut"):parts.append("防淋湿 -%.0f%%"%(float(e.wet_cut)*100.))
	if e.has("scree_grip"):parts.append("碎石/雪防滑 -%.0f%%"%(float(e.scree_grip)*100.))
	if e.has("stability"):parts.append("徒步风险系数   单杖 -20%   双杖 -40%")
	if e.has("shelter"):parts.append("扎营避风雨 · 须在营地且风力适宜")
	if e.has("ride"):parts.append("骑行 / 推行 / 扛车 / 原地停放")
	if e.has("backup"):parts.append("手机电量 +%d%% · 限一次"%int(e.backup))
	if e.has("light"):parts.append("夜路照明")
	if e.has("analog"):parts.append("无需电量 · 依据地标辨路")
	if e.has("heal"):parts.append("恢复生命并固定, 休息加快恢复")
	if e.has("fake_membrane"):parts.append("标称暴雨级压胶 · 网红拼色")
	if e.has("ul_totem"):parts.append("怒省 3.5g · 心理减压")
	if e.has("emergency_paste"):parts.append("绝境无粮可挤3口续命")
	if e.has("cheap_backup"):parts.append("常温+25% / 低温易罢工")
	if e.has("camera_photo"):parts.append("观景点打卡减压 -28")
	if e.has("umbrella_rain"):parts.append("防雨 55% · 风≥7m/s吹翻")
	if e.has("fragile_melon"):parts.append("摔跤必碎湿衣")
	if e.has("chair_rest"):parts.append("坐休回体+35% · 双倍减压")
	return "   ".join(parts)


func refresh(data:Dictionary)->void:
	view=data
	screen.update_state(view)
	if is_instance_valid(hiker) and hiker.has_method("set_loadout"):
		var clothes:Dictionary=view.get("equipped",{})
		var goods:Dictionary=view.get("inventory",{})
		var chosen:=str(view.get("character","balanced"))
		var sig:=str([chosen,clothes,goods])
		if hiker.get_meta("signature","")!=sig:
			hiker.set_meta("signature",sig)
			hiker.call("set_loadout",chosen,clothes,goods)

func _weather(value:Variant)->String:
	if value is Dictionary:
		if value.has("label") or value.has("name"):return str(value.get("label",value.get("name","")))
		if value.has("front"):return "%s → %s" % [_weather(str(value.get("first",value.get("current","")))),_weather(str(value.front))]
		if value.has("id"):return _weather(str(value.id))
	if value is String and not value.is_empty():return str(WEATHER_CN.get(value,value))
	return "关注云层与迎风坡"


func _stat_cell(grid:GridContainer,kicker_txt:String,val_txt:String,accent_col:Color=Color("#f3efe2"))->void:
	var box:=PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var st:=StyleBoxFlat.new()
	st.bg_color=Color("#0a131744")
	st.border_color=Color("#e7e1cc38")
	st.border_width_top=1
	st.content_margin_left=10
	st.content_margin_right=10
	st.content_margin_top=8
	st.content_margin_bottom=8
	box.add_theme_stylebox_override("panel",st)
	grid.add_child(box)
	var vb:=VBoxContainer.new()
	vb.add_theme_constant_override("separation",2)
	box.add_child(vb)
	var k:=_label(vb,kicker_txt,12)
	k.add_theme_color_override("font_color",Color("#a4b4b5"))
	var v:=_label(vb,val_txt,23)
	v.add_theme_font_override("font",ui_bold)
	v.add_theme_color_override("font_color",accent_col)

func music_panel()->void:
	var music:Variant=get_node("/root/Scenario").music
	if not is_instance_valid(music):return
	var box:=_ghost_card(Vector4(.07,.20,.44,.20))
	_kicker(box,"随身听  ·  离线播放")
	var title:=_label(box,"",25)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var status:=_label(box,"",15)
	status.add_theme_color_override("font_color",Color("#9cd4b7"))
	_rule(box)
	var controls:=HBoxContainer.new()
	controls.add_theme_constant_override("separation",8)
	box.add_child(controls)
	var keys:=[]
	for move:int in [-1,0,1]:
		var b:=Button.new()
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_dress_button(b,move==0)
		b.text=["上一首","P  播放","N  下一首"][move+1]
		if move==0:b.pressed.connect(music.toggle)
		else:b.pressed.connect(music.advance.bind(move))
		keys.append(b)
		controls.add_child(b)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	box.add_child(row)
	var vol:=_label(row,"",15)
	vol.custom_minimum_size.x=88
	var slider:=HSlider.new()
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.value=music.level*100.
	slider.value_changed.connect(func(v:float)->void:
		if absf(v-music.level*100.)>.4:music.set_level(v*.01)
		vol.text="静音" if music.muted else "音量 %d%%"%roundi(v))
	row.add_child(slider)
	var mute_btn:=Button.new()
	_dress_button(mute_btn,false)
	mute_btn.custom_minimum_size.x=56
	mute_btn.pressed.connect(music.toggle_mute)
	row.add_child(mute_btn)
	var duck_btn:=Button.new()
	_dress_button(duck_btn,false)
	duck_btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
	duck_btn.pressed.connect(music.toggle_auto_duck)
	box.add_child(duck_btn)
	var tracks:=OptionButton.new()
	tracks.fit_to_longest_item=false
	tracks.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	tracks.item_selected.connect(music.start_at)
	box.add_child(tracks)
	var add:=Button.new()
	_dress_button(add,false)
	add.text="导入本地音频"
	add.pressed.connect(music.choose)
	box.add_child(add)
	_label(box,"P 播放 / N 切歌 / [ ] 调音量 · 支持拖入 MP3 / OGG / WAV（上限 48 MB）。",14)
	var update_player:=func()->void:
		title.text=music.titles[music.index]
		keys[1].text="P  暂停" if music.active else "P  播放"
		vol.text="静音" if music.muted else "音量 %d%%"%roundi(music.level*100)
		slider.set_value_no_signal(music.level*100.)
		mute_btn.text="取消静音" if music.muted else "静音"
		duck_btn.text="  危险自动压低随身听   ·   %s"%("已开启" if music.auto_duck else "已关闭")
		duck_btn.add_theme_color_override("font_color",Color("#9cd4b7") if music.auto_duck else Color("#8ca0a3"))
		var source:String=music.source_label(music.index)
		status.text=music.notice if music.notice else (("播放中" if music.active else "已暂停" if music.stream else "待机")+"  ·  "+source)
		tracks.clear()
		for i in music.titles.size():tracks.add_item("%02d  %s"%[i+1,music.titles[i].left(40)])
		tracks.select(music.index)
	update_player.call()
	music.changed.connect(update_player)
	box.tree_exiting.connect(func()->void:
		if is_instance_valid(music) and music.changed.is_connected(update_player):music.changed.disconnect(update_player))

func _volume_slider(parent:VBoxContainer,title_txt:String,channel_key:String,mix:Node)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	var lbl:=_label(row,title_txt,15)
	lbl.custom_minimum_size.x=86
	var cur:float=mix.get_channel_level(channel_key)
	var sld:=HSlider.new()
	sld.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sld.value=cur*100.
	row.add_child(sld)
	var pct:=_label(row,"静音" if cur<=.001 else "%d%%"%roundi(cur*100.),14)
	pct.custom_minimum_size.x=44
	pct.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	sld.value_changed.connect(func(v:float)->void:
		mix.set_channel_level(channel_key,v*.01)
		pct.text="静音" if v<=.1 else "%d%%"%roundi(v))

func _toggle_btn(parent:VBoxContainer,title_txt:String,is_on:bool,sig:String)->void:
	var btn:=Button.new()
	_dress_button(btn,false)
	btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
	btn.text="  %s   ·   %s"%[title_txt,"已开启" if is_on else "已关闭"]
	btn.add_theme_color_override("font_color",Color("#9cd4b7") if is_on else Color("#8ca0a3"))
	parent.add_child(btn)
	btn.pressed.connect(func()->void:
		command.emit(sig,{})
		var now_on:=bool(view.get("opt_bob",true)) if sig=="toggle_bob" else (bool(view.get("opt_audio_pulse",true)) if sig=="toggle_pulse" else (bool(view.effects) if sig=="toggle_effects" else not bool(view.get("hide_progress",false))))
		btn.text="  %s   ·   %s"%[title_txt,"已开启" if now_on else "已关闭"]
		btn.add_theme_color_override("font_color",Color("#9cd4b7") if now_on else Color("#8ca0a3"))
	)

func set_overlay(kind:String)->void:
	if phase!="play":return
	if kind=="map" and overlay!="map" and not get_node("/root/Scenario").map_available():return
	overlay="" if kind==overlay else kind
	_screen("hud" if overlay.is_empty() else overlay)
	command.emit("overlay",{"name":kind,"open":not overlay.is_empty()})
	if overlay in ["","bag","profile","map"]:return
	panel=_ghost_card(Vector4(.56,.20,.93,.20))
	_kicker(panel,"0%d %s  ·  行前及途中设置"%[int(view.get("chapter",1)),str(view.chapter_name)])
	if overlay=="pause":
		music_panel()
		_label(panel,"穿越暂停",38)
		_rule(panel)
		_kicker(panel,"视听与界面")
		_toggle_btn(panel,"镜头步态起伏",bool(view.get("opt_bob",true)),"toggle_bob")
		_toggle_btn(panel,"呼吸与心跳声",bool(view.get("opt_audio_pulse",true)),"toggle_pulse")
		_toggle_btn(panel,"失温与高心率镜头",bool(view.effects),"toggle_effects")
		_toggle_btn(panel,"顶部进度读数",not bool(view.get("hide_progress",false)),"toggle_progress")
		var mix:Variant=get_node("/root/Scenario").get("audio_mix")
		if is_instance_valid(mix):
			_rule(panel)
			_kicker(panel,"独立音量")
			_volume_slider(panel,"环境风雪","ambience",mix)
			_volume_slider(panel,"脚步拟音","foley",mix)
			_volume_slider(panel,"人声生理","voice",mix)
		_rule(panel)
		_btn(panel,"结束本次穿越并返回主菜单","restart")
	var b:=Button.new()
	_dress_button(b,true)
	b.text="返回穿越"
	b.custom_minimum_size.y=48
	panel.add_child(b)
	b.pressed.connect(set_overlay.bind(kind))
	b.grab_focus()

func _input(event:InputEvent)->void:
	if phase!="play" or not event is InputEventKey or not event.pressed or event.echo:return
	var kind:=""
	match event.physical_keycode:
		KEY_TAB:kind="bag"
		KEY_M:kind="map"
		KEY_I:kind="profile"
		KEY_ESCAPE:kind=overlay if not overlay.is_empty() else "pause"
	if kind.is_empty():return
	get_viewport().set_input_as_handled()
	set_overlay(kind)

func _minutes(t:float)->String:
	var total:=maxi(0,roundi(t))
	return "%02d:%02d"%[floori(total/60.),total%60]

func _entry(id:String)->String:
	if id.begins_with("recovered:"):return "外伤恢复"
	if id.begins_with("wound:"):
		if view.get("season",0)==2:return "跌倒"
		var core:Variant=get_node("/root/Scenario").core
		return core.PARTS[id.get_slice(":",1)]+"  /  "+core.TRAUMA[int(id.get_slice(":",2))]
	match id:
		"slide:start":return "失足滑下陡坡"
		"rescue":return "发出求救"
		"rescue_whistle":return "吹响救生哨协助定位"
		"shout":return "大声呼救"
		"located":return "回应搜救队"
		"reached":return "救援队抵达"
		"fatal_fall":return "致命撞击或坠落"
		"slide:land":return "在坡面稳住"
		"slide:injury":return "滑坠受伤"
		"sprain":return "跌倒" if view.get("season",0)==2 else "摔倒扭伤"
		"camp_pitch":return "在背风处扎帐休整"
		"chapter:2":return "离开旧棚, 进入林线"
		"chapter:3":return "穿过岩门, 抵达敖山大梁"
		"chapter:4":return "离开导向架, 进入迷脊"
		"chapter:5":return "越过缺口, 进入冰斗"
	if id.begins_with("use:"):
		var key:=id.trim_prefix("use:")
		if key=="water":return "饮水补给"
		if key=="thermos":return "喝下热姜茶"
		if key=="bar":return "吃下能量棒"
		if key=="jerky":return "吃下牛肉干"
		if key=="energy_gel":return "吸食能量胶"
		if key=="biscuit":return "吃下压缩饼干"
		if key=="electrolyte":return "冲服电解质"
		if key=="painkiller":return "服用止痛片"
		if key=="warmer":return "贴上暖宝宝"
		if key=="toothpaste":return "断粮绝境中靠薄荷牙膏吊着一口气"
		if key=="lnt_bag":return "套上无痕垃圾袋应急挡风防雨"
		return "使用"+str(view.get("catalog",{}).get(key,{}).get("name","补给"))
	if id.begins_with("photo:"):return "观景点咔嚓打卡（"+id.trim_prefix("photo:")+"）"
	if id.begins_with("camp:"):return "搜索旧营地" if id=="camp:relic_camp" else "搜索营地"
	return str({"lookback:pale_cleft":"在白裂石回望台看清了两条来路","unstable_footing":"脚步不稳, 失足风险上升","slip":"滑倒受伤","poncho_torn":"山脊大风撕破了一次性雨衣","tomato_crushed":"滑倒压烂了一盒圣女果","fake_shell_soaked":"99元冲锋衣涂层透水，里外皆湿","cheap_bank_frozen":"杂牌充电宝低温罢工","backup_power_cheap":"用杂牌充电宝勉强补电","umbrella_flipped":"山风将折叠伞吹翻报废","watermelon_smashed":"摔跤把山顶冰西瓜摔稀碎","biscuit_regret":"饿极想起刚才嫌重扔掉的压缩干粮","ul_irony":"牙刷锯了 3.5 克，包却沉得要命","battery_low":"手机电量不足","battery_depleted":"手机断电","cold":"感冒","fever":"发热","recovered":"身体恢复","backup_power":"使用备用电源"}.get(id,""))

func _report_log(source:Array)->void:
	var events:Array[Dictionary]=[]
	for item in source:
		if item is Dictionary and item.has("at") and not _entry(str(item.get("id",""))).is_empty():
			events.append(item)
	_rule(panel)
	_kicker(panel,"沿途关键记录 · %d 条"%events.size())
	if events.is_empty():
		var empty_lbl:=_label(panel,"本程推进平稳，途中未触发异常险情或记录事件。",15)
		empty_lbl.add_theme_color_override("font_color",Color("#8ca0a3"))
		var pad:=Control.new()
		pad.size_flags_vertical=Control.SIZE_EXPAND_FILL
		panel.add_child(pad)
		return
	var log_rows:=_list(panel)
	for item in events:
		var line:=HBoxContainer.new()
		log_rows.add_child(line)
		var when:=_kicker(line,_minutes(float(item.at)))
		line.custom_minimum_size.y=32.
		when.custom_minimum_size.x=64
		_label(line,_entry(str(item.id)),16).size_flags_horizontal=Control.SIZE_EXPAND_FILL

func show_result(data:Dictionary)->void:
	phase="result";overlay=""
	_screen("result")
	panel=_ghost_card(Vector4(.09,.12,.56,.88))
	_kicker(panel,"秦岭穿越  ·  "+("五章穿越" if view.five else ("三章全线" if view.full_route else "天脊单章"))+"  ·  穿越结算报告")
	var outcome:=str(data.get("outcome",""))
	var title:Variant={"rescued":"救援撤离","success":"抵达终点","arrived":"抵达终点","completed":"抵达终点","evacuated":"安全撤离","evacuation":"安全撤离","failed":"穿越失败","dead":"穿越失败"}.get(outcome,outcome)
	_label(panel,str(title),44)
	var s:Dictionary=data.get("state",data)
	var reason:=str(data.get("reason",""))
	if outcome in ["failed","dead","rescued"] and reason!="":
		var rlbl:=_label(panel,"原因："+reason,16)
		rlbl.add_theme_color_override("font_color",Color("#ff9d81"))
	_rule(panel)
	var stats_grid:=GridContainer.new()
	stats_grid.columns=3
	stats_grid.add_theme_constant_override("h_separation",10)
	stats_grid.add_theme_constant_override("v_separation",10)
	panel.add_child(stats_grid)
	var score:Variant=data.get("score",s.get("score"))
	var low_t:=float(s.lowest_temperature) if s.has("lowest_temperature") else float(s.get("temperature",37.))
	_stat_cell(stats_grid,"行进距离","%.0f m"%float(s.get("distance",0)),Color("#f3efe2"))
	_stat_cell(stats_grid,"穿越用时",_minutes(float(s.get("elapsed",0))),Color("#f3efe2"))
	_stat_cell(stats_grid,"综合评分",("%.1f"%float(score)) if score!=null else "—",Color("#ff8a3d"))
	_stat_cell(stats_grid,"剩余生命","%d"%int(s.get("hp",0)),Color("#9cd4b7") if int(s.get("hp",0))>=50 else Color("#eb6148"))
	_stat_cell(stats_grid,"最低体温","%.1f°C"%low_t,Color("#7ec8f2") if low_t<35.8 else Color("#f3efe2"))
	var wt_txt:="%.2f → %.2f kg"%[float(s.initial_weight),float(s.weight)] if (s.has("initial_weight") and s.has("weight")) else "%.2f kg"%float(view.get("weight",0.))
	_stat_cell(stats_grid,"负重变化",wt_txt,Color("#a8b8b8"))

	var badges:=PackedStringArray()
	if int(s.get("camps",0))>0:badges.append("营地探索 %d 处"%int(s.camps))
	if int(s.get("lnt_count",0))>0:badges.append("无痕山林 · 带走废料 %d 件"%int(s.get("lnt_count",0)))
	if low_t>=36.0 and outcome in ["success","arrived","completed"]:badges.append("稳健控温 · 全程未失温")
	if bool(s.get("pseudo_ul",false)):badges.append("「伪轻量化大师」")
	var pc:=int(s.get("photo_count",0))
	if pc>0:badges.append("山系打卡出片 %d 张 · 「%s」"%[pc,"山系摄影大师" if pc>=3 else "山系打卡达人"])
	if not badges.is_empty():
		var b_lbl:=_label(panel,"   ·   ".join(badges),15)
		b_lbl.add_theme_color_override("font_color",Color("#9cd4b7"))

	_report_log(data.get("events",s.get("events",[])))
	var side:=_ghost_card(Vector4(.60,.10,.91,.90))
	_kicker(side,"归队定格  ·  FIELD KIT")
	_preview(side)
	var b:=_btn(panel,"返回主菜单","restart")
	_dress_button(b,true)
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size=Vector2(380,52)
	b.grab_focus()
