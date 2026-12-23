extends RefCounted

const Cross=preload("res://Crossing.gd")
const PAPER=Color("e6e2d0")
const INK=Color("203735")
const MUTED=Color("56685f")
const RED=Color("b84321")
const PINE=Color("186458")
const GOLD=Color("e9a052")
const BOX=Rect2(80,154,852,640)
const DIM=Vector2i(639,480)
var paper:ImageTexture
var preview:ImageTexture
var source:=0
var sheet:=0
var traverse:=preload("res://ch04/TraverseAtlas.gd").new()
var contours:=false
var overlay:ImageTexture
var origin:Vector2
var ratio:float
var trail:PackedVector2Array
var bypass:PackedVector2Array
const ROCK_LINE:=Color("ffce78")
var shortcut:=PackedVector2Array()
var cut_profile:=PackedVector2Array()
var cut_samples:=PackedVector2Array()
var cut_index:=-1
var cut_length:=0.
var labels:Array
var section:=PackedVector2Array()
var diversion:=PackedVector2Array()
var profile_title:String
var profile_note:String
var spot_heights:Array
var main_samples:=PackedVector2Array()
var branch_samples:=PackedVector2Array()
var last_fix:=Vector2.INF
var main_index:=0
var branch_index:=-1
var f:Variant
var sim:Variant
var selected:=1

# Add samples between authored bends, with the same interpolation as the walkable mesh.
func profile_samples(w:Variant,points:PackedVector2Array,locations:PackedVector2Array)->PackedVector2Array:
	locations.clear()
	locations.append(points[0])
	var samples:=PackedVector2Array([Vector2(0.,1480.+w.ground_y(points[0])*7.9)])
	var dist:=0.
	for i in range(1,points.size()):
		var a:=points[i-1]
		var length:=a.distance_to(points[i])
		var count:=maxi(1,ceili(length/2.))
		for j in range(1,count+1):
			var t:=float(j)/count
			var location:=a.lerp(points[i],t)
			locations.append(location)
			samples.append(Vector2(dist+length*t,1480.+w.ground_y(location)*7.9))
		dist+=length
	return samples

func chainage(point:Vector2)->float:
	var best:=INF
	var along:=0.
	var dist:=0.
	for i in range(1,trail.size()):
		var a:=trail[i-1]
		var nearest:=Geometry2D.get_closest_point_to_segment(point,a,trail[i])
		var gap:=point.distance_squared_to(nearest)
		if gap<best:
			best=gap
			along=dist+a.distance_to(nearest)
		dist+=a.distance_to(trail[i])
	return along

func build_profile(w:Variant)->void:
	last_fix=Vector2.INF
	section=profile_samples(w,trail,main_samples)
	diversion=profile_samples(w,bypass,branch_samples)
	var start:=chainage(bypass[0])
	var finish:=chainage(bypass[-1])
	var main_min:=INF
	var branch_min:=INF
	var top:=-INF
	for p in section:
		main_min=minf(main_min,p.y)
		top=maxf(top,p.y)
	for p in diversion:
		branch_min=minf(branch_min,p.y)
		top=maxf(top,p.y)
	var base:=minf(main_min,branch_min)
	var extra:=diversion[-1].x-(finish-start)
	profile_title="起 %.0f    主路最低 %.0f    终 %.0f m"%[section[0].y,main_min,section[-1].y]
	profile_note="绕行 %.0f m   /   多走 %.0f m   /   最低 %.0f m"%[diversion[-1].x,extra,branch_min]
	var scale_x:=482./section[-1].x
	var scale_y:=59./maxf(1.,top-base)
	cut_samples.clear()
	cut_profile.clear()
	if not shortcut.is_empty():
		cut_profile=profile_samples(w,shortcut,cut_samples)
		cut_length=cut_profile[-1].x
		var split:=chainage(shortcut[0])
		var join:=chainage(shortcut[-1])
		for i in cut_profile.size():
			var sample:=cut_profile[i]
			cut_profile[i]=Vector2(1001.+lerpf(split,join,sample.x/cut_length)*scale_x,693.-(sample.y-base)*scale_y)
	# Align the branch at both junctions. Its true length is printed separately.
	for i in diversion.size():
		var p:=diversion[i]
		diversion[i]=Vector2(1001.+lerpf(start,finish,p.x/diversion[-1].x)*scale_x,693.-(p.y-base)*scale_y)
	for i in section.size():
		var p:=section[i]
		section[i]=Vector2(1001.+p.x*scale_x,693.-(p.y-base)*scale_y)

# The phone location follows the nearest sampled route, including the lower branch.
func profile_fix(p:Vector2)->void:
	if p!=last_fix:
		last_fix=p
		var best:=INF
		branch_index=-1
		cut_index=-1
		for i in main_samples.size():
			var gap:=p.distance_squared_to(main_samples[i])
			if gap<best:
				main_index=i
				best=gap
		for i in branch_samples.size():
			var gap:=p.distance_squared_to(branch_samples[i])
			if gap<best:
				branch_index=i
				best=gap
		for i in cut_samples.size():
			var gap:=p.distance_squared_to(cut_samples[i])
			if gap<best:
				cut_index=i
				branch_index=-1
				best=gap
		if cut_index>=0:
			while main_index>0 and section[main_index].x>cut_profile[0].x:main_index-=1
		elif branch_index>=0:
			while main_index>0 and section[main_index].x>diversion[0].x:main_index-=1
	var pnode:=section[main_index]
	if main_index>0:f.draw_polyline(section.slice(0,main_index+1),f.MINT,3.,true)
	if branch_index>=0:
		pnode=diversion[branch_index]
		if branch_index>0:dashed(diversion.slice(0,branch_index+1),f.MINT,3.,6.)
	if cut_index>=0:
		pnode=cut_profile[cut_index]
		if cut_index>0:dashed(cut_profile.slice(0,cut_index+1),f.MINT,3.,4.)
	f.draw_circle(pnode,6.,Color("fef9f2"))
	f.draw_circle(pnode,4.,Color("175894"))

