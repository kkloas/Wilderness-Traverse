extends "res://mobile/TrailInk.gd"

var base:=Vector2.ZERO
var edge:=0.
var right:=1600.
var center:=800.
var bottom:=900.
var sound:=false

func _ready()->void:
	load_heading()
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func layout()->void:
	var view:=get_viewport_rect().size
	if view.y<=0.:return
	var factor:=minf(view.y/900.,view.x/1440.)
	scale=Vector2.ONE*factor
	size=view/factor
	center=size.x*.5
	edge=42.
	right=size.x-42.
	bottom=size.y-28.
	if OS.has_feature("android"):
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>screen.y and safe.has_area():
			edge=maxf(edge,safe.position.x/factor+12.)
			right=minf(right,(screen.x-maxi(0,screen.x-safe.end.x))/factor-12.)
			bottom=minf(bottom,safe.end.y/factor-10.)
	base=Vector2(edge+176.,bottom-236.)
	queue_redraw()

func pick(p:Vector2)->String:
	for key in hits:
		if hits[key].has_point(p):return key
	return ""

func _draw()->void:
	hits.clear()
	var sim:Variant=host.sim
	if not is_instance_valid(sim.ui):return
	field=sim.ui.screen
	if sim.phase=="title" and not host.toy:
		if host.settings:
			options(true)
		else:home(sim)
		return
	if sim.phase=="dying":
		stroke("climb","查看结果",center-146.,bottom-70.,292.)
		return
	if sim.phase=="play" and sim.overlay=="pause":
		options(false)
		return
	if sim.phase!="play" or sim.overlay!="":
		if host.zoom>1.:stroke("zoom","还原",right-180.,bottom-46.,180.)
		return
	if sim.discoveries.card!="":
		stroke("back","收起",center-104.,bottom-48.,208.)
		return
	hud(sim)

func home(sim:Variant)->void:
	var end:=minf(right-20.,center+724.)
	var at:=Vector2(end-91.,146.)
	hits.options=Rect2(at-Vector2(96,41),Vector2(192,82))
	shade(end-300.,114.,size.x-end+300.,64.,.65,72.)
	glyph("options",at+Vector2(-56,0),GOLD,.88)
	word(at+Vector2(-24,0),"行前设置",24,LIGHT,0,"serif")
	rule(end-168.,at.y+32.,168.)
	if host.book.slots.is_empty():return
	var x:=end-488.
	var y:float=size.y*.5+113.-host.book.slots.size()*94.
	shade(x-235.,y-40.,size.x-x+235.,host.book.slots.size()*94.+48.,.88,110.)
	word(Vector2(x,y-24.),"上次行程",19,GOLD,0,"normal")
	ink("brush_divider",Rect2(x+104.,y-28.,384.,8.),GOLD)
	for mode in ["hike","bike"]:
		if not host.book.slots.has(mode):continue
		var d:Dictionary=host.book.slots[mode]
		hits[mode]=Rect2(x-8.,y,506.,90.)
		ink("diamond_marker",Rect2(x,y+31.,26.,26.),GOLD)
		word(Vector2(x+42.,y+44.),"继续生存" if mode=="hike" else "继续骑行",27,LIGHT,0,"serif")
		word(Vector2(x+194.,y+44.),"0%d  %s"%[d.chapter,sim.CHAPTER_NAMES[d.chapter]],21,LIGHT,0,"normal")
		word(Vector2(end-42.,y+44.),"%.2f km"%(float(d.core.state.distance)/1000.),21,LIGHT,2,"mono")
		glyph("arrow",Vector2(end-12.,y+44.),GOLD,.84)
		rule(x,y+89.,488.)
		y+=94.

