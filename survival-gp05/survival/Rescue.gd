extends RefCounted

const TEAM=preload("res://survival/RescueTeam.gd")
const CROSS=preload("res://Crossing.gd")
const HOLD:=1.35
const CONTACT_TIME:=5.6
const DISPATCH:=240.
const MAX_WAIT:=1500.
var sim:Variant
var aid:Variant
var reported:=Vector3.INF
var found_hub:=false
var detour_delay:=0.
var relay_left:=0.
var stage:=""
var eta:=0.
var elapsed:=0.
var accelerated:=false
var responded:=false
var radio:=false
var called:=false
var hold:=-1.
var cooldown:=0.
var caption:=""
var speech_left:=0.
var voice:AudioStreamPlayer
var team:Node3D
var drill:=0.
var shout_time:=-100.
var incident:=0.
var prone:=0.
var effort:=0.
var cycle:=0.
var fatal:=""
var end_pose:=Vector3.ZERO
var end_height:=0.

func _init(owner_node:Node)->void:
	sim=owner_node
	aid=preload("res://survival/TrailAid.gd").new(sim)

func reset()->void:
	aid.reset()
	reported=Vector3.INF
	found_hub=false
	detour_delay=0.
	relay_left=0.
	if is_instance_valid(team):team.queue_free()
	if is_instance_valid(voice):voice.queue_free()
	team=null
	voice=null
	stage=""
	elapsed=0.
	eta=0.
	hold=-1.
	cooldown=0.
	accelerated=false
	responded=false
	called=false
	radio=false
	incident=0.
	drill=0.
	shout_time=-100.
	prone=0.
	effort=0.
	cycle=0.
	speech_left=0.
	caption=""

func voice_path(id:String,crew:bool)->String:
	return "res://sound/rescue/%s%s.wav"%["female/" if (not crew and sim.is_female()) else "",id]

func speak(id:String,line:String,seconds:float,crew:=false)->void:
	caption=line
	speech_left=seconds
	if sim.qaa:return
	if not is_instance_valid(voice):
		voice=AudioStreamPlayer.new()
		voice.bus=&"Voice"
		voice.process_mode=Node.PROCESS_MODE_PAUSABLE
		sim.add_child(voice)
	voice.stop()
	if crew and is_instance_valid(team):
		team.say(id)
		return
	voice.stream=load(voice_path(id,crew))
	voice.pitch_scale=1.
	voice.volume_db=(-10. if id=="search" else -4.) if crew else -3.
	voice.play()

# Access costs in seconds include the climb to each remote evacuation point.
# Use route position, never accumulated walking distance or straight-line shortcuts.
func approach_time()->float:
	var chapter:int=sim.chapter_id
	var offset:=absf(sim.data_env.get("offset",0.))
	var along:=clampf(sim.progress,0.,sim.DISTANCES[chapter]) if chapter<=3 else 0.
	var path:float=.55*(sim.OFFSETS[chapter]+along) if chapter<=3 else 220.+.30*sim.scene.routes.remaining(true)
	if chapter==2:
		var p:Vector2=sim.scene.p2(sim.scene.player.position)
		var gully:float=absf(along-sim.scene.field(sim.scene.LOOK).z)+sim.scene.LOOK.distance_to(CROSS.EXIT)
		if CROSS.in_gully(p):
			gully=p.distance_to(CROSS.EXIT)
			offset=absf(CROSS.gully_frame(p).x)
		path=minf(path,215.+.55*gully)
	elif chapter==3:
		for marker in sim.markers:
			if marker.role=="evac" and marker.has("mark"):
				path=minf(path,365.+.36*absf(along-marker.mark))
	return path+minf(210.,maxf(0.,offset-2.)*5.)

func estimate(wx:Dictionary,by_phone:bool)->float:
	var s:Dictionary=sim.core.state
	var route:=approach_time()
	var height:=280.*smoothstep(1600.,3700.,float(s.altitude))
	var exposure:=maxf(0.,float(wx.get("local_wind",wx.wind))-3.)*5.+float(wx.rain)*80.
	exposure+=50.*(1.-smoothstep(10.,80.,float(wx.get("visibility",180.))))
	var delay:float=exposure+(90. if s.night else 0.)
	var time:=clampf(DISPATCH+route+height+delay,DISPATCH,MAX_WAIT)
	if by_phone:return time
	# The messenger first has to get off the mountain to report the location.
	return clampf(time*1.75+45.+(90. if s.night else 0.),480.,2700.)

