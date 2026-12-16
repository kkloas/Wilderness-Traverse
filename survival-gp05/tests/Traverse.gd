extends SceneTree
# Run with --headless --fixed-fps 60 --script res://tests/Traverse.gd.
# Optional rendered comparison: -- --traverse-shots=<existing directory>
var sim:Variant
var campaign:Variant
var shots:=""
var failures:=0
var checks:=0

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--traverse-shots="):shots=arg.trim_prefix("--traverse-shots=")
	call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("TRAVERSE "+label)

func wait_for(ch:int)->void:
	for frame in 300:
		if sim.chapter_id==ch and is_instance_valid(sim.scene):
			await physics_frame
			return
		await process_frame
	push_error("No chapter %d"%ch)
	quit(2)

func shot(label:String,bench:=false)->void:
	if shots.is_empty():
		await process_frame
		return
	for i in (36 if label.begins_with("map") else 12):await RenderingServer.frame_post_draw
	if bench:
		for n in 3:
			var times:=[]
			for i in 60:
				var start:=Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				times.append((Time.get_ticks_usec()-start)*.001)
			times.sort()
			print("BENCH ",label," p95=",times[56]," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," VRAM MiB=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.)
	var img:=root.get_texture().get_image()
	check(img.save_png(shots.path_join(label+".png"))==OK,label)
	img.resize(960,540,Image.INTERPOLATE_LANCZOS)
	img.save_jpg(shots.path_join(label+"-small.jpg"),.93)

func sight(w:Variant,p:Vector2,q:Vector2)->float:
	var a:Vector3=w.at(p,1.65)
	var b:Vector3=w.at(q)
	var gap:=INF
	for k in range(1,199):
		var pt:=a.lerp(b,k/200.)
		gap=minf(gap,pt.y-w.ground_y(w.p2(pt)))
	return gap

func paths(w:Variant)->void:
	var r:Variant=w.routes
	for row in [["start",1450],["shoulder",520],["sill",640],["view",250]]:
		check(absf(r.summit[row[0]]-row[1])<.05,"summit via "+row[0])
	for row in [["shoulder",550],["sill",310],["view",700]]:
		check(absf(r.escape[row[0]]-row[1])<.05,"exit via "+row[0])
	var total:=0.
	for key in [["start","saddle"],["saddle","scree"],["scree","lower"],["lower","sill"],["sill","view"],["view","peak"]]:
		total+=r.graph[key[0]][key[1]]
	check(absf(total-1760.)<.05,"low total")
	var both:PackedVector2Array=r.path_between(["start","saddle","teeth","scree","lower","sill","shoulder","view","peak"])
	total=0.
	for i in range(1,both.size()):total+=both[i-1].distance_to(both[i])
	check(absf(total-2020.)<.05 and both.has(r.nodes.shoulder),"reverse crossing stays on the path")
	check(r.path_between(["shoulder","sill"])[0]==r.nodes.shoulder,"authored direction unchanged")
	var grade:=0.
	var hits:=0
	var wet:=0
	var samples:=0
	for edge in r.edges:
		for i in range(1,edge.points.size()):
			var a:Vector2=edge.points[i-1]
			var b:Vector2=edge.points[i]
			var side:=a.direction_to(b).orthogonal()
			var count:=ceili(a.distance_to(b)/.45)
			for j in count:
				var p:=a.lerp(b,float(j)/count)
				grade=maxf(grade,sim.trail.downhill(p).length())
				for d in [-.31,0.,.31]:
					var at:Vector2=p+side*d
					if w.water(at):wet+=1
					var query:=PhysicsRayQueryParameters3D.create(w.at(at,1.74),w.at(at,.21))
					query.hit_from_inside=true
					query.exclude=[w.player.get_rid()]
					var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(query)
					if not hit.is_empty():
						hits+=1
						if hits<=4:print("OBSTACLE ",edge.a," ",edge.b," at ",at," height ",hit.position.y-w.ground_y(at)," ",hit.collider," ",hit.shape)
					samples+=1
	print("SURVEY rays=",samples," solid=",hits," water=",wet," max grade=",grade)
	check(grade<.58 and hits==0 and wet==0,"walkable corridors")
	for dx in [-40,0,40]:
		var lake:=Vector2(1612+dx,-884)
		check(w.water(lake) and sight(w,r.nodes.shoulder,lake)>0.,"shoulder lake "+str(dx))
	check(sight(w,r.nodes.lower,Vector2(1612,-884))<0.,"stone sill")
	var mid:Vector2=r.nodes.saddle
	r.locate(mid+Vector2(3,6))
	var chosen:int=r.current
	r.locate(mid+Vector2(.1,-.1))
	check(chosen==r.current and r.edges[chosen].kind=="low","junction continuity")
	r.locate(mid+Vector2(8,-7))
	check(r.edges[r.current].kind=="high","change leg")
	for key in ["teeth","scree","lower","sill","shoulder","view","peak"]:
		var pt:Vector2=r.nodes[key]
		print(key," ",pt," altitude=",1480.+7.9*w.ground_y(pt))
	check(w.shelter(r.nodes.lower)>w.shelter(r.nodes.upper),"snow and wind")

