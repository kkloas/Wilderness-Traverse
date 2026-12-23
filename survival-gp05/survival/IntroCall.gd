extends RefCounted

enum State { IDLE, DELAY, RINGING, ACTIVE, DROPPED, DONE }

const CallScreen := preload("res://ui/CallScreen.gd")
const ANSWER_SLIDE_SEC := .28
const DELAY_SEC := 1.1
const RING_TIMEOUT := 3.2
const RING_INTERVAL := 1.55
const DROP_HOLD_SEC := 1.85
const DROP_DISTANCE_M := 44.0

const PROFILES := {
	"balanced": {
		"caller": "阿哲 · 室友",
		"short": "阿哲",
		"female_caller": false,
		"female_hiker": false,
		"line1": "喂，周衡！你真去秦岭棠口了？昨晚还嘴硬说刷两期视频就够，今天别硬撑啊。",
		"line2": "棠口林道往拔云台那段看着平，真过了界牌就没信号了，注意补水留余量。",
	},
	"heavy": {
		"caller": "老陈 · 山友领队",
		"short": "老陈",
		"female_caller": false,
		"female_hiker": false,
		"line1": "老高，到棠口进山了？你这套重装背得扎实，可别因为底气足就踩太猛。",
		"line2": "往拔云台到棠峪林口风口陡着呢，该卸包歇就歇，有事趁现在还能打通说一声。",
	},
	"light": {
		"caller": "阿K · 轻量化骑友",
		"short": "阿K",
		"female_caller": false,
		"female_hiker": false,
		"line1": "喂林川，听说你把牙刷柄都锯了半截进棠口？轻量化归轻量化，保命衣服可别省没了。",
		"line2": "前面过林口就断网了，身上热量和水掉得比表显快，别为了凑克重挨冻。",
	},
	"nimble": {
		"caller": "小雨 · 摄影搭子",
		"short": "小雨",
		"female_caller": true,
		"female_hiker": true,
		"line1": "宁宁你到棠口入口了吧？光顾着找机位和找烤肠，路滑的地方可千万别分神。",
		"line2": "一进林道里面很快就没信号了，降温前记得把外套套上，安全回来再看成片。",
	},
}

const ROAST_TEXTS := {
	"m": {
		"bike": "等等，你真把山地车扛进山了？前头林道能骑几步，后面上梁可全是推车爬坡。",
		"budget": "我看了眼你这配装，真就图便宜凑合穿进山啊？山里淋一场雨可不讲情面。",
		"light_coat": "你连件正经防风保暖的外套都没带够吧？林子里面阴风一吹掉温很快的。",
		"winter": "这大冬天的去走秦岭线，垭口风一上来体感零下好几度，手脚冰了赶紧停下来加衣。",
		"ok": "看你包里防风补给都备得还行，心态别飘就行，按自己节奏稳稳走。",
	},
	"f": {
		"bike": "天呐，你连山地车都推来秦岭了？前半截潇洒完，上坡可别累到哭着推。",
		"budget": "你买那身网红平替冲锋衣真靠谱吗？别外面下小雨里面下大雨啊，多留神点。",
		"light_coat": "你穿这么单薄进山拍照不冷啊？山里背阴处凉得很，觉得发抖马上加衣服。",
		"winter": "冬天进秦岭风硬得要命，可别为了出片摘手套摘太久，冻僵了赶紧收手。",
		"ok": "你这次装备挑得还算靠谱嘛，别只顾着低头拍风景，抬头多看脚下和路标。",
	},
}

const REPLY_TEXTS := {
	"m": "放心，路书和水粮我都带着呢，真不对劲我会及时撤，先挂了往上走。",
	"f": "知道啦，我都心里有数，风大我就少拍两张早点收工，先挂了继续走。",
}

const C_BG := Color("091416cf")
const C_IV := Color("f5eedc")
const C_AMBER := Color("e5a94c")
const C_MINT := Color("84d8a6")
const C_SOFT := Color("cfd7cf")

var sim:Variant
var state:int = State.IDLE
var state_t := 0.0
var ring_cd := 0.0
var call_t := 0.0
var lift := 0.0
var lowered := 0.0
var display_panel:CallScreen
var signal_sample := -1
var subtitle_beat := -1
var subtitle_rows:Array[String] = []
var subtitle_width := 0.0
var drop_hold := 0.0
var beat := -1
var beat_t := 0.0
var beat_dur := 0.0
var beats:Array = []
var active_profile:Dictionary = {}
var roast_key := "ok"
var voice:AudioStreamPlayer
var sfx:AudioStreamPlayer


