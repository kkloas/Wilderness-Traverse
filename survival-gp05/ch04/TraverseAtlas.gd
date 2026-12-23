extends RefCounted

# Cache both outline profiles and every visible leg with the chapter's raster.
var paths:Array[PackedVector2Array]=[]
var colors:Array[Color]=[]
var kinds:Array[String]=[]
var names:Array=[]
var profiles:Array=[]
var village_road:=PackedVector2Array()
var min_alt:=INF
var max_alt:=-INF
var cross_length:=0.
const MAIN=Color("d95936")
const BYPASS=Color("a9d6be")
const DESCENT_LABELS={
	"peak":Vector2(-52,-19),"gate":Vector2(-52,20),"sky":Vector2(60,28),
	"fork":Vector2(-52,1),"slabs":Vector2(-52,-6),"woods":Vector2(52,5),
	"join":Vector2(-49,-21),"birch":Vector2(51,6),"valley":Vector2(48,36)}

func prepare(book:Variant,w:Variant,ch:int)->void:
	var r:Variant=w.routes
	paths.clear();colors.clear();kinds.clear();profiles.clear();village_road.clear()
	min_alt=INF;max_alt=-INF;cross_length=0.
	var high:=["start","saddle","teeth","upper"]
	var low:=["start","saddle","scree","lower"]
	if ch==5:
		high=["upper","shoulder","view","peak","gate"]
		low=["lower","sill","view","peak","gate"]
	elif ch==6:
		high=["peak","gate","sky","fork","slabs","join","birch","valley"]
		low=["peak","gate","sky","fork","woods","join","birch","valley"]
		# Visible landmark only. Keep it out of the navigation graph and profiles.
		for x in range(int(w.ROAD_BEND.x)-175,int(w.ROAD_BEND.x)+247,4):
			village_road.append(Vector2(x,w.road_z(x)))
	book.trail=r.path_between(high)
	book.bypass=r.path_between(low)
	if ch==5:
		var bend:PackedVector2Array=w.preview_edges[1].points
		var end:Vector2=w.Pass.STATION[5]
		var tail:=PackedVector2Array([bend[0]])
		for i in range(1,bend.size()):
			if bend[i].x>=end.x:break
			tail.append(bend[i])
		tail.append(end)
		book.trail.append_array(tail.slice(1))
		book.bypass.append_array(tail.slice(1))
		paths.append(tail)
		colors.append(Color(r.COLORS.common))
		kinds.append("common")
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
		var color:=Color(r.COLORS[edge.kind])
		if ch==6:color=BYPASS if edge.kind=="low" else MAIN
		colors.append(color)
		kinds.append(edge.kind)
		if edge.kind=="cross":cross_length=edge.length
	for path:PackedVector2Array in [book.trail,book.bypass]:
		var locations:=PackedVector2Array()
		var samples:PackedVector2Array=book.profile_samples(w,path,locations)
		if ch==6 and profiles.is_empty():book.main_samples=locations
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
	if ch==6:
		# The two full distances stay independent. Align only the split section on the graph.
		var fork:float=book.chainage(r.nodes.fork)
		var join:float=book.chainage(r.nodes.join)
		var branch:PackedVector2Array=book.profile_samples(w,r.path_between(["fork","woods","join"]),book.branch_samples)
		var low_point:=INF
		for p in branch:low_point=minf(low_point,p.y)
		profiles[0]["leg"]=join-fork
		profiles[1]["leg"]=branch[-1].x
		profiles[1]["lowest"]=low_point
		book.last_fix=Vector2.INF
		book.section=_descent_curve(profiles[0].points,0.,profiles[0].points[-1].x)
		book.diversion=_descent_curve(branch,fork,join)

func _descent_curve(samples:PackedVector2Array,first:float,last:float)->PackedVector2Array:
	var curve:=PackedVector2Array()
	for p in samples:
		var x:=lerpf(first,last,p.x/samples[-1].x)
		curve.append(Vector2(1046.+482.*x/profiles[0].points[-1].x,456.+108.*(max_alt-p.y)/maxf(1.,max_alt-min_alt)))
	return curve

func _stroke(book:Variant,points:PackedVector2Array,color:Color,dashed:bool)->void:
	var f:Variant=book.f
	f.draw_polyline(points,Color("091820b5"),7.,true)
	if dashed:book.dashed(points,color,3.,7.)
	else:f.draw_polyline(points,color,3.5,true)