func branches(w:Variant)->void:
	var r:Variant=w.routes
	check(w.nearby(r.CAIRNS)==["cairns","千仙阵"] and not r.nodes.has("cairns"),"scenery is not a junction")
	check(w.get_node("TraverseLandmarks").get_meta("cairns",0)>=24,"scattered cairn groups")
	var markers:=0
	for child in w.get_children():
		if child is MultiMeshInstance3D and child.name.begins_with("Inscription"):
			markers+=1
			check(child.multimesh.get_instance_transform(0).basis.determinant()>.99,"visible inscription rock")
	check(markers==1 and w.has_node("Inscription"+r.LAKE_NAME),"painted lake marker")
	check(w.has_node("SaddleTimber") and w.get_node("SaddleTimber").mesh.size.y>2.,"stone-supported timber")
	check(w.rig.has_node("WeatherStation") and w.rig.has_node("SolarCells"),"summit instruments")
	check(r.NAMES.scree=="九叠石海" and r.NAMES.peak=="拔云台" and r.NAMES.station=="闻公旧站","fictional sites")
	check(w.has_node("TraverseLandmarks") and w.get_node("TraverseLandmarks").get_child_count()>50,"landmark colliders loaded")
	check(absf(r.graph.teeth.spur-65.)<.02 and absf(r.graph.sill.inlet-71.)<.02,"side trips")
	for key in ["spur","inlet"]:
		var anchor:String="teeth" if key=="spur" else "sill"
		r.locate(r.nodes[key])
		check(r.graph[key].size()==1 and absf(r.remaining()-r.summit[anchor]-r.graph[anchor][key])<.02,"return to "+anchor)
		check(absf(r.remaining(true)-r.escape[anchor]-r.graph[anchor][key])<.02,"station via "+anchor)
		if key=="spur":check(r.readout().next=="双齿岩","no phantom through route")
		var reverse:PackedVector2Array=r.path_between([anchor,key,anchor])
		check(reverse[0]==reverse[-1],"retrace "+key)
	var shelf:Vector2=r.nodes.spur
	for i in 12:
		var p:=shelf+Vector2.from_angle(TAU*i/12.)*3.5
		check(sim.trail.downhill(p).length()<.17,"turning shelf")
	var offsets:=preload("res://ch04/TraverseRocks.gd").TEETH
	var a:Vector2=r.nodes.teeth+offsets[0]
	var b:Vector2=r.nodes.teeth+offsets[1]
	var approach:Vector2=r.nodes.teeth+Vector2(-24.,9.)
	check(absf((a-shelf).angle_to(b-shelf))<.01,"single skyline on spur")
	check(absf((a-approach).angle_to(b-approach))>.12,"double skyline on approach")
	for origin:Vector2 in [shelf,approach]:
		var query:=PhysicsRayQueryParameters3D.create(w.at(origin,1.65),w.at(a,3.8))
		query.exclude=[w.player.get_rid()]
		var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty() and hit.collider.name=="TraverseLandmarks" and (hit.position.distance_to(w.at(a,3.8))>6.)==(origin==shelf),"rock occlusion "+str(origin))