func cancel_wait()->void:
	accelerated=false

func watch_focus()->void:
	var window:Window=sim.get_window()
	if not window.focus_exited.is_connected(cancel_wait):window.focus_exited.connect(cancel_wait)

func request()->void:
	if stage!="" or sim.trail.slide or sim.core.state.hp<=0.:return
	if aid.phase=="offer" and aid.given:
		aid.accept()
		return
	var reason:String=sim.radio.call_error()
	if not reason.is_empty():
		aid.waiting=true
		accelerated=false
		caption="呼叫失败 / "+reason
		speech_left=4.
		hold=-1.
		sim.core._event("call_failed")
		sim.repaint()
		return
	dispatch(true,false)

func dispatch(connected:bool,helper:bool)->void:
	if stage!="" or (not helper and (not connected or not sim.radio.can_call())):return
	var s:Dictionary=sim.core.state
	radio=connected
	var wx:Dictionary=sim.weather_read()
	eta=estimate(wx,connected)
	relay_left=0. if connected else eta-estimate(wx,true)
	reported=sim.scene.player.position
	found_hub=aid.landmark()!=""
	detour_delay=0.
	var minimum:=DISPATCH if connected else 480.
	var approach:=eta-relay_left
	if found_hub:approach*=.85
	if sim.core.inventory.has("whistle"):
		approach*=1.-sim.core.catalog.whistle.effects.rescue_boost
		sim.core._event("rescue_whistle")
	eta=maxf(minimum,relay_left+approach)
	watch_focus()
	stage="search"
	elapsed=0.
	hold=-1.
	accelerated=false
	aid.waiting=false
	speech_left=0.
	sim.core._event("rescue")
	if helper:
		sim.core._event("hiker_call" if connected else "hiker_relay")
	else:
		var before:float=s.battery
		sim.core.drain_phone(4.)
		sim.phone_warning(before)
		speak("radio","救援队  /  已收到求救",4.,true)
	sim.repaint()

func update_location()->void:
	if reported==Vector3.INF or eta<=45.:return
	var here:Vector3=sim.scene.player.position
	var hub:String=aid.landmark()
	if not found_hub and hub!="":
		found_hub=true
		reported=here
		eta=maxf(45.,eta-detour_delay-minf(180.,(eta-relay_left)*.2))
		detour_delay=0.
		sim.core._event("rescue_landmark")
		sim.hint("到达"+hub+" / 更容易被找到")
	# Only the net distance matters. Repeated short trips do not restart the clock.
	var delta:=maxf(0.,here.distance_to(reported)-25.)
	var penalty:=minf(180.,delta*1.8)
	var cap:=MAX_WAIT if radio else 2700.
	var change:=minf(cap-eta,penalty-detour_delay)
	if detour_delay<=0. and change>0.:sim.hint("远离报信地点 / 搜寻时间增加")
	eta=maxf(45.,eta+change)
	detour_delay+=change

func shout()->void:
	if cooldown>0. or stage=="contact" or sim.trail.slide:return
	cooldown=4.
	if stage=="":
		shout_time=sim.core.state.elapsed
		speak("call","吹哨呼救 / 留意附近的脚步声" if sim.core.inventory.has("whistle") else "救命! 有人吗?     长按 R 联系救援",2.8)
		sim.core._event("shout")
	elif stage=="search" and eta<=45. and not responded:
		responded=true
		eta=maxf(17.,eta-10.)
		sim.core._event("located")
		speak("reply","我在这里!     队员已确认方向",2.6)
	else:speak("reply","我在这里!",2.2)

func unstable_crawl()->bool:
	return sim.core.state.down and (sim.trail.slide or not sim.scene.player.is_on_floor())

func try_stand()->void:
	if unstable_crawl() or sim.busy() or stage=="contact":return
	if sim.core.can_rise():
		sim.core.state.down=false
		sim.end_rest()
		sim.hint("已撑起身体, 只能跛行" if sim.core.state.injury>=2 else "已撑起身体, 慢慢走")
		sim.repaint()
	elif effort<=0.:
		effort=.98
		speak("rise","站不起来  /  Tab 护理后休息, 或长按 R 求救" if sim.trail.season!=2 else "站不起来  /  Tab 背包    长按 R 求救",3.)