func draw(book:Variant,w:Variant,d:Dictionary)->void:
	var f:Variant=book.f
	var r:Variant=w.routes
	var phone:bool=not d.paper_map and d.nav_ok
	var descending:bool=book.sheet==6
	if descending:
		var road:=PackedVector2Array()
		for point in village_road:road.append(book.project(point))
		f.draw_polyline(road,Color("27302de0"),5.,true)
		f.draw_polyline(road,Color("d6c8ae"),2.5,true)
		var creek:=PackedVector2Array()
		for u in range(-21,44,2):creek.append(book.project(w.CULVERT+Vector2(u,w.creek_offset(u))))
		f.draw_polyline(creek,Color("24494b"),3.8,true)
		f.draw_polyline(creek,Color("a5d5ec"),1.9,true)
	for i in paths.size():
		var stroke:=PackedVector2Array()
		for point:Vector2 in paths[i]:stroke.append(book.project(point))
		_stroke(book,stroke,colors[i],kinds[i] in ["cross","exit","water"] or (descending and kinds[i]=="low"))
	for key:String in names:
		var pos:Vector2=book.project(r.nodes[key])
		if descending:
			var label_at:Vector2=pos+DESCENT_LABELS[key]
			var end:=label_at+Vector2(-signf(label_at.x-pos.x)*(r.NAMES[key].length()*8.5+3.),0.)
			f.draw_line(pos,end,Color("f3efe2cc"),1.5,true)
			f.draw_circle(pos,6.,Color("122329"))
			f.draw_circle(pos,3.5,Color("f5e7c5"))
			f.label(label_at.x,label_at.y,r.NAMES[key],17,f.IV,1,true,true)
			continue
		if key=="gate":
			var dir:Vector2=(r.nodes.gate-r.nodes.peak).normalized()
			var tip:=pos+dir*24.
			var wing:=dir.orthogonal()*6.
			f.draw_line(pos,tip,f.MINT,3.,true)
			f.draw_colored_polygon(PackedVector2Array([tip,tip-dir*10.+wing,tip-dir*10.-wing]),f.MINT)
			f.label(tip.x,tip.y+18.,r.NAMES[key],17,f.MINT,1,true,true)
			continue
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
	var scale_x:=700. if descending else 98.
	f.rect(scale_x,722,148,52,Color("0c1d24c0"),3.)
	f.label(scale_x+13.,738,"游戏距离 100 m",14,f.IV)
	f.line(scale_x+13.,758,scale_x+13.+100.*book.ratio,758,f.IV,3.)
	var mapped:Rect2=book.BOX
	if descending:
		mapped=mapped.intersection(Rect2(book.project(w.offset),Vector2(w.nx-1,w.nz-1)*book.ratio))
		for x in [(book.BOX.position.x+mapped.position.x)*.5,(book.BOX.end.x+mapped.end.x)*.5]:
			f.label(x,474,"无数据",14,f.SOFT,1)
	var fix:=Vector2.ZERO
	if phone:
		fix=w.p2(w.player.position)+book.sim.radio.gps_shift()
		var loc:Vector2=book.project(fix)
		var border:=mapped.grow(-15.)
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
	f.label(979,175,["迷脊 / 飞航梁","冰斗 / 湖前石槛","归谷 / 杉界"][book.sheet-4],28,f.IV,0,true)
	f.action(1340,151,186,47,"隐藏等高线" if book.contours else "叠加等高线","contours",book.contours)
	var heading:=int(fposmod(-rad_to_deg(w.player.rotation.y),360.))
	var status:="纸图 / 无定位     指北针 %03d 度"%heading
	if phone:status="海拔 %.0f m     航向 %03d 度     实走 %.0f m"%[d.state.altitude,heading,d.travelled]
	f.label(979,225,status,17,f.SOFT)
	f.line(979,255,1528,255,Color(f.PARCH,.24))
	if phone:
		var info:Dictionary=r.readout()
		var kind:String=info.kind
		if descending:kind={"high":"板石坡","low":"冷杉弯"}.get(r.edges[r.current].kind,kind)
		var subtitle:="%s    至%s %.0f m"%[kind,info.next,info.to_next]
		if info.junction!="":subtitle="当前位置 / "+info.junction
		if descending and r.edges[r.current].b=="fork" and info.next==r.NAMES.fork and info.to_next<36.:
			subtitle="杉界 %.0f m    左侧板石坡 %.0f m    右侧冷杉弯 %.0f m"%[info.to_next,profiles[0].leg,profiles[1].leg]
		if info.gap>9.:subtitle="偏离图示线路 %.0f m / 余程按最近路段估算"%info.gap
		f.label(979,290,subtitle,19,f.IV,0,true)
		if descending:
			f.label(979,339,"至棠峪林口  %.0f m"%info.valley,22,f.AMBER,0,true)
			f.label(1250,339,"回拔云台  %.0f m"%info.peak,19,f.IV,0,true)
		else:
			f.label(979,339,"至拔云台 %.0f m"%info.peak,18,f.IV,0,true)
			f.label(1150,339,"至闻公旧站 %.0f m"%info.station,18,Color("81ccff"),0,true)
			f.label(1344,339,"至棠峪林口 %.0f m"%info.valley,18,f.AMBER,0,true)
	else:
		f.label(979,290,"按山形和等高线核对方位",19,f.IV,0,true)
		var note:="飞航梁到上口 610 m / 到下口 780 m" if book.sheet==4 else "湖前石槛到拔云台 640 m / 到闻公旧站 310 m"
		if descending:note="杉界到下板坪 / 板石坡 %.0f m / 冷杉弯 %.0f m"%[profiles[0].leg,profiles[1].leg]
		f.label(979,339,note,17,f.SOFT)
	f.line(979,377,1528,377,Color(f.PARCH,.24))
	f.label(979,410,["导向架后坡至两处缺口","两处缺口至石屋右侧下山口","拔云台至棠峪林口"][book.sheet-4],19,f.IV,0,true)
	f.label(1528,410,"模拟海拔 / m",14,f.SOFT,2)
	var longest:=maxf(profiles[0].points[-1].x,profiles[1].points[-1].x)
	for i in 3:
		var y:=456.+i*54.
		f.line(1046,y,1528,y,Color(f.PARCH,.15))
		f.mlabel(1031,y,"%.0f"%lerpf(max_alt,min_alt,i*.5),14,f.SOFT,2)
	for i in 2:
		var profile:Dictionary=profiles[i]
		var curve:=PackedVector2Array()
		var col:=Color(r.COLORS["high" if i==0 else "low"])
		var route:="高线" if i==0 else "低线"
		if descending:
			curve=book.section if i==0 else book.diversion
			col=MAIN if i==0 else BYPASS
			route="经板石坡" if i==0 else "经冷杉弯"
		else:
			for p:Vector2 in profile.points:
				curve.append(Vector2(1046.+482.*p.x/longest,456.+108.*(max_alt-p.y)/maxf(1.,max_alt-min_alt)))
		f.draw_circle(curve[-1],4.,col)
		var y:=610.+i*38.
		if descending and i==1:
			book.dashed(curve,col,2.5,6.)
			book.dashed(PackedVector2Array([Vector2(979,y),Vector2(1010,y)]),col,3.,6.)
		else:
			f.draw_polyline(curve,col,2.5,true)
			f.line(979,y,1010,y,col,3.)
		f.label(1027,y,"%s  %.0f m      爬升 +%.0f m      下降 %.0f m"%[route,profile.points[-1].x,profile.rise,profile.fall],17,col,0,true)
	f.line(979,686,1528,686,Color(f.PARCH,.24))
	if descending:
		if phone:book.profile_fix(fix)
		f.label(979,720,"杉界分路, 下板坪汇合. 剖面按板石坡里程对齐.",16,f.IV)
		f.label(979,755,"冷杉弯绕行 %.0f m / 多走 %.0f m / 最低 %.0f m"%[profiles[1].leg,profiles[1].leg-profiles[0].leg,profiles[1].lowest],16,BYPASS)
		f.label(979,784,"经过丹桦坪, 抵达棠峪林口完成穿越.",16,Color("ebcca5"))
		return
	f.label(979,720,"浅色实线  共线      浅色虚线  横切 %.0f m"%cross_length,16,f.IV)
	if book.sheet==4:
		f.label(979,762,"回望双齿岩. 两道岩齿重合时, 核对山脊走向.",16,Color("ebcca5"))
	else:
		f.label(979,755,"青色虚线  取水往返 %.0f m / 需挤压滤水器"% (2.*r.graph.sill.inlet),16,Color("9feaf4"))
		f.label(979,784,"蓝色虚线  闻公旧站撤离 / 到达后按两次 E 确认.",16,Color("9cdafa"))
