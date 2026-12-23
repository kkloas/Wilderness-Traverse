extends RefCounted

# A step follows two collision-tested legs. The ordinary CharacterBody still
# moves and resolves contacts once per physics frame, including on descent.
var sim:Variant
var active:=false
var scrambling:=false
var start:=Vector3.ZERO
var finish:=Vector3.ZERO
var elapsed:=0.
var duration:=0.
var progress:=0.
var height:=0.
var descent:=false
var turning:=0.
var bow:=0.
var gaze:=0.
var strain:=0.
var regrip:=false
var cooldown:=0.
var prompt:=""
var probe_time:=0.
var scramble_time:=0.
var walk_angle:=0.
var low_step:=false
var grips:Dictionary={}

func _init(owner_node:Node)->void:
	sim=owner_node

func ray(a:Vector3,b:Vector3)->Dictionary:
	var body:CharacterBody3D=sim.scene.player
	var query:=PhysicsRayQueryParameters3D.create(a,b,body.collision_mask,[body.get_rid()])
	return body.get_world_3d().direct_space_state.intersect_ray(query)

func _shape(hit:Dictionary)->Node:
	if hit.is_empty() or not hit.collider is StaticBody3D:return null
	var body:StaticBody3D=hit.collider
	return body.shape_owner_get_owner(body.shape_find_owner(hit.shape))

func rock(hit:Dictionary)->bool:
	var shape:=_shape(hit)
	return shape!=null and shape.has_meta("scramble")

func on_stone(p:Vector3)->bool:
	var stone:=_shape(ray(p+Vector3.UP*.09,p-Vector3.UP*.16))
	return stone!=null and stone.has_meta("foothold")

func ledge(dir:Vector3,manual:bool)->Vector3:
	var target:=_probe(dir,manual)
	if target!=Vector3.INF or not manual:return target
	# At the seam between rocks, try a handhold just to either side.
	for angle in [-.26,.26]:
		target=_probe(dir.rotated(Vector3.UP,angle),true)
		if target!=Vector3.INF:return target
	return Vector3.INF

func _probe(dir:Vector3,manual:bool)->Vector3:
	low_step=false
	var body:CharacterBody3D=sim.scene.player
	var p:=body.position
	var reach:=1.02 if manual else .72
	var face:Dictionary={}
	for level:float in [.115,.46,1.02]:
		var at:=p+Vector3.UP*level
		var hit:=ray(at,at+dir*reach)
		if not manual and hit.is_empty():break
		if hit.is_empty() or not hit.collider is StaticBody3D:continue
		# A tilted, walkable tread isn't the front face of a step.
		if hit.normal.y>.72 and rock(hit) and _shape(hit).has_meta("foothold"):continue
		if rock(hit) or (manual and hit.normal.y<.65):
			face=hit
			break
		if not manual and level>.4:break
	var down:=face.is_empty()
	var target:Vector3
	var min_drop:=.36
	if down:
		if not manual:return Vector3.INF
		var under:=ray(p+Vector3.UP*.13,p-Vector3.UP*.12)
		if under.is_empty() or not under.collider is StaticBody3D or under.normal.y<.76:return Vector3.INF
		if not rock(under):min_drop=.55
		var stone:=_shape(under)
		if stone!=null and stone.has_meta("foothold") and not stone.has_meta("ledge"):return Vector3.INF
		target=p+dir*.91
	else:
		if face.normal.dot(dir)>(-.40 if manual else -.58):return Vector3.INF
		target=face.position+dir*.39
		target.y=p.y
	var top:=ray(target+Vector3.UP*1.95,target-Vector3.UP*1.88)
	if top.is_empty() or not top.collider is StaticBody3D or top.normal.y<.76:return Vector3.INF
	if not manual and not rock(top):return Vector3.INF
	target=top.position
	var rise:=target.y-p.y
	if (down and rise>-min_drop) or (not down and rise<.12) or absf(rise)>1.80:return Vector3.INF
	if not sim.trail.limits.grow(-2.).has_point(Vector2(target.x,target.z)):return Vector3.INF
	# A central ray alone can land on a narrow tip or the far side of a gap.
	for offset:Vector3 in [dir,-dir,dir.cross(Vector3.UP),Vector3.UP.cross(dir)]:
		var q:=target+offset*.21
		var foot:=ray(q+Vector3.UP*.23,q-Vector3.UP*.23)
		if foot.is_empty() or not foot.collider is StaticBody3D or foot.normal.y<.74:return Vector3.INF
	var from:=body.global_transform
	var lift:=maxf(0.,rise)+.10
	if body.test_move(from,Vector3.UP*lift):return Vector3.INF
	from.origin.y+=lift
	var across:=Vector3(target.x-p.x,0.,target.z-p.z)
	if body.test_move(from,across):return Vector3.INF
	from.origin+=across
	if body.test_move(from,Vector3.DOWN*(from.origin.y-target.y-.05)):return Vector3.INF
	if not down and rise<=.64:
		# Measure the riser at the lip. The slope on either side of it is
		# already walkable and must not count towards the manual climb limit.
		var step:=_shape(top)
		if step!=null and step.has_meta("foothold") and not step.has_meta("ledge") and _shape(face)==step:
			var toe:Vector3=face.position-dir*.065
			var heel:=ray(toe+Vector3.UP*.62,toe-Vector3.UP*.78)
			var rim:=ray(toe+dir*.13+Vector3.UP*.62,toe+dir*.13-Vector3.UP*.44)
			low_step=not heel.is_empty() and _shape(rim)==step and rim.position.y-heel.position.y<=.355
	return target

