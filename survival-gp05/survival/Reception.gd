extends RefCounted

const Cross=preload("res://Crossing.gd")
var sim:Variant
var raised:=false
var lift:=0.
var bars:=0
var stable:=0.
var lock_pos:=Vector3.INF
var calibrated_until:=-1.
var line:=PackedVector2Array()
var followed:=false
var check_in:=0.
var status:=""
var last_weather:={}
var cached_at:=-1.

func _init(owner_node:Node)->void:
	sim=owner_node

func enter()->void:
	raised=false
	lift=0.
	stable=0.
	bars=0
	lock_pos=Vector3.INF
	calibrated_until=-1.
	followed=false
	line.clear()
	var w:Variant=sim.scene
	match sim.chapter_id:
		1:line=PackedVector2Array([w.FORK_A,w.LOG_P,Vector2(42,-60),w.FORK_C])
		2:line=PackedVector2Array([w.LOOK,Cross.CHUTE[0],Cross.CHUTE[1],Cross.EXIT])
		3:line=PackedVector2Array([w.main(240),w.shift(279,11.),w.shift(349,13.),w.main(392)])

func signal_bars(search:bool)->int:
	var w:Variant=sim.scene
	var p:Vector3=w.player.position
	var q:Vector2=w.p2(p)
	var z:String=sim._landmark_zone()[0]
	var base:=.74
	if sim.chapter_id==1:base=.68 if z in ["crest","hut","trailhead"] else .08
	elif sim.chapter_id==2:base=.07 if Cross.in_gully(q) or sim.progress<160. else .66
	elif sim.data_env.get("shelter",false) or sim.data_env.get("route_lee",false):base=.08
	elif sim.chapter_id>=4:base=lerpf(1.25,.06,w.shelter(q))
	if z in ["window","edge","gate","fork","pale_lookout","rig","lip","peak","saddle","cairns","teeth","pass"]:base=2.58
	if sim.chapter_id==2 and q.distance_to(w.EXIT)<10.:base=2.6
	var extra:=clampf(p.y-w.ground_y(q),0.,2.)*.65
	var wx:Dictionary=sim.weather_read()
	var penalty:=.32 if wx.id=="snow" or wx.get("local_wind",wx.wind)>13. else 0.
	if search:
		var forward:Vector2=-w.p2(w.player.basis.z)
		var rise:float=w.ground_y(q+forward*12.)-p.y
		extra+=smoothstep(-2.,4.,-rise)*1.16
	return clampi(floori(base+extra-penalty),0,3)

func locked()->bool:
	var pos:Vector3=sim.scene.player.position
	return lock_pos!=Vector3.INF and pos.distance_to(lock_pos)<4. and absf(pos.y-lock_pos.y)<.65 and sim.core.state.elapsed<calibrated_until

func network()->int:
	if sim.core.state.phone_frozen or sim.core.state.battery<=0.:return 0
	if sim.core.touring:return 3
	return maxi(2 if locked() else 0,signal_bars(false))

func call_error()->String:
	var s:Dictionary=sim.core.state
	if s.phone_frozen:return "低温保护 / 先让手机回温"
	if s.battery<=0.:return "手机没电 / 连接充电宝"
	if s.battery<4.:return "电量不足以拨号 / 连接充电宝"
	if network()<2:return "信号不足 / 换到开阔处, 按住 U 搜信号"
	return ""

func can_call()->bool:
	return call_error().is_empty()

# Keep the last report on the device. Simulation weather remains live.
func report(current:Dictionary)->Dictionary:
	if sim.core.touring:return current
	var now:float=sim.core.state.elapsed
	var online:=network()>0
	if last_weather.is_empty() or cached_at>now or online:
		last_weather=current.duplicate()
		cached_at=now
		return current if online else offline()
	return offline()

func offline()->Dictionary:
	var saved:=last_weather.duplicate()
	saved.offline=true
	saved.warning=""
	saved.warning_label=""
	return saved

func frame(dt:float)->void:
	var s:Dictionary=sim.core.state
	check_in-=dt
	var want:=Input.is_physical_key_pressed(KEY_U)
	raised=want and s.battery>0. and not s.phone_frozen and not sim.busy() and not sim.bike.attached() and sim.rescue.stage=="" and not sim.trail.climb.scrambling
	lift=move_toward(lift,1. if raised else 0.,dt*3.)
	if not raised:
		stable=0.
		status=""
		return
	if check_in<=0.:
		check_in=.10
		bars=signal_bars(true)
	stable=minf(1.5,stable+dt) if bars>0 and lift>=.96 and sim.scene.player.velocity.length()<.5 else 0.
	if stable>=1.5 and not locked():
		lock_pos=sim.scene.player.position
		calibrated_until=s.elapsed+60.
		sim.read_weather(sim.progress,sim.scene.skyline.visible_distance if sim.chapter_id==3 else 0.)
		sim.core._event("signal_lock")
		sim.repaint()
	if locked() and s.battery<4.:status="电量不足以拨号 / 请先充电"
	elif locked():
		var wx:Dictionary=sim.weather_read()
		status="定位已校准  /  %s  /  按住 R 求救"%("预警 "+str(sim.WX.get(wx.warning,wx.warning)) if wx.warning!="" else "暂无预警")
	elif bars==0:status="无服务  /  缓慢转身或换到高处"
	elif sim.scene.player.velocity.length()>=.5:status="已发现信号  /  停稳后保持 1.5 秒"
	else:status="%d 格信号  /  保持 %.1f 秒"%[bars,1.5-stable]

func gps_shift()->Vector2:
	var s:Dictionary=sim.core.state
	if sim.core.touring or s.elapsed<calibrated_until:return Vector2.ZERO
	var wx:Dictionary=sim.weather_read()
	if not ((wx.id=="fog" and s.altitude>2800.) or (s.altitude>2800. and sim.data_env.get("route_lee",false) and wx.visibility<55.)):return Vector2.ZERO
	return Vector2.from_angle(s.elapsed*.088)*(6.5+2.5*sin(s.elapsed*.17))

func track()->void:
	if line.is_empty() or not sim.core.inventory.has("wild_track") or sim.trail_cues.has("wild_track_trap"):return
	var p:Vector2=sim.scene.p2(sim.scene.player.position)
	var closest:=INF
	for i in range(1,line.size()):
		var point:=Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i])
		closest=minf(closest,point.distance_to(p))
	var gap:float=sim.data_env.get("offset",0.)
	if gap<2. or closest>9.:followed=false
	elif closest<4. and gap>3.:followed=true
	if followed and (sim.trail.slide or gap>18.):
		sim.trail_cues["wild_track_trap"]=true
		sim.core._event("wild_track_trap")
		sim.hint("网友说'有腿就行', 没说腿能不能保住")
