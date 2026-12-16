extends Node

const BUS_AMBIENCE := &"Ambience"
const BUS_FOLEY := &"Foley"
const BUS_VOICE := &"Voice"
const BUS_MUSIC := &"Music"
const SETTINGS_PATH := "user://audio_mix.cfg"

const SFX_FILES := {
	"drink": ["res://sound/sfx_drink0.wav", "res://sound/sfx_drink1.wav", "res://sound/sfx_drink2.wav"],
	"eat": ["res://sound/sfx_eat0.wav", "res://sound/sfx_eat1.wav", "res://sound/sfx_eat2.wav"],
	"zip": ["res://sound/sfx_zip0.wav", "res://sound/sfx_zip1.wav", "res://sound/sfx_zip2.wav"],
	"cloth": ["res://sound/sfx_cloth0.wav", "res://sound/sfx_cloth1.wav", "res://sound/sfx_cloth2.wav"],
	"med": ["res://sound/sfx_med0.wav", "res://sound/sfx_med1.wav", "res://sound/sfx_med2.wav"],
	"spray": ["res://sound/sfx_spray0.wav", "res://sound/sfx_spray1.wav", "res://sound/sfx_spray2.wav"],
	"pole_click": ["res://sound/sfx_pole_click0.wav", "res://sound/sfx_pole_click1.wav", "res://sound/sfx_pole_click2.wav"],
	"fall": ["res://sound/sfx_fall0.wav", "res://sound/sfx_fall1.wav", "res://sound/sfx_fall2.wav"],
	"slide": ["res://sound/sfx_slide0.wav", "res://sound/sfx_slide1.wav", "res://sound/sfx_slide2.wav"],
	"bike_gear": ["res://sound/sfx_bike_gear0.wav", "res://sound/sfx_bike_gear1.wav", "res://sound/sfx_bike_gear2.wav"],
}

var sim: Variant
var amb_idx := -1
var foley_idx := -1
var voice_idx := -1
var music_idx := -1
var amb_lp: AudioEffectLowPassFilter
var foley_lp: AudioEffectLowPassFilter
var sfx_streams: Dictionary = {}
var last_sfx_idx: Dictionary = {}
var sfx_pool: Array[AudioStreamPlayer] = []
var sfx_cursor := 0
var rain_player: AudioStreamPlayer
var duck_amt := 0.
var muffle_amt := 0.
var rain_level := 0.
var channel_levels: Dictionary = {"ambience": 1.0, "foley": 1.0, "voice": 1.0}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	setup_buses()
	for k: String in SFX_FILES:
		var list: Array[AudioStream] = []
		for path: String in SFX_FILES[k]:
			if ResourceLoader.exists(path):
				list.append(load(path))
		if not list.is_empty():
			sfx_streams[k] = list
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_FOLEY
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		sfx_pool.append(p)
	rain_player = AudioStreamPlayer.new()
	rain_player.bus = BUS_AMBIENCE
	rain_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	if ResourceLoader.exists("res://sound/rain_loop.wav"):
		rain_player.stream = load("res://sound/rain_loop.wav")
	rain_player.volume_db = -80.
	add_child(rain_player)


func _ensure_bus(bus_name: StringName) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
	return idx


func _ensure_lowpass(idx: int) -> AudioEffectLowPassFilter:
	for i in AudioServer.get_bus_effect_count(idx):
		var fx := AudioServer.get_bus_effect(idx, i)
		if fx is AudioEffectLowPassFilter:
			fx.cutoff_hz = 18000.
			return fx
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 18000.
	lp.resonance = .5
	AudioServer.add_bus_effect(idx, lp)
	return lp


func setup_buses() -> void:
	amb_idx = _ensure_bus(BUS_AMBIENCE)
	foley_idx = _ensure_bus(BUS_FOLEY)
	voice_idx = _ensure_bus(BUS_VOICE)
	music_idx = _ensure_bus(BUS_MUSIC)
	amb_lp = _ensure_lowpass(amb_idx)
	foley_lp = _ensure_lowpass(foley_idx)
	_apply_bus_gains()


func _apply_bus_gains() -> void:
	if amb_idx >= 0:
		var a := float(channel_levels.get("ambience", 1.0))
		AudioServer.set_bus_mute(amb_idx, a <= .001)
		AudioServer.set_bus_volume_db(amb_idx, (-80. if a <= .001 else linear_to_db(a)) - 7.5 * duck_amt)
	if foley_idx >= 0:
		var f := float(channel_levels.get("foley", 1.0))
		AudioServer.set_bus_mute(foley_idx, f <= .001)
		AudioServer.set_bus_volume_db(foley_idx, -80. if f <= .001 else linear_to_db(f))
	if voice_idx >= 0:
		var v := float(channel_levels.get("voice", 1.0))
		AudioServer.set_bus_mute(voice_idx, v <= .001)
		AudioServer.set_bus_volume_db(voice_idx, -80. if v <= .001 else linear_to_db(v))
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, -9.0 * duck_amt)


func set_channel_level(channel: String, value: float, persist := true) -> void:
	if not channel_levels.has(channel):
		return
	channel_levels[channel] = clampf(value, 0., 1.)
	_apply_bus_gains()
	if persist:
		save_settings(sim.music if is_instance_valid(sim) else null)


func get_channel_level(channel: String) -> float:
	return float(channel_levels.get(channel, 1.0))


