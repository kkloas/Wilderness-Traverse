extends RefCounted
const Cross=preload("res://Crossing.gd")
const Bedding=preload("res://characters/Bedding.gd")
var sim:Variant
var season:=0
var cues:={}
var guide:=""
var sub:=""
var guide_t:=0.
var wx:=""
var crouch:=false
var sitting:=0.
var low:=0.
var lying:Node3D
var falling:=0.
var angle:=0.
var timer:=0.
var impact:=0.
var slide:=false
var speed:=0.
var slide_t:=0.
var lateral:=0.
var drift:=Vector2.ZERO
var pitch_deg:=0.
var start_y:=0.
var runaway:=0.
var previous_y:=0.
var loose_slide:=false
var peak:=0.
var air_peak:=-INF
var slip_cooldown:=0.
var ledge:=false
var trapped:=false
var limits:=Rect2()
var slope_alert:=false
var rescue_pending:=false
var side:=0.
var effects:=true
var fall_count:=0

func _init(owner_node:Node)->void:
	sim=owner_node

func enter(fresh:bool)->void:
	if fresh:cues.clear();wx="";fall_count=0
	crouch=false;slide=false;falling=0.;sitting=0.;low=0.;angle=0.;impact=0.;guide_t=0.
	drift=Vector2.ZERO;air_peak=-INF;speed=0.;slide_t=0.;lateral=0.;peak=0.;slip_cooldown=0.
	ledge=false;trapped=false;slope_alert=false;rescue_pending=false
	runaway=0.;loose_slide=false
	var w:Variant=sim.scene
	limits=(Rect2(w.offset,Vector2(w.nx-1,w.nz-1)) if sim.chapter_id>=3 else Rect2(w.ORIGIN,Vector2(w.NX-1,w.NZ-1)*w.STEP)).grow(-2.)
	sim.core.altitude(w.player.position.y,true)
	if sim.chapter_id==2:
		sim.markers.append({"id":"gully_exit","role":"evac","at":sim.scene.at(Cross.EXIT),"radius":3.4})
	adjust_weather()

func adjust_weather()->void:
	if not is_instance_valid(sim.scene):return
	var sky:Variant=sim.scene.skyline if sim.chapter_id>=3 else sim.scene.highland
	sky.terrain.set_shader_parameter("season_tint",float(season-1))
	if sim.chapter_id>=3:sky.grass.set_shader_parameter("season_tint",float(season-1))
	if sim.chapter_id==2:sky.cover_mat.set_shader_parameter("season_tint",float(season-1))
	if sim.chapter_id<3:
		var needles:ShaderMaterial=sim.scene.crown if sim.chapter_id==1 else sim.scene.pine.spray
		needles.set_shader_parameter("season_tint",float(season-1))

func teach(id:String,headline:String,body:String,important:=false)->void:
	if season==2 or (season==1 and not important) or cues.has(id):return
	cues[id]=true
	guide=headline;sub=body;guide_t=7.5 if season==0 else 5.

func introduction()->void:
	match sim.chapter_id:
		1:teach("intro","初入林道","M 导航 / Shift 轻按慢跑, 长按加速 / I 体况")
		2:teach("trees","林线  /  盆景原","坡下没有路标. 继续上山可选近路或绕行树岛避风.",true)
		3:teach("ridge","敖山大梁  /  石海","迎风脊较短, 背风沟更稳. 看风向和体温再选路.",true)
		4:teach("divide","迷脊 / 飞航梁","高线短而迎风, 低线沿石河. 双齿岩与九叠石海之间可换线.",true)
		5:teach("cirque","冰斗 / 湖前石槛","回望台通往拔云台. 到闻公旧站按两次 E 可撤离.",true)

func prompt()->String:
	if slide:return "失足滑坠    %.1f m/s     按住 S 减速    A / D 纠偏"%speed
	if sim.core.state.down:return ""
	if falling>0.:return "跌倒  /  尝试起身"
	if trapped or ledge:return "地形受阻    /    沿缓坡折返, 或按 I 求救撤离"
	if slope_alert and sim.bike.mode=="ride":return "陡坡边缘    /    提前减速, 停稳可推行"
	if slope_alert:return "陡坡边缘    /    Ctrl 蹲行, 切勿直冲"
	if sim.core.state.injury>=2:return "跛行    /    停下休息, 按 I 查看伤势"
	return ""

func downhill(p:Vector2)->Vector2:
	var w:Variant=sim.scene
	var x:=Vector2(.65,0)
	var z:=Vector2(0,.65)
	return Vector2(w.ground_y(p-x)-w.ground_y(p+x),w.ground_y(p-z)-w.ground_y(p+z))/1.3

