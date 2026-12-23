extends RefCounted

const HOLD:=1.2
const DIRECTION_COUNT:=12
var sim:Variant
var chapter:=0
var entry:=Vector3.ZERO
var road:Array[Vector3]=[]
var hold:=-1.
var requested:=false
var cooldown:=0.

func _init(owner_node:Node)->void:
	sim=owner_node

func enter()->void:
	chapter=sim.chapter_id
	road.clear()
	entry=sim.scene.player.position
	hold=-1.
	requested=false
	cooldown=0.

func remember(offset:float,grounded:bool)->void:
	# Chapters 4 and 5 share one physics world and switch without bind_world.
	if chapter!=sim.chapter_id:
		enter()
		entry=sim.scene.at(sim.scene.routes.nodes[sim.scene.entry])
	if not sim.core.touring or not grounded or offset>1.25:return
	var body:CharacterBody3D=sim.scene.player
	if body.is_on_wall() or body.get_floor_normal().y<.82 or sim.trail.slide or sim.trail.climb.active:return
	if not road.is_empty() and body.position.distance_squared_to(road.back())<4.:return
	if road.size()>=12:road.pop_front()
	road.append(body.position)

func tick(dt:float)->void:
	if chapter!=sim.chapter_id or sim.phase!="play" or sim.get_tree().paused or not is_instance_valid(sim.scene):
		hold=-1.
		requested=false
		return
	cooldown=maxf(0.,cooldown-dt)
	if hold>=0.:
		if not Input.is_physical_key_pressed(KEY_BACKSPACE):
			hold=-1.
		else:
			hold+=dt
			if hold>=HOLD:requested=true
	if not requested:return
	requested=false
	hold=-1.
	sim.hint(_recover())
	sim.repaint()

func _allowed(p:Vector2)->bool:
	var w:Variant=sim.scene
	if not sim.trail.limits.has_point(p):return false
	# Do not activate chapter transfers, a lake boundary or the summit trigger.
	match chapter:
		1:return p.distance_to(w.EXIT)>4. and not w.Cross.crossing(1,p)
		2:return not w.Cross.crossing(1,p,true) and not w.Cross.crossing(2,p)
		3:
			# A direct start stands 6 m below the crest. A stationary
			# recovery inside the pass never triggers a downhill crossing.
			var q:Vector2=w.Pass.pass_frame(p)
			if sim.full_route and absf(q.x)>w.Pass.HALF_WIDTH and w.Pass.pass_edge(q,true)>=0.:return false
			return not w.Pass.crossing(3,p) and not w.Pass.crossing(2,p,true)
		# Each crossing lands on the inactive side of the other chapter's gate.
		6:return w.bounds.has_point(p) and not w.at_pass(p,true) and p.distance_to(w.routes.nodes.peak)>4.5 and p.distance_to(w.routes.nodes.valley)>6.
		_:
			if chapter==5 and w.at_pass(p,false):return false
			if chapter==4 and w.Pass.crossing(3,p,true):return false
			if not w.bounds.has_point(p) or w.water(p) or p.distance_to(w.routes.nodes.peak)<4.5:return false
			var dx:float=p.x-w.routes.nodes.upper.x
			return dx<=.9 if chapter==4 else dx>=-.9

# Probe only on request. The central ray needs solid ground, clearance for
# the actual player capsule, and support on both sides of the footprint.
func _landing(p:Vector2)->Vector3:
	if not _allowed(p):return Vector3.INF
	var w:Variant=sim.scene
	var body:CharacterBody3D=w.player
	var ground:Vector3=w.at(p)
	var hit:Dictionary=sim.trail.climb.ray(ground+Vector3.UP*.8,ground-Vector3.UP*.6)
	if hit.is_empty() or hit.normal.y<.79 or absf(hit.position.y-ground.y)>.28:return Vector3.INF
	var foot:Vector3=hit.position
	var pose:=body.global_transform
	pose.origin=foot+Vector3.UP*.12
	if body.test_move(pose,Vector3.DOWN*.025,null,.025,true):return Vector3.INF
	for axis:Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var q:=foot+axis*.27
		var support:Dictionary=sim.trail.climb.ray(q+Vector3.UP*.26,q-Vector3.UP*.26)
		if support.is_empty() or support.normal.y<.69:return Vector3.INF
	return pose.origin