# Find two patches on the actual upper rock, moving in from its downhill
# edge. Keep the resulting transforms in world space while the body moves.
func _brace()->void:
	grips.clear()
	var high:=start if descent else finish
	var low:=finish if descent else start
	var stone:=_shape(ray(high+Vector3.UP*.1,high-Vector3.UP*.16))
	if stone==null or not stone.has_meta("ledge"):return
	var forward:=Vector3(high.x-low.x,0.,high.z-low.z).normalized()
	var across:=forward.cross(Vector3.UP)
	for i in 2:
		var side:=1. if i==0 else -1.
		for k in range(12,-1,-1):
			var p:=high+across*(.205*side)-forward*(.065*k)
			var patch:=ray(p+Vector3.UP*.28,p-Vector3.UP*.24)
			if _shape(patch)!=stone or patch.normal.y<.78:continue
			p+=forward*.105
			var grip:=ray(p+Vector3.UP*.28,p-Vector3.UP*.24)
			if _shape(grip)!=stone or grip.normal.y<.8:continue
			var normal:Vector3=grip.normal
			var aim:=forward.slide(normal).normalized()
			grips[i]=Transform3D(Basis.looking_at(aim,normal),grip.position)
			break

func difficulty(h:float,down:bool)->Vector2:
	var c:Variant=sim.core
	var s:Dictionary=c.state
	var wx:Dictionary=sim.weather_read()
	var wet:=clampf(float(wx.rain)+s.wetness*.45+(.6 if sim.data_env.terrain=="snow" else 0.),0.,1.)
	var wind:=clampf((float(wx.get("local_wind",wx.wind))-6.)/18.,0.,1.)
	var load_factor:float=c.load_ratio()*.39
	var power:=float(c.persona[1])
	var agility:=float(c.persona[3])
	var injury:float=s.injury*.16+s.dizzy*.003+maxf(0.,32.-s.stamina)*.009
	if c.arm_hurt():injury+=.28
	var slip:=wet*.26+wind*.21+injury+load_factor*.45+(4.-agility)*.11
	if c.equipped.get("hands","")=="gloves":slip-=.08
	var effort:=1.+load_factor+injury+wet*.16+(4.-agility)*.10
	if not down:effort+=(3.-power)*.13*h-.17*c.jog_form(0.)
	return Vector2(maxf(.65,effort),maxf(0.,slip))