func ridge_views(w:Variant)->void:
	var p:Vector2=w.routes.nodes.teeth
	visit(w,p+Vector2(-24.,9.))
	w.camera.look_at(w.at(p+Vector2(-2.,-8.),3.2))
	await shot("teeth",true)
	w.skyline.flow(0.,.9,0.,0.,{"id":"fog","sky_density":.82,"mountain_mist":.61,"regional_visibility":15.})
	await shot("teeth-fog")
	w.skyline.flow(0.,.5,0.,0.)
	if not shots.is_empty():
		var old_season:int=sim.trail.season
		for season in [1,2]:
			sim.trail.season=season
			sim.trail.adjust_weather()
			w.snowpack.depth=.75 if season==2 else 0.
			w.snowpack._sync()
			await shot("teeth-winter" if season==2 else "teeth-autumn")
		sim.trail.season=old_season
		sim.trail.adjust_weather()
		w.snowpack.depth=0.
		w.snowpack._sync()
	visit(w,w.routes.nodes.spur)
	w.camera.look_at(w.at(p+Vector2(-2.,-8.),3.2))
	await shot("lookback")
	visit(w,w.routes.nodes.scree+Vector2(-16.,-11.))
	w.camera.look_at(w.at(w.routes.nodes.scree,1.2))
	await shot("talus",true)
	if not shots.is_empty():
		visit(w,Vector2(1051,-848))
		w.camera.look_at(w.at(Vector2(1037,-910),2.))
		await shot("sea")
		w.skyline.flow(0.,.8,0.,0.,{"id":"fog","sky_density":.86,"mountain_mist":.14,"regional_visibility":55.})
		await shot("sea-cloud")
		w.skyline.flow(0.,.5,0.,0.)

func filter_checks(w:Variant)->void:
	var p:Vector2=w.routes.nodes.inlet
	visit(w,p)
	var s:Dictionary=sim.core.state
	s.hydration=42.
	check(not w.water(p) and w.water(p+Vector2(0,-3)),"dry bank beside lake")
	check(sim.here().get("role","")=="water" and not sim.data_env.shelter and not sim.data_env.can_pitch_tent,"no shelter granted")
	check(not sim.core.inventory.has("water_filter"),"no free filter")
	sim.interact()
	check(s.hydration==42. and sim.queued_item=="" and "滤水器" in sim.message,"gear required")
	sim.core.inventory["water_filter"]=1
	visit(w,p+Vector2(6.,4.))
	sim.use_item("water_filter")
	check(s.hydration==42. and sim.queued_item=="" and sim.here().is_empty(),"dry weather outside inlet")
	visit(w,p+Vector2(-1.4,2.2))
	w.camera.look_at(w.at(p+Vector2(2.1,1.4),1.))
	sim.msg_t=0.
	sim.trail.guide_t=0.
	sim.repaint()
	check(sim.landmark_name=="取水点","shore landmark")
	check("E 使用挤压滤水器" in sim.view().hint,"take water prompt")
	await shot("filter")
	sim.interact()
	if sim.queued_item!="":
		w.player.position=w.at(p+Vector2(6.,4.),.08)
		sim.commit_item()
		check(s.hydration==42. and s.filter_cd==0.,"leave before contact")
		for i in 220:
			if not sim.busy():break
			sim.step(1./60.,0.,false,true)
		visit(w,p)
		s.hydration=42.
		sim.interact()
		sim.commit_item()
	check(absf(s.hydration-70.)<.01 and s.filter_cd==45. and sim.core.inventory.has("water_filter"),"filter at inlet")
	var env:Dictionary=sim.item_environment("water_filter")
	check(not sim.core.use("water_filter",env) and s.hydration==70.,"cooldown")
	visit(w,w.routes.nodes.sill)
	visit(w,p)
	check(s.filter_cd==45. and s.hydration==70.,"no refill on reentry")
	check("冷却" in sim.nearby_text(),"cooldown prompt")
	for i in 220:
		if not sim.busy():break
		sim.step(1./60.,0.,false,true)
	check(not sim.busy(),"interaction finished")

