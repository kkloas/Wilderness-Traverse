extends RefCounted

# A tap and a short manual share the same initial pull on the handlebars.
const TAP:=.22
const MAX_HOLD:=1.15
var lifting:=false
var flying:=false
var elapsed:=0.
var cooldown:=0.
var lift:=0.
var side:=0.
var grade:=0.
var compression:=0.
var incoming:=Vector3.ZERO

func reset()->void:
	lifting=false;flying=false;elapsed=0.;cooldown=0.
	lift=0.;side=0.;grade=0.;compression=0.
	incoming=Vector3.ZERO

func start(sim:Variant)->void:
	if lifting or flying or cooldown>0. or sim.bike.speed<1.65 or sim.bike.brake:return
	if not sim.scene.player.is_on_floor() or sim.trail.slide or sim.busy():return
	if not sim.bike.can_ride(sim.core.state) or sim.core.state.stamina<9.:return
	lifting=true
	elapsed=0.

func drive(sim:Variant,dt:float)->void:
	var body:CharacterBody3D=sim.scene.player
	var bike:Variant=sim.bike
	var env:Dictionary=sim.data_env
	cooldown=maxf(0.,cooldown-dt)
	compression=move_toward(compression,0.,dt*5.)
	if lifting:
		elapsed+=dt
		var held:=Input.is_physical_key_pressed(KEY_SPACE)
		if bike.brake or bike.speed<1.45 or not body.is_on_floor() or elapsed>=MAX_HOLD or (not held and elapsed>TAP):
			lifting=false
			cooldown=.25
		else:
			lift=.23*smoothstep(0.,.14,elapsed)+.11*smoothstep(.14,.37,elapsed)
			if not held and elapsed>=.10:
				lifting=false
				flying=true
				elapsed=0.
				# Use the contact slope, not the terrain behind the rear wheel.
				# Cap the upward impulse so a short rise cannot launch the rider over a high log.
				var normal:=body.get_floor_normal()
				grade=atan2(normal.dot(body.basis.z),normal.y)
				var push:=lerpf(3.25,3.9,smoothstep(1.65,5.4,bike.speed))
				body.velocity.y=clampf(push+tan(grade)*bike.speed,1.4,4.)
				if not env.get("touring",false):sim.core.state.stamina-=1.8
	if flying:
		elapsed+=dt
		body.floor_snap_length=0.
		incoming=body.velocity
		env.bike_air=true
		env.pedal=.35
		var input:=float(env.counter)
		side=move_toward(side,input,dt*(6.5 if input==0. else 4.5))
		lift=lerpf(.21,-.055,smoothstep(.055,.38,elapsed))
	else:
		if not lifting:lift=move_toward(lift,0.,dt*2.1)
		side=move_toward(side,0.,dt*5.)

func land(sim:Variant,drop:float)->void:
	var body:CharacterBody3D=sim.scene.player
	var bike:Variant=sim.bike
	var env:Dictionary=sim.data_env
	var s:Dictionary=sim.core.state
	var normal:=body.get_floor_normal()
	var fast:=smoothstep(5.,10.,bike.speed)
	var rough:=clampf(float(sim.core.terrain(env)[2])+float(env.loose),0.,1.)
	var mismatch:=absf(grade+lift-atan2(normal.dot(body.basis.z),normal.y))
	# Measure impact across the slope, so a landing along a descent is gentler.
	var hard:=smoothstep(4.4,7.,-incoming.dot(normal))
	var strain:=absf(side)*(.59+.48*fast)+.14*fast+.22*rough+.62*hard+.48*mismatch
	if not env.get("touring",false):
		strain*=1.+.33*float(env.get("bike_load",0.))-.08*float(env.get("strength",0.))-.08*float(env.get("agility",0.))
	flying=false
	cooldown=.32
	compression=.42+.58*minf(1.,strain)
	lift=0.
	env.bike_air=false
	body.floor_snap_length=.50
	if strain<.46 and drop<1.55:return
	bike.cut_power()
	# A hard drop or high-speed sideways landing still has a physical impact.
	# A rough landing on top of an existing wobble must not skip correction.
	var crash:bool=drop>=1.55 or (strain>=1. and (hard>.72 or (absf(side)>.6 and bike.speed>=8.)))
	if not env.get("touring",false):
		if crash:
			sim.core.impact(maxf(4.1,bike.speed*.78),drop,false,side)
			bike.park(sim,true)
			return
		sim.core.warn_lean(maxf(40.,s.risk+strain*54.),side)
	bike.speed*=.42 if crash else .74
	env.bike_speed=bike.speed
