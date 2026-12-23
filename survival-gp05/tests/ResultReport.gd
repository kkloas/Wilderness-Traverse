extends SceneTree

const Core=preload("res://survival/Core.gd")
const Report=preload("res://survival/Report.gd")
const Hikers=preload("res://survival/Hikers.gd")
var failures:=0

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,label:String)->void:
	if ok:return
	failures+=1
	push_error("REPORT "+label)

func sample(id:String,outcome:String,tour:bool)->Dictionary:
	var c:=Core.new()
	c.begin(4817,id,"clear")
	c.set_route(true,"clear")
	c.choose_season(2,"clear")
	c.touring=tour
	c.initial_load=9.85
	c.state.distance=3950. if outcome=="success" else 720.
	c.state.elapsed=1280.
	c.state.ascent=820.
	c.state.lnt_count=3
	c.inventory.bike=1
	c.saves=1
	c.falls=2
	for code in ["chapter:2","use:water","use:water","unstable_footing","wound:leg_l:2","slide:injury","note:pass","signal_lock","wild_track_trap","fake_shell_soaked","use:toothpaste","takin_ate_biscuit","watermelon_smashed","umbrella_flipped","battery_low"]:
		c._event(code)
		c.state.elapsed+=5.
	var result:=c.finish(outcome,{"character":id,"season":2,"chapter_name":"冰斗"})
	if tour:result.ride_distance=3000.
	return result

func run()->void:
	var c:=Core.new()
	c.begin(4817,"balanced","clear")
	c.choose_season(2,"clear")
	var base:float=c.finish("success").score
	c._event("wild_track_trap")
	check(is_equal_approx(c.finish("success").score,base-3.),"penalty applied")
	c._event("use:toothpaste")
	check(is_equal_approx(c.finish("success").score,base+2.),"bonus applied")
	check(Report.describe_event("wound:leg_l:2",{},0).text=="左腿扭伤","injury name")
	var sim:Variant=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for op in ["season/2","five","prep","check","start"]:sim.ui.screen.select(op)
	check(sim.core.initial_load>0. and is_equal_approx(sim.core.initial_load,sim.core.weight()),"load recorded on departure")
	for i in 16:await physics_frame
	sim.finish("success")
	var ui:Variant=sim.ui
	check(ui.phase=="result","live finish")
	var cases:={"success":"穿越成功","evacuated":"安全撤离","rescued":"救援撤离","failed":"穿越失败","tour":"骑行畅游"}
	var ids:=Hikers.NAMES.keys()
	var n:=0
	for mode:String in cases:
		var id:String=ids[n%ids.size()]
		n+=1
		var tour:=mode=="tour"
		var data:=sample(id,"success" if tour else mode,tour)
		var report:=Report.build(data,ui.view)
		check(report.title.begins_with(cases[mode]),mode+" title")
		check(report.recap.contains(Hikers.TRAITS[id][0]) and report.recap.contains("冬季"),mode+" character")
		check(report.log_summary.contains("稳住失衡 ×1") and report.log_summary.contains("跌倒滑坠 ×2"),"actual counts")
		check(report.share_text.contains(report.grade_title) and report.badges.size()>0,mode+" badges")
		if tour:
			check(report.grade=="游" and report.recap.contains("3000 m") and not report.share_text.contains("综合评分"),"tour distance")
		else:
			var expected:float=data.score_detail.base
			for mod in data.score_detail.modifiers:expected+=mod.delta
			check(absf(data.score-clampf(expected,0.,52. if mode=="failed" else 100.))<.06,mode+" total")
		ui.view.character=id
		ui.show_result(data)
		for i in 6:await process_frame
		var expanded:=false
		var copy:=false
		var restart:=false
		for button in ui.panel.find_children("*","Button",true,false):
			if button.text.begins_with("查看全部"):
				button.pressed.emit()
				expanded=button.text.begins_with("只看精华")
				button.pressed.emit()
			if button.text=="复制本局战报":copy=true
			if button.text=="返回主菜单":restart=true
			if DisplayServer.get_name()!="headless":
				var bounds:Rect2=button.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,button.size)
				check(root.get_visible_rect().encloses(bounds),mode+" clipped "+button.text+" "+str(bounds))
		check(expanded and copy and restart,mode+" report controls")
		print("REPORT ",mode," ",report.grade," ",report.grade_title," ",data.score)
		for arg in OS.get_cmdline_user_args():
			if not arg.begins_with("--report-shots=") or DisplayServer.get_name()=="headless":continue
			await RenderingServer.frame_post_draw
			var path:=arg.trim_prefix("--report-shots=").path_join("report_%d_%s.png"%[root.size.x,mode])
			check(root.get_texture().get_image().save_png(path)==OK,"screenshot")
	print("RESULT REPORT FINISH failures=",failures)
	quit(1 if failures else 0)
