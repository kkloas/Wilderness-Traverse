extends RefCounted

# Keep the elapsed history for Snowpack, plus one committed forecast. The
# next draw depends on the terrain at the change, never on UI query frequency.
const BLEND:=40.
const WARNING:=30.
const TYPES:=["clear","overcast","fog","wind","rain"]
const WEIGHTS:=[
	[7.,5.,1.1,1.,2.],
	[3.5,5.,2.1,2.,4.],
	[1.5,4.,2.5,3.5,6.]
]

static func start(state:Dictionary,season:int,weather_seed:int)->Array:
	state.weather_seed=weather_seed
	state.weather_exposure=.3
	var rng:=RandomNumberGenerator.new()
	rng.seed=weather_seed
	var first:="clear" if rng.randf()<[.72,.46,.22][season] else "overcast"
	# Persist a dry or damp tendency across fronts, including isolated squalls.
	state.weather_moisture=lerpf([.06,.28,.60][season],1.45,smoothstep(.10,.90,rng.randf()))
	var plan:=[[0.,first]]
	_append(plan,state,season)
	return plan

static func advance(plan:Array,state:Dictionary,season:int,env:Dictionary,dt:float)->void:
	# Filter short changes at a rock, forest edge or chapter seam.
	var target:=smoothstep(.22,1.32,float(env.get("wind_multiplier",.72)))
	if env.get("gully",false) or env.get("route_lee",false):target*=.55
	state.weather_exposure=move_toward(state.weather_exposure,target,dt*.065)
	while state.elapsed>=plan.back()[0]:
		_append(plan,state,season)

static func _append(plan:Array,state:Dictionary,season:int)->void:
	# Draw by event number so the saved state and plan suffice to resume.
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(state.weather_seed)^(plan.size()*0x9E3779B1)
	var high:=smoothstep(1800.,3450.,state.altitude)
	var exposed:=float(state.weather_exposure)
	var weights:=PackedFloat32Array(WEIGHTS[season])
	weights[0]*=1.18-.48*high
	weights[2]*=(1.48-.76*exposed+.24*high)*(.7+.3*state.weather_moisture)
	weights[3]*=.5+.65*high+.76*exposed
	weights[4]*=(.7+.36*high+.32*exposed)*state.weather_moisture
	var current:String=plan.back()[1]
	var duration:=rng.randf_range(86.,160.)
	match current:
		"clear":
			duration=rng.randf_range(155.,310.)
			weights[4]=0. # Cloud must build before precipitation.
		"overcast":
			duration=rng.randf_range(110.,220.)
		"rain","snow":
			weights[0]=0.
			weights[1]*=1.6
	weights[TYPES.find("rain" if current=="snow" else current)]=0.
	var next:String=TYPES[rng.rand_weighted(weights)]
	if season==2 and next=="rain":next="snow"
	plan.append([float(plan.back()[0])+duration,next])

static func localize(w:Dictionary,state:Dictionary)->void:
	var high:=smoothstep(1800.,3450.,state.altitude)
	var exposed:=float(state.weather_exposure)
	w.temperature-=high*2.5
	w.wind*=1.+high*.12
	w.rain*=lerpf(.76,1.,exposed)
	w.visibility*=1.-.26*(1.-exposed)*w.fog
