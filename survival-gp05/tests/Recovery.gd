extends SceneTree
var sim:Variant

func _initialize()->void:
	call_deferred("test")

func press(code:Key,down:=true)->void:
	var key:=InputEventKey.new()
	key.physical_keycode=code
	key.keycode=code
	key.pressed=down
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in n:await physics_frame

const Cross=preload("res://Crossing.gd")
var vis:=DisplayServer.get_name()!="headless"
var errors:=0

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:errors+=1

func snap(tag:String)->void:
	if not vis:return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/"+tag+".png")

func tap(key:Key)->void:
	press(key)
	press(key,false)
	await frames(2)

func jump(ch:int)->void:
	root.get_node("Campaign").call_deferred("_open",ch,{})
	while sim.chapter_id!=ch:await process_frame
	await frames(6)

func test()->void:
	sim=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for op in ["full","prep","buy/baiyao_spray","buy/bandage_kit","check","start"]:sim.ui.screen.select(op)
	await frames(31)
	var c:Variant=sim.core
	var s:Dictionary=c.state
	s.hr=180.
	var t:float=s.elapsed
	await tap(KEY_C)
	await frames(298)
	print("CHECK HR at 5s=",s.hr)
	await frames(300)
	print("CHECK HR at 10s=",s.hr," delta=",s.elapsed-t)
	check(s.hr>150. and s.hr<161. and is_equal_approx(s.elapsed-t,10.),"real clock")
	c.fall(true)
	var prior:Dictionary=s.wounds.duplicate()
	check(c.use("baiyao_spray") and s.wounds==prior and s.injury==2 and s.buffs.painkiller>0.,"spray")
	check(c.use("bandage_kit") and s.wounds==prior and s.injury==2,"bandage")
	check(c.use("first_aid") and s.wounds==prior and s.injury==2,"first aid")
	var ankle:String=s.wounds.keys()[0]
	c.tick(60.,{},{"mode":"idle","resting":true})
	check(absf(float(s.damage[ankle])-35.)<.02 and s.injury==2,"recovery first minute")
	c.tick(60.,{},{"mode":"walk","displaced":true})
	check(is_equal_approx(s.damage[ankle],35.) and s.trend[ankle]==0,"no healing while walking")
	for i in 60:c.tick(5.,{},{"mode":"idle","resting":true})
	check(s.wounds.has(ankle) and s.spray==0.,"treatment fades before full recovery")
	for i in 105:c.tick(5.,{},{"mode":"idle","resting":true})
	check(s.buffs.painkiller==0 and s.wounds.is_empty() and s.injury==0 and s.damage.is_empty(),"recovery complete")
	c.impact(11.,0.,true,-1.)
	check(s.injury==3 and c.movement_mode("fast")=="careful" and c.speed("fast")>0. and c.speed("fast")<.6,"self rescue")
	check(s.down and not c.can_rise(),"down after impact")
	for i in 2:c.tick(60.,{},{"mode":"idle","resting":true})
	check(s.wounds.leg_l==4 and s.damage.leg_l>=89.9 and not c.can_rise(),"fracture remains")
	s.fixed=true
	check(not c.can_rise(),"fixation alone cannot restore support")
	for i in 11:c.tick(60.,{},{"mode":"idle","resting":true})
	check(c.can_rise() and s.down and s.wounds.leg_l==4,"fixed after rest")
	s.fixed=false
	check(not c.can_rise(),"fracture requires fixation")
	c.begin(4817)
	c.choose_season(0)
	s=c.state
	c.wound("ankle_r",3)
	check(s.down and not c.can_rise() and c.speed("fast")<=.42,"sprain blocks support")
	c.tick(20.,{},{"mode":"walk","displaced":true})
	check(s.damage.ankle_r==62. and s.trend.ankle_r==0,"crawling holds damage")
	c.tick(60.,{},{"mode":"idle"})
	check(absf(s.damage.ankle_r-61.)<.02 and s.trend.ankle_r<0,"slow recovery")
	s.damage.ankle_r=50.
	c._support()
	check(s.down and not c.can_rise(),"threshold inclusive")
	c.tick(.5,{},{"mode":"idle"})
	check(s.down and c.can_rise() and c.trauma_label("ankle_r")=="扭伤","manual rise required")
	sim.rescue.try_stand()
	check(not s.down and c.speed("walk")<.8 and c.movement_mode("fast")=="careful","limp after rise")
	var low:Variant=load("res://survival/Core.gd").new()
	var high:Variant=load("res://survival/Core.gd").new()
	for model in [low,high]:
		model.begin(4817)
		model.choose_season(0)
		for i in 120:
			model.altitude((180. if model==high else 0.)+i*.75)
			model.tick(.5,{"slope":.45},{"mode":"fast"})
	print("CHECK ALT low=",low.state.dizzy," high=",high.state.dizzy," ascent=",high.state.ascent)
	check(high.state.dizzy>40 and low.state.dizzy==0.,"climb")
	high.tick(30.,{},{"mode":"idle","resting":true})
	check(high.state.dizzy<25.,"dizziness improves")
	print("FINISH errors=",errors)
	sim.scene.set_physics_process(false)
	sim.scene.wind.stop()
	sim.scene.feet.stop()
	sim.breath_player.stop()
	sim.pulse_player.stop()
	var cutoff:=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<cutoff:await process_frame
	quit(errors)