func drive(dt:float,grade:float,uphill:float)->bool:
	var body:CharacterBody3D=sim.scene.player
	if active:
		_advance(dt)
		return true
	var held:=Input.is_physical_key_pressed(KEY_SPACE)
	var moving:=Input.is_physical_key_pressed(KEY_W)
	var s:Dictionary=sim.core.state
	cooldown=maxf(0.,cooldown-dt)
	probe_time-=dt
	scrambling=false
	if sim.qaa or sim.trail.slide or sim.trail.falling>0. or sim.bike.attached() or sim.busy() or sim.rest_until>0. or not body.is_on_floor() or s.down or sim.rescue.stage!="" or sim.trail.crouch or sim.radio.raised or cooldown>0.:
		prompt=""
		return false
	if not held and not moving:
		prompt=""
		return false
	if not held and probe_time>0. and grade<=.8:return false
	probe_time=.10
	prompt=""
	var dir:Vector3=-body.basis.z
	var land:=ledge(dir,held)
	if land==Vector3.INF:
		if body.position.y>sim.scene.ground_y(sim.scene.p2(body.position))+.13:
			grade=tan(body.get_floor_angle())
			var n:=body.get_floor_normal()
			uphill=Vector2(body.basis.z.x,body.basis.z.z).dot(Vector2(n.x,n.z).normalized())
		# At the foot of a steep bank the player can still be standing on flat ground.
		if body.is_on_wall():
			var wall:=body.get_wall_normal()
			if wall.y>=.535 and wall.dot(dir)<-.3:
				grade=tan(acos(wall.y))
				uphill=Vector2(body.basis.z.x,body.basis.z.z).dot(Vector2(wall.x,wall.z).normalized())
		if grade>=.46 and grade<=1.58 and uphill>.30 and moving:
			prompt="按住空格 + W  /  手脚并用"
			if held and s.stamina>6. and s.injury<2:
				scrambling=true
				walk_angle=body.floor_max_angle
				body.floor_max_angle=deg_to_rad(58.)
				var stress:=difficulty(.44,false)
				stress.x*=1.+.48*float(sim.data_env.loose)+.35*maxf(0.,grade-.65)
				strain=stress.y
				scramble_time+=dt
				sim.core.spend_climb(dt*4.8*stress.x)
				sim.data_env.climbing=true
				var pace:=1.13/stress.x
				body.velocity=dir*pace+Vector3.DOWN*minf(.24,pace*.24)
				sim.pace_control.reset()
				sim.data_env.move_mode="careful"
				sim.data_env.crouch=true
				return true
			if held:prompt="体力或伤势不允许攀爬, 先休息或绕行"
			if sim.data_env.offset>2.6 and grade>.8:
				body.velocity=body.velocity.limit_length(.64)
				return true
		elif held:prompt="没有稳固落脚点  /  沿岩边换个位置"
		return false
	height=absf(land.y-body.position.y)
	if low_step:height=minf(height,.35)
	descent=land.y<body.position.y
	if not moving and not descent:
		prompt="W + 空格  /  翻越障碍"
		return false
	if height>.35:
		prompt="按住空格  /  扶岩下行" if descent else "按住空格  /  攀上岩台"
		if not held:return false
		if s.injury>=2 or sim.last_move_mode=="fast":
			prompt="伤势过重, 沿缓坡绕行" if s.injury>=2 else "先减速站稳"
			body.velocity=Vector3.DOWN*.42
			sim.pace_control.reset()
			sim.sprint_needs_release=true
			return true
	var effort:=difficulty(height,descent)
	strain=effort.y
	var cost:=height*(6. if descent else 11.5)*effort.x if height>.35 else 0.
	if height>.35 and s.stamina<cost+4.:
		prompt="体力不足  /  休息后再攀爬"
		body.velocity=Vector3.DOWN*.42
		return true
	start=body.position
	gaze=sim.scene.camera.rotation.x
	finish=land
	if height>.35:_brace()
	else:grips.clear()
	active=true
	elapsed=0.
	progress=0.
	regrip=height>.35 and strain>.53
	duration=(.55+height*.6)*effort.x+(.24 if regrip else 0.) if height>.35 else .23
	if low_step:duration=clampf(start.distance_to(finish)/2.25,.27,.47)
	if height>.35:
		if descent:duration=maxf(duration,2.25)
		if not sim.core.touring:
			sim.core.spend_climb(cost)
			s.hr=minf(188.,s.hr+cost*1.4)
			s.risk=clampf(s.risk+strain*height*15.,0.,100.)
		sim.core._event("climb:down" if descent else "climb:up")
		sim.play_sfx("cloth",-14.)
		sim.pace_control.reset()
		sim.sprint_needs_release=true
		sim.msg_t=0.
	_advance(dt)
	return true

