extends SceneTree

# --fixed-fps 60 --script res://tests/RootPaths.gd -- --r1-weather=clear --seed=28
# --ride-paths for original bends, --path-photos for the scenes, --window-paths
# for two continuous approaches. --offset-paths and --right-paths vary the line.
var sim:Variant
var failures:=0
var riding:=false
var lateral:=0.

func _initialize()->void:call_deferred("run")

func key(code:Key,pressed:bool)->void:
	if Input.is_physical_key_pressed(code)==pressed:return
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

func check(ok:bool,msg:String)->void:
	if ok:return
	failures+=1
	print("FAIL ",msg," at ",sim.scene.player.position)

func aim(at:Vector2)->void:
	var w:Variant=sim.scene
	var dir:Vector2=at-w.p2(w.player.position)
	w.player.rotation.y=atan2(-dir.x,-dir.y)
	if riding:sim.bike.heading=w.player.rotation.y

func place(point:Vector2,target:Vector2)->void:
	var w:Variant=sim.scene
	var surface:Dictionary=sim.trail.climb.ray(w.at(point,2.5),w.at(point,-1.))
	w.player.position=surface.get("position",w.at(point))+Vector3.UP*.045
	w.player.velocity=Vector3.ZERO
	sim.bike.speed=0.
	w.camera.rotation.x=-.16
	aim(target)
	await frames(14)

func walk(cut:bool,back:bool)->float:
	var w:Variant=sim.scene
	var path:Variant=w.shortcut
	var line:PackedVector2Array=(path.line if cut else path.main).duplicate()
	if cut and lateral!=0.:
		for index in range(1,line.size()-1):
			line[index]+=(line[index+1]-line[index-1]).normalized().orthogonal()*lateral
	if back:line.reverse()
	await place(line[0],line[1])
	var cl:Variant=sim.trail.climb
	var i:=1
	var n:=0
	var busy:=false
	var moves:=0
	var touched:Dictionary={}
	var rest:=false
	var previous:float=w.field(line[0]).z
	var jump:=0.
	var offset:=0.
	var elapsed:=0.
	key(KEY_W,true)
	while i<line.size() and n<4400:
		await physics_frame
		n+=1
		elapsed+=1./Engine.physics_ticks_per_second
		var here:Vector2=w.p2(w.player.position)
		var info:Vector3=w.field(here)
		jump=maxf(jump,absf(previous-info.z))
		previous=info.z
		offset=maxf(offset,info.y)
		if cl.active and not busy and cl.height>.35:
			moves+=1
			print("  LEDGE ",w.player.position," h=",cl.height," descending=",cl.descent)
			check(cl.descent==back,"wrong direction")
			if cut:
				check(cl.grips.size()==2,"missing palm contact")
				for patch:Transform3D in cl.grips.values():
					var probe:Dictionary=cl.ray(patch.origin+Vector3.UP*.06,patch.origin-Vector3.UP*.06)
					check(not probe.is_empty() and probe.position.distance_to(patch.origin)<.005 and probe.normal.dot(patch.basis.y)>.99,"palm alignment")
		busy=cl.active
		if here.distance_to(line[i])<(.32 if riding else .12) or (here-line[i]).dot(line[i]-line[i-1])>=0.:i+=1
		if i>=line.size():break
		if not cl.active:aim(line[i])
		if cut:
			var s:float=path.nearest(here).y
			if not cl.active and w.player.is_on_floor():
				var foot:Variant=cl._shape(cl.ray(w.player.position+Vector3.UP*.12,w.player.position-Vector3.UP*.16))
				if foot!=null and foot.has_meta("foothold"):touched[foot]=true
				if path.upper and not rest and absf(s-22.7)<.25:
					key(KEY_W,false)
					await frames(25)
					var p:Vector3=w.player.position
					await frames(60)
					check(p.distance_to(w.player.position)<.04 and cl.on_stone(p),"stable stone platform")
					if back and "--low-paths" in OS.get_cmdline_user_args():
						sim.core.state.stamina=18.
						print("RETURN platform=",w.player.position," stamina=",sim.core.state.stamina)
					key(KEY_W,true)
					rest=true
			if n%800==0:print("  TRACE s=",s," at ",w.player.position," prompt=",cl.prompt," active=",cl.active)
			var grab:=false
			for ledge in path.steps:
				var gap:float=(s-ledge) if back else (ledge-s)
				if gap>0. and gap<(.39 if back else .49):grab=true
			key(KEY_SPACE,grab and not cl.active)
	key(KEY_SPACE,false)
	key(KEY_W,false)
	if riding:key(KEY_S,true)
	await frames(40)
	key(KEY_S,false)
	print("PATH ",sim.chapter_id," cut=",cut," back=",back," ride=",riding," time=",elapsed," actions=",moves," max_offset=",offset," largest_step=",jump)
	check(i==line.size(),"did not reach junction")
	check(moves==(path.steps.size() if cut else 0),"handholds")
	check(offset<.6 and jump<.6,"progress discontinuity")
	if cut:
		print("STONE CONTACT ",touched.size()," of ",path.bed.joints.size()-1," rest=",rest)
		check(touched.size()>=(path.bed.joints.size()-1)*.85,"missed steps")
		if path.upper:check(rest,"missed platform")
	return elapsed