func visit(w:Variant,p:Vector2)->void:
	w.player.position=w.at(p,.08)
	sim.core.altitude(w.ground_y(p),true)
	var route:Vector3=w.closest(p)
	sim.movement(.016,Vector3.ZERO,route,true)
	w.check_arrival(p,route,.016)
	sim._update_landmarks(.35)
	sim.repaint()

func chart(ch:int)->void:
	var book:Variant=sim.ui.screen.journal
	var start:=Time.get_ticks_usec()
	sim.ui.set_overlay("map")
	await shot("map%d"%ch)
	if shots.is_empty():book.prepare(sim.scene,ch)
	else:check(sim.phone_lift>=.99 and sim.ui.screen.modulate.a>.99,"phone raised")
	print("MAP ",ch," elapsed incl frames_ms=",(Time.get_ticks_usec()-start)/1000.)
	var cached:Variant=book.paper
	check(book.traverse.profiles.size()==2 and book.sheet==ch,"profile and sheet")
	check(not book.traverse.kinds.has("spur") and book.traverse.kinds.has("water")==(ch==5),"only signed trails on chart")
	if ch==4:check(book.BOX.has_point(book.project(sim.scene.routes.nodes.spur)),"spur contours on sheet")
	for path in book.traverse.paths:
		for p in path:check(book.BOX.has_point(book.project(p)),"map crop")
	sim.ui.screen.select("source/paper")
	sim.ui.screen.select("contours")
	await shot("paper%d"%ch)
	check(sim.view().paper_map and cached==book.paper,"paper switch and cache")
	sim.ui.screen.select("source/phone")
	sim.ui.set_overlay("map")
	await process_frame
	check(sim.overlay=="","close map")

