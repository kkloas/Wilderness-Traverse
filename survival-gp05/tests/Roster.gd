extends SceneTree

const Core=preload("res://survival/Core.gd")
const Hikers=preload("res://survival/Hikers.gd")
const XuNing=preload("res://characters/rig/XuNing.res")
var failures:=0
var shots:=""

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--roster-shots="):shots=arg.trim_prefix("--roster-shots=")
	call_deferred("run")

func check(ok:bool,topic:String)->void:
	if not ok:
		failures+=1
		push_error("Roster: "+topic)

func kit(id:String)->RefCounted:
	var c:=Core.new()
	c.begin(4817,id)
	c.set_route(true,"clear")
	c.choose_season(0,"clear")
	for item in ["shell","fleece","bar","bar","water","water","paper_map","headlamp","blanket","first_aid"]:c.buy(item)
	return c

func compare()->void:
	var results:={}
	for id:String in Hikers.NAMES:
		var jog:Variant=kit(id)
		var speed:float=jog.speed("jog")
		check(is_equal_approx(jog.weight(),4.4),id+" equal pack")
		check(jog.speed("jog",{"run_blend":1.})==jog.speed("fast"),id+" transition to sprint")
		jog.tick(60.,{},{"mode":"jog"})
		var sprint:Variant=kit(id)
		sprint.tick(30.,{},{"mode":"fast"})
		check(sprint.state.stamina<jog.state.stamina,id+" sprint remains costly")
		var carry:Variant=kit(id)
		carry.buy("bike")
		carry.carrying_bike=true
		check(is_equal_approx(carry.weight(),16.4) and carry.jog_form(0.)==0.,id+" no heavy jog bonus")
		var hill:={"slope":.18}
		var hauling:float=carry.speed("carry",hill)
		carry.tick(30.,hill,{"mode":"carry"})
		var rock:Variant=kit(id)
		rock.state.wetness=1.
		rock.tick(3.,{"terrain":"wet_rock","downhill":.32},{"mode":"jog"})
		results[id]={"jog":speed,"cost":100.-jog.state.stamina,"haul":hauling,"carry":100.-carry.state.stamina,"risk":rock.state.risk}
		print(id," ",results[id])
		rock.tick(5.,{},{"mode":"idle"})
		check(rock.state.risk==0. and not rock.tilt,id+" stop restores balance")
	var normal:Dictionary=results.balanced
	check(is_equal_approx(normal.jog,3.30/(1.+.45*pow(4.4/11.5,1.5))),"unchanged default jog")
	for id:String in results:
		var r:Dictionary=results[id]
		if id!="light":check(r.jog<results.light.jog and r.cost>results.light.cost,"runner beats "+id)
		if id!="heavy":check(r.carry>results.heavy.carry and r.haul<results.heavy.haul,"carrier beats "+id)
		if id!="nimble":check(r.risk>results.nimble.risk,"footing beats "+id)
	check(results.light.cost<normal.cost*.85 and results.nimble.risk<normal.risk*.8 and results.nimble.risk>0.,"noticeable but finite advantages")
	check(results.nimble.carry>results.light.carry and results.light.carry>normal.carry,"burden follows strength")

func snap(name:String)->void:
	for i in 4:await process_frame
	if shots.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,name)

func run()->void:
	compare()
	var sim:Variant=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	var field:Variant=sim.ui.screen
	field.select("full")
	field.select("prep")
	var budget_before:int=sim.core.budget
	field.select("buy/bike")
	var cart:Dictionary=sim.core.inventory.duplicate()
	var budget:int=sim.core.budget
	check(cart.has("bike") and budget==budget_before-int(sim.core.catalog.bike.price),"bike purchased")
	for id in ["nimble","heavy","light","balanced","nimble"]:
		field.select("character/"+id)
		await process_frame
		var h:Variant=sim.ui.hiker
		check(sim.character==id and sim.core.persona==Hikers.STATS[id] and h.selected==id,"selection "+id)
		check((h.skin.mesh==XuNing)==(id=="nimble") and h.skin.get_surface_override_material(0)==h.textile,"mesh and fabric "+id)
		check(sim.core.budget==budget and sim.core.inventory==cart,"preserve purchases "+id)
	field.select("gait")
	await snap("cast-shop")
	field.select("zoom")
	await snap("cast-zoom")
	field.select("check")
	await snap("cast-check")
	field.select("start")
	await snap("cast-trail")
	check(sim.phase=="play" and sim.body_model.selected=="nimble" and sim.core.inventory==cart,"departure")
	field.select("character/heavy")
	check(sim.character=="nimble","no switching on trail")
	sim.scene.camera.rotation.x=-1.44
	await snap("cast-boots")
	check(sim.body_model.visible and sim.body_model.first_person,"first person")
	sim.ui.set_overlay("profile")
	await snap("cast-profile")
	check(sim.overlay=="profile" and sim.ui.hiker.skin.mesh==XuNing,"injury view")
	sim.ui.set_overlay("profile")
	for chapter in [2,3]:
		root.get_node("Campaign").call_deferred("_open",chapter,{})
		while sim.chapter_id!=chapter:await process_frame
		for i in 8:await process_frame
		check(sim.body_model.selected=="nimble" and sim.core.persona==Hikers.STATS.nimble,"retained across chapter "+str(chapter))
	print("GP05 ROSTER failures=",failures)
	quit(1 if failures else 0)