func exhausted()->void:
	var path:Variant=sim.scene.shortcut
	var s:float=path.steps[0]
	await place(path.sample(s-.46),path.sample(s+.14))
	var stamina:float=sim.core.state.stamina
	sim.core.state.stamina=1.
	key(KEY_W,true)
	key(KEY_SPACE,true)
	await frames(6)
	check(not sim.trail.climb.active and sim.trail.climb.prompt.contains("体力不足"),"exhaustion prevents climbing")
	key(KEY_SPACE,false)
	key(KEY_W,false)
	sim.core.state.stamina=stamina

func window(start:int,end:int)->void:
	var w:Variant=sim.scene
	var p:Vector2=w.p2(w.PATH[start])
	var target:Vector2=w.p2(w.PATH[end])
	await place(p,w.p2(w.PATH[start+1]))
	w.camera.rotation.x=.06
	var index:=start+1
	var clear:=0
	var seen:=0
	var shots:=0
	var n:=0
	key(KEY_W,true)
	while index<=end and n<2200:
		await physics_frame
		n+=1
		var here:Vector2=w.p2(w.player.position)
		var marker:Vector3=w.at(w.TREE,2.22)
		var distance:=here.distance_to(target)
		var dest:Vector2=w.p2(w.PATH[index])
		if distance<17.:
			seen+=1
			var hit:Dictionary=sim.trail.climb.ray(w.camera.global_position,marker)
			if w.camera.is_position_in_frustum(marker) and (hit.is_empty() or hit.position.distance_to(marker)<1.):
				clear+=1
			if RenderingServer.get_rendering_device()!=null and distance<16.-shots*5.:
				await snap("window"+str(end)+"-"+str(shots))
				shots+=1
		if here.distance_to(dest)<.27:index+=1
		if index<=end:aim(w.p2(w.PATH[index]))
	key(KEY_W,false)
	print("WINDOW ",start," -> ",end," frustum and physics clear=",clear," of ",seen)
	check(index>end and clear>15,"window approach")

func check_approach(w:Variant)->void:
	# The fork marks the end of the continuous uphill approach. Sample the
	# rendered route and the surface shared with the height-map collider.
	check(w.p2(w.PATH[w.FORK_INDEX-1])==w.FORK_A and w.p2(w.PATH[w.FORK_INDEX])==w.FORK_B,"log fork anchors")
	var peak:=0.
	var drop:=0.
	var high:float=w.ground_y(w.p2(w.PATH[0]))
	for i in range(1,w.FORK_INDEX+1):
		var a:Vector2=w.p2(w.PATH[i-1])
		var b:Vector2=w.p2(w.PATH[i])
		check(w.highland.lines[i-1]==a and w.highland.lines[i]==b,"approach path alignment")
		var forward:=a.direction_to(b)
		var samples:=ceili(a.distance_to(b)*4.)
		for j in range(1,samples+1):
			var p:=a.lerp(b,float(j)/samples)
			var ground:float=w.ground_y(p)
			high=maxf(high,ground)
			drop=maxf(drop,high-ground)
			peak=maxf(peak,absf(w.ground_y(p+.65*forward)-w.ground_y(p-.65*forward))/1.3)
	print("APPROACH max grade=",peak," drop=",drop)
	check(drop<.05 and peak<.25,"approach uphill without steps")

