extends "res://tests/Traverse.gd"
# --headless --fixed-fps 60 --script res://tests/Valley.gd
# For the eye-level views use a renderer and -- --traverse-shots=<existing directory>.

func gates_and_routes(w:Variant)->void:
	var r:Variant=w.routes
	var p:Dictionary=r.nodes
	check(p.peak==Vector2(1954,-1007) and p.gate==Vector2(1957.2,-1001),"shared courtyard")
	check(absf(1480.+7.9*w.ground_y(p.gate)-3739.818)<.05,"summit threshold elevation")
	check(not w.at_pass(p.gate,false) and not w.at_pass(p.gate,true),"explore the courtyard without changing maps")
	var gate:Vector2=w.Pass.STATION[5]
	var back:Vector2=gate-w.Pass.AXIS[5]*(w.Pass.BACK+.1)
	check(w.at_pass(gate,false) and not w.at_pass(gate,true),"forward gate")
	check(w.at_pass(back,true) and not w.at_pass(back,false),"return gate")
	check(w.shelter(p.woods)>w.shelter(p.slabs) and w.canopy(p.birch)>w.canopy(p.sky),"forest transition")
	for via:String in ["slabs","woods"]:
		var itinerary:=["peak","gate","sky","fork",via,"join","birch","valley"]
		var path:PackedVector2Array=r.path_between(itinerary)
		var total:=0.
		for i in range(1,path.size()):total+=path[i-1].distance_to(path[i])
		var expected:float=sim.DESCENT+(sim.DETOUR if via=="woods" else 0.)
		check(absf(total-expected)<.05,via+" length")
		itinerary.reverse()
		path.reverse()
		check(path==r.path_between(itinerary),via+" return geometry")
		var first:PackedVector2Array=r.path_between(["fork",via])
		var dir:=first[0].direction_to(first[1])
		r.locate(p.fork+dir*5.)
		r.locate(p.fork+dir*9.)
		var remaining:float=total-r.graph.peak.gate-r.graph.gate.sky-r.graph.sky.fork-9.
		check(r.readout().next==r.NAMES[via] and absf(r.valley_remaining()-remaining)<.05,via+" downstream")
		r.locate(p.fork+dir*5.)
		check(r.readout().next==r.NAMES.fork and absf(r.valley_remaining()-remaining-4.)<.05,via+" upstream")
	r.locate(p.valley)
	check(r.valley_remaining()<.01 and w.nearby(p.valley)==["valley",r.NAMES.valley],"forest road end")
	check(absf(1480.+7.9*w.ground_y(p.valley)-1700.)<.1,"valley elevation")
	for off in [Vector2(0,3.8),Vector2(0,3.23),Vector2(0,2.4),Vector2(-4.,0),Vector2(7.,.2)]:
		w.check_arrival(p.valley+off,Vector3.ZERO,0.)
		check(not w.cleared and sim.phase=="play","outside road crossing "+str(off))
	for off in [Vector2(-2.8,.3),Vector2(0,1.7),Vector2(2.8,-.4)]:
		check(w.on_crossing(p.valley+off),"inside road crossing "+str(off))
	r.locate(p.gate)

