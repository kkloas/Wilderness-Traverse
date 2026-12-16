extends AudioStreamPlayer
signal changed
const BUILTIN_COUNT := 10
var builtin_count := BUILTIN_COUNT
var titles:=PackedStringArray([
	"折返山径","河谷圆舞曲","D 大调卡农",
	"月光（德彪西）","裸体歌舞第一号（萨蒂）","哥德堡变奏曲 · 咏叹调（巴赫）",
	"G 弦上的咏叹调（巴赫）","降E大调夜曲 Op.9 No.2（肖邦）","雨滴前奏曲 Op.28 No.15（肖邦）","晨景 · 培尔·金特（格里格）"
])
var paths:=PackedStringArray([
	"res://sound/switchbacks.ogg","res://sound/valley_waltz.ogg","res://sound/canon.ogg",
	"res://sound/clair_de_lune.ogg","res://sound/gymnopedie_1.ogg","res://sound/goldberg_aria.ogg",
	"res://sound/air_g_string.ogg","res://sound/chopin_nocturne.ogg","res://sound/chopin_raindrop.ogg","res://sound/grieg_morning.ogg"
])
var sources:=PackedStringArray([
	"原创 · 尼龙弦与钢琴轻音乐","原创 · 三拍子古典钢琴","帕赫贝尔 · 室内乐改编 · 公有领域",
	"德彪西 / Laurens Goedhart / CC BY 3.0","萨蒂 · 钢琴独奏 · CC0 公有领域","巴赫 · 钢琴独奏 (Open Goldberg) · CC0",
	"巴赫 · 弦乐团演奏 · 公有领域","肖邦 · 钢琴独奏 · CC0 公有领域","肖邦 · 钢琴独奏 · CC0 公有领域",
	"格里格 · 交响乐团 (Musopen) · 公有领域"
])
var index:=0
var level:=.48
var muted:=false
var auto_duck:=true
var duck:=0.
var notice:=""
var picker:FileDialog
var active:=false

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(&"Music")!=-1:bus=&"Music"
	finished.connect(advance.bind(1))
	get_window().files_dropped.connect(import_files)
	volume_db=-80.

func source_label(i:int)->String:
	return sources[i] if i>=0 and i<sources.size() else "本地导入歌曲"

func _apply_volume()->void:
	if muted or level<=.001:volume_db=-80.
	else:volume_db=linear_to_db(maxf(.0001,level)) - 7. - duck

func _persist()->void:
	var owner_node:=get_parent()
	if is_instance_valid(owner_node):
		var mix:Variant=owner_node.get("audio_mix")
		if is_instance_valid(mix):mix.save_settings(self)

func set_level(v:float,persist:=true)->void:
	level=clampf(v,0.,1.)
	if level>.001 and muted:muted=false
	_apply_volume()
	if persist:_persist()
	changed.emit()

func step_level(delta:float)->void:
	set_level(level+delta,true)

func toggle_mute()->void:
	muted=not muted
	_apply_volume()
	_persist()
	changed.emit()

func toggle_auto_duck()->void:
	auto_duck=not auto_duck
	if not auto_duck:duck=0.
	_apply_volume()
	_persist()
	changed.emit()

func _process(dt:float)->void:
	if not active:return
	if auto_duck:
		var s:Dictionary=get_parent().core.state
		var w:Dictionary=get_parent().reading
		var hazard:=float(s.risk)>55. or float(s.temperature)<35.8 or float(s.hr)>161. or float(s.hp)<35.
		hazard=hazard or not str(w.get("warning","")).is_empty() or float(w.get("visibility",180.))<35. or float(w.get("local_wind",0.))>10.
		duck=move_toward(duck,15. if hazard else 0.,dt*(36. if hazard else 4.))
	else:
		duck=move_toward(duck,0.,dt*8.)
	_apply_volume()

func local_audio(path:String)->AudioStream:
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<44 or f.get_length()>48*1024*1024:return null
	var head:=f.get_buffer(12)
	f.close()
	match path.get_extension().to_lower():
		"mp3":
			if head.slice(0,3).get_string_from_ascii()=="ID3" or (head[0]==255 and head[1]>=224):
				return AudioStreamMP3.load_from_file(path)
		"ogg":
			if head.slice(0,4).get_string_from_ascii()=="OggS":return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			if head.slice(0,4).get_string_from_ascii()=="RIFF" and head.slice(8).get_string_from_ascii()=="WAVE":return AudioStreamWAV.load_from_file(path)
	return null

func import_files(files:PackedStringArray)->void:
	if get_parent().phase!="play":return
	var count:=0
	var first:=paths.size()
	for path in files:
		if path in paths or not path.is_absolute_path() or path.begins_with("res://"):continue
		var test:=local_audio(path)
		if not test or test.get_length()<=0.:continue
		titles.append(path.get_file().get_basename())
		paths.append(path)
		count+=1
	if count>0:start_at(first)
	notice="已加入 %d 首, 跳过 %d 首"%[count,files.size()-count] if count else "未添加, 请检查重复项, 格式或大小"
	if get_parent().overlay.is_empty():get_parent().hint(notice)
	changed.emit()

func choose()->void:
	if not is_instance_valid(picker):
		picker=FileDialog.new()
		picker.use_native_dialog=true
		picker.access=FileDialog.ACCESS_FILESYSTEM
		picker.file_mode=FileDialog.FILE_MODE_OPEN_FILES
		picker.filters=PackedStringArray(["*.mp3,*.ogg,*.wav ; MP3 / Ogg Vorbis / WAV"])
		picker.title="加入本地音乐"
		add_child(picker)
		picker.files_selected.connect(import_files)
	picker.popup_centered_ratio(.72)

func start_at(which:int)->void:
	notice=""
	for i in paths.size():
		var k:=posmod(which+i,paths.size())
		var audio:AudioStream=load(paths[k]) if paths[k].begins_with("res://") else local_audio(paths[k])
		if not audio or audio.get_length()<=0.:
			notice="已跳过无法读取的歌曲"
			continue
		stop()
		stream=audio
		index=k
		active=true
		stream_paused=false
		_process(0.)
		play()
		changed.emit()
		return

func advance(by:int)->void:
	start_at(index+by)

func toggle()->void:
	if not stream:
		start_at(index)
		return
	active=not active
	stream_paused=not active
	changed.emit()

func end_trip()->void:
	stop()
	active=false
	stream=null
	duck=0.
	notice=""