func clearance()->void:
	var w:Variant=sim.scene
	var path:Variant=w.shortcut
	var space:PhysicsDirectSpaceState3D=w.get_world_3d().direct_space_state
	var blocked:=0
	# Probe both sides of the line at ankle height and above. The central
	# shelves are intentional, so only count the new convex rock banks.
	for i in range(1,floori(path.lengths[-1]*5.)):
		var centre:Vector2=path.sample(i*.2)
		var side:Vector2=(path.sample(i*.2+.1)-centre).normalized().orthogonal()
		for lateral in [-.52,.52]:
			var p:Vector3=w.at(centre+side*float(lateral))
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.1,p+Vector3.UP*.10,1,[w.player.get_rid()]))
			if hit.get("collider")!=w.support:continue
			var body:StaticBody3D=w.support
			var shape:CollisionShape3D=body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
			if shape.has_meta("flank"):
				print("NARROW ",p)
				blocked+=1
	print("CLEARANCE ",sim.chapter_id," blocked=",blocked)
	check(blocked==0,"side clearance")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	riding="--ride-paths" in args
	if "--offset-paths" in args:lateral=.23
	if "--right-paths" in args:lateral=-.23
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var screen:Variant=sim.ui.screen
	screen.select("season/2" if "--winter-paths" in args else "season/0")
	if riding:screen.select("tour")
	else:
		for op in ["five","prep","check","start"]:screen.select(op)
	await frames(16)
	check_approach(sim.scene)
	for chapter in [1,2]:
		if chapter==2:
			root.get_node("Campaign").call_deferred("_open",2,{})
			while sim.chapter_id!=2:await process_frame
			await frames(12)
		if "--window-paths" in args:
			if chapter==2:
				await window(15,16)
				await window(34,36)
			continue
		clearance()
		if "--path-photos" in args:
			await photos()
			continue
		var full:float=await walk(false,false)
		if not riding:
			var short:float=await walk(true,false)
			print("SAVED ",chapter," ",full-short," s")
			check(full-short>=(3. if chapter==1 else 5.),"walking time")
			await walk(true,true)
			await exhausted()
		await walk(false,true)
	print("ROOT PATHS failures=",failures)
	await frames(70)
	# Allow playback buffers to drain before headless teardown.
	paused=true
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):player.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failures else 0)

func snap(tag:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var folder:="res://../.work/stonepaths/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var name:=str(sim.chapter_id)+"-"+tag+("-bike" if riding else "")+"-"+str(sim.trail.season)
	check(root.get_texture().get_image().save_png(folder+name+".png")==OK,"snapshot")

func photos()->void:
	var w:Variant=sim.scene
	var path:Variant=w.shortcut
	if not path.upper:
		await place(w.p2(w.PATH[3]),w.p2(w.PATH[5]))
		await snap("approach")
		await place(Vector2(21.05,-50.8),Vector2(22,-105))
		w.camera.rotation.x=-.39
		await snap("roots")
	else:
		await place(w.p2(w.PATH[5]),w.p2(w.PATH[6]))
		w.camera.rotation.x=-.3
		await snap("roots")
		await place(path.sample(22.7),path.sample(26.))
		await snap("rest")
	for s in path.steps:
		await place(path.sample(s-3.8),path.sample(s))
		w.camera.rotation.x=-.12
		await snap("rock"+str(int(s)))
		await place(path.sample(s+2.5),path.sample(s))
		w.camera.rotation.x=-.55
		await snap("down"+str(int(s)))
		await place(path.sample(s-6.2),path.sample(s))
		w.camera.rotation.x=.11
		await snap("slope"+str(int(s)))
	await place(path.line[0].move_toward(w.p2(w.PATH[7 if path.upper else w.FORK_INDEX+1]),3.2),path.sample(6.))
	await snap("entry")
	key(KEY_M,true)
	key(KEY_M,false)
	await frames(35)
	check(sim.overlay=="map","open map")
	await snap("map")
	key(KEY_M,true)
	key(KEY_M,false)
	await frames(18)
	if not riding:
		sim.core.state.battery=0.
		key(KEY_M,true)
		key(KEY_M,false)
		await frames(35)
		check(sim.overlay=="map" and sim.view().paper_map,"paper map")
		await snap("paper")
		key(KEY_M,true)
		key(KEY_M,false)
		sim.paper_mode=false
		sim.core.state.battery=100.
		await frames(18)
	await place(Vector2(272,-90),Vector2(275,-102))
	await snap("seam")
	if path.upper:
		await place(w.LOOK,w.TREE)
		w.camera.rotation.x=.14
		await snap("opening")
		await place(w.p2(w.PATH[14]),w.p2(w.PATH[15]))
		w.camera.rotation.x=.03
		await snap("grass")
		await place(w.TREE+Vector2(-5.,8.),w.TREE)
		w.camera.look_at(w.at(w.TREE,2.))
		await snap("pine")
