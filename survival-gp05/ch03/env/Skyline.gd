extends Node3D
var field_tex: Texture2D
var range_mat:=ShaderMaterial.new();
var terrain: ShaderMaterial
var sky_mat := ShaderMaterial.new()
var rain_mat := ShaderMaterial.new()
var spray := MultiMeshInstance3D.new()
var sun: DirectionalLight3D
var world: Environment
var player: CharacterBody3D
var mode := 0
var phase := 0.
var wet := .13
var drift := 0.
var grass:=ShaderMaterial.new()
var rock:=ShaderMaterial.new()
var front:=ShaderMaterial.new()
var veil:=MeshInstance3D.new()
var march:=0.
var exposure:=0.
var visible_distance:=1100.
var cloud_active:=false

func surface(stage)->ShaderMaterial:
	var bytes:=FileAccess.get_file_as_bytes("res://ch03/env/field.bin")
	if bytes.size()!=1048576:bytes=bytes.decompress(1048576,FileAccess.COMPRESSION_DEFLATE)
	assert(bytes.size()==1048576)
	var noise:=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,bytes)
	noise.generate_mipmaps()
	field_tex=ImageTexture.create_from_image(noise)
	terrain=ShaderMaterial.new()
	terrain.shader=preload("res://ch03/env/ground.gdshader")
	terrain.set_shader_parameter("field",field_tex)
	terrain.set_shader_parameter("trail_color",preload("res://surfaces/rocky_trail_02_Diffuse.jpg"))
	terrain.set_shader_parameter("trail_arm",preload("res://surfaces/rocky_trail_02_arm.jpg"))
	terrain.set_shader_parameter("trail_norm",preload("res://surfaces/rocky_trail_02_nor_gl.jpg"))
	terrain.set_shader_parameter("alpine_color",preload("res://surfaces/aerial_grass_rock_Diffuse.jpg"))
	terrain.set_shader_parameter("alpine_arm",preload("res://surfaces/aerial_grass_rock_arm.jpg"))
	terrain.set_shader_parameter("alpine_norm",preload("res://surfaces/aerial_grass_rock_nor_gl.jpg"))
	terrain.set_shader_parameter("range_color",preload("res://surfaces/rocky_terrain_02_Diffuse.jpg"))
	return terrain