func joystick()->void:
	var hot:bool=host.auto_walk
	var at:=base-Vector2(0,200)
	hits.auto=Rect2(at-Vector2(88,38),Vector2(176,76))
	wash(Rect2(at.x-104.,at.y-32.,104.,64.),Color(INK,0.),Color(INK,.64))
	wash(Rect2(at.x,at.y-32.,104.,64.),Color(INK,.64),Color(INK,0.))
	if hot:ink("brush_focus_amber",hits.auto,Color(1.,1.,1.,.78))
	glyph("auto",at-Vector2(58,0),LIGHT if hot else GOLD,.8)
	word(at+Vector2(15,0),"停止前行" if hot else "持续前行",21)
	draw_circle(base,112.,Color(INK,.24),true,-1.,true)
	for i in 4:
		var a:=i*PI*.5
		draw_arc(base,112.,a-.68,a+.68,32,Color(LIGHT,.54),1.8,true)
	for i in 32:
		var v:=Vector2.UP.rotated(i*TAU/32.)
		var major:=i%8==0
		draw_line(base+v*(89. if major else 99.),base+v*106.,GOLD if i==0 else Color(LIGHT,.73 if major else .38),3. if major else 1.5,true)
	var tip:=base+Vector2(0,-113)
	draw_colored_polygon(PackedVector2Array([tip+Vector2(0,-10),tip+Vector2(9,5),tip+Vector2(-9,5)]),GOLD)
	var thumb:Vector2=base+host.stick*76.
	draw_circle(thumb,44.,Color(INK,.55),true,-1.,true)
	ring(thumb,43.,GOLD if hot or host.owns("stick") else Color(LIGHT,.84),2.)
	draw_circle(thumb,37.,Color(LIGHT,.17),true,-1.,true)
	ink("qinling_crest",Rect2(thumb-Vector2.ONE*26.,Vector2.ONE*52.),GOLD if hot else LIGHT)

func disc(op:String,id:String,txt:String,at:Vector2,r:=56.,accent:=false)->void:
	var held:bool=host.owns(op)
	hits[op]=Rect2(at-Vector2.ONE*(r+5.),Vector2.ONE*(2.*r+10.))
	var tone:=GOLD if accent else LIGHT
	draw_circle(at,r,Color("b95821d2") if held else Color(INK,.49),true,-1.,true)
	ring(at,r-1.,Color(tone,.93 if accent else .59),2.)
	if accent or held:
		draw_arc(at,r-6.,-2.29,-.85,32,tone,3.,true)
		draw_arc(at,r-6.,.85,2.29,32,tone,2.,true)
	glyph(id,at-Vector2(0,13),tone,1.08 if r>=61. else .86)
	word(at+Vector2(0,21),txt,23 if r>=61. else 20,LIGHT)

func tools(tour:bool)->void:
	var items:=[["pause","暂停"],["map","地图"]]
	if tour:items.append(["lamp","头灯"])
	else:items.append_array([["bag","背包"],["profile","状态"]])
	items.append(["more","更多"])
	var n:=items.size()
	var x:=right-96.*n
	var y:=219.
	wash(Rect2(x-92.,y-48.,92.,96.),Color(INK,0.),Color(INK,.5))
	draw_rect(Rect2(x,y-48.,size.x-x,96.),Color(INK,.5))
	for i in n:
		var op:String=items[i][0]
		var close:bool=op=="more" and host.expanded
		var hot:bool=close or host.owns(op) or (op=="lamp" and host.sim.using_light)
		var at:=Vector2(right-46.-i*96.,y)
		hits[op]=Rect2(at-Vector2(46,46),Vector2(92,92))
		if i>0:draw_line(at+Vector2(48,-19),at+Vector2(48,19),RULE,1.4)
		glyph("close" if close else op,at-Vector2(0,14),GOLD if hot else LIGHT,.94)
		word(at+Vector2(0,21),"收起" if close else items[i][1],20,GOLD if hot else LIGHT)

func hud(sim:Variant)->void:
	var bike:Variant=sim.bike
	var st:Dictionary=sim.core.state
	var tour:bool=sim.core.touring
	var riding:bool=bike.mode=="ride"
	tools(tour)
	joystick()
	if tour:
		word(Vector2(edge,bottom-47.),"骑行畅游   /   已行 %.2f km"%(sim.ui.view.travelled/1000.),22,LIGHT,0)
	elif not host.expanded:
		for i in 4:hits[["drink","food","coat","lamp"][i]]=slot(i)
	if host.expanded:
		extras(sim)
	else:
		var at:=Vector2(right-94.,bottom-(157. if tour else 212.))
		if riding:
			disc("climb","jump","小跳",at,67.,true)
			disc("brake","brake","刹车",at+Vector2(-158.,0.),60.)
			disc("speed","speed","加速",at+Vector2(-131.,-139.),54.)
			disc("mount","mount","下车",at+Vector2(20.,-155.),52.)
			if tour:word(at+Vector2(0,98.),"长按抬轮",20)
		elif st.down or sim.trail.slide:
			disc("climb","jump","起身",at,66.,true)
			disc("brake","brake","撑住",at+Vector2(-152.,0.),60.)
			disc("call","call","呼救",at+Vector2(0.,-148.),52.)
		else:
			var attached:bool=bike.attached()
			disc("use","use","停放" if attached else "互动",at,67.,true)
			if not attached:disc("climb","climb","攀爬",at+Vector2(-158.,0.),60.,sim.trail.climb.prompt!="")
			disc("speed","speed","加速",at+Vector2(-131.,-139.),54.)
			if tour or bike.nearby(sim) or attached:disc("mount","mount","骑行",at+Vector2(20.,-155.),52.)
			else:disc("crouch","crouch","蹲行",at+Vector2(20.,-155.),52.)
	hints(sim,st,riding)

