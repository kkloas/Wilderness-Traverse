extends "res://tests/Touring.gd"
# --headless --fixed-fps 60 --script res://tests/ValleyRide.gd -- --r1-weather=rain [--lower]
# Continuous ride from the chapter gate, using the same steering and brakes
# as the player. The initial facing direction comes from the courtyard.
func run()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	sim.ui.screen.select("tour")
	await frames(15)
	await jump(6)
	if sim.weather_override=="rain":
		sim.core.plan=[[0.,"rain"],[9999.,"rain"],[19999.,"rain"]]
		sim.read_weather(0.,0.)
		check(sim.reading.rain>.5,"wet surface")
	var w:Variant=sim.scene
	var bike:Variant=sim.bike
	var end:Vector2=w.routes.nodes.valley
	for delta in [Vector2(0,3.9),Vector2(0,2.25),Vector2(-4.8,0),Vector2(5.2,-.4)]:
		w.check_arrival(end+delta,Vector3.ZERO,0.)
		check(sim.phase=="play" and not w.cleared,"outside gate "+str(delta))
	var branch:="woods" if "--lower" in OS.get_cmdline_user_args() else "slabs"
	var line:PackedVector2Array=w.routes.path_between(["gate","sky","fork",branch,"join","birch","valley"])
	var i:=1
	var worst:=0.
	var peak:=0.
	var start:float=sim.core.state.ride_distance
	var keys:={KEY_W:false,KEY_S:false,KEY_A:false,KEY_D:false}
	var stopped:=0
	for frame in 36000:
		if sim.phase!="play" or bike.mode!="ride":break
		var pos:Vector2=w.p2(w.player.position)
		while i<line.size()-1 and (pos.distance_to(line[i])<.9 or (pos-line[i]).dot(line[i]-line[i-1])>0.):i+=1
		var near:=Geometry2D.get_closest_point_to_segment(pos,line[i-1],line[i])
		worst=maxf(worst,near.distance_to(pos))
		var aim:=near
		var ahead:=clampf(1.36+bike.speed*.46,1.5,3.2)
		var j:=i
		while j<line.size() and ahead>0.:
			var gap:=aim.distance_to(line[j])
			aim=aim.move_toward(line[j],ahead)
			ahead-=gap
			j+=1
		var delta:=aim-pos
		var turn:=wrapf(atan2(-delta.x,-delta.y)-bike.heading,-PI,PI)
		var target:=lerpf(3.83,1.32,smoothstep(.065,.56,absf(turn)))
		# Brake for a sharp change of heading before the steering point.
		if i+1<line.size() and pos.distance_to(line[i])<5.:
			var bend:=line[i-1].direction_to(line[i]).angle_to(line[i].direction_to(line[i+1]))
			if absf(bend)>.73:target=minf(1.72,target)
		var correct:float=turn+bike.steer*.155
		var want:={KEY_W:bike.speed<target-.08,KEY_S:bike.speed>target+.14,KEY_A:correct>.047,KEY_D:correct<-.047}
		for key in want:
			if want[key]!=keys[key]:press(key,want[key])
		keys=want
		peak=maxf(peak,bike.speed)
		stopped=stopped+1 if bike.speed<.15 else 0
		if stopped>96 or worst>6.:
			print("STOP ",i," ",pos," ",turn," ",bike.heading," ",bike.speed)
			break
		await physics_frame
	for key in keys:
		if keys[key]:press(key,false)
	var distance:float=sim.core.state.ride_distance-start
	print("RIDE ",branch," weather=",sim.reading.id," metres=",distance," peak_mps=",peak," error_m=",worst," passed=",i,"/",line.size()-1)
	check(i==line.size()-1 and worst<2. and distance>1000.,"stayed on riding line")
	var finish:Vector2=w.p2(w.player.position)
	print("ROAD offset=",finish-end," road gap=",w.roadside(finish))
	check(w.on_crossing(finish),"rolled beyond fence onto village road")
	check(sim.phase=="result" and sim.core.outcome=="success","riding finish")
	quit(1 if failures else 0)
