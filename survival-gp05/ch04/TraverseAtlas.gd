extends RefCounted

# Cache both outline profiles and every visible leg with the chapter's raster.
var paths:Array[PackedVector2Array]=[]
var colors:Array[Color]=[]
var kinds:Array[String]=[]
var names:Array=[]
var profiles:Array=[]
var min_alt:=INF
var max_alt:=-INF
var cross_length:=0.

func prepare(book:Variant,w:Variant,ch:int)->void:
	var r:Variant=w.routes
	paths.clear();colors.clear();kinds.clear();profiles.clear()
	min_alt=INF;max_alt=-INF
	var high:=["start","saddle","teeth","upper"] if ch==4 else ["upper","shoulder","view","peak"]
	var low:=["start","saddle","scree","lower"] if ch==4 else ["lower","sill","view","peak"]
	book.trail=r.path_between(high)
	book.bypass=r.path_between(low)
	names=high.duplicate()
	for key:String in low:
		if not names.has(key):names.append(key)
	book.labels=[]
	# The false crest contributes terrain contours, never a signed route.
	if ch==5:names.append_array(["station","inlet"])
	for key:String in names:book.labels.append([r.nodes[key],r.NAMES[key]])
	for edge:Dictionary in r.edges:
		if not names.has(edge.a) or not names.has(edge.b):continue
		paths.append(edge.points)
		colors.append(Color(r.COLORS[edge.kind]))
		kinds.append(edge.kind)
		if edge.kind=="cross":cross_length=edge.length
	for path:PackedVector2Array in [book.trail,book.bypass]:
		var samples:PackedVector2Array=book.profile_samples(w,path,PackedVector2Array())
		var rise:=0.
		var fall:=0.
		for i in samples.size():
			min_alt=minf(min_alt,samples[i].y)
			max_alt=maxf(max_alt,samples[i].y)
			if i>0:
				var dy:=samples[i].y-samples[i-1].y
				rise+=maxf(dy,0.)
				fall+=maxf(-dy,0.)
		profiles.append({"points":samples,"rise":rise,"fall":fall})

func _stroke(f:Variant,points:PackedVector2Array,color:Color,dashed:bool)->void:
	f.draw_polyline(points,Color("091820b5"),7.,true)
	if dashed:
		for i in range(1,points.size()):
			f.draw_dashed_line(points[i-1],points[i],color,3.,7.,true,true)
	else:f.draw_polyline(points,color,3.5,true)