func hints(sim:Variant,st:Dictionary,riding:bool)->void:
	var y:=bottom-49.
	var left:=edge+(350. if sim.core.touring else 542.)
	var end:=right-(538. if host.expanded else 392.)
	var mid:=clampf(center,left,end)
	var span:=minf(mid-left,end-mid)*2.
	if sim.rescue.stage!="contact" and sim.ui.view.has("hint"):
		for k in ["hint","warning"]:
			var txt:String=host.instruction(sim.ui.view[k])
			if txt=="" or span<160.:continue
			var lines:PackedStringArray=split_hint(txt) if field.bold.get_string_size(txt,0,-1,20).x>span else PackedStringArray([txt])
			for i in range(lines.size()-1,-1,-1):
				var w:float=field.bold.get_string_size(lines[i],0,-1,20).x
				word(Vector2(mid,y),lines[i],clampi(floori(20.*span/maxf(w,1.)),15,21),GOLD if k=="warning" else LIGHT)
				y-=32.
	if not sim.core.touring and not st.down and not sim.trail.slide and sim.trail.falling<=0. and st.risk>27.:
		balance_meter(sim.core.tilt,st.risk,riding)

# Keep the correction cue above the hint stack and between the thumb zones.
func balance_meter(lean:int,risk:float,riding:bool)->void:
	var p:=Vector2(center,bottom-243.)
	var color:=ORANGE if risk>=74. else GOLD
	var tip:="车身不稳" if riding else "注意脚下"
	if lean!=0:tip="摇杆向右" if lean<0 else "摇杆向左"
	var stop:="按住刹车" if riding else ("停止前行" if host.auto_walk else "松开摇杆")
	var dark:=Color(INK,.78)
	wash(Rect2(p.x-256.,p.y-50.,88.,95.),Color(INK,0.),dark)
	draw_rect(Rect2(p.x-168.,p.y-50.,336.,95.),dark)
	wash(Rect2(p.x+168.,p.y-50.,88.,95.),dark,Color(INK,0.))
	word(p+Vector2(0,-22.),tip+"  /  "+stop,26,color)
	var mid:=p+Vector2(0,18.)
	draw_line(mid-Vector2(143,0),mid+Vector2(143,0),Color(LIGHT,.48),2.,true)
	for x in [-1.,0.,1.]:
		var tick:=mid+Vector2(x*143.,0.)
		draw_line(tick-Vector2(0,7),tick+Vector2(0,7),MINT if x==0. else ORANGE,3.,true)
	var dot:=mid+Vector2(1.39*lean*risk,0.)
	draw_line(mid,dot,color,4.,true)
	draw_circle(dot,7.,color,true,-1.,true)
	if lean!=0:
		var arrow:=mid-Vector2(lean*70.,0.)
		for i in 2:
			var tip_at:=arrow+Vector2(lean*15.*i,0.)
			draw_polyline(PackedVector2Array([tip_at+Vector2(lean*9.,-9.),tip_at,tip_at+Vector2(lean*9.,9.)]),LIGHT,3.,true)

func split_hint(txt:String)->PackedStringArray:
	var pos:=txt.length()>>1
	for i in range(0,mini(6,pos)):
		for j in [pos-i,pos+i]:
			if txt[j] in [" ",",",".","/"]:
				return PackedStringArray([txt.left(j).strip_edges(),txt.substr(j+1).strip_edges()])
	return PackedStringArray([txt.left(pos),txt.substr(pos)])

func slot(i:int)->Rect2:
	return Rect2(right-376.+94.*i,bottom-98.,92.,98.)

