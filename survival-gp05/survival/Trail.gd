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
var climb:Variant
var pitch_deg:=0.
var start_y:=0.
var runaway:=0.
var previous_y:=0.
var loose_slide:=false
var peak:=0.
var air_peak:=-INF
var slip_cooldown:=0.
var slip_time:=0.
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
	climb=preload("res://survival/Climb.gd").new(sim)
	if fresh:cues.clear();wx="";fall_count=0
	crouch=false;slide=false;falling=0.;sitting=0.;low=0.;angle=0.;impact=0.;guide_t=0.
	drift=Vector2.ZERO;air_peak=-INF;speed=0.;slide_t=0.;lateral=0.;peak=0.;slip_cooldown=0.;slip_time=0.
	sim.core.balance_grace=sim.core.BALANCE_WINDOW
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
	var tint:=float(season-1)
	sky.terrain.set_shader_parameter("season_tint",tint)
	if sim.chapter_id>=3:
		if sky.preview_terrain:sky.preview_terrain.set_shader_parameter("season_tint",tint)
		if sky.underfoot:sky.underfoot.set_shader_parameter("season_tint",tint)
		sky.grass.set_shader_parameter("season_tint",tint)
		sky.range_mat.set_shader_parameter("season_tint",tint)
		for mat:ShaderMaterial in sky.fir_tints:
			mat.set_shader_parameter("season_tint",1. if season==2 else sky.fir_tints[mat])
	else:
		# The title scene can be built before the player picks a season.
		for mat:ShaderMaterial in sky.woodland_materials:
			mat.set_shader_parameter("season_tint",tint)
		var needles:ShaderMaterial=sim.scene.crown if sim.chapter_id==1 else sim.scene.pine.spray
		needles.set_shader_parameter("season_tint",tint)

func teach(id:String,headline:String,body:String,important:=false)->void:
	if season==2 or (season==1 and not important) or cues.has(id):return
	cues[id]=true
	guide=headline;sub=body;guide_t=7.5 if season==0 else 5.

func introduction()->void:
	if sim.core.touring and sim.chapter_id==1:
		guide="骑行畅游  /  棠口林道"
		sub="沿路看风景, 无需补给. M 地图, B 下车或召回山地车."
		guide_t=8.
		return
	match sim.chapter_id:
		1:teach("intro","初入林道","M 导航 / Shift 轻按慢跑, 长按加速 / I 体况")
		2:teach("trees","林线  /  盆景原","坡下没有路标. 继续上山可选近路或绕行树岛避风.",true)
		3:teach("ridge","敖山大梁  /  石海","W + 空格攀岩, 在岩沿按空格下行. U 举高手机找信号.",true)
		4:teach("divide","迷脊 / 飞航梁","高线短而迎风, 低线沿石河. 双齿岩与九叠石海之间可换线.",true)
		5:teach("cirque","冰斗 / 湖前石槛","经回望台登顶后还需下山. 到闻公旧站按两次 E 可撤离.",true)
		6:teach("descent","归谷 / 棠峪林口","杉界分两路. 板石坡短而陡, 冷杉弯绕行避风, 两路在下板坪汇合.",true)

func prompt()->String:
	if sim.core.state.down and sim.scene.player.velocity.y < -3. and not sim.scene.player.is_on_floor() and not sim.scene.player.is_on_wall():return "失去支撑 / 正在坠落"
	if slide and sim.core.state.down:
		if sim.core.state.stamina<=0.:return "手臂已脱力 / A D 调整方向"
		return "正在滑落  /  按住 S 用手撑住  /  A D 调整方向"
	if slide:return "失足滑坠    %.1f m/s     按住 S 减速    A / D 纠偏"%speed
	if sim.core.state.down:return "前方陡坡 / 沿坡横移, 避免向下直爬" if slope_alert else ""
	if falling>0.:return "跌倒  /  尝试起身"
	if climb!=null and climb.prompt!="":return climb.prompt
	if sim.chapter_id==2 or (sim.chapter_id==3 and sim.full_route):
		var q:=Cross.pass_frame(sim.scene.p2(sim.scene.player.position))
		if absf(q.x)>Cross.HALF_WIDTH and Cross.pass_edge(q,sim.chapter_id==3)>-6.:
			return "山脊边缘  /  向双裂岩靠拢, 两侧草坡都能通过"
	if trapped or ledge:return "地形受阻    /    沿缓坡折返, 或按 I 求救撤离"
	if slope_alert and sim.bike.mode=="ride":return "陡坡边缘    /    提前减速, 停稳可推行"
	if slope_alert:return "陡坡边缘    /    Ctrl 蹲行, 切勿直冲"
	return ""