func woodland(w:Variant,step:float)->PackedByteArray:
	var mask:=Image.create(DIM.x,DIM.y,false,Image.FORMAT_R8)
	var grove:Node=w.get_node_or_null("QinlingWoodlands")
	if grove:
		for child in grove.get_children():
			if not child is MultiMeshInstance3D:continue
			var key:=String(child.name)
			if not (key.begins_with("tree") or key.begins_with("far") or key.begins_with("bund")):continue
			var radius:=maxi(1,roundi((2. if key.begins_with("bund") else 3.5)/step))
			var group:MultiMesh=child.multimesh
			for j in group.instance_count:
				var pos:=group.get_instance_transform(j).origin
				var pixel:=Vector2i((Vector2(pos.x,pos.z)-origin)/step)
				if Rect2i(Vector2i.ZERO,DIM).has_point(pixel):
					mask.fill_rect(Rect2i(pixel-Vector2i.ONE*radius,Vector2i.ONE*(radius*2+1)),Color.WHITE)
	mask.resize(213,160,Image.INTERPOLATE_LANCZOS)
	mask.resize(DIM.x,DIM.y,Image.INTERPOLATE_BILINEAR)
	return mask.get_data()

func mark_contours(bands:PackedInt32Array)->void:
	spot_heights=[]
	for x in [78,540]:
		var last:=-1
		for y in range(81,DIM.y-89):
			var i:int=y*DIM.x+x
			var level:=floori(bands[i]*.2)
			var prev:=floori(bands[i-DIM.x]*.2)
			if level==prev or last==maxi(level,prev):continue
			var pos:=BOX.position+Vector2(x,y)*(BOX.size.x/DIM.x)
			var room:=true
			for tag in labels:
				var gap:Vector2=(project(tag[0])-pos).abs()
				if gap.x<147. and gap.y<64.:room=false
			if not room:continue
			if spot_heights.size()>0 and pos.distance_to(spot_heights[-1][0])<126.:continue
			last=maxi(prev,level)
			spot_heights.append([pos,str(last*200)])
func draw(canvas:Control,owner_node:Node)->void:
	f=canvas
	sim=owner_node
	var d:Dictionary=f.data
	var chart:bool=f.section=="map"
	if chart and not d.paper_map:
		f.rect(20,12,1560,876,Color("202829"),36)
		f.rect(20,12,1560,876,Color("849190"),36,3)
		f.rect(31,23,1538,854,Color("101d21"),28)
		f.draw_circle(Vector2(51,450),7,Color("050a0c"))
		f.rect(675,863,250,4,Color("a2afac"),2)
	f.gradient(Rect2(-f.pad.x,-f.pad.y,1600+f.pad.x*2.,140),Color("050b0de0"),Color("050b0d00"))
	f.gradient(Rect2(-f.pad.x,770,1600+f.pad.x*2.,130+f.pad.y),Color("050b0d00"),Color("050b0de0"))
	f.draw_texture_rect(f.ui_tex("qinling_crest"),Rect2(64,38,44,44),false)
	f.slabel(122,60,("纸图与指南针" if d.paper_map else "山地导航") if chart else "个人档案",32,f.IV,0,true)
	if chart:
		f.mlabel(358,61,"0%d  %s"%[d.chapter,d.chapter_name],16,f.PARCH,0,true)
		if d.inventory.has("paper_map"):
			f.action(606,38,156,44,"切至手机" if d.paper_map else "展开纸图","source/phone" if d.paper_map else "source/paper",false,d.paper_map and not d.nav_ok)
		if not d.paper_map and d.nav_ok:
			f.action(788,38,194,44,"关闭持续导航" if d.navigation else "开启持续导航","navigation",d.navigation)
	else:
		f.draw_texture_rect(f.ui_tex("seal_qinling"),Rect2(292,44,32,32),false)
		f.mlabel(342,62,"FIELD RECORD / 0%d %s"%[d.chapter,d.chapter_name],14,Color(f.PARCH,.74),0,true)
	f.brush_action(1110,36,188,48,"个人档案    I" if chart else "地形图    M","profile" if chart else "map",false)
	f.brush_action(1318,36,214,48,"返回穿越    Esc","dismiss",true)
	f.draw_texture_rect(f.ui_tex("brush_divider"),Rect2(64,98,1468,7),false,Color(f.PARCH,.28))
	if chart:
		if d.paper_map or d.nav_ok:atlas()
		else:f.label(800,450,"手机冻关机 / 暖宝宝, 帐篷或棚屋回温" if d.state.phone_frozen else "手机已关机 / Tab 查看充电宝",26,f.AMBER,1,true)
	else:profile()
	f.line(64,808,1532,808,Color(f.PARCH,.14),1.)
	f.label(68,838,"秦岭虚构徒步路线  ·  仅供游戏体验" if chart else "在途体况档案  ·  查看时自动暂停",15,Color(f.PARCH,.70))
	if chart and not d.paper_map and d.nav_ok:
		var wx:Dictionary=d.phone_weather
		var next:String=sim.core.next_weather()
		var shown:float=wx.air_temperature
		if d.effects and d.state.delirium>.45 and d.season!=2 and fmod(d.state.elapsed,3.)<1.:shown=26.
		f.label(975,121,"信号 %d/3  /  按住 U 搜信号"%sim.radio.network() if sim.radio.gps_shift()==Vector2.ZERO else "GPS 弱信号 +/-8m  /  U 搜信号校准",16,f.AMBER)
		var forecast:String="预计 "+f.ui._weather(next) if next!="" else "天气稳定"
		if wx.warning!="":forecast="即将转为 "+str(wx.warning_label)
		if wx.get("offline",false):forecast="离线 / 上次天气记录"
		f.mlabel(1532,838,"%02d:%02d   %s  %.0f C   空气湿度 %d%%   风速 %.1f m/s   %s   |   电量 %d%%"%[int(d.state.world_minutes/60)%24,int(d.state.world_minutes)%60,f.ui._weather(wx),shown,roundi(wx.humidity*100.),wx.get("local_wind",wx.wind),forecast,ceili(d.state.battery)],17,f.AMBER if d.state.battery<=15. or wx.warning!="" else f.MINT,2,true)
		if d.state.battery<=15.:f.rect(31,23,1538,854,Color("03091638"),28)
	elif not chart:f.mlabel(1532,838,"背负 %.2f kg"%d.weight,16,f.IV,2,true)
	f=null
	sim=null