# Called while Field draws, so its live pulse, game icons and weather effects
# stay in the same pass. Use the touch transform even on ultrawide displays.
func instruments(f:Variant)->void:
	var sim:Variant=host.sim
	if sim.core.touring or sim.discoveries.card!="" or sim.overlay!="":return
	var panel_matrix:Transform2D=f.get_global_transform_with_canvas().affine_inverse()*get_global_transform_with_canvas()
	f.draw_set_transform_matrix(panel_matrix*Transform2D(0.,Vector2(1.1,1.1),0.,Vector2(edge,bottom-66.)))
	var s:Dictionary=sim.core.state
	var t:float=s.temperature
	f.vital_ring(28.,0.,0,(t-33.)/4.2,"%.1f°C"%t,f.VERM if t<35.8 else Color("e07b53"),t<35.8)
	var values:=[s.stamina,s.energy,s.hydration,s.hp]
	var colors:=[f.OCHRE,Color("e2b659"),f.PINE_SOFT,Color("f08a75")]
	for i in 4:
		var v:float=values[i]
		var warn:=v<(35. if i==3 else 22.)
		f.vital_ring(96.+i*68.,0.,i+1,v/100.,str(roundi(v)),f.DANGER if warn else colors[i],warn)
	f.draw_hr_pulse(346.,0.,roundi(s.hr),s.get("hr_trend",0),s.get("exertion_strained",false),true)
	f.mlabel(346.,24.,"衣湿 "+f.wetness_label(s.wetness),15,f.COLD_BLUE if s.wetness<.5 else f.AMBER,0,true,true)
	f.draw_set_transform_matrix(panel_matrix)
	if not host.expanded:
		# Order follows the mobile KEY_1, KEY_2 and KEY_3 actions in Scenario.
		var inv:Dictionary=sim.core.inventory
		var groups:=[["water","maidong","pocari","thermos","cola","redbull","instant_coffee"],
			["bar","snickers","jerky","egg_sausage","trail_mix","white_rabbit","energy_gel","biscuit","naan","cherry_tomatoes","zhacai","latiao","laoganma","seaweed_soup","instant_noodles","freeze_dried_rice","hotpot"],
			["down","shell","hiking_poncho","disposable_poncho"],["headlamp"]]
		for i in 4:
			var id:String=["water","bar","shell","headlamp"][i]
			for item in groups[i]:
				if inv.has(item):id=item;break
			var at:=slot(i).get_center()-Vector2(0,7)
			var n:=int(inv.get(id,0))
			var active:bool=sim.using_light if i==3 else sim.core.equipped.values().has(id)
			var held:bool=host.owns(["drink","food","coat","lamp"][i])
			f.rect(at.x-38.,at.y-38.,76.,76.,Color("a64b26bb") if held else Color(INK,.52),3)
			f.brackets(at.x-38.,at.y-38.,76.,76.,ORANGE if active else Color(LIGHT,.58),10.,1.7)
			f.icon(id,at.x,at.y-7.,54.,1. if n>0 else .32)
			var tag:String=["喝水","进食","换装","头灯"][i]
			if i<2:tag+=" x%d"%n
			f.label(at.x,at.y+26.,tag,16,GOLD if active else LIGHT,1,true,true)
	f.draw_set_transform_matrix(Transform2D.IDENTITY)

func extras(sim:Variant)->void:
	var tour:bool=sim.core.touring
	var items:=[["use","互动"],["crouch","蹲行"]]
	if not tour:
		items=[["drink","喝水"],["food","进食"],["coat","换装"],["lamp","头灯"],["pole","手杖"],["crouch","蹲行"],
			["sit","休整"],["tent","扎营"],["wait","等待"],["radio","信号"],["call","呼救"]]
		if sim.core.inventory.has("bike"):items.append_array([["mount","上车"],["use","推车"],["carry","扛车"]])
	var width:=336. if tour else 504.
	var x:=right-width
	var y:=305.
	var h:=ceilf(items.size()/3.)*86.+(16. if tour else 88.)
	wash(Rect2(x-108.,y-16.,108.,h),Color(INK,0.),Color(INK,.86))
	draw_rect(Rect2(x,y-16.,size.x-x,h),Color(INK,.86))
	for i in items.size():
		var op:String=items[i][0]
		var a:=Vector2(x+(i%3)*168.,y+floorf(i/3.)*86.)
		hits[op]=Rect2(a,Vector2(166,84))
		var hot:bool=host.owns(op) or (op=="lamp" and sim.using_light)
		if hot:ink("brush_focus_amber",hits[op],Color(1.,1.,1.,.7))
		var art:String={"drink":"water","food":"bar","coat":"shell","lamp":"headlamp","pole":"poles","tent":"tent","sit":"sit_pad","wait":"camp_chair","call":"whistle"}.get(op,"")
		if art!="":
			if not field.images.has(art):field.images[art]=preload("res://ui/ItemIcons.gd").texture(art)
			draw_texture_rect(field.images[art],Rect2(a+Vector2(3,10),Vector2(60,60)),false)
		else:glyph(op,a+Vector2(34,39),GOLD,.9)
		word(a+Vector2(70,40),items[i][1],22,LIGHT,0)
		rule(a.x,a.y+81.,145.)
	if not tour:word(Vector2(x,y+h-52.),"长按信号举起手机  /  长按呼救请求援助",20,GOLD,0,"normal")