func save_settings(music: Variant = null) -> void:
	if is_instance_valid(sim) and (sim.qaa or DisplayServer.get_name() == "headless"):
		return
	var cfg := ConfigFile.new()
	for k: String in channel_levels:
		cfg.set_value("mix", k, float(channel_levels[k]))
	var m: Variant = music if is_instance_valid(music) else (sim.music if is_instance_valid(sim) else null)
	if is_instance_valid(m):
		cfg.set_value("walkman", "level", float(m.level))
		cfg.set_value("walkman", "muted", bool(m.muted))
		cfg.set_value("walkman", "auto_duck", bool(m.auto_duck))
	cfg.save(SETTINGS_PATH)


func load_settings(music: Variant = null) -> void:
	if is_instance_valid(sim) and (sim.qaa or DisplayServer.get_name() == "headless"):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k: String in channel_levels.keys():
		channel_levels[k] = clampf(float(cfg.get_value("mix", k, 1.0)), 0., 1.)
	_apply_bus_gains()
	if is_instance_valid(music):
		music.level = clampf(float(cfg.get_value("walkman", "level", music.level)), 0., 1.)
		music.muted = bool(cfg.get_value("walkman", "muted", false))
		music.auto_duck = bool(cfg.get_value("walkman", "auto_duck", true))
		music._apply_volume()
		music.changed.emit()


func bind_scene(scene: Node, chapter_id: int) -> void:
	if not is_instance_valid(scene):
		return
	var feet_node: Variant = scene.get("feet")
	if is_instance_valid(feet_node):
		feet_node.bus = BUS_FOLEY
	if chapter_id != 2:
		var wind_node: Variant = scene.get("wind")
		if is_instance_valid(wind_node):
			wind_node.bus = BUS_AMBIENCE
	if chapter_id == 3:
		var ring_node: Variant = scene.get("ring")
		if is_instance_valid(ring_node):
			ring_node.bus = BUS_AMBIENCE


func play_sfx(id: String, db: float = -12., pitch: float = 1.) -> void:
	if sfx_pool.is_empty() or not sfx_streams.has(id):
		return
	var list: Array = sfx_streams[id]
	if list.is_empty():
		return
	var idx := 0
	if list.size() > 1:
		idx = rng.randi_range(0, list.size() - 2)
		if idx >= int(last_sfx_idx.get(id, list.size() - 1)):
			idx += 1
		last_sfx_idx[id] = idx
	var p := sfx_pool[sfx_cursor % sfx_pool.size()]
	sfx_cursor += 1
	p.stop()
	p.stream = list[idx]
	p.volume_db = db + rng.randf_range(-1.2, .8)
	p.pitch_scale = pitch * rng.randf_range(.95, 1.05)
	p.play()


func _process(dt: float) -> void:
	if is_instance_valid(sim):
		tick(sim, dt)


func tick(owner_sim: Variant, dt: float) -> void:
	if amb_idx < 0:
		setup_buses()
	var speaking := false
	if owner_sim.rescue != null:
		if is_instance_valid(owner_sim.rescue.voice) and owner_sim.rescue.voice.playing:
			speaking = true
		elif is_instance_valid(owner_sim.rescue.team) and is_instance_valid(owner_sim.rescue.team.voice) and owner_sim.rescue.team.voice.playing:
			speaking = true
	var duck_target := 1. if speaking else 0.
	duck_amt = move_toward(duck_amt, duck_target, dt * (10. if speaking else 1.5))
	_apply_bus_gains()

	var muffle_target := 0.
	if owner_sim.phase in ["play", "dying"] and owner_sim.core != null:
		var s: Dictionary = owner_sim.core.state
		var cold_m := smoothstep(35.8, 34.4, float(s.get("temperature", 37.)))
		var hurt_m := smoothstep(28., 8., float(s.get("hp", 100.)))
		var dying_m := .85 if owner_sim.phase == "dying" else 0.
		muffle_target = maxf(cold_m, maxf(hurt_m, dying_m))
	muffle_amt = move_toward(muffle_amt, muffle_target, dt * 2.5)
	if amb_lp:
		amb_lp.cutoff_hz = lerpf(18000., 850., muffle_amt)
	if foley_lp:
		foley_lp.cutoff_hz = lerpf(18000., 1400., muffle_amt)

	if not owner_sim.qaa and owner_sim.phase == "play" and is_instance_valid(rain_player) and rain_player.stream != null:
		var wx: Dictionary = owner_sim.weather_read()
		var rain_val := float(wx.get("rain", 0.))
		var is_snow := str(wx.get("id", "")) == "snow"
		var target_rain := clampf(rain_val, 0., 1.) if (not is_snow and rain_val > .05) else 0.
		rain_level = move_toward(rain_level, target_rain, dt * 1.4)
		if rain_level > .01:
			var shelter_db := -5.5 if owner_sim.tent_until > 0. else 0.
			rain_player.volume_db = lerpf(-38., -15., rain_level) + shelter_db
			if not rain_player.playing:
				rain_player.play()
		elif rain_player.playing:
			rain_player.stop()
	elif is_instance_valid(rain_player) and rain_player.playing:
		rain_player.stop()
		rain_level = 0.


func stop_all() -> void:
	for p in sfx_pool:
		if is_instance_valid(p):
			p.stop()
	if is_instance_valid(rain_player):
		rain_player.stop()
	duck_amt = 0.
	muffle_amt = 0.
	rain_level = 0.
	_apply_bus_gains()
	if amb_lp:
		amb_lp.cutoff_hz = 18000.
	if foley_lp:
		foley_lp.cutoff_hz = 18000.