func profile()->void:
	var d:Dictionary=f.data
	var s:Dictionary=d.state
	# Open Left Silhouette Zone (No heavy enclosing prison box)
	for i in 13:
		var y:=188+i*44
		f.line(100,y,648,y,Color("f3efe20e"))
		f.line(94,y,106 if i%3 else 120,y,Color("d8a65744"))
	var image_rect:=Rect2(94,148,568,620)
	f.draw_texture_rect(f.stage.get_texture(),image_rect,false)
	f.slabel(68,150,"伤情定位",23,f.IV,0,true)
	f.label(650,152,"正面 / "+f.Hikers.NAMES[d.character],15,f.SOFT,2)
	var anchors:={"head":["Head",0.],"chest":["Spine1",0.],"arm_l":["LeftForeArm",0.],"arm_r":["RightForeArm",0.],"leg_l":["LeftLeg",.33],"leg_r":["RightLeg",.33],"ankle_l":["LeftFoot",0.],"ankle_r":["RightFoot",0.]}
	var human:Variant=f.ui.hiker
	var bone:Skeleton3D=human.skeleton
	var lanes:=[220.,220.]
	for part:String in anchors:
		var level:=int(s.wounds.get(part,0))
		var dizzy:bool=part=="head" and s.dizzy>28.
		if not level and not dizzy:continue
		var idx:=bone.find_bone(anchors[part][0])
		if idx<0:idx=bone.find_bone("Hips")
		var wp:=bone.to_global(bone.get_bone_global_pose(idx).origin)
		if part=="head":wp.y+=.073
		if part=="chest":wp.y+=.17
		if part.begins_with("leg"):wp.y-=.105
		var at:Vector2=image_rect.position+f.camera.unproject_position(wp)*image_rect.size/Vector2(f.stage.size)
		var right:=int(at.x>=378.)
		var col:Color=f.trauma_color(float(s.damage.get(part,0.))) if level else GOLD
		var target:=maxf(lanes[right],clampf(at.y,230.,680.))
		lanes[right]=target+56.
		var dst:=526 if right else 228
		if d.season!=2:f.line(at.x,at.y,dst,target,col,2.)
		f.draw_circle(at,29,Color(col,.24))
		f.draw_arc(at,18.,0,TAU,40,col,2.3,true)
		f.draw_circle(at,7,col)
		f.draw_circle(at,3,Color.WHITE)
		if d.season==2:
			if level:f.label(at.x+20,at.y,f.trend_text(part),18,col,0,true,true)
			continue
		var x:=524 if right else 92
		f.rect(x,target-22,135,44,Color("161210e8"),3)
		f.rect(x,target-22,4,44,col)
		var mark:String=sim.core.PARTS[part]+(f.trend_text(part) if level else "  眩晕")
		f.label(x+68,target,mark,17,col,1,true)
	if d.season!=2:f.slabel(68,766,"无外伤" if s.wounds.is_empty() else "伤势变化",19,f.MINT if s.wounds.is_empty() else Color("ff9781"),0,true)
	if d.season!=2:f.label(650,766,"跌倒 %d 次"%sim.core.falls,16,f.IV,2)

	# Center vertical divider separating 3D silhouette from Open Biometric Telemetry
	f.line(688,128,688,782,Color(f.PARCH,.15),1.)
	f.slabel(724,150,"生理遥测",26,f.IV,0,true)
	var symptoms:String=sim.core.condition_text()
	f.mlabel(1532,152,"暂无疾病" if symptoms=="" else symptoms,16,f.MINT if symptoms=="" else f.AMBER,2,true)
	var vitals:=[
		["生命",s.hp,"%.0f"%s.hp,"跌倒、失温和长期缺水断粮都会损伤生命，急救包可恢复部分生命。"],
		["体力",s.stamina,"%.0f"%s.stamina,"站定即可恢复体力，疲劳会压低当前上限（当前上限 %d）。"%(100.-.45*s.fatigue)],
		["能量",s.energy,"%.0f"%s.energy,"路餐补充能量。缺食会拖慢体力恢复，耗尽后持续损失生命。"],
		["水分",s.hydration,"%.0f"%s.hydration,"行进与跑动持续消耗水分。缺水会降低步速与体力恢复。"],
		["心率",s.hr/1.86,"%d bpm"%s.hr,"跑步与连续爬坡推高心率。原地坐休后心率逐步回落，不会瞬间平复。"],
		["核心体温",clampf((s.temperature-32.)*18.,0.,100.),"%.1f °C"%s.temperature,"失温可能引发燥热错觉. 这里显示真实体温, 注意保暖." if s.delirium>.25 else "山风与湿衣会加快散热。添衣或在背风处休整可减少体热散失。"],
		["眩晕",s.dizzy,"%d%%"%s.dizzy,"海拔、快速爬升与透支共同影响眩晕。放慢步速或坐休可缓和。"],
		["失衡",s.risk,"%d%%"%s.risk,"失衡时松开 Shift 或向反侧调整；若已滑坠，按住 S 减速并 A / D 纠偏。"],
		["衣物湿度",s.wetness*100,"%d%%"%(s.wetness*100),"防雨层能阻挡浸湿。衣物越湿，越容易在强风里失温和打滑。"],
		["疲劳",s.fatigue,"%d%%"%s.fatigue,"疲劳会压缩体力上限并推高失足风险。C 坐休或营地 T 扎帐可恢复。"],
		["压力",s.stress,"%d%%"%s.stress,"失温、伤痛、高疲劳与浓雾低能见度都会累积心理压力。"],
		["电量",s.battery,"%d%%"%s.battery,"手机定位持续耗电，低温会加快掉电；纸图离线使用，需比对山脊地标。"]]

	if d.season==2:
		for vital:Array in vitals:vital[2]=""
		vitals[1][3]="站定可以恢复体力, 疲劳时上限会降低."

	# Tier 1: Core Vitals (0..3) — Open hairline-top smoked strips
	for i in 4:
		var x:=724.+float(i)*205.
		var y:=194.
		var entry:Array=vitals[i]
		var chosen:=selected==i
		var hov:bool=f.zone(x,y,192,86,"vital/"+str(i))
		var val:float=float(entry[1])
		var worry:bool=val<25.
		f.rect(x,y,192,86,Color("16262b88") if chosen or hov else Color("0a131668"),3)
		if chosen:f.draw_texture_rect(f.ui_tex("brush_focus_light"),Rect2(x,y,192,86),false,Color(1.,1.,1.,.10))
		f.line(x,y,x+192.,y,GOLD if chosen else (Color(f.IV,.45) if hov else Color(f.PARCH,.18)),2. if chosen else 1.)
		f.label(x+12,y+24,str(entry[0]),14,Color(f.PARCH,.85),0,true)
		f.mlabel(x+180,y+26,str(entry[2]),23,f.DANGER if worry else f.IV,2,true)
		f.rect(x+12,y+60,168,5,Color("ffffff16"),2)
		var bar_c:Color=f.DANGER if worry else ([Color("f08a75"),f.OCHRE,Color("e2b659"),f.PINE_SOFT][i])
		f.rect(x+12,y+60,168.*f.meter_fraction(val/100.),5,bar_c,2)

	# Tier 2: Physiological Telemetry (4, 5, 8) — 3 wide open strips
	var tier2:=[4,5,8]
	for t_i in 3:
		var idx:int=tier2[t_i]
		var x:=724.+float(t_i)*274.
		var y:=296.
		var entry:Array=vitals[idx]
		var chosen:=selected==idx
		var hov:bool=f.zone(x,y,260,78,"vital/"+str(idx))
		var val:float=float(entry[1])
		var worry:bool=(s.temperature<35.8 if idx==5 else (s.hr>150. if idx==4 else val>45.))
		f.rect(x,y,260,78,Color("16262b88") if chosen or hov else Color("0a131668"),3)
		if chosen:f.draw_texture_rect(f.ui_tex("brush_focus_light"),Rect2(x,y,260,78),false,Color(1.,1.,1.,.10))
		f.line(x,y,x+260.,y,GOLD if chosen else (Color(f.IV,.45) if hov else Color(f.PARCH,.18)),2. if chosen else 1.)
		f.label(x+12,y+24,str(entry[0]),14,Color(f.PARCH,.85),0,true)
		f.mlabel(x+248,y+26,str(entry[2]),20,f.AMBER if worry else f.IV,2,true)
		f.rect(x+12,y+54,236,4,Color("ffffff16"),2)
		f.rect(x+12,y+54,236.*f.meter_fraction(val/100.),4,f.DANGER if worry else (f.MINT if idx==5 else f.COLD_BLUE),2)

	# Tier 3: Secondary Loads (6, 7, 9, 10, 11) — 5 compact hairline strips
	var tier3:=[6,7,9,10,11]
	for t_i in 5:
		var idx:int=tier3[t_i]
		var x:=724.+float(t_i)*164.
		var y:=390.
		var entry:Array=vitals[idx]
		var chosen:=selected==idx
		var hov:bool=f.zone(x,y,152,70,"vital/"+str(idx))
		var val:float=float(entry[1])
		var worry:bool=(val<24. if idx==11 else val>42.)
		f.rect(x,y,152,70,Color("16262b88") if chosen or hov else Color("0a131668"),3)
		if chosen:f.draw_texture_rect(f.ui_tex("brush_focus_light"),Rect2(x,y,152,70),false,Color(1.,1.,1.,.10))
		f.line(x,y,x+152.,y,GOLD if chosen else (Color(f.IV,.45) if hov else Color(f.PARCH,.18)),2. if chosen else 1.)
		f.label(x+10,y+22,str(entry[0]),13,Color(f.PARCH,.85),0,true)
		f.mlabel(x+142,y+22,str(entry[2]),16,f.DANGER if worry else f.IV,2,true)
		f.rect(x+10,y+48,132,4,Color("ffffff16"),2)
		f.rect(x+10,y+48,132.*f.meter_fraction(val/100.),4,f.DANGER if worry else f.MINT,2)

	# Selected Vital Detail Strip (borderless left-accented note)
	f.line(724,480,1532,480,Color(f.PARCH,.14),1.)
	f.rect(724,494,3.,74.,GOLD)
	var pw:float=float(f.pill(740,512,str(vitals[selected][0]),Color("d8a65724"),GOLD,13))
	f.label(740.+pw+12.,512,"点击上方任意指标切换说明",13,Color(f.PARCH,.58))
	f.wrap_label(740,544,780,str(vitals[selected][3]),15,f.IV,21.)

	# Protection & Active Effects Row
	var tags:=PackedStringArray()
	var aliases:={"electrolyte":"电解质","warmer":"暖贴","satiety":"耐饿","painkiller":"镇痛","blister":"护足","foot_warmer":"暖脚","altitude":"高原安","caffeine":"提神","fever":"退热","plastic_wrap":"垃圾袋应急","shroom_trip":"见手青致幻","stomach_upset":"生水闹肚子"}
	if s.altitude_med_until<=s.elapsed:aliases.altitude="吸氧"
	for k in aliases:
		if s.buffs[k]>0.:tags.append(aliases[k])
	var gear:Vector3=f.ui._protection(d.equipped)
	var px_c:=724.
	px_c+=f.pill(px_c,612,"保暖 %.2f"%gear.x,Color("ffffff12"),f.AMBER,13)+8.
	px_c+=f.pill(px_c,612,"防风 %d%%"%roundi(gear.y*100.),Color("ffffff12"),f.MINT,13)+8.
	px_c+=f.pill(px_c,612,"防雨 %d%%"%roundi(gear.z*100.),Color("ffffff12"),f.COLD_BLUE,13)+8.
	px_c+=f.pill(px_c,612,["空手","单杖","双杖"][d.pole_count],Color("ffffff12"),f.IV,13)+8.
	var med_avail:=PackedStringArray()
	for mid in ["first_aid","baiyao_spray","bandage_kit","painkiller"]:
		if d.inventory.has(mid):med_avail.append(str(d.catalog[mid].name))
	var med_note:=(" · 可用护理: "+" / ".join(med_avail)+" (Tab 背包使用)") if (d.season!=2 and s.injury>0 and not med_avail.is_empty()) else ""
	f.label(724,652,"生效状态: "+("当前无临时增益" if tags.is_empty() else " · ".join(tags))+med_note,14,f.MINT if not tags.is_empty() else f.SOFT)
	var note:="轻按 R 喊话, 长按 R 请求救援"
	if d.season!=2:
		if s.dizzy>28.:note="出现眩晕, 请放慢脚步"
		if s.altitude_stage==1:note="轻度高反仍在持续, 休整或下撤"
		if s.illness>0:note="注意补水, 换干衣后在背风处休整"
		if s.altitude_stage>=2:note="高反加重, 停止冲刺, 休整或下撤"
		if s.altitude_stage>0 and s.altitude_med_until>s.elapsed:note="高原安生效中, 停下休整可逐渐缓解"
		if not s.wounds.is_empty():note="↓ 缓解    ↑ 加重    停下休息, 喷雾或包扎可加快恢复"
		if s.wounds.values().has(4):note="骨折须固定并休息, 恢复承重后才能起身"
		if s.down and sim.core.can_rise():note="可以按 Space 尝试起身"
	var pending:bool=sim.trail.rescue_pending
	var active:bool=sim.rescue.stage!=""
	if active:note="按住 X 快进等待, 松开即停. 留意保暖和补给"
	elif sim.rescue.aid.phase=="offer" and sim.rescue.aid.given:note="可请身边的驴友代为求援"
	elif not sim.radio.can_call():
		f.label(724,706,sim.radio.call_error(),15,f.AMBER,0,true)
		if pending or s.wounds.is_empty():note="无法拨号 / 轻按 R 喊话, 停下按住 X 等驴友"
	f.line(724,684,1532,684,Color(f.PARCH,.15),1.)
	f.label(724,734,"确认后等待接应, 获救即结束本局" if pending and sim.radio.can_call() else note,17,f.DANGER if pending else f.MINT,0,true)
	f.brush_action(1272,706,260,54,"等待救援" if active else ("确认求救" if pending else "求救撤离"),"rescue",pending,sim.trail.slide or active)