func run()->void:
	sim=root.get_node("Scenario")
	campaign=root.get_node("Campaign")
	while sim.phase!="title":await process_frame
	await shot("title")
	for op in ["five","prep","check","start"]:sim.ui.screen.select(op)
	check(sim.five and sim.full_route and sim.view().route_length==3870.,"five option")
	check(sim.core.inventory.get("biscuit",0)==1 and sim.core.inventory.water==3 and sim.core.budget>=0,"five provisions")
	await physics_frame
	campaign.call_deferred("_open",3,{})
	await wait_for(3)
	var w:Variant=sim.scene
	w.set_physics_process(false)
	sim.ui.hide()
	if not shots.is_empty():
		w.player.position=w.at(w.M-w.FWD*11.7+w.LAT*2.3,.08)
		w.camera.look_at(w.at(w.M+w.LAT*2.2,3.25))
		await shot("instruments")
		w.player.position=w.at(w.M-w.FWD*9.+w.LAT*2.3,.08)
		w.camera.look_at(w.at(w.M+w.LAT*2.2,2.5))
		await shot("equipment")
		w.player.position=w.at(w.main(277),.08)
		w.camera.look_at(w.at(w.main(295),1.4))
		await shot("flank")
		w.player.position=w.at(w.main(711),.08)
		w.camera.look_at(w.at(w.main(779),1.7))
		await shot("summer")
	w.player.position=w.at(w.main(801),.08)
	w.camera.look_at(w.at(w.main(839),1.1))
	await shot("scree",true)
	var p:Vector2=w.main(920)
	w.player.position=w.at(p,.1)
	check(sim._landmark_zone()==["rig","导向架"],"rig on arrival")
	var origin:Vector3=w.player.position
	w.snowpack.depth=.48
	var drift:float=w.skyline.drift
	var energy:float=sim.core.state.energy
	sim.rescue.stage="waiting"
	w.check_arrival(p,w.closest(p),.016)
	check(not campaign.switching,"rescue prevents handoff")
	sim.rescue.stage=""
	w.check_arrival(p,w.closest(p),.016)
	await wait_for(4)
	w=sim.scene
	w.set_physics_process(false)
	check(origin.distance_to(w.player.position)<.15,"seam position")
	check(absf(w.skyline.drift-drift)<.3 and absf(w.snowpack.depth-.48)<.01,"cloud and snow handoff")
	w.snowpack.depth=0.
	w.snowpack._sync()
	check(absf(sim.core.state.energy-energy)<.1,"body handoff")
	paths(w)
	branches(w)
	var r:Variant=w.routes
	visit(w,r.nodes.saddle)
	check(r.readout().junction=="飞航梁","fork label")
	w.camera.look_at(w.at(r.nodes.teeth,1.8))
	await shot("divide",true)
	sim.ui.show()
	await chart(4)
	sim.ui.hide()
	await ridge_views(w)
	sim.ui.show()
	for key:String in ["upper","lower"]:
		var gate:Vector2=r.nodes[key]
		visit(w,gate+Vector2(3,0))
		check(sim.chapter_id==5 and w.entry==key and sim.scene==w,"pass "+key)
		visit(w,gate-Vector2(3,0))
		check(sim.chapter_id==4 and sim.scene==w,"return "+key)
	visit(w,r.nodes.lower+Vector2(5,0))
	sim.ui.hide()
	for key:String in ["lower","shoulder","sill"]:
		visit(w,r.nodes[key])
		w.camera.look_at(w.at(Vector2(1612,-884)))
		await shot(key,key=="shoulder")
	if not shots.is_empty():
		visit(w,Vector2(1580,-1039))
		w.camera.look_at(w.at(Vector2(1620,-1034),.6))
		await shot("cairns",true)
		var saved_season:int=sim.trail.season
		sim.trail.season=1
		sim.trail.adjust_weather()
		w.skyline.flow(0.,.83,0.,0.,{"id":"cloud","sky_density":.84,"regional_visibility":99.})
		await shot("heath")
		sim.trail.season=saved_season
		sim.trail.adjust_weather()
		w.skyline.flow(0.,.5,0.,0.)
		visit(w,r.nodes.sill)
	sim.ui.show()
	await chart(5)
	check(r.readout().junction=="湖前石槛" and absf(r.remaining()-640.)<.1,"sill readout")
	var charge:float=sim.core.state.battery
	sim.core.state.battery=0.
	sim.ui.set_overlay("map")
	check(sim.view().paper_map and not sim.view().nav_ok,"unpowered paper fallback")
	sim.ui.set_overlay("map")
	sim.core.state.battery=charge
	sim.ui.hide()
	visit(w,r.nodes.inlet+Vector2(-4.,5.))
	w.camera.look_at(w.at(Vector2(1602,-887),.75))
	await shot("bank")
	visit(w,r.nodes.peak+Vector2(-14.,4.))
	w.camera.look_at(w.at(r.nodes.peak,1.4))
	await shot("summit")
	visit(w,r.nodes.station+Vector2(-14.,-5.))
	w.camera.look_at(w.at(r.nodes.station,.94))
	await shot("station")
	if not shots.is_empty():
		visit(w,r.nodes.station+Vector2(-5.,1.75))
		w.camera.look_at(w.at(r.nodes.station+Vector2(1.5,0.),1.11))
		await shot("doorway")
	sim.ui.show()
	await filter_checks(w)
	visit(w,r.nodes.station)
	sim.interact()
	check(sim.phase=="play" and sim.mark_time>0.,"first E")
	sim.interact()
	check(sim.core.outcome=="evacuated","second E")
	sim.command("restart",{})
	while sim.phase!="title":await process_frame
	for op in ["five","prep","check","start"]:sim.ui.screen.select(op)
	campaign.call_deferred("_open",4,{})
	await wait_for(4)
	w=sim.scene
	w.set_physics_process(false)
	visit(w,w.routes.nodes.peak)
	check(sim.core.outcome=="success","peak")
	print("TRAVERSE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