func input(e:InputEventKey)->bool:
	if e.echo:return false
	var code:=e.keycode if e.keycode else e.physical_keycode
	if sim.phase=="dying":
		if code==KEY_SPACE and e.pressed and elapsed>.65:sim.complete("failed")
		return true
	if sim.phase!="play" or not sim.overlay.is_empty():return false
	if e.pressed and code in [KEY_E,KEY_1,KEY_2,KEY_3]:accelerated=false
	if code==KEY_R:
		if e.pressed:
			accelerated=false
			if aid.phase=="offer" and aid.given:aid.accept()
			elif stage=="":hold=0.
			else:shout()
		elif hold>=0.:
			hold=-1.
			shout()
	elif code==KEY_SPACE and sim.core.state.down:
		if e.pressed:try_stand()
	elif code==KEY_X and stage in ["","search"] and not sim.core.touring:
		if e.pressed:
			watch_focus()
			if stage=="" and safe_to_wait():aid.waiting=true
		accelerated=e.pressed and (stage=="" or eta>18.) and safe_to_wait()
		if e.pressed and not accelerated:sim.hint("请先停稳并照顾体况, 暂不能快进")
	else:return false
	return true

func safe_to_wait()->bool:
	var s:Dictionary=sim.core.state
	return not unstable_crawl() and aid.phase=="" and not sim.bike.attached() and not sim.radio.raised and hold<0. and s.hp>18. and s.temperature>=35. and minf(s.energy,s.hydration)>5. and sim.queued_item.is_empty() and not sim.busy()

func wait_step(dt:float)->void:
	if stage=="":
		aid.tick(dt,sim.core.state.elapsed-shout_time<12.)
		if accelerated and not safe_to_wait():accelerated=false
		return
	if stage!="search":return
	update_location()
	eta=maxf(0.,eta-dt)
	if relay_left>0.:
		relay_left=maxf(0.,relay_left-dt)
		if relay_left<=0.:
			accelerated=false
			sim.hint("驴友已传达位置 / 救援队出发了")
			sim.core._event("hiker_reported")
	if accelerated and (eta<=18. or not safe_to_wait()):accelerated=false

func frame(dt:float,moving:bool)->void:
	var s:Dictionary=sim.core.state
	incident=maxf(0.,incident-dt)
	effort=maxf(0.,effort-dt)
	speech_left=maxf(0.,speech_left-dt)
	cooldown=maxf(0.,cooldown-dt)
	if hold>=0.:
		hold+=dt
		if hold>=HOLD:
			hold=-1.
			request()
	aid.frame(dt)
	if moving and aid.phase=="" and speech_left<=0.:aid.waiting=false
	if accelerated and (moving or (stage=="search" and eta<=18.) or not safe_to_wait()):accelerated=false
	prone=move_toward(prone,float(s.down),dt*1.65)
	if unstable_crawl():return
	if stage=="search":
		elapsed+=dt
		if eta<=45. and not called and elapsed>3.8:
			called=true
			speak("search","远处  /  有人吗? 还能听到吗?     R 回应",4.,true)
		if eta<=16.:
			team=TEAM.new()
			sim.scene.add_child(team)
			team.deploy(sim)
			stage="approach"
			elapsed=0.
			speak("distant","救援队  /  听到了! 坚持住!",3.,true)
	elif stage=="approach":
		elapsed+=dt
		if elapsed<2.1 and not moving and sim.opt_bob:
			look_at_medic(dt,sim.scene.camera)
		if team.approach(dt):
			stage="contact"
			elapsed=0.
			sim.core._event("reached")
			speak("safe","救援队  /  别动, 我们带你下山.",5.1,true)
		elif elapsed>=3.8 and elapsed-dt<3.8:
			speak("near","救援队  /  看见你了! 我们马上到!",3.3,true)
		elif team.blocked>2. or elapsed>22.:
			# Reacquire a clear approach from the new location if the caller moved.
			team.position=team.choose_entry()
			team.blocked=0.
			team.detour=0.
			elapsed=0.
	elif stage=="contact":
		elapsed+=dt
		team.attend(dt,elapsed)
		if elapsed>=CONTACT_TIME:sim.finish("rescued")

func landed()->void:
	if sim.core.state.down and sim.core.state.hp>0.:
		incident=2.45
		speak("pain","啊! 我的腿!",2.)

