extends RefCounted

# A thin film forms rapidly, then dries more slowly under a closed sky.
# This is surface gloss only. The hiker's wetness belongs to Core.
static func surface_wetness(wet:float,rain:float,cloud:float,dt:float)->float:
	var target:=.13+.87*rain
	var speed:=.052 if target>wet else lerpf(.014,.006,cloud)
	return move_toward(wet,target,dt*speed)

static func evening(rain:float,minutes:float)->float:
	return smoothstep(970.,1062.,minutes)*(1.-smoothstep(1078.,1110.,minutes))*(1.-rain)

static func ridge_gust(phase:float,wind:float,rain:float,mist:float)->float:
	return (.26+.88*wind+.27*rain+.22*mist)*(1.+.20*sin(phase*1.5)+.11*sin(phase*3.8))

# Blend the forest's light into the exact same environment used on the ridge.
static func ridge_light(world:Environment,sun:DirectionalLight3D,density:float,mist:float,rain:float,white:float,dusk:float,darkness:float,strength:float,manual_fog:float=-1.)->void:
	var clear:=1.-smoothstep(.21,.74,maxf(density,mist))
	var day:=(1.-darkness)*(1.-clampf(maxf(mist,rain),0.,1.))
	var haze:=.00081+.00012*clear+.00084*density+(.008*mist if manual_fog<0. else manual_fog)+.003*rain+.092*white+.00048*day
	var fog:=Color("c7d9ec").lerp(Color("9cb3cb"),density).lerp(Color("ced7e3"),mist).lerp(Color("738ca5"),rain)
	fog=fog.lerp(Color("bfd4e7"),white).lerp(Color("e5b7a6"),.46*dusk)
	var beam:=Color("ffdcaa").lerp(Color("dae5ff"),density).lerp(Color("ffdfaf"),clear)
	beam=beam.lerp(Color("ffb376"),dusk).lerp(Color("fff0d9"),.46*day)
	var light:=(1.91-1.29*density-.16*rain-.58*mist+1.10*clear)*lerpf(1.,.13,darkness)*(1.-.14*day)
	var fill:=(.71+.22*density-.18*rain+.07*clear)*(1.-.31*dusk)*lerpf(1.,.35,darkness)*(1.-.09*day)
	var bounce:=Color("9bb8de").lerp(Color("bfccde"),density).lerp(Color("96b5e7"),clear).lerp(Color("718ba3"),darkness)
	world.fog_sky_affect=lerpf(world.fog_sky_affect,lerpf(.014+.29*rain+.27*mist,1.,white),strength)
	world.fog_density=lerpf(world.fog_density,haze,strength)
	world.fog_light_color=world.fog_light_color.lerp(fog,strength)
	sun.light_color=sun.light_color.lerp(beam,strength)
	sun.light_energy=lerpf(sun.light_energy,light,strength)
	world.ambient_light_energy=lerpf(world.ambient_light_energy,fill,strength)
	world.ambient_light_color=world.ambient_light_color.lerp(bounce,strength)

# Set up desktop-only effects once per environment, outside the weather loop.
static func configure(world:Environment,sun:DirectionalLight3D)->void:
	if RenderingServer.get_current_rendering_method()!="forward_plus":return
	world.ssao_enabled=true
	world.ssao_radius=1.03
	world.ssao_intensity=2.15
	world.ssao_power=1.29
	sun.light_angular_distance=.64