func downhill(p:Vector2)->Vector2:
	var w:Variant=sim.scene
	var x:=Vector2(.65,0)
	var z:=Vector2(0,.65)
	return Vector2(w.ground_y(p-x)-w.ground_y(p+x),w.ground_y(p-z)-w.ground_y(p+z))/1.3

# Crawl stability depends on the arms and the surface, not on walking poles.
func crawl_grip(wet:float)->float:
	var core:Variant=sim.core
	var grip:=1.-.22*wet-.15*smoothstep(.35,1.25,core.load_ratio())
	if sim.data_env.get("terrain","")=="snow":grip-=.14
	if core.arm_hurt():grip-=.18
	grip-=.26*(1.-smoothstep(0.,30.,core.state.stamina))
	return clampf(grip,.25,1.)

# The smooth terrain estimate can be steeper than the actual foothold.
# Require sustained downhill travel. A single triangle cannot start a slide.
func slip_ready(dt:float,unstable:bool,crawl:bool,axis:Vector2)->bool:
	if not unstable or crawl:
		slip_time=0.
		return unstable
	var riding:bool=sim.bike.mode=="ride"
	var input:=int(sim.data_env.get("counter",0))
	var correcting:bool=input*sim.core.tilt<0
	var stopping:bool=(sim.bike.brake or sim.bike.speed<.6) if riding else sim.last_move_mode=="idle"
	if stopping or correcting or (riding and sim.bike.correction>0.):
		slip_time=0.
		return false
	var right:Vector3=sim.scene.player.basis.x
	var window:float=sim.core.BALANCE_WINDOW
	slip_time+=dt
	sim.data_env["slope_warning"]=true
	if slip_time<window:
		var level:=lerpf(40. if riding else 54.,89.,slip_time/window)
		sim.core.warn_lean(level,axis.dot(Vector2(right.x,right.z)))
		return false
	slip_time=0.
	return true

