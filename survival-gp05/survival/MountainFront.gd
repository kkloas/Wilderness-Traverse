extends RefCounted

# Local mountain squalls run on the survival clock, independent of map and HUD queries.
const WARNING:=18.
const RISE:=12.
const FADE:=16.
const LABELS:={"wind":"山脊阵风","rain":"强冷雨","fog":"浓雾强风","snow":"暴风雪"}
var rng:=RandomNumberGenerator.new()
var season:=-1
var next_roll:=0.
var kind:=""
var age:=0.
var duration:=0.

func configure(seed_value:int,index:int)->void:
	season=index
	rng.seed=seed_value^0x5A179D
	kind=""
	age=0.
	next_roll=rng.randf_range(18.,32.)

func advance(dt:float,altitude:float)->void:
	if season<0:return
	if altitude<=2800.:
		kind=""
		return
	if kind!="":
		age+=dt
		if age>=duration:kind=""
	next_roll-=dt
	if next_roll>0.:return
	# Even a successful roll leaves a gap before the next warning.
	next_roll=rng.randf_range(128.,168.)
	var exposure:=smoothstep(2800.,3400.,altitude)
	if rng.randf()>=exposure*[.27,.50,.72][season]:return
	var roll:=rng.randf()
	if season==2:kind="snow" if roll<.72 else ("fog" if roll<.88 else "wind")
	else:kind="wind" if roll<.36 else ("fog" if roll<.64 else "rain")
	age=-WARNING
	duration=RISE+rng.randf_range(24.,38.)+FADE

func apply(w:Dictionary,altitude:float)->void:
	if kind=="" or altitude<=2800.:return
	if age<0.:
		w.warning=kind
		w["alpine_warning"]=LABELS[kind]
		return
	var strength:=smoothstep(0.,RISE,age)*smoothstep(0.,FADE,duration-age)*smoothstep(2800.,2970.,altitude)
	if strength<=0.:return
	# Keep the base forecast running underneath. Retain any existing precipitation.
	w["background"]=w.id
	w["alpine"]=LABELS[kind]
	w["mountain_mist"]=strength*(.12 if kind=="wind" else (.46 if kind=="rain" else 1.))
	w.warning=""
	w.wind=lerpf(float(w.wind),maxf(float(w.wind),[14.,17.,20.][season]),strength)
	w.temperature-=strength*[3.,4.,5.][season]
	var limit:=9. if kind in ["fog","snow"] else (24. if kind=="rain" else 49.)
	w.visibility=lerpf(float(w.visibility),minf(float(w.visibility),limit),strength)
	if kind in ["rain","snow"]:
		w.rain=lerpf(float(w.rain),1.,strength)
		w.id=kind
	elif w.rain<.01:w.id=kind
