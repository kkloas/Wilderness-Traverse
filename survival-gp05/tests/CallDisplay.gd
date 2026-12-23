extends SceneTree
# Exercise the real hand, map preview and phone lifetime, including in headless tests.
var errors:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:errors+=1

func frames(n:int)->void:
	for i in n:await process_frame

func tap(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func run()->void:
	var sim:Variant=root.get_node("Scenario")
	while sim.phase!="title":await process_frame
	for op in ["season/0","five","prep","check","start"]:sim.ui.screen.select(op)
	await frames(10)
	var ic:Variant=sim.intro_call
	ic.start(true)
	await frames(3)
	var phone:Variant=ic.display_panel
	check(is_instance_valid(phone),"screen created on first lift")
	if not is_instance_valid(phone):quit(1);return
	check(phone.mode==&"incoming" and phone.contact=="阿哲" and phone.relation=="室友","contact and note")
	check(phone.view.disable_3d and phone.view.size.y>phone.view.size.x*2,"portrait 2D display")
	phone.view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	ic.present_hand()
	check(phone.view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"no render for unchanged display")
	var s:Dictionary=sim.core.state
	s.battery=12.5
	ic.present_hand()
	check(phone.charge==13 and phone.bars==sim.radio.network() and phone.minute==int(s.world_minutes),"device readings")
	check(phone.view.render_target_update_mode==SubViewport.UPDATE_ONCE,"single refresh on charge change")
	tap(KEY_E)
	await frames(7)
	check(ic.state==ic.State.ACTIVE and phone.step>0 and phone.step<7 and ic.lowered==0.,"answer animates before lowering")
	await frames(65)
	check(ic.lowered==1. and phone.mode==&"speaking" and phone.second==1,"timer after lowering")
	tap(KEY_M)
	await frames(40)
	check(sim.overlay=="map" and not phone.visible and sim.hands.phone_visible(),"map takes priority")
	tap(KEY_M)
	await frames(4)
	check(ic.display_panel==phone and phone.visible and not sim.hands.phone_visible(),"restore call after map")
	tap(KEY_X)
	await frames(28)
	check(ic.state==ic.State.DONE and not is_instance_valid(phone) and ic.display_panel==null,"hangup releases display")
	ic.start(true)
	ic.tick(ic.RING_TIMEOUT)
	check(ic.state==ic.State.ACTIVE,"auto answer")
	sim.progress=ic.DROP_DISTANCE_M
	ic.tick(.01)
	ic.present_hand()
	phone=ic.display_panel
	check(ic.state==ic.State.DROPPED and phone.mode==&"lost" and phone.bars==0,"signal loss")
	await frames(145)
	check(ic.state==ic.State.DONE and not is_instance_valid(phone),"drop releases display")
	print("CALL DISPLAY FINISH errors=",errors)
	quit(1 if errors else 0)