func _advance(dt:float)->void:
	var body:CharacterBody3D=sim.scene.player
	elapsed+=dt
	var prev:=progress
	progress=minf(1.,elapsed/duration)
	if regrip:progress-=.047*exp(-pow((progress-.49)/.045,2.))
	if height>.35 and prev<.38 and progress>=.38:sim.play_footstep("boulder",false)
	# Lift before crossing a lip. On the way down clear it before lowering.
	if height>.35 and (sim.opt_bob or bow!=0. or turning!=0.):
		var shift:=smoothstep(0.,.25,progress)*(1.-smoothstep(.68,1.,progress))
		var pitch:=clampf(-.98-gaze,-1.12,0.)*shift
		sim.scene.camera.rotation.x+=pitch-bow
		bow=pitch
		var turn:=PI*smoothstep(.0,.39,progress)*(1.-smoothstep(.68,1.,progress)) if descent else 0.
		sim.scene.camera.rotation.y+=turn-turning
		turning=turn
	var side:=smoothstep(.11,.47,progress) if descent else smoothstep(.52,.86,progress)
	var rise:=smoothstep(.49,.97,progress) if descent else smoothstep(.12,.51,progress)
	var target:=start.lerp(finish,side)
	target.y=lerpf(start.y,finish.y,rise)+(.035 if low_step else .10)*smoothstep(0.,.1,progress)*(1.-smoothstep(.86,.99,progress))
	if progress>=1.:target.y-=.045
	body.floor_snap_length=0.
	body.velocity=(target-body.position)/dt
	sim.data_env.climbing=height>.35
	sim.data_env.move_mode="careful"
	sim.data_env.crouch=true
	sim.trail.drift=Vector2.ZERO
	if progress>=1.:
		active=false
		prompt=""
		cooldown=.13
		body.floor_snap_length=.5
		if height>.35:sim.play_footstep("boulder",false)

func pose(hands:Node,camera:Camera3D)->void:
	var t:=progress
	if scrambling:t=fposmod(scramble_time*.84,1.)
	var press:=sin(PI*t) if not scrambling else .68
	camera.position.y-=press*(.34 if not descent or scrambling else .52)
	if sim.opt_bob:camera.rotation.z+=.026*press*sin(TAU*t)
	var planted:=not scrambling and not grips.is_empty()
	if planted:
		var bend:=smoothstep(.06,.27,t)*(1.-smoothstep(.59,.89,t))
		var edge:=maxf(start.y,finish.y)+.91
		camera.position.y-=maxf(0.,camera.global_position.y-edge)*bend
	hands.climb_pose(t,descent and not scrambling,descent or scrambling or height>.8,scrambling,regrip and not scrambling,grips if planted else {})

func follow_step(camera:Camera3D)->void:
	# The capsule lifts vertically before clearing the rim. Keep the eyes
	# moving along the tread as the legs absorb the short step.
	var body:CharacterBody3D=sim.scene.player
	var advance:=lerpf(progress,smoothstep(0.,1.,progress),.42)
	var eye:=start.lerp(finish,advance)
	camera.position+=body.basis.inverse()*(eye-body.position)*.84