func landforms(w:Variant)->void:
	var p:Dictionary=w.routes.nodes
	var span:Vector2=w.CULVERT
	check(span==p.valley+Vector2(0,60) and w.roadside(p.valley)<.01,"culvert and crossing")
	if w.brook:
		check(not w.brook.playing,"quiet summit")
		w.creek_audio(span)
		check(w.brook.playing,"water at crossing")
		w.creek_audio(p.valley)
		check(not w.brook.playing,"quiet road")
		var creek:=w.get_node_or_null("ValleyBrook") as MeshInstance3D
		check(creek!=null,"visible stream")
		if creek:
			var arrays:=creek.mesh.surface_get_arrays(0)
			var surface:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var water:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
			var wet_banks:=[false,false]
			var dry:=true
			var seated:=water.size()==surface.size()
			for i in water.size():
				if water[i].x<=0.:continue
				var vertex:=surface[i]
				var actual:float=vertex.y-w.ground_y(Vector2(vertex.x,vertex.z))
				if absf(actual-water[i].x)>.015:seated=false
				if absf(uv[i].x)<1.5:dry=false
				else:wet_banks[int(uv[i].x>0.)]=true
			check(seated and false not in wet_banks,"water follows bed on both sides")
			check(dry,"no wet vertices on the crossing")
	for side:float in [-1.,1.]:
		var depth:float=w.ground_y(span)-w.ground_y(span+Vector2(4.*side,0))
		check(depth>.4 and depth<1.1,"streambed under short span")
		check(absf(w.ground_y(span)-w.ground_y(span+Vector2(1.5*side,0)))<.09,"level culvert")
	# Sample the actual ground, independent of weather and canopy density.
	var lines:=[[p.slabs,p.join,1.4],[p.woods,p.slabs,1.4],[w.FIR_WINDOW,p.slabs,1.4],
			[Vector2(2524.46,-1583.58),p.valley-Vector2(0,50),5.]]
	var grove:PackedVector2Array=w.routes.path_between(["woods","join"])
	var near:=INF
	for i in range(1,grove.size()):
		var step:=Geometry2D.get_closest_point_to_segment(w.FIR_WINDOW,grove[i-1],grove[i])
		if step.distance_to(w.FIR_WINDOW)<.1:
			near=absf((grove[i]-grove[i-1]).angle_to(p.slabs-step))
	check(near<deg_to_rad(15.),"fir opening visible straight ahead")
	var exit:PackedVector2Array=w.routes.path_between(["join","birch"])
	check(absf((exit[1]-exit[0]).angle_to(w.ROAD_BEND-p.join))<deg_to_rad(23.),"approach faces valley")
	for x in range(2350,2401,5):lines.append([p.join,Vector2(x,w.road_z(x)),.2])
	for view in lines:
		var eye:Vector3=w.at(view[0],1.65)
		var end:Vector3=w.at(view[1],view[2])
		var count:=ceili(eye.distance_to(end)*2.)
		var gap:=INF
		for i in count+1:
			var at:=eye.lerp(end,float(i)/count)
			gap=minf(gap,at.y-w.ground_y(Vector2(at.x,at.z)))
		check(gap>.15,"terrain sight line %s to %s"%[view[0],view[1]])

func descent_map(w:Variant)->void:
	var book:Variant=sim.ui.screen.journal
	book.prepare(w,6)
	var atlas:Variant=book.traverse
	var main:Dictionary=atlas.profiles[0]
	var branch:Dictionary=atlas.profiles[1]
	check(absf(main.points[-1].x-sim.DESCENT)<.05 and absf(branch.points[-1].x-sim.DESCENT-sim.DETOUR)<.05,"map distances")
	check(absf(main.leg-285.)<.05 and absf(branch.leg-435.)<.05,"map split lengths")
	for profile:Dictionary in [main,branch]:
		check(absf(profile.fall-profile.rise-2040.)<.1,"map net descent")
	var mapped:bool=not atlas.village_road.is_empty()
	for v in atlas.village_road:
		mapped=mapped and book.BOX.has_point(book.project(v)) and w.roadside(v)<.01
	check(mapped,"village road on sheet")

func clearance(w:Variant)->void:
	var space:PhysicsDirectSpaceState3D=w.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.new()
	ray.hit_from_inside=true
	ray.exclude=[w.player.get_rid()]
	var grade:=0.
	var blocked:=0
	var wet:=0
	var samples:=0
	for edge in w.routes.edges:
		var pts:PackedVector2Array=edge.points
		for i in range(1,pts.size()):
			var side:=pts[i-1].direction_to(pts[i]).orthogonal()
			var count:=ceili(pts[i-1].distance_to(pts[i])/.25)
			for j in count+1:
				var at:=pts[i-1].lerp(pts[i],float(j)/count)
				for offset:float in [-.31,0.,.31]:
					var q:=at+side*offset
					grade=maxf(grade,sim.trail.downhill(q).length())
					if w.water(q):wet+=1
					ray.from=w.at(q,1.79)
					ray.to=w.at(q,.25)
					var hit:=space.intersect_ray(ray)
					if not hit.is_empty():
						blocked+=1
						if blocked<=5:print("OBSTACLE ",edge.a," ",edge.b," ",q," ",hit.collider," ",hit.shape)
					samples+=1
	print("VALLEY rays=",samples," solid=",blocked," wet=",wet," max grade=",grade)
	check(samples>18000 and grade<.45 and blocked==0 and wet==0,"both descent corridors")

