extends SceneTree

# Approach each gate under player control. Never load the destination directly.
const Cross=preload("res://Crossing.gd")
var sim:Variant
var campaign:Variant
var ride:=false
var crossings:=0
var failures:=0
var checks:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func move_forward(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_W
	event.physical_keycode=KEY_W
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func cross_gate(destination:int,pass_name:="upper")->bool:
	var source:int=sim.chapter_id
	var stage:Variant=sim.scene
	var gate:=mini(source,destination)
	var centre:Vector2=stage.routes.nodes[pass_name] if gate==4 else Cross.STATION[gate]
	var axis:Vector2=Vector2.RIGHT if gate==4 else Cross.AXIS[gate]
	if gate!=4 and destination<source:centre-=axis*Cross.BACK
	if gate==5:
		if source==5 and not stage.cleared:
			var summit:Vector2=stage.routes.nodes.peak
			stage.player.position=stage.at(summit,.04)
			stage.check_arrival(summit,stage.closest(summit),.016)
			check(sim.phase=="play" and stage.cleared,"summit does not finish")
	if gate==2:
		# Keep the first centre crossing, then approach from both shoulders.
		var side:float=[0.,-12.,12.,10.,-9.][crossings%5]
		centre+=Vector2(-axis.y,axis.x)*side
		crossings+=1
	var direction:=axis if source<destination else -axis
	var yaw:=atan2(-direction.x,-direction.y)
	var label:="%d -> %d "%[source,destination]
	# For an immediate turn, start exactly where the last crossing ended.
	if stage.p2(stage.player.position).distance_to(centre)>5.:
		stage.player.position=stage.at(centre-direction*1.6,.04)
	stage.player.rotation.y=yaw
	stage.camera.rotation.x=-.16
	stage.player.velocity=Vector3.ZERO
	if source>=3:stage.cur_vel=Vector2.ZERO
	sim.previous_pos=stage.player.position
	if ride:
		sim.bike.heading=yaw
		# The jumps between test sites skip the long stretches where a
		# rider can regain balance. Stop before each new approach.
		sim.bike.speed=0.
		for i in 210:
			if sim.core.state.risk<1.:break
			await physics_frame
		sim.bike.speed=3.5
	var elapsed:float=sim.core.state.elapsed
	var energy:float=sim.core.state.energy
	var distance:float=sim.core.state.distance
	var gear:Dictionary=sim.core.equipped.duplicate(true)
	var pack:Dictionary=sim.core.inventory.duplicate(true)
	var sky:Variant=stage.skyline if source>=3 else stage.highland
	var drift:float=sky.drift
	var wet:float=sky.wet
	var cycle:float=sim.trail_cycle
	var stamina:float=sim.core.state.stamina
	move_forward(true)
	for i in 300:
		drift=sky.drift
		wet=sky.wet
		cycle=sim.trail_cycle
		stamina=sim.core.state.stamina
		await physics_frame
		# Fixed-FPS runs can simulate hundreds of ticks per second. A worker
		# catching up with a teleport must still finish within a real deadline.
		if campaign.switching:
			var deadline:=Time.get_ticks_msec()+15000
			while campaign.switching and Time.get_ticks_msec()<deadline:await process_frame
			check(not campaign.switching,label+"loading deadline")
			if campaign.switching:return false
		if sim.chapter_id!=source:break
	move_forward(false)
	stage=sim.scene
	var position:Vector2=stage.p2(stage.player.position)
	print("GATE ",label,position," chapter=",sim.chapter_id," progress=",sim.progress," speed=",sim.bike.speed," risk=",sim.core.state.risk," falls=",sim.core.falls)
	check(sim.chapter_id==destination and campaign.chapter==destination,label+"chapter")
	if sim.chapter_id!=destination:return false
	sky=stage.skyline if destination>=3 else stage.highland
	check(absf(sky.drift-drift)<.3,label+"clouds")
	check(absf(sky.wet-wet)<.01,label+"wet surface")
	if not ride:check(absf(angle_difference(cycle,sim.trail_cycle))<.6,label+"stride phase")
	check(absf(sim.core.state.stamina-stamina)<5.,label+"stamina")
	check(position.distance_to(centre)<3. and absf(angle_difference(yaw,stage.player.rotation.y))<.12,label+"position and heading")
	check(absf(stage.camera.rotation.x+.16)<.05,label+"pitch")
	check(sim.core.state.elapsed>=elapsed and sim.core.state.distance>=distance and absf(sim.core.state.energy-energy)<3.,label+"physical state")
	check(sim.core.inventory==pack and sim.core.equipped==gear,label+"gear")
	if ride:check(sim.bike.mode=="ride" and sim.bike.speed>.1,label+"mounted and moving")
	if destination<source and gate<4:check(sim.progress>sim.DISTANCES[destination]-12.,label+"return progress")
	if gate==4:check(stage.entry==pass_name,label+pass_name)
	if gate==5:
		check(sim.unstuck._allowed(stage.p2(sim.unstuck.entry)),label+"safe recovery at handoff")
		var forbidden:Vector2=Cross.STATION[5] if destination==5 else Cross.STATION[5]-axis*(Cross.BACK+.2)
		check(not sim.unstuck._allowed(forbidden),label+"cannot recover into transfer")
	for i in 10:await physics_frame
	check(sim.chapter_id==destination and not campaign.switching,label+"no bounce")
	return sim.chapter_id==destination

func guards()->void:
	var gate:Vector2=Cross.STATION[2]
	var f:Vector2=Cross.AXIS[2]
	var outside:=gate-f*(Cross.BACK+.2)
	campaign.check_return(sim.scene,gate,gate-f*.3)
	campaign.check_return(sim.scene,outside,outside)
	campaign.check_return(sim.scene,outside-f,outside)
	campaign.check_return(sim.scene,gate,outside+f.orthogonal()*15.)
	check(not campaign.switching,"dead band, idle, uphill and outside saddle")
	sim.rescue.stage="waiting"
	campaign.check_return(sim.scene,gate,outside)
	sim.rescue.stage=""
	sim.core.state.down=true
	campaign.check_return(sim.scene,gate,outside)
	sim.core.state.down=false
	sim.full_route=false
	campaign.check_return(sim.scene,gate,outside)
	sim.full_route=true
	check(not campaign.switching,"rescue, down and isolated ridge")

# A distant ridge can look intact in fog even when whole columns have
# zeroed indices. Check its topology and the actual shared valley rim.
func valley_join(w:Variant,forest:bool)->void:
	var heights:PackedFloat32Array=w.h if forest else w.rel
	var width:int=w.NX if forest else w.nx
	var depth:int=w.NZ if forest else w.nz
	var paired:=false
	for collider:CollisionShape3D in w.find_children("*","CollisionShape3D",true,false):
		var shape:=collider.shape as HeightMapShape3D
		if shape and shape.map_width==width and shape.map_depth==depth:
			paired=shape.map_data==heights
			break
	check(paired,"terrain and collision agree")
	if DisplayServer.get_name()=="headless" and "--full" not in OS.get_cmdline_user_args():return
	var divide:=w.get_node_or_null("PassDivide") as MeshInstance3D
	check(divide!=null and divide.mesh.get_surface_count()>=2,"continuous valley below divide")
	if not divide or divide.mesh.get_surface_count()<2:return
	var strip:PackedInt32Array=divide.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	check(strip.count(0)==1,"no missing ridge sectors")
	var apron:Array=divide.mesh.surface_get_arrays(1)
	var rim:PackedVector3Array=apron[Mesh.ARRAY_VERTEX]
	var perimeter:=2*(width+depth-2)
	var joined:=rim.size()>perimeter and rim.size()%perimeter==0
	if joined:
		for i in perimeter:
			var p:=rim[i]
			if absf(w.ground_y(Vector2(p.x,p.z))-p.y)>.002:
				joined=false
				break
	check(joined,"every rim vertex touches the walkable map")

func run()->void:
	sim=root.get_node("Scenario")
	campaign=root.get_node("Campaign")
	while sim.phase!="title":await process_frame
	ride="--ride-test" in OS.get_cmdline_user_args()
	for op in ["season/2","five","prep"]:sim.ui.screen.select(op)
	sim.command("buy",{"id":"bike"})
	for op in ["check","start"]:sim.ui.screen.select(op)
	await physics_frame
	check(sim.core.season==2 and sim.five,"winter full route")
	sim.core.state.stamina=74.
	check(sim.bike.mode=="parked","bike at trailhead")
	var parked:Vector3=sim.bike.parked
	if ride:sim.bike.switch_mode(sim,KEY_B)
	sim.core.search_camp("forest_hut")
	check(sim.core.camps.has("forest_hut"),"first visit to camp")
	var pass_name:="upper"
	var first_ridge:=true
	for ch in [2,3,4,5,6,5,6,5,4,5,4,3,2,1,2,3,2,3]:
		var was_in_cirque:bool=sim.chapter_id==5
		if not await cross_gate(ch,pass_name):break
		if first_ridge and ch in [2,3]:valley_join(sim.scene,ch==2)
		if was_in_cirque and ch==4:pass_name="lower"
		if ch==3:
			guards()
			if first_ridge:
				first_ridge=false
				sim.scene.snowpack.depth=.55
				sim.scene.snowpack._sync()
			else:check(sim.scene.snowpack.depth>.4,"ridge snow after re-entry")
		if ch==1:
			check(sim.core.camps.has("forest_hut") and sim.core.search_camp("forest_hut").is_empty(),"camp not replenished")
			if not ride:check(sim.bike.parked.is_equal_approx(parked) and is_instance_valid(sim.bike.model),"parked bike stays at trailhead")
	print("RETURN TRIP ride=",ride," checks=",checks," failures=",failures)
	# Allow playback buffers to drain before headless teardown.
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	while campaign.preparing():await process_frame
	quit(1 if failures else 0)