func draw(book:Variant,w:Variant,d:Dictionary)->void:
	var f:Variant=book.f
	var r:Variant=w.routes
	var phone:bool=not d.paper_map and d.nav_ok
	for i in paths.size():
		var stroke:=PackedVector2Array()
		for point:Vector2 in paths[i]:stroke.append(book.project(point))
		_stroke(f,stroke,colors[i],kinds[i] in ["cross","exit","water"])
	for key:String in names:
		var pos:Vector2=book.project(r.nodes[key])
		if key=="inlet":
			f.draw_circle(pos,10.,Color("103342"))
			f.draw_circle(pos,6.,Color(r.COLORS.water))
			f.label(pos.x-15.,pos.y-17.,r.NAMES[key],17,Color("a9f4ff"),2,true,true)
			continue
		var below:=key in ["lower","scree","sill","station"]
		var dx:float={"start":-16.,"upper":17.,"saddle":-12.,"view":21.}.get(key,0.)
		var dy:=27. if below else -27.
		f.draw_circle(pos,7.,Color("122329"))
		f.draw_circle(pos,4.,Color("f5e7c5"))
		f.label(pos.x+dx,pos.y+dy,r.NAMES[key],17,f.IV,1,true,true)
	if book.sheet==5:
		var field:Vector2=book.project(r.CAIRNS)
		f.label(field.x,field.y-26.,r.CAIRN_NAME,16,Color("e1d6bc"),1,true,true)
		var lake:Vector2=book.project(Vector2(1612,-884))
		f.label(lake.x,lake.y,r.LAKE_NAME,17,Color("d6f3ff"),1,true,true)
	f.label(114,189,"N",19,f.IV,1,true,true)
	f.line(114,211,114,245,f.IV,2.)
	f.draw_colored_polygon(PackedVector2Array([Vector2(114,204),Vector2(108,222),Vector2(120,222)]),f.AMBER)
	f.rect(98,722,148,52,Color("0c1d24c0"),3.)
	f.label(111,738,"游戏距离 100 m",14,f.IV)
	f.line(111,758,111+100.*book.ratio,758,f.IV,3.)
	if phone:
		var loc:Vector2=book.project(w.p2(w.player.position))
		var border:Rect2=book.BOX.grow(-15.)
		if border.has_point(loc):
			f.draw_circle(loc,14.,Color.WHITE)
			f.draw_circle(loc,12.,Color("185698"))
			var arrow:=PackedVector2Array()
			for v:Vector2 in [Vector2(0,-10),Vector2(-6,6),Vector2(6,6)]:
				arrow.append(loc+v.rotated(-w.player.rotation.y))
			f.draw_colored_polygon(arrow,Color.WHITE)
		else:
			loc=loc.clamp(border.position,border.end)
			f.label(loc.x,loc.y,"图外",15,f.IV,1,true,true)
	f.label(979,175,"迷脊 / 飞航梁" if book.sheet==4 else "冰斗 / 湖前石槛",28,f.IV,0,true)
	f.action(1340,151,186,47,"隐藏等高线" if book.contours else "叠加等高线","contours",book.contours)
	var heading:=int(fposmod(-rad_to_deg(w.player.rotation.y),360.))
	var status:="纸图 / 无定位     指北针 %03d 度"%heading
	if phone:status="海拔 %.0f m     航向 %03d 度     实走 %.0f m"%[d.state.altitude,heading,d.travelled]
	f.label(979,225,status,17,f.SOFT)
	f.line(979,255,1528,255,Color(f.PARCH,.24))
	if phone:
		var info:Dictionary=r.readout()
		var subtitle:="%s    至%s %.0f m"%[info.kind,info.next,info.to_next]
		if info.junction!="":subtitle="当前位置 / "+info.junction
		if info.gap>9.:subtitle="偏离图示线路 %.0f m / 余程按最近路段估算"%info.gap
		f.label(979,290,subtitle,19,f.IV,0,true)
		f.label(979,339,"至拔云台  %.0f m"%info.peak,22,f.AMBER,0,true)
		f.label(1250,339,"至闻公旧站  %.0f m"%info.station,22,Color("81ccff"),0,true)
	else:
		f.label(979,290,"按山形和等高线核对方位",19,f.IV,0,true)
		f.label(979,339,"飞航梁到上口 610 m / 到下口 780 m" if book.sheet==4 else "湖前石槛到拔云台 640 m / 到闻公旧站 310 m",17,f.SOFT)
	f.line(979,377,1528,377,Color(f.PARCH,.24))
	f.label(979,410,"导向架后坡至两处缺口" if book.sheet==4 else "两处缺口至拔云台",19,f.IV,0,true)
	f.label(1528,410,"模拟海拔 / m",14,f.SOFT,2)
	var longest:=maxf(profiles[0].points[-1].x,profiles[1].points[-1].x)
	for i in 3:
		var y:=456.+i*54.
		f.line(1046,y,1528,y,Color(f.PARCH,.15))
		f.mlabel(1031,y,"%.0f"%lerpf(max_alt,min_alt,i*.5),14,f.SOFT,2)
	for i in 2:
		var profile:Dictionary=profiles[i]
		var curve:=PackedVector2Array()
		for p:Vector2 in profile.points:
			curve.append(Vector2(1046.+482.*p.x/longest,456.+108.*(max_alt-p.y)/maxf(1.,max_alt-min_alt)))
		var col:=Color(r.COLORS["high" if i==0 else "low"])
		f.draw_polyline(curve,col,2.5,true)
		f.draw_circle(curve[-1],4.,col)
		var y:=610.+i*38.
		f.line(979,y,1010,y,col,3.)
		f.label(1027,y,"%s  %.0f m      爬升 +%.0f m      下降 %.0f m"%["高线" if i==0 else "低线",profile.points[-1].x,profile.rise,profile.fall],17,col,0,true)
	f.line(979,686,1528,686,Color(f.PARCH,.24))
	f.label(979,720,"浅色实线  共线      浅色虚线  横切 %.0f m"%cross_length,16,f.IV)
	if book.sheet==4:
		f.label(979,762,"回望双齿岩. 两道岩齿重合时, 核对山脊走向.",16,Color("ebcca5"))
	else:
		f.label(979,755,"青色虚线  取水往返 %.0f m / 需挤压滤水器"% (2.*r.graph.sill.inlet),16,Color("9feaf4"))
		f.label(979,784,"蓝色虚线  闻公旧站撤离 / 到达后按两次 E 确认.",16,Color("9cdafa"))