func views(w:Variant)->void:
	# Keep the simulation still. Camera placement does not call movement or arrival.
	var mouse_input:bool=w.is_processing_input()
	w.set_process_input(false)
	var start:Transform3D=w.player.transform
	var camera:Transform3D=w.camera.transform
	sim.ui.hide()
	for row in [
			["valley-summit",1966,-985,1954,-1007,2.1],
			["valley-sky-post",2068,-1000.7,2073,-1005,1.12],
			["valley-sky",2072,-1007,2169,-1142,8.],
			["valley-fork-far",2162.4,-1126.86,2169,-1142,1.55],
			["valley-fork",2165,-1132.8,2170,-1147,1.1],
			["valley-directions",2168,-1140,2170,-1145,1.4],
			["valley-return",2176.8,-1144.3,2170,-1145,1.3],
			["valley-return-rock",2164,-1148,2170,-1145,1.35],
			["valley-left",2164,-1148,2152,-1162,1.5],
			["valley-right",2176.8,-1144.3,2194,-1149.3,1.53],
			["valley-slabs",2183,-1260,2276,-1344,4.],
			["valley-woods",2319,-1249,2338,-1259,1.43],
			["valley-window",2328.5,-1317,2313,-1313,3.55],
			["valley-from-slabs",2273.53,-1340.85,2280.5,-1349.55,1.46],
			["valley-from-woods",2276.5,-1340,2275,-1352,1.5],
			["valley-onward",2276,-1344,2282.33,-1351.74,1.5],
			["valley-join",2276,-1344,2384,-1655,18.],
			["valley-birch-post",2395,-1445.7,2400,-1450,1.17],
			["valley-birch",2399,-1451,2405,-1473,1.2],
			["valley-bank",2536.12,-1578.33,2524.46,-1583.58,1.3],
			["valley-village",2524.46,-1583.58,2513,-1705,5.],
			["valley-culvert",2515.51,-1587.82,2513,-1597,.7],
			["valley-road",2513,-1638,2513,-1657,1.45]]:
		var eye:=Vector2(row[1],row[2])
		w.player.position=w.at(eye,.05)
		w.camera.global_position=w.at(eye,1.65)
		w.camera.look_at(w.at(Vector2(row[3],row[4]),row[5]))
		w.skyline.flow(0.,.53,0.,0.,{"id":"clear","sky_density":.28,"regional_visibility":420.})
		# A camera cut can leave the renderer reporting the preceding view.
		if row[0]=="valley-fork":
			for frame in 150:await RenderingServer.frame_post_draw
		await shot(row[0],row[0]=="valley-fork")
		if row[0] in ["valley-fork","valley-directions","valley-return","valley-return-rock"]:
			w.skyline.flow(0.,.9,0.,0.,{"id":"fog","sky_density":.82,"mountain_mist":.61,"regional_visibility":18.})
			await shot(row[0]+"-fog")
			w.skyline.flow(0.,.64,0.,0.)
			var previous:float=w.snowpack.depth
			w.snowpack.depth=.72
			w.snowpack._sync()
			await shot(row[0]+"-snow")
			w.snowpack.depth=previous
			w.snowpack._sync()
	w.player.transform=start
	w.camera.transform=camera
	w.set_process_input(mouse_input)
	sim.ui.show()

func run()->void:
	if not shots.is_empty() and (DisplayServer.get_name()=="headless" or not DirAccess.dir_exists_absolute(shots)):
		push_error("Valley screenshots require a renderer and an existing directory")
		quit(2)
		return
	sim=root.get_node("Scenario")
	campaign=root.get_node("Campaign")
	while sim.phase!="title":await process_frame
	for op in ["five","prep","check","start"]:sim.ui.screen.select(op)
	await wait_for(1)
	campaign.call_deferred("_open",6,{})
	await wait_for(6)
	var w:Variant=sim.scene
	w.set_physics_process(false)
	sim.set_physics_process(false)
	gates_and_routes(w)
	landforms(w)
	descent_map(w)
	clearance(w)
	if not shots.is_empty():
		# Read both the phone and paper before committing to a branch.
		visit(w,Vector2(2162.4,-1126.86))
		visit(w,Vector2(2165,-1132.8))
		check(w.routes.readout().next==w.routes.NAMES.fork,"approach direction on map")
		w.player.rotation.y=atan2(-10.,23.)
		await chart(6)
		await views(w)
	check(sim.chapter_id==6 and sim.phase=="play" and sim.core.outcome=="" and not w.cleared,"no accidental finish")
	print("VALLEY checks=",checks," failures=",failures)
	# This fixture exits in play, before the normal end-of-trip audio cleanup.
	paused=true
	w.wind.stop()
	# Fixed FPS can finish a dozen headless frames before the mixer drains.
	for frame in 12:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failures else 0)