func drive(dt:float)->void:
	if sim.rescue.stage=="contact":
		slip_time=0.
		ledge=false
		slope_alert=false
		return
	var w:Variant=sim.scene
	var body:CharacterBody3D=w.player
	var p:Vector2=w.p2(body.position)
	var desired:=Vector2(body.velocity.x,body.velocity.z)
	var crawl:bool=sim.core.state.down
	if sim.bike.mode=="ride":
		desired=Vector2(-sin(sim.bike.heading),-cos(sim.bike.heading))*sim.bike.speed
	var off:float=sim.data_env.get("offset",0.)
	var d:=downhill(p)
	var grade:=d.length()
	var axis:=d.normalized()
	var uphill:=Vector2(body.basis.z.x,body.basis.z.z).dot(axis)
	if climb.drive(dt,grade,uphill):
		slip_time=0.
		air_peak=body.position.y
		slope_alert=false
		return
	# A horizontal shelf can sit over very steep underlying terrain.
	if body.is_on_floor() and (crawl or (grade>.4 and (body.position.y>w.ground_y(p)+.13 or tan(body.get_floor_angle())<grade-.16))):
		grade=tan(body.get_floor_angle())
		var n:=body.get_floor_normal()
		axis=Vector2(n.x,n.z).normalized()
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
	if not gully:threshold=maxf(threshold,.44 if mode in ["ride","fast","jog"] else .53)
	var unstable:=grade>threshold and (moving_down>(.72 if crouch and gully else .36) or (grade>1.12 and not trapped))
	var grip:=crawl_grip(wet) if crawl else 1.
	var too_steep:=false
	if crawl:
		# A low stance helps on traverses. Even a stationary body slips on a steep face.
		threshold=.27+.48*grip
		too_steep=grade>threshold+.24 and not trapped
		unstable=too_steep or (grade>threshold and moving_down>.22)
	slope_alert=not sim.core.touring and (outside or crawl) and grade>threshold*.8 and not slide
	slip_cooldown=maxf(0.,slip_cooldown-dt)
	var exposed:bool=not sim.core.touring and not slide and unstable and (body.is_on_floor() or body.is_on_wall())
	exposed=exposed and (slip_cooldown<=0. or too_steep) and (sim.rest_until<=0. or crawl) and (falling<=0. or crawl)
	if slip_ready(dt,exposed,crawl,axis):
		sim.rescue.cancel_wait()
		if sim.rest_until>0.:sim.end_rest()
		slide=true;slide_t=0.;crouch=false;lateral=0.;trapped=false
		drift=desired*.58+axis*1.52
		start_y=body.position.y;peak=drift.length()
		runaway=0.;previous_y=start_y;loose_slide=gully or crawl
		sim.msg_t=0.;sim.sprint_needs_release=true
		sim.core._event("slide:start")
		if not sim.qaa:sim.play_sfx("slide",-9.,1.)
		sim.repaint()
	if slide:
		if not sim.qaa and int((slide_t+dt)*2.2)!=int(slide_t*2.2):sim.play_sfx("slide",-15.+minf(speed,12.)*.4,.9+.08*sin(slide_t*17.))
		slide_t+=dt
		var brake:bool=Input.is_physical_key_pressed(KEY_S) and (not crawl or sim.core.state.stamina>0.)
		var steer:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		lateral=move_toward(lateral,steer,dt*4.)
		if body.is_on_floor() or body.is_on_wall():
			var norm:=1./sqrt(1.+grade*grade)
			var friction:=maxf(.12,.32-wet*.16)
			if crawl:
				if brake:
					friction+=.92*grip
					sim.core.spend_climb(dt*(8.+6.*(1.-grip)))
			elif brake:friction+=.58
			var cross_axis:=Vector2(body.basis.x.x,body.basis.x.z)
			if loose_slide:
				cross_axis=cross_axis.slide(axis)
				if brake and not crawl:friction+=.16
				if brake and drift.length()<4.:runaway=maxf(0.,runaway-3.*dt)
				if crawl and not axis.is_zero_approx():
					var across:=Vector2(-axis.y,axis.x)
					cross_axis=across*grip*(-1. if across.dot(cross_axis)<0. else 1.)
			drift+=(axis*(9.8*grade*norm)+cross_axis*lateral*3.5)*dt
			drift=drift.move_toward(Vector2.ZERO,dt*(9.8*friction*norm+.013*drift.length_squared()))
			drift=drift.limit_length(22.)
		speed=drift.length()
		peak=maxf(peak,speed)
		desired=drift
		body.floor_snap_length=.26
	else:
		# Shorten a slipping stride while there is still footing to regain.
		# Keep the lateral component available for crossing the fall line.
		if slip_time>0. and sim.bike.mode!="ride":
			desired-=axis*maxf(0.,desired.dot(axis)-.65)
		body.floor_snap_length=.14 if crawl else .50
		if is_finite(air_peak) and not body.is_on_floor() and not sim.bike.hop.flying:
			desired=drift if crawl else drift.move_toward(desired,dt*1.4)
		drift=desired
	if body.is_on_floor() or (crawl and not is_finite(air_peak)):air_peak=body.position.y
	elif is_finite(air_peak):air_peak=maxf(air_peak,body.position.y)
	# The outermost terrain cells are the physical end of the mesh. Leave room to turn back.
	ledge=not limits.grow(-2.).has_point(p)
	if ledge:
		if (p.x<=limits.position.x and desired.x<0.) or (p.x>=limits.end.x and desired.x>0.):desired.x=0.
		if (p.y<=limits.position.y and desired.y<0.) or (p.y>=limits.end.y and desired.y>0.):desired.y=0.
	body.velocity.x=desired.x;body.velocity.z=desired.y
	if sim.bike.mode=="ride" and not slide:sim.bike.hop.drive(sim,dt)