func build(stage)->void:
	name="Tianji"
	world=stage.world
	sun=stage.sun
	player=stage.player
	var env:=WorldEnvironment.new()
	env.environment=world
	world.background_mode=Environment.BG_SKY
	world.sky=Sky.new()
	sky_mat.shader=preload("res://ch03/env/sky.gdshader")
	sky_mat.set_shader_parameter("field",field_tex)
	var raw:=FileAccess.get_file_as_bytes("res://ch03/env/mist.bin")
	var slices:Array[Image]=[]
	for j in 96:
		slices.append(Image.create_from_data(96,96,false,Image.FORMAT_R8,raw.slice(j*9216,(j+1)*9216)))
	var volume:=ImageTexture3D.new()
	var err:=volume.create(Image.FORMAT_R8,96,96,96,false,slices)
	if err!=OK:push_error("Missing v0.5.1 cloud field")
	sky_mat.set_shader_parameter("cloud_volume",volume)
	world.sky.sky_material=sky_mat
	world.sky.radiance_size=Sky.RADIANCE_SIZE_32
	world.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	world.fog_enabled=true
	world.fog_light_energy=.89
	add_child(env)
	sun.rotation_degrees=Vector3(-25,39,0)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=94.
	sun.shadow_bias=.045
	sun.shadow_normal_bias=1.45
	sun.directional_shadow_blend_splits=true
	add_child(sun)
	rain_mat.shader=preload("res://ch03/env/rain.gdshader")
	var drop:=QuadMesh.new()
	drop.material=rain_mat
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true;mm.mesh=drop
	mm.instance_count=3300
	var rng:=RandomNumberGenerator.new()
	rng.seed=448
	for j in mm.instance_count:
		mm.set_instance_transform(j,Transform3D.IDENTITY)
		mm.set_instance_custom_data(j,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	spray.multimesh=mm
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.custom_aabb=AABB(Vector3(-12,-8,-12),Vector3(24,16,24))
	add_child(spray)
	grass.shader=preload("res://ch03/env/grass.gdshader")
	grass.set_shader_parameter("field",field_tex)
	rock.shader=preload("res://ch03/env/rock.gdshader")
	rock.set_shader_parameter("field",field_tex)
	rock.set_shader_parameter("granite",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	rock.set_shader_parameter("arm",preload("res://surfaces/lichen_rock_arm.jpg"))
	rock.set_shader_parameter("relief",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
	front.shader=preload("res://ch03/env/front.gdshader")
	front.set_shader_parameter("cloud",volume)
	front.render_priority=12
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	veil.mesh=quad
	veil.material_override=front
	veil.extra_cull_margin=16384.
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(veil)
	flow(0.,0.,-.1,0.)

func pick(index:int)->void:
	mode=clampi(index,0,3)
	if mode==3:wet=1.
	if mode==0:wet=.13

# Whiteout uses 5%-contrast distance, following the v0.5.1 front model.
# Both the clock and the safe end of the 60m bench can release it.
static func whiteout(t:float,s:float,offset:float)->float:
	if t<0. or t>25.5:return 0.
	var tail:=1.-smoothstep(16.75,25.5,t)
	var spatial:=smoothstep(691.,700.,s)*(1.-smoothstep(740.,760.,s))*(1.-smoothstep(10.,16.,offset))
	var attack:=.135*smoothstep(.0,.7,t)+.31*smoothstep(.7,5.,t)+.555*smoothstep(5.,6.,t)
	return minf(tail*attack,spatial)

func flow(dt:float,wind:float,frost:float,bank_gain:float,sample:Dictionary={})->void:
	phase+=dt
	var white:=float(sample.get("mountain_mist",0.))
	var mist:=1. if mode==2 else maxf(0.,frost)
	var rain:=1. if mode==3 else 0.
	var density:float=[.19,.81,.79,1.][mode]
	var night:=false
	var ice:=false
	if not sample.is_empty():
		var w:=str(sample.get("id","clear"))
		rain=float(sample.get("rain",0.))
		mist=maxf(frost,clampf((65.-float(sample.get("regional_visibility",120.)))/60.,0.,.89))
		density=clampf(float(sample.get("sky_density",.21)),.18,1.)
		night=bool(sample.get("night",false))
		ice=w=="snow"
	wet=move_toward(wet,.13 + rain*.87,dt*.033)
	var gust:=(.26+.88*wind+.27*rain+.22*mist)*(1.+.20*sin(phase*1.5)+.11*sin(phase*3.8))
	drift+=dt*gust*3.1
	var state:=Vector4(density,wet,gust,drift)
	# A low evening sun tints the granite and the top of the cloud deck.
	var minutes:=float(Scenario.core.state.get("world_minutes",660.)) if Scenario.enabled() else 660.
	var dusk:=smoothstep(970.,1062.,minutes)*(1.-smoothstep(1078.,1110.,minutes))*(1.-rain)
	sun.rotation_degrees=Vector3(lerpf(-25.,-6.,dusk),39.,0.)
	sky_mat.set_shader_parameter("dusk",dusk)
	sky_mat.set_shader_parameter("cloud_eye",player.position+Vector3.UP*1.65)
	for mat in [terrain,sky_mat,grass,rock,range_mat]:
		mat.set_shader_parameter("sun_dir",sun.basis.z)
		mat.set_shader_parameter("weather_state",state)
		mat.set_shader_parameter("bank",maxf(mist*.19,white))
	spray.position=player.position+Vector3.UP*1.65
	spray.visible=rain>.01
	if spray.visible:
		rain_mat.set_shader_parameter("weather_state",state)
		rain_mat.set_shader_parameter("rainfall",rain)
		rain_mat.set_shader_parameter("snowfall",1. if ice else 0.)
	world.fog_sky_affect=lerpf(.014+.29*rain+.27*mist,1.,white)
	var clear:=1.-smoothstep(.21,.74,maxf(density,mist))
	world.fog_density=.00081+.00012*clear+.00084*density+(.014*float(mode==2) if sample.is_empty() else .008*mist)+.003*rain
	world.fog_light_color=Color("c7d9ec").lerp(Color("9cb3cb"),density).lerp(Color("ced7e3"),mist).lerp(Color("738ca5"),rain)
	# Match the unlit mountain backdrop without a second fullscreen pass.
	world.fog_density+=.092*white
	world.fog_light_color=world.fog_light_color.lerp(Color("bfd4e7"),white)
	sun.light_color=Color("ffdcaa").lerp(Color("dae5ff"),density).lerp(Color("ffdfaf"),clear)
	sun.light_energy=1.91-1.29*density-.16*rain-.58*mist+1.10*clear
	world.ambient_light_energy=.71+.22*density-.18*rain+.07*clear
	world.ambient_light_color=Color("9bb8de").lerp(Color("bfccde"),density).lerp(Color("96b5e7"),clear)
	sun.light_color=sun.light_color.lerp(Color("ffb376"),dusk)
	world.fog_light_color=world.fog_light_color.lerp(Color("e5b7a6"),.46*dusk)
	world.ambient_light_energy*=1.-.31*dusk
	if night:
		sun.light_energy*=.13
		world.ambient_light_energy*=.35
		world.ambient_light_color=Color("718ba3")
	# The existing depth pass also draws low orographic clouds in daylight.
	var deck:=(1.-smoothstep(.16,.62,white))*(1.-rain) if not night else 0.
	veil.visible=frost>.0001 or bank_gain>.001 or deck>.001
	visible_distance=4.87/maxf(.0036,frost)
	if veil.visible:
		front.set_shader_parameter("front",Vector4(bank_gain,bank_gain,visible_distance,drift))
		front.set_shader_parameter("deck",Vector3(density,deck,dusk))
		front.set_shader_parameter("squall",1. if frost>.0001 else 0.)