func crawling(dt:float,distance:float,camera:Camera3D)->void:
	var body:CharacterBody3D=sim.scene.player
	var h:Variant=sim.hands
	var prev:=cycle
	cycle+=distance*TAU/.79
	var press:=sin(effort*PI)
	var motion:=float(sim.opt_bob)
	camera.position.y+=prone*(press*.18+motion*(.014*sin(cycle*2.)+.006*sin(sim.trail.timer*3.)))
	camera.rotation.z+=motion*(.024*sin(cycle)*prone+.23*smoothstep(1.,2.1,incident)*sin((2.45-incident)*4.)+.09*press)
	if incident>.82:camera.rotation.x=lerpf(camera.rotation.x,-.34,dt*4.)
	if int(cycle/PI)!=int(prev/PI):sim.sample_voice(sim.scene.feet,"path",-19.,.69)
	if not h.action.is_empty():return
	h.stick_r.hide()
	h.stick_l.hide()
	for i in 2:
		var side:=1. if i==0 else -1.
		var arm:Node3D=h.right if i==0 else h.left
		var turn:=fposmod(cycle/TAU+i*.5,1.)
		var swing:=maxf(0.,(turn-.57)/.43)
		var advance:=.79*(.285-turn+smoothstep(0.,1.,swing))
		var pos:Vector3=Vector3(side*.235,.0,-.48)+sim.walk_dir*advance
		var place:=body.to_global(pos)
		var ground:float=sim.scene.ground_y(Vector2(place.x,place.z))-body.position.y
		pos.y=clampf(ground,-.24,.24)+.052+.117*sin(PI*swing)+.08*press
		var rotation:=Vector3(-.095+.19*sin(PI*swing),side*.12,side*1.54)
		var basis:=Basis.from_euler(rotation).scaled_local(Vector3(side,1,1))
		arm.show()
		arm.transform=camera.transform.affine_inverse()*Transform3D(basis,pos)
		h.set_grip(h.hand if i==0 else h.helper,1,.16+.19*sin(PI*swing))

func look_at_medic(dt:float,camera:Camera3D)->void:
	var body:CharacterBody3D=sim.scene.player
	var target:Vector3=team.position+Vector3.UP*(1.46-(.48*smoothstep(.25,1.65,elapsed) if stage=="contact" else .45))-camera.global_position
	body.rotation.y=lerp_angle(body.rotation.y,atan2(-target.x,-target.z),minf(1.,dt*2.25))
	camera.rotation.x=lerp_angle(camera.rotation.x,atan2(target.y,Vector2(target.x,target.z).length()),minf(1.,dt*3.))

func death()->void:
	stage="dying"
	elapsed=0.
	sim.phase="dying"
	sim.ui.phase="dying"
	sim.get_tree().paused=true
	var camera:Camera3D=sim.scene.camera
	end_pose=camera.rotation
	end_height=camera.position.y
	fatal="crash" if sim.core.fatal_reason!="" else ("cold" if sim.core.state.temperature<35. else "last")
	if is_instance_valid(team):team.voice.stop()
	speak(fatal,{"crash":"啊!","cold":"好冷... 我撑不住了.","last":"不... 不行了."}[fatal],2.9)
	voice.process_mode=Node.PROCESS_MODE_ALWAYS
	sim.pulse_cd=0.
	if sim.opt_audio_pulse:sim.sample_voice(sim.breath_player,"breath_f" if sim.is_female() else "breath",-12.,.69)
	sim.body_model.hide()
	sim.hands.hide()
	sim.ui.screen.queue_redraw()

func death_frame(dt:float)->void:
	elapsed+=dt
	var camera:Camera3D=sim.scene.camera
	if sim.opt_audio_pulse and elapsed<4.9:
		sim.pulse_cd-=dt
		if sim.pulse_cd<=0.:
			sim.pulse_cd=.47+elapsed*.24
			sim.pulse_player.volume_db=-13.-elapsed*4.
			sim.pulse_player.pitch_scale=1.-elapsed*.08
			sim.pulse_player.play()
	var fall:=smoothstep(0.,.91 if fatal=="crash" else 3.4,elapsed)
	var hit:=exp(-elapsed*2.5)*sin(elapsed*21.) if fatal=="crash" else 0.
	var tremor:=sin(elapsed*24.)*.014*(1.-fall) if fatal=="cold" else 0.
	camera.position.y=lerpf(end_height,.24,fall)+.08*hit
	camera.rotation.x=lerp_angle(end_pose.x,-.09,fall)-.18*sin(fall*PI)
	camera.rotation.z=end_pose.z+(.94 if fatal=="crash" else -.61)*fall+float(sim.opt_bob)*(hit*.28+tremor)
	sim.ui.screen.queue_redraw()
	if elapsed>=6.8:sim.complete("failed")

