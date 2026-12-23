extends SceneTree

var sim:Variant
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	print("CHECK ",title," ",ok)
	if not ok:failures+=1

func tap_e()->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

func snap(tag:String)->void:
	if DisplayServer.get_name()=="headless":return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--salvage-shots="):
			await process_frame
			await RenderingServer.frame_post_draw
			var path:=str(arg).trim_prefix("--salvage-shots=").path_join(tag+".png")
			check(root.get_texture().get_image().save_png(path)==OK,"render "+tag)

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(8)

func approach(at:Vector2)->void:
	var w:Variant=sim.scene
	w.player.position=w.at(at,.06)
	w.player.rotation.y=0.
	w.player.velocity=Vector3.ZERO
	w.camera.rotation.x=-.87
	await frames(12)

func visit_camp(p:Vector2)->void:
	await approach(p)
	var marker:Dictionary=sim.here()
	check(marker.get("role","")=="camp","camp marker")
	var old_injury:int=sim.core.state.injury
	sim.core.state.injury=2
	check(sim.nearby_text().contains("搜索旧营地"),"limping can see camp search")
	sim.rest_until=10.
	check(sim.nearby_text().contains("1 喝水") and sim.nearby_text().contains("2 进食"),"limping can see rest controls")
	sim.rest_until=0.
	sim.core.state.injury=old_injury
	tap_e()
	check(sim.core.camps.has(marker.id) and sim.nearby_text().contains("营地已搜过"),"camp searched "+marker.id)
	var items:Dictionary=sim.core.inventory.duplicate()
	tap_e()
	check(items==sim.core.inventory,"camp no repeat "+marker.id)

func visit_litter()->void:
	for pile in sim.discoveries.piles:
		var at:Vector3=pile.node.position
		await approach(Vector2(at.x,at.z+1.24))
		check(sim.scene.player.is_on_floor() and sim.here().is_empty(),"walkable, no camp or exit "+pile.key)
		check(sim.discoveries.nearby().get("key","")==pile.key,"visible litter "+pile.key)
		sim.msg_t=0.
		sim.trail.guide_t=0.
		sim.repaint()
		await snap("litter_"+pile.id)
		var old_mode:String=sim.bike.mode
		sim.bike.mode="parked"
		sim.bike.chapter=sim.chapter_id
		sim.bike.parked=sim.scene.player.position
		check(sim.nearby_text().contains("翻找"),"supply prompt by parked bike "+pile.key)
		sim.core.state.down=true
		sim.rescue.stage="contact"
		check(sim.discoveries.nearby().is_empty(),"no pickup during contact")
		sim.rescue.stage="search"
		check(sim.nearby_text().contains("翻找"),"crawl to search "+pile.key)
		var camp_count:int=sim.core.camps.size()
		var events:int=sim.core.log_events.size()
		var old_weight:float=sim.core.weight()
		tap_e()
		var kg:float=sim.core.weight()
		check(sim.trail_cues.has(pile.key) and sim.msg_t>0.,"searched "+pile.key)
		check((kg>old_weight and sim.message.contains("未开封")) or (kg==old_weight and sim.message.contains("空瓶")),"feedback "+pile.key+" "+sim.message)
		check(sim.nearby_text().contains("已搜过"),"used prompt "+pile.key)
		tap_e()
		check(sim.core.weight()==kg and sim.core.camps.size()==camp_count and sim.core.log_events.size()==events,"no repeat or score "+pile.key)
		sim.core.state.down=false
		sim.rescue.stage=""
		sim.bike.mode=old_mode

func run()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for op in ["season/0","five","prep","check","start"]:sim.ui.screen.select(op)
	await frames(16)
	check(sim.core.loot_seed==sim.core.seed_value,"scripted seed")
	await visit_camp(sim.scene.CAMP+Vector2(1.55,0.))
	await jump(2)
	check(sim.discoveries.piles.size()==1,"grove pile")
	await visit_litter()
	await jump(3)
	await visit_camp(sim.scene.shift(610,-1.25))
	var tent:Vector3=sim.discoveries.tent.position
	await approach(Vector2(tent.x,tent.z+.56))
	sim.core.state.down=true
	sim.rescue.stage="search"
	var kg:float=sim.core.weight()
	tap_e()
	check(sim.core.weight()>kg and sim.discoveries.card=="" and sim.message.contains("找到"),"rescue tent pickup")
	check(sim.nearby_text().contains("已搜过"),"tent already searched")
	sim.core.state.down=false
	sim.rescue.stage=""
	check(sim.discoveries.piles.size()==1,"tent pile")
	await visit_litter()
	await jump(4)
	check(sim.discoveries.piles.size()==2,"saddle and station piles")
	await visit_litter()
	check(sim.chapter_id==5 and sim.trail_cues.has("litter:station") and sim.trail_cues.has("litter:lee"),"cross-chapter pickup memory")
	var saddle:Vector3=sim.discoveries.piles[0].node.position
	await approach(Vector2(saddle.x,saddle.z+1.24))
	check(sim.chapter_id==4 and sim.nearby_text().contains("已搜过"),"no refresh on return")
	print("SALVAGE FINISH failures=",failures)
	quit(1 if failures else 0)