func drive(dt:float)->void:
	if sim.core.state.down or sim.rescue.stage=="contact":
		ledge=false
		slope_alert=false
		return
	var w:Variant=sim.scene
	var body:CharacterBody3D=w.player
	var p:Vector2=w.p2(body.position)
	var desired:=Vector2(body.velocity.x,body.velocity.z)
	if sim.bike.mode=="ride":
		desired=Vector2(-sin(sim.bike.heading),-cos(sim.bike.heading))*sim.bike.speed
	var off:float=sim.data_env.get("offset",0.)
	var d:=downhill(p)
	var grade:=d.length()
	var axis:=d.normalized()
	pitch_deg=rad_to_deg(atan(grade))
	var wet:float=clampf(sim.weather_read().rain+sim.core.state.wetness*.35,0.,1.)
	var moving_down:=maxf(0.,desired.normalized().dot(axis))
	var mode:String=sim.last_move_mode
	var threshold:=.63-.14*wet+(.18 if crouch else 0.)
	threshold-=float({"fast":.12,"jog":.055,"ride":.14,"carry":.07}.get(mode,0.))
	if mode in ["idle","careful","walk"]:threshold+=.037*sim.core.pole_count
	threshold-=.001*sim.core.state.dizzy+.025*sim.core.state.injury
	var outside:=off>1.85 or bool(sim.data_env.get("open_terrain",false))
	var gully:=bool(sim.data_env.get("gully",false))
	if mode=="ride":threshold+=.18*(1.-smoothstep(1.,4.5,sim.bike.speed))
	if gully:
		threshold+=.10 if crouch else -.105
		if crouch:threshold+=.06*wet
		threshold-=.14*smoothstep(50.,95.,sim.core.state.risk)
	elif not outside:threshold+=.58
	var unstable:=grade>threshold and (moving_down>(.72 if crouch and gully else .36) or (grade>1.12 and not trapped) or (falling>0. and outside and not trapped))
	slope_alert=outside and grade>threshold*.8 and not slide
	slip_cooldown=maxf(0.,slip_cooldown-dt)
	if not slide and unstable and slip_cooldown<=0. and (body.is_on_floor() or body.is_on_wall()) and sim.rest_until<=0.:
		slide=true;slide_t=0.;crouch=false;lateral=0.;trapped=false
		drift=desired*.58+axis*1.52
		start_y=body.position.y;peak=drift.length()
		runaway=0.;previous_y=start_y;loose_slide=gully
		sim.msg_t=0.;sim.sprint_needs_release=true
		sim.core._event("slide:start")
		if not sim.qaa:sim.play_sfx("slide",-9.,1.)
		sim.repaint()
	if slide:
		if not sim.qaa and int((slide_t+dt)*2.2)!=int(slide_t*2.2):sim.play_sfx("slide",-15.+minf(speed,12.)*.4,.9+.08*sin(slide_t*17.))
		slide_t+=dt
		var brake:=Input.is_physical_key_pressed(KEY_S)
		var steer:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		lateral=move_toward(lateral,steer,dt*4.)
		if body.is_on_floor() or body.is_on_wall():
			var norm:=1./sqrt(1.+grade*grade)
			var friction:=maxf(.12,.32-wet*.16)+(0.58 if brake else 0.)
			var cross_axis:=Vector2(body.basis.x.x,body.basis.x.z)
			if loose_slide:
				cross_axis=cross_axis.slide(axis)
				if brake:friction+=.16
				if brake and drift.length()<4.:runaway=maxf(0.,runaway-3.*dt)
			drift+=(axis*(9.8*grade*norm)+cross_axis*lateral*3.5)*dt
			drift=drift.move_toward(Vector2.ZERO,dt*(9.8*friction*norm+.013*drift.length_squared()))
			drift=drift.limit_length(22.)
		speed=drift.length()
		peak=maxf(peak,speed)
		desired=drift
		body.floor_snap_length=.26
	else:
		body.floor_snap_length=.50
		if is_finite(air_peak) and not body.is_on_floor():
			desired=drift.move_toward(desired,dt*1.4)
		drift=desired
	if body.is_on_floor():air_peak=body.position.y
	elif is_finite(air_peak):air_peak=maxf(air_peak,body.position.y)
	# The outermost terrain cells are the physical end of the mesh. Leave room to turn back.
	ledge=not limits.grow(-2.).has_point(p)
	if ledge:
		if (p.x<=limits.position.x and desired.x<0.) or (p.x>=limits.end.x and desired.x>0.):desired.x=0.
		if (p.y<=limits.position.y and desired.y<0.) or (p.y>=limits.end.y and desired.y>0.):desired.y=0.
	body.velocity.x=desired.x;body.velocity.z=desired.y

