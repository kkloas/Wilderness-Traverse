extends Node3D

# A short local approach. Probe the terrain and obstacles only when the team arrives.
var sim:Variant
var medic:Variant
var boots:=AudioStreamPlayer3D.new()
var voice:=AudioStreamPlayer3D.new()
var age:=0.
var stride:=0.
var blocked:=0.
var detour:=0.
var rng:=RandomNumberGenerator.new()

func clear_path(a:Vector3,b:Vector3)->bool:
	var w:Variant=sim.scene
	var lift:=Vector3.UP*.57
	var ray:=PhysicsRayQueryParameters3D.create(a+lift,b+lift,4294967295,[w.player.get_rid()])
	return w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func choose_entry()->Vector3:
	var w:Variant=sim.scene
	var start:Vector2=w.p2(w.player.position)
	var front:Vector2=w.p2(-w.player.basis.z)
	var best:Vector3=w.at(start+front*2.5)
	var score:=-INF
	for i in 18:
		var theta:=ceilf(i*.5)*.349*(1. if i%2==0 else -1.)
		var direction:=front.rotated(theta)
		var prev:Vector3=w.at(start)
		var cost:=absf(theta)*4.
		for k in range(1,17):
			var next:Vector3=w.at(start+direction*k)
			var rise:=absf(next.y-prev.y)
			if rise>.85 or not clear_path(prev,next):break
			cost+=rise*.9
			prev=next
			if k>=3 and k-cost>score:
				score=k-cost
				best=next
	return best

func deploy(owner_sim:Variant,hiker:="")->void:
	sim=owner_sim
	position=choose_entry()
	medic=preload("res://characters/Hiker.tscn").instantiate()
	add_child(medic)
	if not hiker.is_empty():
		var coat:String={"light":"fleece","balanced":"shell","heavy":"down","nimble":"hiking_poncho"}[hiker]
		if sim.trail.season==2 and coat=="fleece":coat="down"
		medic.set_loadout(hiker,{"outer":coat,"head":"beanie"},{"water":1,"pad":1})
		medic.set_process(false)
	else:
		outfit_medic()
	add_child(boots)
	add_child(voice)
	boots.bus=&"Foley"
	voice.bus=&"Voice"
	voice.position.y=1.45
	voice.unit_size=7.
	voice.pitch_scale=1.
	boots.unit_size=3.
	boots.volume_db=-12.
	look_at(Vector3(sim.scene.player.position.x,position.y,sim.scene.player.position.z))

func outfit_medic()->void:
	medic.set_loadout("balanced",{"outer":"shell","face":"buff_gaiter","legs":"gaiters"},{"headlamp":1,"water":1,"sleeping_bag":1})
	medic.textile.set_shader_parameter("dye",Color("ff521d"))
	medic.set_process(false)
	var lamp:=OmniLight3D.new()
	medic.gear.headlamp.add_child(lamp)
	lamp.position=Vector3(0,0,.09)
	lamp.light_color=Color("ffefd4")
	lamp.light_energy=.28
	lamp.omni_range=2.4
	var lens:=MeshInstance3D.new()
	var bulb:=SphereMesh.new()
	bulb.radius=.026
	bulb.height=.052
	lens.mesh=bulb
	var glow:=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color(2.8,2.6,2.)
	lens.material_override=glow
	lamp.add_child(lens)
	lens.position.z=-.046

func say(id:String)->void:
	voice.stream=load("res://sound/rescue/"+id+".wav")
	voice.play()

func bearing()->String:
	var camera:Camera3D=sim.scene.camera
	var local:=camera.to_local(position+Vector3.UP*1.25)
	if local.z>0.:return "左后方" if local.x<0. else "右后方"
	if absf(local.x)>absf(local.z)*.34:return "左侧" if local.x<0. else "右侧"
	return "前方"

func approach(dt:float,destination:=Vector3.INF,stop_at:=1.55)->bool:
	age+=dt
	var w:Variant=sim.scene
	var here:Vector2=w.p2(position)
	var goal:Vector3=w.player.position if destination==Vector3.INF else destination
	var offset:Vector2=w.p2(goal)-here
	var distance:=offset.length()
	var speed:=clampf((distance-1.25)*1.7,.48,2.3)
	var direction:=offset.normalized()
	var before:=position
	if distance>stop_at:
		# Look ahead to avoid trees and boulders, also if the caller has moved.
		for angle:float in [detour,0.,.63,-.63,1.19,-1.19,1.67,-1.67]:
			var step:=direction.rotated(angle)
			var ahead:Vector3=w.at(here+step*.68)
			if absf(ahead.y-position.y)>.62 or not clear_path(position,ahead):continue
			position=w.at(here+step*speed*dt)
			detour=move_toward(angle,0.,dt*2.4)
			break
	var delta:=position-before
	blocked=blocked+dt if delta.length_squared()<.000001 else 0.
	var target:=delta if delta.length_squared()>.000001 else Vector3(direction.x,0,direction.y)
	rotation.y=lerp_angle(rotation.y,atan2(-target.x,-target.z),minf(1.,dt*7.))
	medic.set_motion(delta.length()/dt,true)
	medic._process(dt)
	stride+=delta.length()
	if stride>.79:
		stride-=.79
		var surface:="stone" if str(sim.data_env.get("terrain","")) in ["scree","boulder","wet_rock"] else "path"
		if sim.foot_sounds.has(surface):
			boots.stream=sim.foot_sounds[surface][rng.randi_range(0,3)]
			boots.play()
	return distance<=stop_at or (blocked>.7 and distance<2.6 and clear_path(position,goal))

func attend(dt:float,t:float)->void:
	var focus:Vector3=sim.scene.player.position-position
	rotation.y=lerp_angle(rotation.y,atan2(-focus.x,-focus.z),minf(1.,dt*6.))
	medic.set_motion(0.,true)
	medic._process(dt)
	var crouch:=smoothstep(.25,1.65,t)
	medic.trail_pose(0.,0.,0.,Vector3.FORWARD,1.,sim.scene,dt,.36*crouch,.88*crouch)
	medic.bend("Spine01",Vector3(.1+.34*crouch,0.,.06*crouch))
	medic.bend("Head",Vector3(.13*crouch,.08*sin(t*2.),0.))
	medic.bend("RightArm",Vector3(.05-(.88+.16*smoothstep(1.4,2.5,t))*crouch,-.13*crouch,.19-.23*crouch))
	medic.bend("RightForeArm",Vector3(-.38-.35*crouch,0.,.08))
	medic.attach(medic.mask,"Head")
	medic.attach(medic.pack,"Spine")
	medic.align_kit()
