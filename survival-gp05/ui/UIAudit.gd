extends SceneTree

var sim:Variant
var ui:Variant
var board:Variant
var failures:=0

func _initialize()->void:
	call_deferred("verify")

func check(ok:bool,topic:String)->void:
	if not ok:
		failures+=1
		push_error(topic)

func click(key:String)->void:
	await process_frame
	await process_frame
	for h in board.hits:
		if h[1]==key:
			var e:=InputEventMouseButton.new()
			e.pressed=true
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=board.get_global_transform_with_canvas()*h[0].get_center()
			check(root.get_visible_rect().has_point(e.position),"outside "+key)
			board._input(e)
			e.pressed=false
			board._input(e)
			return
	check(false,"missing hit target "+key)

func press(code:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	e.physical_keycode=code
	ui._input(e)

func verify()->void:
	sim=root.get_node("Scenario")
	while not is_instance_valid(sim.ui):
		await process_frame
	ui=sim.ui
	board=ui.screen
	await click("five")
	check(sim.phase=="brief" and sim.five and sim.full_route,"five chapter survival brief")
	await click("prep")
	check(sim.phase=="prep" and board.listing().size()==77,"catalog")
	await click("zoom")
	check(board.zoom,"zoom")
	await click("right")
	await click("gait")
	check(ui.hiker.target_speed>0.,"walk")
	await click("gait")
	check(ui.hiker.target_speed==0.,"idle")
	await click("preset/empty")
	check(sim.core.budget==1100 and sim.core.inventory=={&"phone":1},"reset kit")
	var ordered:Array=board.listing()
	for id:String in sim.core.catalog:
		if id=="phone":continue
		var target_page:=floori(float(ordered.find(id))/15.)
		while board.page!=target_page:
			await click("page/next" if target_page>board.page else "page/prev")
		await click("pick/"+id)
		var cash:int=sim.core.budget
		await click("buy")
		check(sim.core.inventory.has(id) and sim.core.budget==cash-int(sim.core.catalog[id].price),"buy "+id)
		await click("sell")
		check(sim.core.budget==cash and not sim.core.inventory.has(id),"refund "+id)
	await click("group/1")
	await click("pick/gaiters")
	await click("buy")
	check(sim.core.equipped.get("leg","")=="gaiters","gaiters equip")
	await click("equip")
	check(not sim.core.equipped.has("leg"),"gaiters remove")
	await click("sell")
	await click("pick/buff_gaiter")
	await click("buy")
	check(sim.core.equipped.get("face","")=="buff_gaiter","buff_gaiter equip")
	await click("equip")
	check(not sim.core.equipped.has("face"),"buff_gaiter remove")
	await click("sell")
	await click("pick/sunglasses")
	await click("buy")
	check(sim.core.equipped.get("eyes","")=="sunglasses","sunglasses equip")
	await click("equip")
	check(not sim.core.equipped.has("eyes"),"sunglasses remove")
	await click("sell")
	await click("pick/beanie")
	await click("buy")
	check(sim.core.equipped.get("head","")=="beanie","beanie equip")
	await click("equip")
	check(not sim.core.equipped.has("head"),"beanie remove")
	await click("sell")
	await click("pick/gloves")
	await click("buy")
	check(sim.core.equipped.get("hands","")=="gloves","gloves equip")
	await click("equip")
	check(not sim.core.equipped.has("hands"),"gloves remove")
	await click("sell")
	await click("pick/hiking_poncho")
	await click("buy")
	check(sim.core.equipped.get("outer","")=="hiking_poncho","hiking_poncho equip")
	await click("sell")
	await click("pick/fake_shell")
	await click("buy")
	check(sim.core.equipped.get("outer","")=="fake_shell","fake_shell equip")
	await click("equip")
	check(not sim.core.equipped.has("outer"),"fake_shell remove")
	await click("sell")
	await click("group/4")
	await click("page/next")
	await click("sausage_out")
	check(board.timed_note=="真想吃烤肠建议现在返回主菜单" and not sim.core.inventory.has("instant_sausage_out"),"sausage_out gag toast")
	await click("group/0")
	await click("preset/shenmiyuan")
	check(sim.core.budget>=0 and sim.core.inventory.has("water_filter") and sim.core.inventory.has("zhacai"),"preset shenmiyuan")
	await click("preset/shanxi")
	check(sim.core.budget>=0 and sim.core.inventory.has("fake_shell") and sim.core.inventory.has("pocket_camera"),"preset shanxi")
	await click("preset/budget200")
	check(sim.core.budget>=780 and sim.core.inventory.has("toothpaste") and sim.core.inventory.has("folding_umbrella"),"preset budget200")
	await click("preset/mengshe")
	check(sim.core.budget>=0 and sim.core.inventory.has("bike") and sim.core.inventory.has("watermelon"),"preset mengshe")
	await click("preset/empty")
	await click("character/heavy")
	check(sim.core.inventory=={&"phone":1},"changing body keeps empty kit")
	await click("preset/heavy")
	check(sim.core.inventory.has("tent") and ui.hiker.gear.tent.visible,"tent")
	await click("character/balanced")
	check(sim.core.inventory.has("tent"),"changing body preserves shopping")
	await click("preset/light")
	await click("group/1")
	await click("pick/shell")
	await click("equip")
	check(not ui.hiker.gear.shell.visible,"remove")
	await click("equip")
	check(ui.hiker.gear.shell.visible,"wear")
	await click("check")
	check(sim.phase=="check","review")
	await click("start")
	check(sim.phase=="play" and board.section=="hud" and not paused,"start")
	press(KEY_TAB)
	check(sim.overlay=="bag" and paused and board.picked=="water","open bag")
	await click("use")
	check(not paused and sim.core.inventory.water==6 and sim.hands.action=="water","pending water")
	for i in 177:await process_frame
	check(sim.core.inventory.water==5 and sim.core.state.hydration>99.,"drink")
	press(KEY_TAB)
	await click("confirm")
	await click("cancel")
	check(sim.core.inventory.water==5,"cancel drop")
	for remaining in range(4,-1,-1):
		await click("confirm")
		await click("drop")
		check(sim.core.inventory.get("water",0)==remaining,"discard exactly one")
	check(not sim.core.inventory.has("water"),"discard")
	await click("pick/paper_map")
	await click("map")
	check(sim.overlay=="map" and paused,"map")
	press(KEY_ESCAPE)
	check(not paused and sim.overlay.is_empty(),"close")
	press(KEY_ESCAPE)
	check(sim.overlay=="pause" and paused,"pause")
	press(KEY_ESCAPE)
	sim.finish("success")
	await process_frame
	var has_title:=false
	for label in ui.panel.find_children("*","Label",true,false):
		if label.text.begins_with("穿越成功"):has_title=true
	check(ui.phase=="result" and has_title,"report")
	print("GP05 UI 77 buy/refund pairs, gag presets, slots, kits, zoom, equip, HUD, bag, drink, drop, map, pause, results. failures=",failures)
	await create_timer(.15,true,false,true).timeout
	quit(1 if failures else 0)