func _init(owner_sim:Variant) -> void:
	sim = owner_sim


func reset() -> void:
	_release_display()
	state = State.IDLE
	state_t = 0.0
	ring_cd = 0.0
	call_t = 0.0
	lift = 0.0
	lowered = 0.0
	subtitle_beat = -1
	subtitle_rows.clear()
	drop_hold = 0.0
	beat = -1
	beat_t = 0.0
	beat_dur = 0.0
	beats.clear()
	active_profile = {}
	stop_audio()


func stop_audio() -> void:
	if is_instance_valid(voice):
		voice.stop()
		voice.stream = null
	if is_instance_valid(sfx):
		sfx.stop()
		sfx.stream = null


func _sfx_finished() -> void:
	sfx.stream = null


func _ensure_players() -> void:
	if not is_instance_valid(sim) or not (sim is Node) or not sim.is_inside_tree():
		return
	if not is_instance_valid(voice):
		voice = AudioStreamPlayer.new()
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		voice.bus = &"Voice" if AudioServer.get_bus_index(&"Voice") >= 0 else &"Master"
		sim.add_child(voice)
	if not is_instance_valid(sfx):
		sfx = AudioStreamPlayer.new()
		sfx.finished.connect(_sfx_finished)
		sfx.process_mode = Node.PROCESS_MODE_PAUSABLE
		sfx.bus = &"Foley" if AudioServer.get_bus_index(&"Foley") >= 0 else &"Master"
		sim.add_child(sfx)


func _load_wav(fname:String) -> AudioStream:
	var path := "res://sound/intro/" + fname
	if not ResourceLoader.exists(path):
		return null
	# The players retain the current clips. Do not accumulate past dialogue.
	return load(path) as AudioStream