func _road_point(body:CharacterBody3D)->Vector3:
	var bike:Variant=sim.bike
	for i in range(road.size()-1,-2,-1):
		var sample:Vector3=road[i] if i>=0 else entry
		var p:=Vector2(sample.x,sample.z)
		if i>=0 and p.distance_to(sim.scene.p2(body.position))<1.7:continue
		var dest:=_landing(p)
		if not dest.is_finite():continue
		if bike.mode!="parked":return dest
		# A dismounted player needs a separate place to stand next to the bike.
		for side:float in [1.,-1.]:
			var parking:=_landing(sim.scene.p2(dest+body.basis.x*side*.95))
			if not parking.is_finite() or absf(parking.y-dest.y)>.5:continue
			bike.parked=parking
			bike.chapter=chapter
			bike.heading=body.rotation.y
			bike.place(sim)
			return dest
	return Vector3.INF

func _obstacle(body:CharacterBody3D)->Vector3:
	var pose:=body.global_transform
	pose.origin.y+=.09
	var hit:=KinematicCollision3D.new()
	for i in DIRECTION_COUNT:
		var dir:=Vector3.FORWARD.rotated(Vector3.UP,TAU*i/DIRECTION_COUNT)
		if not body.test_move(pose,dir*.14,hit,.002,true,4):continue
		for j in hit.get_collision_count():
			var normal:=hit.get_normal(j)
			if absf(normal.y)<.6:return normal.slide(Vector3.UP).normalized()
	return Vector3.ZERO

func _squeeze(body:CharacterBody3D,away:Vector3)->Vector3:
	var origin:=body.position
	for distance:float in [.72,1.1,1.55]:
		# Search outwards from the contact normal, alternating left and right.
		for i in DIRECTION_COUNT:
			var step:=ceilf(i*.5)*(1. if i%2 else -1.)
			var dir:=away.rotated(Vector3.UP,step*TAU/DIRECTION_COUNT)
			if dir.dot(away)<-.01:continue
			var dest:=_landing(sim.scene.p2(origin+dir*distance))
			if not dest.is_finite() or absf(dest.y-.12-origin.y)>.48:continue
			# No crossing a second obstacle to get out of the first.
			if not sim.trail.climb.ray(origin+Vector3.UP*.85,dest+Vector3.UP*.85).is_empty():continue
			return dest
	return Vector3.INF

func _recover()->String:
	var body:CharacterBody3D=sim.scene.player
	var touring:bool=sim.core.touring
	var bike:Variant=sim.bike
	if cooldown>0.:return "刚刚脱困, 请稍后再试"
	if sim.core.state.down or sim.core.state.hp<=0. or sim.rescue.stage!="" or sim.rest_until>0. or sim.busy():
		return "请先结束当前动作或处理伤势"
	var dest:Vector3
	if touring:
		dest=_road_point(body)
	else:
		if bike.hop.flying or body.velocity.length()>1.:return "请先停稳再尝试脱困"
		var away:=_obstacle(body)
		if away.is_zero_approx():return "身边没有障碍, 可直接移动"
		dest=_squeeze(body,away)
	if not dest.is_finite():return "附近没有安全落脚点, 尝试换个方向"
	body.position=dest
	body.velocity=Vector3.ZERO
	body.floor_snap_length=.50
	body.reset_physics_interpolation()
	sim.previous_pos=dest
	sim.core.altitude(dest.y,true)
	sim.pace_control.reset()
	sim.trail.drift=Vector2.ZERO
	sim.trail.air_peak=dest.y
	sim.trail.trapped=false
	sim.trail.ledge=false
	if chapter>=3:sim.scene.cur_vel=Vector2.ZERO
	if bike.attached():
		bike.hop.reset()
		bike.reset_controls()
		bike.speed=0.
		bike.steer=0.
		bike.yaw_offset=0.
		sim.scene.camera.rotation.y=0.
	cooldown=5.
	if touring:return "已带车回到本章山路"
	# Never upgrade a previous abrasion to a sprain by repeating this action.
	for arm:String in ["arm_l","arm_r"]:
		if not sim.core.state.wounds.has(arm):
			sim.core.wound(arm,1)
			return "已挤出障碍, 手臂轻微擦伤  /  I 查看"
	return "已挤出障碍, 原有伤势未加重"
