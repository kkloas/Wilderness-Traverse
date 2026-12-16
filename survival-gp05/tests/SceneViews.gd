extends "res://tests/Traverse.gd"
# Local photo index order, including an extra 08b study of the instruments.
# Run with a renderer and -- --traverse-shots=<existing directory>.
# Views use game terrain, meshes and weather. No reference textures are loaded.

# Rows contain image id, eye X/Z/lift, target X/Z/lift, vertical FOV, cloudiness.
func views(w:Variant,rows:Array)->void:
	w.set_physics_process(false)
	sim.ui.hide()
	for row in rows:
		var a:=Vector2(row[1],row[2])
		var b:=Vector2(row[4],row[5])
		w.player.position=w.at(a,.07)
		w.player.rotation.y=0.
		var eye:Vector3=w.at(a,row[3])
		var aim:Vector3=w.at(b,row[6])
		if row[0]=="26":
			eye.y=w.ground_y(w.routes.nodes.peak)+row[3]
			aim.y=w.ground_y(w.routes.nodes.peak)+row[6]
		w.camera.global_position=eye
		w.camera.fov=row[7]
		w.camera.look_at(aim)
		if sim.chapter_id==2:w.highland.flow(0.,-1.)
		if sim.chapter_id>=3:
			sim.core.state.world_minutes=1061. if row[0]=="26" else 690.
			var cover:float=row[8]
			w.skyline.flow(0.,.63,0.,0.,{"id":"cloud","sky_density":.21+.61*cover,"regional_visibility":420.-345.*cover,"mountain_mist":cover*.013})
		await shot(row[0])

func run()->void:
	if shots.is_empty() or DisplayServer.get_name()=="headless" or not DirAccess.dir_exists_absolute(shots):
		push_error("SceneViews requires a renderer and --traverse-shots=<existing directory>")
		quit(2)
		return
	sim=root.get_node("Scenario")
	campaign=root.get_node("Campaign")
	while sim.phase!="title":await process_frame
	for op in ["five","prep","check","start"]:sim.ui.screen.select(op)
	await wait_for(1)
	await views(sim.scene,[
		["02",34,-113,6.5,63,-134,1.7,52],
		["03",61,-131,3,37,-110,6,48]])
	campaign.call_deferred("_open",2,{})
	await wait_for(2)
	await views(sim.scene,[
		["04",324,-417,2.1,336,-442,.64,49],
		["05",344,-424,2.3,330,-441,3,44],
		["06",268,-313,6.6,272,-300,2.85,47],
		["07",274,-307,4.7,272,-300,3.7,36]])
	campaign.call_deferred("_open",3,{})
	await wait_for(3)
	var w:Variant=sim.scene
	w.set_physics_process(false)
	sim.ui.hide()
	var m:Vector3=w.at(w.M)
	var f:=Vector3(w.FWD.x,0,w.FWD.y)
	var l:=Vector3(w.LAT.x,0,w.LAT.y)
	for row in [
			["08",m-f*24.+Vector3.UP*8.8,m-l*1.4+Vector3.UP*6.2,52.,.37],
			["08b",m-f*10.+l*2.5+Vector3.UP*1.7,m+l*2.2+Vector3.UP*2.5,50.,.27],
			["09",w.at(w.main(74),1.66),w.at(w.main(105),1.3),49.,.24],
			["10",w.at(w.main(12),26.),w.at(w.main(85),1.),44.,.41],
			["11",w.at(w.main(303),4.),w.at(w.main(271),.0),49.,.36],
			["12",w.at(w.main(173),3.),w.at(w.main(142),.0),49.,.47]]:
		w.player.position=row[1]-Vector3.UP*1.65
		w.camera.global_position=row[1]
		w.camera.fov=row[3]
		w.camera.look_at(row[2])
		w.skyline.flow(0.,.48,0.,0.,{"id":"cloud","sky_density":row[4]})
		await shot(row[0])
	campaign.call_deferred("_open",4,{})
	await wait_for(4)
	await views(sim.scene,[
		["01",1784,-931,109,1912,-992,0,45,.9],
		["13",805,-927,4.2,825,-902,7,46,0.],
		["14",798,-916,1.72,804.5,-919.4,1.58,42,0.],
		["15",850,-957,4.1,839,-946,.4,44,.41],
		["16",802,-918,26,867,-979,3,41,.94],
		["17",837,-958,3,807,-942,1,45,.55],
		["18",1022,-1006,9,1049,-1026,2.5,41,.67],
		["19",1024,-1008,3.9,1055,-1025,2,45,.63],
		["20",1193,-1017,22,1250,-1041,4,41,.74],
		["21",1073,-808,36,1032,-874,1,51,.7],
		["22",1049,-932,39,1074,-857,-3,45,.72],
		["23",1591,-1042,12,1618,-1047,0,41,.55],
		["24",1593,-1036,2.3,1613,-1031,.5,45,.72],
		["25",1934,-997.8,7.6,1952.4,-1008.6,1.16,49,.82],
		["26",1915,-1024,5.4,1952,-1019,1.63,39,.15],
		["27",1766,-673,1.75,1765,-641,1.2,52,.24],
		["28",1811,-625,32,1754,-683,7,43,.37]])
	check(checks==29,"28 reference views and one instrument detail")
	print("SCENE VIEWS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