func _play_sfx(fname:String, db:float = -10.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_players()
	if not is_instance_valid(sfx):
		return
	var st := _load_wav(fname)
	if st != null:
		sfx.stream = st
		sfx.volume_db = db
		sfx.play()


func _play_voice(fname:String, db:float = -2.0) -> AudioStream:
	var st := _load_wav(fname)
	if DisplayServer.get_name() == "headless":
		return st
	_ensure_players()
	if not is_instance_valid(voice):
		return st
	if st != null:
		voice.stream = st
		voice.volume_db = db
		voice.play()
	return st


func _character_id() -> String:
	var cid := str(sim.character)
	return cid if PROFILES.has(cid) else "balanced"


func _hiker_label(cid:String, prof:Dictionary) -> String:
	return "许宁（我）" if bool(prof.get("female_hiker", false)) else {
		"balanced": "周衡（我）",
		"heavy": "高岩（我）",
		"light": "林川（我）",
	}.get(cid, "我")


func pick_roast_key() -> String:
	var inv:Dictionary = sim.core.inventory
	if inv.has("bike"):
		return "bike"
	if inv.has("fake_shell"):
		return "budget"
	var has_layer := inv.has("shell") or inv.has("fleece") or inv.has("down") or inv.has("hiking_poncho") or inv.has("disposable_poncho")
	if not has_layer:
		return "light_coat"
	if int(sim.core.budget) >= 720 and not inv.has("shell") and not inv.has("down"):
		return "budget"
	if sim.trail != null and int(sim.trail.season) == 2:
		return "winter"
	return "ok"


func _build_beats(cid:String, prof:Dictionary) -> Array:
	roast_key = pick_roast_key()
	var c_prefix := "f" if bool(prof.get("female_caller", false)) else "m"
	var h_suffix := "f" if bool(prof.get("female_hiker", false)) else "m"
	return [
		{
			"speaker": str(prof.caller),
			"text": str(prof.line1),
			"wav": cid + "_1.wav",
			"self": false,
		},
		{
			"speaker": str(prof.caller),
			"text": str(ROAST_TEXTS[c_prefix][roast_key]),
			"wav": "%s_roast_%s.wav" % [c_prefix, roast_key],
			"self": false,
		},
		{
			"speaker": _hiker_label(cid, prof),
			"text": str(REPLY_TEXTS[h_suffix]),
			"wav": "reply_%s.wav" % h_suffix,
			"self": true,
		},
		{
			"speaker": str(prof.caller),
			"text": str(prof.line2),
			"wav": cid + "_2.wav",
			"self": false,
		},
	]


func start(force:bool = false, arrived:bool = false) -> void:
	reset()
	if not force:
		if DisplayServer.get_name() == "headless":
			return
		if sim.qaa or sim.core.touring:
			return
		if not sim.shot_dir.is_empty() or not sim.r1_shots_dir.is_empty() or not sim.item_shots_dir.is_empty():
			return
	if int(sim.chapter_id) != 1 or arrived:
		return
	var cid := _character_id()
	active_profile = PROFILES[cid]
	beats = _build_beats(cid, active_profile)
	if force:
		state = State.RINGING
		lift = 1.0
		state_t = 0.0
		ring_cd = RING_INTERVAL
		_play_sfx("phone_ring.wav", -12.0)
	else:
		state = State.DELAY
		state_t = 0.0


func answer() -> void:
	if state != State.RINGING:
		return
	if is_instance_valid(sfx):
		sfx.stop()
	_play_sfx("phone_answer.wav", -8.0)
	state = State.ACTIVE
	state_t = 0.0
	call_t = 0.0
	beat = -1
	_advance_beat()


func _advance_beat() -> void:
	beat += 1
	beat_t = 0.0
	if beat >= beats.size():
		drop_signal()
		return
	var b:Dictionary = beats[beat]
	var st := _play_voice(str(b.wav), -2.5 if not bool(b.self) else -3.5)
	var len_s := st.get_length() if st != null else 0.0
	beat_dur = maxf(len_s, 2.2) + 0.38


func hangup() -> void:
	if state not in [State.RINGING, State.ACTIVE]:
		return
	stop_audio()
	_play_sfx("phone_answer.wav", -14.0)
	state = State.DONE
	drop_hold = 0.0
	if is_instance_valid(sim):
		sim.hint("已挂断通话")


func drop_signal() -> void:
	if state not in [State.RINGING, State.ACTIVE]:
		return
	stop_audio()
	_play_sfx("phone_drop.wav", -9.0)
	state = State.DROPPED
	state_t = 0.0
	drop_hold = DROP_HOLD_SEC
	if is_instance_valid(sim):
		sim.hint("林间信号已中断，接下来只剩脚下的路")


func is_active() -> bool:
	return state in [State.RINGING, State.ACTIVE, State.DROPPED]


func wants_hand() -> bool:
	if lift <= 0.01:
		return false
	if sim.qaa or not sim.overlay.is_empty():
		return false
	if sim.radio != null and (sim.radio.raised or sim.radio.lift > 0.):
		return false
	if sim.bike != null and sim.bike.attached():
		return false
	if sim.core != null and (sim.core.state.down or sim.core.state.battery <= 0.0 or sim.core.state.phone_frozen):
		return false
	if sim.busy():
		return false
	return true


func present_hand() -> bool:
	if not wants_hand():
		if is_instance_valid(display_panel):
			display_panel.hide()
		return false
	if not is_instance_valid(display_panel):
		display_panel = CallScreen.new(sim.ui.screen, active_profile)
		sim.hands.add_child(display_panel)
	display_panel.show()
	var stage := &"incoming"
	var slide := 0
	match state:
		State.ACTIVE:
			slide = clampi(ceili(call_t / ANSWER_SLIDE_SEC * CallScreen.SLIDE_STEPS), 1, CallScreen.SLIDE_STEPS)
			if call_t >= ANSWER_SLIDE_SEC:
				stage = &"speaking"
		State.DROPPED:
			stage = &"lost"
		State.DONE:
			stage = &"ended"
	var s:Dictionary = sim.core.state
	var sample := floori(float(s.elapsed) * 2.)
	var bars := display_panel.bars
	if stage != display_panel.mode or sample != signal_sample:
		signal_sample = sample
		bars = 0 if state == State.DROPPED else sim.radio.network()
	display_panel.sync(stage, floori(call_t), int(s.world_minutes), ceili(s.battery), bars, slide)
	sim.hands.call_pose(lift, display_panel, state == State.RINGING, lowered, sim.ui.screen.handheld != null)
	return true


func _release_display() -> void:
	if is_instance_valid(display_panel):
		display_panel.hide()
		display_panel.queue_free()
	display_panel = null
	signal_sample = -1


func tick(dt:float) -> void:
	if state in [State.IDLE, State.DONE] and lift <= 0.001:
		return
	var target_lift := 1.0 if state in [State.RINGING, State.ACTIVE, State.DROPPED] else 0.0
	if state == State.DROPPED and drop_hold <= 0.0:
		target_lift = 0.0
	var rate := 2.6 if target_lift > lift else 3.2
	lift = move_toward(lift, target_lift, dt * rate)
	if state == State.ACTIVE and call_t >= ANSWER_SLIDE_SEC:
		lowered = move_toward(lowered, 1.0, dt * 2.1)
	if target_lift == 0.0 and lift <= 0.01 and display_panel != null:
		_release_display()

	match state:
		State.DELAY:
			state_t += dt
			if state_t >= DELAY_SEC:
				state = State.RINGING
				state_t = 0.0
				ring_cd = RING_INTERVAL
				_play_sfx("phone_ring.wav", -12.0)
		State.RINGING:
			state_t += dt
			ring_cd -= dt
			if ring_cd <= 0.0:
				ring_cd = RING_INTERVAL
				_play_sfx("phone_ring.wav", -12.0)
			if float(sim.progress) >= DROP_DISTANCE_M:
				drop_signal()
			elif state_t >= RING_TIMEOUT:
				answer()
		State.ACTIVE:
			state_t += dt
			call_t += dt
			beat_t += dt
			if float(sim.progress) >= DROP_DISTANCE_M:
				drop_signal()
				return
			var audio_done := not is_instance_valid(voice) or not voice.playing
			if beat_t >= beat_dur or (beat_t >= 1.8 and audio_done and DisplayServer.get_name() != "headless"):
				_advance_beat()
		State.DROPPED:
			state_t += dt
			drop_hold = maxf(0.0, drop_hold - dt)
			if drop_hold <= 0.0 and lift <= 0.01:
				state = State.DONE
		State.DONE:
			pass


func _wrap_rows(font:Font, txt:String, max_w:float, pt:int) -> Array[String]:
	var rows:Array[String] = []
	var cur := ""
	for idx in txt.length():
		var ch := txt.substr(idx, 1)
		var is_punct := ch in ["，", "。", "、", "；", "：", "！", "？", ".", ",", "!", "?", ")", "）", "”"]
		if ch == "\n" or (not cur.is_empty() and not is_punct and font.get_string_size(cur + ch, 0, -1, pt).x > max_w):
			rows.append(cur)
			cur = "" if ch == "\n" else ch
		else:
			cur += ch
	if not cur.is_empty():
		rows.append(cur)
	return rows


func _key(f:Variant, x:float, y:float, letter:String, action:String, tint:Color) -> void:
	f.rect(x, y - 12., 24., 24., Color(tint, .16), 5.)
	f.mlabel(x + 12., y, letter, 16, tint, 1, true)
	f.label(x + 32., y, action, 16, C_IV)


func draw(f:Variant) -> void:
	if state != State.RINGING and state != State.ACTIVE:
		return
	# Stay clear of the compass, the centre hints and the quick slots.
	var mobile:bool = f.handheld != null
	var base:float = 746. + f.pad.y
	if sim.trail.slide or sim.core.state.risk > 27. or sim.core.state.down or sim.rescue.stage != "":
		base -= 110.
	if state == State.RINGING:
		var seconds := ceili(RING_TIMEOUT - state_t)
		if mobile:
			f.rect(597., base - 42., 406., 42., C_BG, 10.)
			f.label(800., base - 21., "%s来电   互动接听   %d 秒后自动接听" % [active_profile.short, seconds], 19, C_IV, 1, true)
		else:
			f.rect(610., base - 42., 380., 42., C_BG, 10.)
			_key(f, 628., base - 21., "E", "接听", C_MINT)
			_key(f, 721., base - 21., "X", "挂断", Color("ffa096"))
			f.label(971., base - 21., "%d 秒后自动接听" % seconds, 15, C_SOFT, 2)
		return
	if beat < 0 or beat >= beats.size():
		return
	var b:Dictionary = beats[beat]
	var pt := 20 if mobile else 18
	if subtitle_beat != beat:
		subtitle_beat = beat
		subtitle_rows = _wrap_rows(f.normal, b.text, 504. if mobile else 710., pt)
		subtitle_width = 0.
		for row in subtitle_rows:
			subtitle_width = maxf(subtitle_width, f.normal.get_string_size(row, 0, -1, pt).x)
	var h := 18. + 26. * subtitle_rows.size()
	var w := subtitle_width + (92. if mobile else 174.)
	var x := 800. - w * .5
	var mid := base - h * .5
	f.rect(x, base - h, w, h, C_BG, 9.)
	f.label(x + 18., mid, "我" if b.self else active_profile.short, pt, C_AMBER if b.self else C_MINT, 0, true)
	for i in subtitle_rows.size():
		f.label(x + 72., base - h + 22. + 26. * i, subtitle_rows[i], pt, C_IV)
	if not mobile:
		_key(f, x + w - 82., mid, "X", "挂断", C_SOFT)