func options(title:bool)->void:
	var sim:Variant=host.sim
	var x:=center-626.
	var y:=(size.y-900.)*.5
	var w:=502.
	var right_x:=center+18.
	var tag:="秦岭   /   荒野穿越" if title else ("骑行畅游" if sim.core.touring else "生存模式")+"   /   0%d  %s"%[sim.chapter_id,sim.CHAPTER_NAMES[sim.chapter_id]]
	word(Vector2(x,y+119.),tag,21,GOLD,0,"normal")
	word(Vector2(x,y+183.),"行前设置" if title else "穿越暂停",55,LIGHT,0,"serif")
	ink("seal_qinling",Rect2(x+242.,y+151.,38.,38.))
	ink("brush_divider",Rect2(x,y+236.,w,9.),GOLD)
	if title:
		var notes:=[["移动","左手控制方向, 右手滑动转向"],["前行","上推越过箭头, 轻触摇杆停止"],["攀爬","上推并按住攀爬, 岩沿长按下行"],["查图","双指缩放, 放大后单指平移"]]
		for i in notes.size():
			var cy:=y+311.+84.*i
			word(Vector2(x,cy),notes[i][0],22,GOLD,0)
			word(Vector2(x+90.,cy),notes[i][1],23,LIGHT,0,"normal")
			rule(x,cy+40.,w)
		stroke("back","返回主菜单",x,y+709.,w)
	else:
		journey(sim,Vector2(x,y+282.),w)
		stroke("back","返回穿越",x,y+467.,w)
		var rows:=[["unstuck","脱困回山路" if sim.core.touring else "脱困  /  手臂会擦伤"],["exit","返回主菜单"]]
		if not host.toy:rows.push_front(["save","保存进度"])
		for i in rows.size():
			var cy:=y+556.+i*82.
			hits[rows[i][0]]=Rect2(x,cy-40.,w,80.)
			word(Vector2(x+w*.5,cy),rows[i][1],25)
			rule(x,cy+40.,w)
		if host.notice!="":word(Vector2(x+w*.5,y+805.),host.notice,20,MINT if host.notice=="行程已保存" else GOLD)
	var w2:=608.
	var tabs:=[["display_tab","画面与操作"],["sound_tab","声音与音乐" if not title and not host.toy else "声音设置"]]
	for i in 2:
		var active:bool=sound==(i==1)
		var tx:=right_x+i*w2*.5
		hits[tabs[i][0]]=Rect2(tx,y+98.,w2*.5,86.)
		word(Vector2(tx+w2*.25,y+139.),tabs[i][1],29,LIGHT if active else FADE,1,"serif")
		if active:ink("brush_divider",Rect2(tx,y+177.,w2*.5,10.),ORANGE)
		else:rule(tx,y+182.,w2*.5)
	var items:Array=[]
	if not sound:
		if not host.toy:
			items.append_array([["grade","画面质量",host.GRAPHICS[host.quality]],["fps","帧率上限","%d FPS"%host.fps]])
		items.append_array([["lookspeed","转向灵敏度","%.1f"%host.sensitivity],["toggle_bob","镜头步态起伏",sim.opt_bob],
			["toggle_effects","眩晕与失温特效",sim.trail.effects],["toggle_progress","顶部进度读数",not sim.opt_hide_progress]])
	else:
		items.append(["toggle_pulse","呼吸与心跳声",sim.opt_audio_pulse])
		if is_instance_valid(sim.audio_mix):
			for op in ["ambience","foley","voice"]:
				items.append([op,{"ambience":"环境风雪","foley":"脚步拟音","voice":"人声"}[op],float(sim.audio_mix.channel_levels[op])])
		if not host.toy and not title:items.append(["volume","随身听音量",float(sim.music.level)])
	var start:=y+235.
	for i in items.size():
		var item:Array=items[i]
		var cy:=start+i*85.
		hits[item[0]]=Rect2(right_x,cy-42.,w2,84.)
		word(Vector2(right_x+12.,cy),item[1],24,LIGHT,0,"normal")
		var val:Variant=item[2]
		var tone:=MINT
		var txt:=str(val)
		if val is bool:
			txt="已开启" if val else "已关闭"
			if not val:tone=FADE
		elif val is float:
			txt="%d%%"%roundi(val*100.)
			var a:=Vector2(right_x+202.,cy)
			draw_line(a,a+Vector2(252.,0),RULE,4.,true)
			draw_line(a,a+Vector2(252.*val,0),MINT,4.,true)
			draw_circle(a+Vector2(252.*val,0),7.,LIGHT,true,-1.,true)
		word(Vector2(right_x+w2-48.,cy),txt,23,tone,2)
		glyph("arrow",Vector2(right_x+w2-15.,cy),Color(LIGHT,.68),.72)
		rule(right_x,cy+42.,w2)
	var end:=start+items.size()*85.
	if sound and not title and not host.toy:
		word(Vector2(right_x+12.,end),"随身听",20,GOLD,0)
		word(Vector2(right_x+118.,end),sim.music.titles[sim.music.index].left(16),25,LIGHT,0,"serif")
		for i in 2:
			var at:=Vector2(right_x+i*310.,end+40.)
			hits[["music","next"][i]]=Rect2(at,Vector2(298.,80.))
			if i==0:ink("brush_focus_amber",hits.music,Color(1.,1.,1.,.85))
			glyph(("pause" if sim.music.active else "play") if i==0 else "next",at+Vector2(89,40),LIGHT,.86)
			word(at+Vector2(170,40),("暂停" if sim.music.active else "播放") if i==0 else "下一曲",23)
	elif not title:
		word(Vector2(right_x+10.,end+8.),"上推摇杆越过箭头持续前行, 轻触摇杆停止",20,GOLD,0,"normal")
		word(Vector2(right_x+10.,end+48.),"双指缩放地图与背包, 放大后单指平移",20,FADE,0,"normal")
	else:word(Vector2(right_x+10.,end+8.),"轻触选项可切换设置",20,GOLD,0,"normal")