func resolve(dt:float)->void:
	var body:CharacterBody3D=sim.scene.player
	var hit:=false
	var collision_speed:=0.
	var side_hit:=lateral
	var ground:=body.is_on_floor()
	var drop:=maxf(0.,air_peak-body.position.y) if ground else 0.
	if ground:air_peak=body.position.y
	if not slide and drop<1.55:
		if sim.bike.mode=="ride":sim.bike.feedback(sim,dt)
		if trapped and body.get_position_delta().length()>.25*dt and falling<=0.:trapped=false
		return
	for i in body.get_slide_collision_count():
		var contact:=body.get_slide_collision(i)
		var normal:=contact.get_normal()
		if normal.y>.35:continue
		var impact_speed:float=-drift.dot(Vector2(normal.x,normal.z))
		if impact_speed>collision_speed:
			collision_speed=impact_speed
			side_hit=-normal.dot(body.basis.x)
		hit=collision_speed>maxf(1.,speed*.31)
	if slide and loose_slide:
		# Track only fast ground travel. Airborne drops use the separate landing test.
		if ground and drop<1.55:
			runaway+=maxf(0.,previous_y-body.position.y)*smoothstep(3.,6.,speed)
		previous_y=body.position.y
	var stalled:=slide_t>.38 and body.get_position_delta().length()<.14*dt
	if slide and not hit and not stalled and not (ground and (drop>=1.55 or (slide_t>.22 and speed<.85))):return
	var slide_drop:=maxf(0.,start_y-body.position.y) if slide else 0.
	var severity:=maxf(collision_speed,peak*.55) if hit else peak
	if not slide:severity=0.
	if absf(side_hit)<.05:side_hit=sin(body.position.x*1.7+body.position.z*.81)
	trapped=hit or stalled
	slide=false;slip_cooldown=2.2;drift=Vector2.ZERO;lateral=0.
	if sim.chapter_id>=3:sim.scene.cur_vel=Vector2.ZERO
	var before:int=sim.core.falls
	sim.core.impact(severity,drop,hit,side_hit,runaway if loose_slide else 0.)
	loose_slide=false
	if sim.core.falls>before:
		sim.core._event("slide:injury")
	else:
		sim.core._event("slide:land")
		sim.hint("稳住了  /  滑落 %.1f m"%slide_drop)
	sim.repaint()

# Evaluate the footprint only when T is pressed. Keep the entrance facing the seated player.
func pitch(tent:Node3D)->void:
	var w:Variant=sim.scene
	var person:CharacterBody3D=w.player
	var origin:Vector2=w.p2(person.position)
	var best:=INF
	var shape:=BoxShape3D.new()
	shape.size=Vector3(1.65,1.16,2.27)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.exclude=[person.get_rid()]
	var physics:=person.get_world_3d().direct_space_state
	for i in 24:
		var yaw:=person.rotation.y+PI*.5+i*TAU/24.
		var axis:=Vector2(sin(yaw),cos(yaw))
		var right:=Vector2(axis.y,-axis.x)
		var center:=origin+axis*2.88
		var y:float=w.ground_y(center)
		var rx:float=(w.ground_y(center+right*.74)-w.ground_y(center-right*.74))/1.48
		var rz:float=(w.ground_y(center+axis)-w.ground_y(center-axis))*.5
		var err:=0.
		for x:float in [-.74,0.,.74]:
			for z:float in [-1.07,0.,1.07]:
				err=maxf(err,absf(w.ground_y(center+right*x+axis*z)-(y+x*rx+z*rz)))
		var score:=err*4.+absf(rx)+absf(rz)+absf(y-person.position.y)*.15+.09*(1.-cos(i*TAU/24.))
		if sim.chapter_id==1 and (center.x<267.55 or center.x>270.2 or absf(center.y+83.)>4.):score+=1.1
		if score>=best:continue
		var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-atan(rz))*Basis(Vector3.BACK,atan(rx))
		var p:=Vector3(center.x,y+minf(err,.07)+.025,center.y)
		query.transform=Transform3D(basis,p+basis.y*.71)
		if not physics.intersect_shape(query,1).is_empty():score+=25.
		if score<best:
			tent.transform=Transform3D(basis,p)
			best=score

func clear_bedding()->void:
	if is_instance_valid(lying):lying.queue_free()
	lying=null

func bedding()->void:
	var active:Dictionary=sim.core.state.bedding
	if active.is_empty() or sim.qaa:
		clear_bedding()
		return
	var in_tent:bool=sim.tent_until>0. and is_instance_valid(sim.camp_mesh)
	# Keep the original footprint when adding a layer after turning the camera.
	var pose:Transform3D=sim.scene.player.transform.translated_local(Vector3(.68,0.,-.39))
	if in_tent:pose=sim.camp_mesh.transform
	elif is_instance_valid(lying):pose=lying.transform
	clear_bedding()
	lying=Node3D.new()
	sim.scene.add_child(lying)
	lying.transform=pose
	Bedding.lay(lying,sim.scene,active,in_tent)