func prepare(w:Variant,ch:int)->void:
	source=w.get_instance_id()
	sheet=ch
	trail=PackedVector2Array()
	bypass=PackedVector2Array()
	shortcut=PackedVector2Array()
	if ch<3:
		shortcut=w.shortcut.line
		for p in w.PATH:trail.append(w.p2(p))
		if ch==1:
			trail.append_array([w.CAMP_E,w.CAMP_NE,w.EXIT])
			trail.append_array(Cross.MAIN.slice(3,5))
			trail.append(Cross.STATION[1])
			bypass=PackedVector2Array([w.FORK_A,w.FORK_M,w.FORK_C])
			labels=[[trail[0],"棠口林道"],[w.FORK_M,"倒木岔口"],[trail[w.FORK_INDEX+2],"林脊"],[w.LOOK,"林窗","window"],[w.CAMP,"冷杉旧棚"]]
		else:
			for p in w.FORK:bypass.append(w.p2(p))
			trail.append_array(w.ridge_line.slice(27,50))
			trail.append(Cross.STATION[2])
			labels=[[trail[0],"旧棚"],[w.LOOK,"风口","edge"],[w.JUNCTION,"盆景原"],[Cross.EXIT,"沟口下撤"],[w.WHITE,"白石坡","white_slope"],[w.EXIT,"双裂岩门"],[w.TREE,"偏冠树","hut"],[w.ENCLOSURE,"白起庙遗址","baiqi"]]
	elif ch>=4:
		traverse.prepare(self,w,ch)
	else:
		trail=w.upper.slice(26,947)
		if Scenario.five:
			trail.append_array(w.approach.slice(1,-1))
			trail.append(Cross.STATION[3])
		bypass=w.lee
		labels=[[w.main(0),"敖山大梁"],[w.main(240),"鞍部"],[w.main(408),"白裂石"],[w.main(610),"水洼子"],[w.main(687),"撤离岔口"],[w.M,"导向架"]]
	var bounds:=Rect2(trail[0],Vector2.ZERO)
	for v in trail:bounds=bounds.expand(v)
	for v in bypass:bounds=bounds.expand(v)
	if ch==5:bounds=bounds.expand(w.routes.nodes.station)
	var area:=Rect2(w.offset,Vector2(w.nx-1,w.nz-1)) if ch>=3 else Rect2(w.ORIGIN,Vector2(w.NX-1,w.NZ-1)*w.STEP)
	ratio=minf((BOX.size.x-135.)/bounds.size.x,(BOX.size.y-99.)/bounds.size.y)
	# The descent runs north. Keep both ends in frame and mask unsurveyed side margins.
	if ch!=6:ratio=maxf(ratio,maxf(BOX.size.x/area.size.x,BOX.size.y/area.size.y))
	var extent:=BOX.size/ratio
	origin=(bounds.get_center()-extent*.5).clamp(area.position,(area.end-extent).max(area.position))
	if ch==6 and extent.x>area.size.x:origin.x=area.get_center().x-extent.x*.5
	if ch<4:build_profile(w)
	var step:=BOX.size.x/(DIM.x*ratio)
	var cover:=woodland(w,step) if ch<3 else PackedByteArray()
	var heights:=PackedFloat32Array()
	var bands:=PackedInt32Array()
	heights.resize(DIM.x*DIM.y)
	bands.resize(DIM.x*DIM.y)
	# Cache the column coordinates once. Match the two triangles in ground_y.
	var grid:PackedFloat32Array=w.rel if ch>=3 else w.h
	var stride:int=w.nx if ch>=3 else w.NX
	var rows:int=w.nz if ch>=3 else w.NZ
	var pitch:float=1. if ch>=3 else w.STEP
	var xs:=PackedInt32Array()
	var blend:=PackedFloat32Array()
	for x in DIM.x:
		var u:=(origin.x-area.position.x+x*step)/pitch
		var column:=clampi(floori(u),0,stride-2)
		xs.append(column)
		blend.append(clampf(u-column,0.,1.))
	for y in DIM.y:
		var v:=(origin.y-area.position.y+y*step)/pitch
		var row:=clampi(floori(v),0,rows-2)
		var tz:=clampf(v-row,0.,1.)
		var start:=row*stride
		for x in DIM.x:
			var k:=start+xs[x]
			var tx:=blend[x]
			var h:float
			if tx+tz<=1.:
				h=grid[k]+(grid[k+1]-grid[k])*tx+(grid[k+stride]-grid[k])*tz
			else:
				h=grid[k+stride+1]+(grid[k+stride]-grid[k+stride+1])*(1.-tx)+(grid[k+1]-grid[k+stride+1])*(1.-tz)
			var i:=y*DIM.x+x
			heights[i]=h
			bands[i]=floori((1480.+h*7.9)/40.)
	mark_contours(bands)
	var img:=Image.create(DIM.x,DIM.y,false,Image.FORMAT_RGB8)
	var lines:=Image.create(DIM.x,DIM.y,false,Image.FORMAT_RGBA8)
	var canopy:=FastNoiseLite.new()
	canopy.seed=147
	canopy.frequency=.043
	canopy.fractal_octaves=2
	var forest:=Color("263e37")
	var shrub:=Color("5c6e4d")
	var hill:=Color("8c8763")
	var rock:=Color("9c9689")
	var weights:PackedByteArray=w.attr if ch>=3 else PackedByteArray()
	var offset:int=w.nx*w.nz if ch>=3 else 0
	for y in DIM.y:
		for x in DIM.x:
			var i:=y*DIM.x+x
			var a:=heights[i]
			var uv:=origin+Vector2(x,y)*step
			if ch==6 and not area.has_point(uv):
				img.set_pixel(x,y,Color("19282a"))
				continue
			var broad:=canopy.get_noise_2dv(uv)
			var leaf:=canopy.get_noise_2dv(uv*6.4)
			var dx:=(heights[y*DIM.x+mini(x+3,DIM.x-1)]-heights[y*DIM.x+maxi(0,x-3)])/(step*6.)
			var dy:=(heights[mini(y+3,DIM.y-1)*DIM.x+x]-heights[maxi(0,y-3)*DIM.x+x])/(step*6.)
			var steep:=Vector2(dx,dy).length()
			var light:=Vector3(-dx,1.,-dy).normalized().dot(Vector3(-.621,.548,-.56))
			var remote:=heights[maxi(y-8,0)*DIM.x+maxi(x-8,0)]
			var ridge:=clampf((a-remote)/step*.055,-.28,.22)
			var hue:Color
			if ch>=3:
				var cell:=uv-area.position
				var granite:=weights[offset+roundi(cell.y)*stride+roundi(cell.x)]/255.
				hue=Color("546c42").lerp(hill,smoothstep(192.,239.,a+9.*broad))
				if ch==6:hue=hue.lerp(forest,w.canopy(uv))
				hue=hue.lerp(rock,smoothstep(.22,.86,granite+.12*broad+.065*leaf))
			else:
				var density:=cover[i]/255.
				var trees:=shrub.lerp(forest,smoothstep(22.,105.,a+13.*broad))
				if ch==1:
					var cut:=0.
					if uv.y> -93. and uv.y<27.:cut=(1.-smoothstep(3.,28.,absf(uv.x-30.-.22*(uv.y+48.))))*smoothstep(-93.,-62.,uv.y)*(1.-smoothstep(-15.,27.,uv.y))
					hue=Color("869458").lerp(trees,.26+.74*density).lerp(forest,cut*.72)
				else:
					hue=shrub.lerp(hill,smoothstep(124.,190.,a+14.*broad)).lerp(trees,density)
				hue=hue.lerp(rock,smoothstep(.73,1.85,steep)*(.29 if ch==1 else .65))
			hue*=clampf(.69+light*.54+ridge*.72+.15*broad+.21*leaf,.42,1.33)
			hue=hue.lerp(Color("283532"),.18)
			var uv_norm:=Vector2(x/float(DIM.x)-.5,y/float(DIM.y)-.5)
			var vig:=clampf(1.-smoothstep(.35,.78,uv_norm.length())*.20,.78,1.)
			if ch>=4 and w.water(uv):hue=Color("377888")
			hue*=vig
			img.set_pixel(x,y,hue)
			var level:=bands[i]
			var left:=bands[i-1] if x>0 else level
			var up:=bands[i-DIM.x] if y>0 else level
			if level!=left or level!=up:
				var major:=floori(level*.2)!=floori(left*.2) or floori(level*.2)!=floori(up*.2)
				lines.set_pixel(x,y,Color("f3ead0",.48 if major else .16))
	paper=ImageTexture.create_from_image(img)
	overlay=ImageTexture.create_from_image(lines)
	# Preview on the handheld display before the detailed map opens.
	var preview_paths:Array=traverse.paths if ch>=4 else [bypass,trail]
	if ch<3:preview_paths.append(shortcut)
	for route_points:PackedVector2Array in preview_paths:
		var color:=Color("eb7646") if route_points==trail else Color("91dca8")
		if ch<3 and route_points==shortcut:color=ROCK_LINE
		if ch>=4:color=traverse.colors[preview_paths.find(route_points)]
		for i in range(1,route_points.size()):
			var a:Vector2=(project(route_points[i-1])-BOX.position)*Vector2(DIM)/BOX.size
			var b:Vector2=(project(route_points[i])-BOX.position)*Vector2(DIM)/BOX.size
			var n:=maxi(1,ceili(a.distance_to(b)))
			for k in n:img.fill_rect(Rect2i(Vector2i(a.lerp(b,float(k)/n))-Vector2i(2,2),Vector2i(5,5)),color)
	preview=ImageTexture.create_from_image(img)