func resolve(dt:float)->void:
	var body:CharacterBody3D=sim.scene.player
	if climb.scrambling:body.floor_max_angle=climb.walk_angle
	var hit:=false
	var collision_speed:=0.
	var side_hit:=lateral
	var ground:=body.is_on_floor()
	var drop:=maxf(0.,air_peak-body.position.y) if ground else 0.
	if ground:air_peak=body.position.y
	if not slide and (drop<1.55 or sim.bike.hop.flying):
		if sim.bike.mode=="ride":sim.bike.feedback(sim,dt)
		if ground and sim.bike.hop.flying:sim.bike.hop.land(sim,drop)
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
	slide=false;slip_cooldown=.35 if sim.core.state.down else 2.2
	drift=Vector2.ZERO;lateral=0.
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
		slip_time=0.
		if not s.down:slip_cooldown=maxf(slip_cooldown,falling+2.25)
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
		if not sim.core.touring and wx!="" and sim.navigation and sim.radio.network()>0.:
			var suggestions:={"fog":"看近处路标, 对照 M 地图和地形.","rain":"湿坡更容易打滑. 穿防雨层, 下坡松开 Shift.","snow":"雪会加速失温, 先加保暖层再找背风点.","wind":"阵风会打乱脚步, 可以走背风支路.","clear":"云开了. 先辨认来路和下一个地标.","overcast":"云层加厚, 留意后续天气预警."}
			teach("wx:"+wx_id,"天气变化  /  "+str(sim.WX.get(wx_id,"")),suggestions.get(wx_id,""))
		wx=wx_id
	if core.tilt!=0 and sim.bike.mode=="ride":teach("brake","车轮失稳","轻点反侧 A / D 扶正, 连按 S 稳车. 按住 S 刹停.",true)
	elif core.tilt!=0:teach("balance","正在失衡","松开 Shift, 停下或朝倾斜反侧调整. Ctrl 蹲行能稳住脚步.",true)
	elif s.dizzy>36.:teach("altitude","高处眩晕","爬升太快, 降低速度或坐休. I 查看体况.",true)
	elif s.temperature<35.9:teach("cold","体温下降","用 3 换保暖层. 背风处按 C 坐休, 在营地用 T 搭帐.")
	elif s.hr>151.:teach("hr","心率过高","持续冲刺会增加失衡风险. 放慢步速或停下恢复.")
	elif sim.here().get("role","")=="camp":teach("camp","抵达旧营地","E 搜索物资, C 坐休, Tab 铺寝具, T 搭帐并铺床.")

# One slow cycle for the camera and HUD. Leave the centre visible even at peak.
func vision_pulse()->float:
	var t:=fposmod(timer,7.2)
	return smoothstep(0.,.20,t)*(1.-smoothstep(.26,.78,t))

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
	var dizzy:=smoothstep(8.,64.,s.dizzy)
	var hypoxia:=float(s.altitude_stage)/3.
	var shiver:=dizzy*(.30+.70*vision_pulse())
	camera.rotation.z+=motion*(dizzy*.034*sin(timer*1.46)+shiver*.016*tremble)
	camera.position.x+=motion*shiver*.022*sin(timer*23.)
	camera.position.y+=motion*(shiver*.014*tremble+hypoxia*.026*breath)
	if slide:
		var tumbling:=smoothstep(1.,12.,speed)
		camera.rotation.z+=motion*tumbling*(.067*sin(slide_t*5.7)+.017*sin(slide_t*13.))
		camera.position.y+=motion*tumbling*.024*sin(slide_t*17.)
	camera.fov+=motion*(hr*1.2+dizzy*1.7*sin(timer*1.85)-hypoxia*(2.4+1.6*breath))
	camera.fov+=motion*smoothstep(.25,.90,s.delirium)*1.05*sin(timer*1.6)
	sim.body_model.position.z=.327-.18*sitting