func tick(dt:float)->void:
	timer+=dt
	sim.core.altitude(sim.scene.player.position.y)
	guide_t=maxf(0.,guide_t-dt)
	falling=maxf(0.,falling-dt)
	var core:Variant=sim.core
	var s:Dictionary=core.state
	if fall_count<core.falls:
		fall_count=core.falls
		falling=2.45 if s.down else 1.65
		sim.rescue.landed()
		sim.sprint_needs_release=true
		sim.end_rest()
		sim.hint(s.last_use_note if not str(s.last_use_note).is_empty() else "跌倒  /  按 I 检查伤势")
		sim.repaint()
		if not sim.qaa:sim.play_sfx("fall",-8.,randf_range(.92,1.06))
	if sim.qaa:return
	var seated:bool=sim.rest_until>0. or slide or falling>.55
	sitting=move_toward(sitting,float(seated),dt*(4.6 if slide or falling>0. else 2.3))
	low=move_toward(low,float(crouch and not seated),dt*3.6)
	impact=move_toward(impact,float(falling>1.17),dt*5.)
	side=move_toward(side,core.tilt*smoothstep(30.,96.,s.risk),dt*1.8)
	var wx_id:=str(sim.weather_read().get("id",""))
	if wx_id!=wx:
		if wx!="" and sim.navigation and s.battery>0.:
			var suggestions:={"fog":"看近处路标, 对照 M 地图和地形.","rain":"湿坡更容易打滑. 穿防雨层, 下坡松开 Shift.","snow":"雪会加速失温, 先加保暖层再找背风点.","wind":"阵风会打乱脚步, 可以走背风支路.","clear":"云开了. 先辨认来路和下一个地标.","overcast":"云层加厚, 留意后续天气预警."}
			teach("wx:"+wx_id,"天气变化  /  "+str(sim.WX.get(wx_id,"")),suggestions.get(wx_id,""))
		wx=wx_id
	if core.tilt!=0 and sim.bike.mode=="ride":teach("brake","车轮失稳","轻点反侧 A / D 扶正, 连按 S 稳车. 按住 S 刹停.",true)
	elif core.tilt!=0:teach("balance","正在失衡","松开 Shift, 停下或朝倾斜反侧调整. Ctrl 蹲行能稳住脚步.",true)
	elif s.dizzy>36.:teach("altitude","高处眩晕","爬升太快, 降低速度或坐休. I 查看体况.",true)
	elif s.temperature<35.9:teach("cold","体温下降","用 3 换保暖层. 背风处按 C 坐休, 在营地用 T 搭帐.")
	elif s.hr>151.:teach("hr","心率过高","持续冲刺会增加失衡风险. 放慢步速或停下恢复.")
	elif sim.here().get("role","")=="camp":teach("camp","抵达旧营地","E 搜索物资, C 坐休, Tab 铺寝具, T 搭帐并铺床.")

func pose(dt:float,camera:Camera3D)->void:
	var s:Dictionary=sim.core.state
	var hr:=smoothstep(144.,178.,s.hr)
	var chill:float=sim.core.frost
	var h:=lerpf(1.65-.45*low-.76*sitting-.13*impact,.356,sim.rescue.prone)
	var hit:CollisionShape3D=sim.scene.player.get_child(0) as CollisionShape3D
	if hit and hit.shape is CapsuleShape3D:
		hit.shape.height=h+.14
		hit.position.y=hit.shape.height*.5+.015
	camera.position.y+=h-1.65
	var motion:=float(effects and sim.opt_bob)
	var breath:=sin(timer*(3.3+hr*1.7))
	var tremble:=sin(timer*31.)*.61+sin(timer*47.)*.39
	camera.position.y+=motion*(breath*.013*hr+tremble*.006*chill)
	angle=lerpf(angle,(-side*.106+.21*impact+(.017*lateral if slide else 0.)),clampf(dt*7.,0.,1.))
	camera.rotation.z+=motion*(angle+hr*.006*sin(timer*6.6)+chill*tremble*.011)
	var dizzy:=smoothstep(24.,85.,s.dizzy)
	camera.rotation.z+=motion*dizzy*.028*sin(timer*1.46)
	if slide:
		var tumbling:=smoothstep(1.,12.,speed)
		camera.rotation.z+=motion*tumbling*(.067*sin(slide_t*5.7)+.017*sin(slide_t*13.))
		camera.position.y+=motion*tumbling*.024*sin(slide_t*17.)
	camera.fov+=motion*(hr*1.2+dizzy*1.7*sin(timer*1.85))
	sim.body_model.position.z=.327-.18*sitting