func journey(sim:Variant,at:Vector2,w:float)->void:
	word(at,"已行  %.2f km"%(sim.ui.view.travelled/1000.),23,LIGHT,0,"mono")
	word(at+Vector2(w,0),["夏季  /  青林","秋季  /  层岚","冬季  /  风雪"][sim.trail.season],20,FADE,2,"normal")
	var profile:Array=field.CROSSING_PROFILE
	var points:=PackedVector2Array()
	var low:float=profile.min()
	var span:float=profile.max()-low
	for i in profile.size():
		var pt:=at+Vector2(w*i/(profile.size()-1.),90.-(profile[i]-low)*54./span)
		if i:
			var prev:=points[-1]
			var foot:=at.y+98.
			draw_polygon(PackedVector2Array([prev,pt,Vector2(pt.x,foot),Vector2(prev.x,foot)]),PackedColorArray([Color(GOLD,.24),Color(GOLD,.24),Color(GOLD,0.),Color(GOLD,0.)]))
		points.append(pt)
	draw_polyline(points,Color(GOLD,.86),2.8,true)
	for i in 6:
		var x:=at.x+24.+(w-48.)*i/5.
		var active:bool=sim.chapter_id==i+1
		if active:
			var pos:=(x-at.x)/w*(profile.size()-1)
			var pt:=points[floori(pos)].lerp(points[ceili(pos)],pos-floorf(pos))
			draw_line(pt,Vector2(x,at.y+103.),GOLD,1.6)
			draw_circle(pt,8.,INK)
			ring(pt,7.,LIGHT)
			draw_circle(pt,3.5,ORANGE)
		word(Vector2(x,at.y+122.),sim.CHAPTER_NAMES[i+1],20,GOLD if active else FADE,1,"bold" if active else "normal")