func draw(f:Variant)->void:
	var s:Dictionary=sim.core.state
	if stage=="dying":
		var shade:=Color("152637" if fatal=="cold" else "0c0909")
		var close:=smoothstep(1.85,6.15,elapsed)
		shade.a=.12+.88*close
		f.rect(-f.pad.x,-f.pad.y,1600.+f.pad.x*2.,900.+f.pad.y*2.,shade)
		var lid:float=(450.+f.pad.y)*close
		f.rect(-f.pad.x,-f.pad.y,1600.+f.pad.x*2.,lid,Color.BLACK)
		f.rect(-f.pad.x,900.+f.pad.y-lid,1600.+f.pad.x*2.,lid,Color.BLACK)
		if elapsed<speech_left:f.label(800,687,caption,20,f.IV,1,true,true)
		if elapsed>.65:f.label(1534,839,"Space  跳过",15,Color(f.IV,.7),2,false,true)
		return
	if incident>0.:
		f.rect(-f.pad.x,-f.pad.y,1600.+f.pad.x*2.,900.+f.pad.y*2.,Color(.28,.045,.02,incident*.093))
	if stage=="contact" and elapsed>4.65:
		f.rect(-f.pad.x,-f.pad.y,1600.+f.pad.x*2.,900.+f.pad.y*2.,Color(.02,.055,.07,smoothstep(4.65,CONTACT_TIME,elapsed)))
	if unstable_crawl():return
	if s.down or stage!="" or hold>0. or speech_left>0. or aid.waiting or aid.text!="" or accelerated:
		var top:="无法承重    WASD  爬行    Tab  护理    停下休息" if s.down else ""
		var actions:="轻按 R  喊话     长按 R  求救"
		var tone:Color=f.AMBER
		if stage=="search":
			top="驴友正在下山报信" if relay_left>0. else "救援队正在搜索"
			if sim.trail.season==0:top+="   /   "+("约 %d 分钟"%ceili(eta/60.) if eta>60. else "预计 %d 秒"%ceili(eta))
			elif sim.trail.season==1:top+="   /   "+("即将抵达" if eta<=45. else "仍需等待")
			actions="R  回应" if called else "R  喊话"
			if eta>18.:actions+="     "+("松开 X 停止快进" if accelerated else "按住 X 快进")
			if accelerated:top+="   /   8 倍快进, 食水消耗中"
			tone=f.MINT
		elif stage=="approach":
			top="搜救员   /   "+team.bearing()
			actions="R  回应     原地等候接应"
			tone=f.MINT
		elif stage=="contact":
			top="救援队已抵达"
			actions="正在协助撤离"
			tone=f.MINT
		elif s.down and sim.core.can_rise():
			top="WASD  爬行    Space  撑起身体"
		if stage=="":
			if aid.waiting and not s.down:top="尚未联系上救援 / 主路和棚屋更容易遇到驴友"
			if s.down or aid.waiting:actions="R 喊话    长按 R 拨号    按住 X 等驴友"
			if accelerated:
				top="等待驴友 / 8 倍快进, 食水消耗中"
				actions="松开 X 停止等待"
		if aid.text!="":
			top=aid.text
			actions="R 请驴友求援并撤离 / 走开继续自救" if aid.phase=="offer" and aid.given else "路过的驴友"
		if hold>0.:
			top="持续按住 R 确认救援撤离"
		if s.down and stage in ["search","approach"]:actions+="     WASD  爬行"
		# Leave the lower interaction, consumption and balance prompts clear.
		var y:=586. if stage in ["search","approach"] or s.down else 680.
		if aid.text!="":y=160.
		if speech_left>0. and aid.text=="":
			f.label(800,y-39.,caption,20,f.IV,1,true,true)
		if top!="":
			f.rect(540,y,520,74,Color("0b171de0"),6)
			f.rect(540,y,3,74,tone)
			f.label(800,y+23.,top,19,tone,1,true)
			f.label(800,y+52.,actions,16,f.IV,1)
			if hold>0.:f.rect(540,y+71.,520.*clampf(hold/HOLD,0.,1.),3.,tone)