func project(p:Vector2)->Vector2:return BOX.position+(p-origin)*ratio

func dashed(stroke:PackedVector2Array,col:Color,width:float,dash:float)->void:
	var cursor:=0.
	for i in range(1,stroke.size()):
		var a:=stroke[i-1]
		var length:=a.distance_to(stroke[i])
		var t:=0.
		while t<length:
			var phase:=fposmod(cursor+t,dash*1.59)
			var span:=minf(length-t,maxf(.02,(dash if phase<dash else dash*1.59)-phase))
			if phase<dash:f.draw_line(a.lerp(stroke[i],t/length),a.lerp(stroke[i],(t+span)/length),col,width,true)
			t+=span
		cursor+=length

func map_symbol(pos:Vector2,kind:String)->void:
	var cream:=Color("f3efe2e6")
	var night:=Color("121d1ded")
	var x:=pos.x
	var y:=pos.y
	f.draw_circle(pos,13.,Color("09100e78"))
	f.draw_circle(pos,10.5,night)
	f.draw_arc(pos,10.5,0.,TAU,24,Color("f3efe299"),1.,true)
	if kind=="偏冠树":
		f.draw_colored_polygon(PackedVector2Array([pos+Vector2(-6,3),pos+Vector2(-1.5,-7),pos+Vector2(6,3)]),cream)
		f.line(x,y+2,x,y+7,cream,2.4)
	elif kind=="沟口下撤":
		f.line(x,y-6,x,y+5,Color("8ec2dd"),2.4)
		f.draw_polyline(PackedVector2Array([pos+Vector2(-5,0),pos+Vector2(0,5),pos+Vector2(5,0)]),cream,2.4,true)
	else:
		f.draw_polyline(PackedVector2Array([pos+Vector2(-6,4),pos+Vector2(0,-6),pos+Vector2(6,4),pos+Vector2(-6,4)]),cream,2.,true)

func route(points:PackedVector2Array,kind:String)->void:
	var stroke:=PackedVector2Array()
	for p in points:stroke.append(project(p))
	if kind=="main":
		f.draw_polyline(stroke,Color("080f0d52"),11.0,true)
		f.draw_polyline(stroke,Color("c84b2c2a"),7.8,true)
		f.draw_polyline(stroke,Color("d95936dc"),3.4,true)
		dashed(stroke,Color("f6ebd2a8"),1.2,6.5)
	elif kind=="bypass":
		f.draw_polyline(stroke,Color("070e0c48"),4.8,true)
		dashed(stroke,Color("a9d6bee0"),2.6,7.5)
	elif kind=="shortcut":
		f.draw_polyline(stroke,Color("1b180da8"),5.8,true)
		dashed(stroke,ROCK_LINE,3.,5.)
	else:
		f.draw_polyline(stroke,Color("070e0c46"),4.6,true)
		dashed(stroke,Color("8ec2dde0"),2.5,6.0)

func atlas()->void:
	var d:Dictionary=f.data
	var ch:int=d.chapter
	var w:Variant=sim.scene
	if source!=w.get_instance_id() or sheet!=ch:prepare(w,ch)
	f.rect(BOX.position.x+4.,BOX.position.y+6.,BOX.size.x,BOX.size.y,Color("03070899"),4)
	f.draw_texture_rect(paper,BOX,false)
	f.rect(BOX.position.x,BOX.position.y,BOX.size.x,BOX.size.y,Color(f.PARCH,.42),2,1.5)
	f.draw_texture_rect(overlay,BOX,false,Color(1.,1.,1.,.92 if contours else .32))
	if contours:
		for mark in spot_heights:
			f.label(mark[0].x,mark[0].y,mark[1],15,Color("f3ead0d8"),1,true,true)
		f.label(908,179,"等高距 40 m   ·   加粗 200 m",15,Color(f.PARCH,.88),2,true,true)
	if ch>=4:
		traverse.draw(self,w,d)
		return
	route(trail,"main")
	route(bypass,"bypass")
	if ch<3:route(shortcut,"shortcut")
	if not d.paper_map and d.nav_ok and d.inventory.has("wild_track"):
		var path:=PackedVector2Array()
		for q in sim.radio.line:path.append(project(q))
		var violet:=Color("cb93ff")
		dashed(path,Color("27103c"),5.,6.)
		dashed(path,violet,3.,6.)
		f.rect(342,741,325,36,Color("140f1ddd"),6)
		dashed(PackedVector2Array([Vector2(358,759),Vector2(405,759)]),violet,3.,7.)
		f.label(418,759,"网友轨迹(有腿就行)",17,violet,0,true)
	for i in labels.size():
		var pos:=project(labels[i][0])
		var x:=pos.x
		var y:=pos.y
		var flip:bool=(ch==2 and i in [2,4]) or (ch==3 and i in [0,2,3]) or (ch==1 and i==3)
		var n:String=labels[i][1]
		if n in ["冷杉旧棚","旧棚","偏冠树","沟口下撤"]:map_symbol(pos,n)
		else:
			f.draw_circle(pos,10.,Color("09100e78"))
			f.draw_circle(pos,7.5 if n=="鞍部" else 6.5,Color("121d1d"))
			f.draw_arc(pos,7.5 if n=="鞍部" else 6.5,0.,TAU,24,Color("f3efe2d8"),1.5,true)
			f.draw_circle(pos,3.6,Color("d8a657") if n=="鞍部" else Color("d95936"))
		var pad_x:=24. if n in ["导向架","鞍部"] else 15.
		var anchor:=x-pad_x if flip else x+pad_x
		var y_label:=y
		if ch==1 and i in [1,3,4]:y_label+=26. if i==4 else -17.
		if ch==3 and i in [3,4]:y_label-=19.
		if ch==1 and i==4:anchor-=9.
		if ch==2 and i==0:y_label+=9
		if ch==2 and i==1:y_label+=12
		if ch==2 and i==3:y_label-=10
		if n=="白起庙遗址":y_label-=15.
		if n in ["导向架","鞍部"]:
			y_label-=14.
			f.line(x+5,y-3,anchor-3,y_label,Color("f3efe2aa"),1.2)
		var ink:=Color("f5efe0")
		if labels[i].size()>2:
			var done:bool=sim.visited(labels[i][2])
			ink=f.MINT if done else Color("ffca79")
			f.draw_arc(pos,11.,0.,TAU,28,ink,2.,true)
			if done:n+=" · 已到"
		f.slabel(anchor,y_label,n,20,ink,2 if flip else 0,true)
	var p:Vector2=w.p2(w.player.position)
	if not d.paper_map:p+=sim.radio.gps_shift()
	var loc:=project(p)
	if not d.paper_map and d.state.battery>0. and not BOX.grow(-14).has_point(loc):
		var at_edge:=loc.clamp(BOX.position+Vector2(22,22),BOX.end-Vector2(22,22))
		f.label(at_edge.x,at_edge.y,"图外",17,f.IV,1,true,true)
	if not d.paper_map and d.state.battery>0. and BOX.grow(-12).has_point(loc):
		var heading:float=-w.player.rotation.y
		f.draw_circle(loc,15,Color("fef9f2"))
		f.draw_circle(loc,13,Color("175894"))
		f.draw_colored_polygon(PackedVector2Array([loc+Vector2.UP.rotated(heading)*11,loc+Vector2(-6,6).rotated(heading),loc+Vector2(6,6).rotated(heading)]),Color.WHITE)
	f.slabel(126,189,"N",20,Color("f3efe2e6"),1,true)
	f.draw_colored_polygon(PackedVector2Array([Vector2(126,204),Vector2(119,232),Vector2(126,225)]),Color("d95936ee"))
	f.draw_colored_polygon(PackedVector2Array([Vector2(126,204),Vector2(126,225),Vector2(133,232)]),Color("f3efe2d8"))
	var base_x:=758 if ch==1 else 96
	f.rect(base_x,729,147,49,Color("0b1417b8"),3)
	f.rect(base_x,729,147,49,Color(f.PARCH,.36),3,1)
	f.label(base_x+14,745,"游戏距离 50 m",15,Color("f3efe2e6"),0,true)
	f.line(base_x+14,765,base_x+14+50.*ratio,765,Color("111b1e"),5)
	f.line(base_x+14,765,base_x+14+25.*ratio,765,Color("f3efe2ee"),3)
	f.slabel(978,176,["","棠口林道","盆景原与风口","敖山大梁"][ch],36,f.IV,0,true)
	var degrees:=fposmod(-rad_to_deg(float(w.player.rotation.y)),360.)
	if d.paper_map:
		f.label(978,232,"指北针  %03d 度 / 对照地标辨向"%int(degrees),16,f.SOFT)
	else:
		f.label(978,232,"海拔 %.0f m / 爬升 +%.0f m / 航向 %03d 度"%[d.state.altitude,d.state.ascent,int(degrees)],16,f.SOFT)
	f.brush_action(1332,154,196,46,"隐藏等高线" if contours else "叠加等高线","contours",false)
	var notes:Array=[[],
		[["林道折返","沿橙标爬升, 倒木处可从西侧绕行."],["攀石近道","林脊弯内有一道石坎, 骑车沿红线走主路."],["冷杉旧棚","过林窗回望山脚, 搜索营地后从棚后穿过林线."]],
		[["攀石近道","风口前有两道石坎, 骑车沿红线走主路."],["风口分行","往西进盆景原. 沟口仅标出终点."],["盆景原","西侧树岛避风, 东侧直上白石坡更短."]],
		[["鞍部选路","沿迎风脊抄近, 或下背风沟再汇合."],["水洼子旧营地","搜索补给, 前方岔口可决定提前撤离."],["山顶导向架","穿过斜石肋, 到导向架后方完成穿越."]]][ch]
	if ch<=2:
		var count:=0
		for site in sim.sights:
			if sim.visited(site[0]):count+=1
		notes[2]=["可选打卡  %d / %d"%[count,sim.sights.size()],"靠近金圈按 E 打卡, 带微单可拍照减压."]
		if ch==1:notes[0]=["林窗回望","越过倒木, 在林窗回望来时的岔口."]
		else:notes[1]=["白石坡与白起庙遗址","白石坡往东, 找缺口处系着红布的石墙."]
	if ch==3 and d.five:notes[2]=["导向架后坡","从导向架后方继续向东, 到飞航梁选线."]
	for i in 3:
		var y:=308.+100*i
		f.line(978,y-34,1528,y-34,Color(f.PARCH,.14))
		f.mlabel(978,y,"%02d"%(i+1),18,GOLD,0,true)
		f.slabel(1027,y,notes[i][0],23,f.IV,0,true)
		f.label(1027,y+38,notes[i][1],17,f.SOFT)
	f.line(979,586,1528,586,Color(f.PARCH,.16),1.)
	f.line(999,612,1024,612,Color("d95936"),3.)
	f.mlabel(1037,612,profile_title,16,f.IV,0,true)
	f.line(1001,699,1483,699,Color(f.PARCH,.20),1.)
	f.draw_polyline(section,Color("d95936"),2.4,true)
	dashed(diversion,Color("a9d6be"),2.6,6.)
	if ch<3:dashed(cut_profile,ROCK_LINE,3.,4.)
	for endpoint in [section[0],section[-1]]:f.draw_circle(endpoint,3.6,Color("d95936"))
	if not d.paper_map and d.state.battery>0.:profile_fix(p)
	dashed(PackedVector2Array([Vector2(999,718),Vector2(1026,718)]),Color("a9d6be"),3.,6.)
	f.label(1037,718,profile_note,16,Color("a9d6be"),0,true,false,320. if ch<3 else 485.)
	if ch<3:
		dashed(PackedVector2Array([Vector2(1366,718),Vector2(1392,718)]),ROCK_LINE,3.,5.)
		f.label(1528,718,"攀石近道 %.0f m"%cut_length,16,ROCK_LINE,2,true,false,130.)
	f.line(979,742,1528,742,Color(f.PARCH,.16),1.)
	var status:="纸图 / 无定位" if d.paper_map else "余程 %.0f m"%maxf(0.,d.route_length-d.route_progress)
	f.label(979,768,status,16,f.MINT,0,true)
	f.label(1528,768,"实线 主路   /   绿线 绕行   /   黄线 徒步" if ch<3 else "实线 推荐主路   ·   虚线 备选绕行",15,Color(f.PARCH,.85),2)
