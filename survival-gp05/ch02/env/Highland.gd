extends Node3D
# First-chapter forest material pass. Uses v0.5.1's 512² RGBA noise field and
# 96³ density volume, but not the earlier ridge mesh or narrow character rail.
const ORIGIN := Vector2(190,-560)
const MASK_W := 1440
const MASK_H := 2048
const MASK_SCALE := 4.
const MASK_SPAN := 6.
var field_tex: Texture2D
var terrain: ShaderMaterial
var sky_mat := ShaderMaterial.new()
var rain_mat := ShaderMaterial.new()
var spray := MultiMeshInstance3D.new()
var sun: DirectionalLight3D
var world: Environment
var player: CharacterBody3D
var mode := 0
var manual := false
var exposure := .12
var clear_view := 0.
var phase := 0.
var wet := .13
var drift := 0.
var lines: Array[Vector2]=[]
var mask := PackedByteArray()
var rock:=ShaderMaterial.new()
var front:=ShaderMaterial.new()
var veil:=MeshInstance3D.new()
var cover_mat := ShaderMaterial.new()

func stamp(a:Vector2,b:Vector2)->void:
	var delta:=b-a
	var length2:=maxf(delta.length_squared(),.0001)
	var x0:=maxi(0,floori((minf(a.x,b.x)-MASK_SPAN-ORIGIN.x)*MASK_SCALE))
	var x1:=mini(MASK_W,ceili((maxf(a.x,b.x)+MASK_SPAN-ORIGIN.x)*MASK_SCALE))
	var z0:=maxi(0,floori((minf(a.y,b.y)-MASK_SPAN-ORIGIN.y)*MASK_SCALE))
	var z1:=mini(MASK_H,ceili((maxf(a.y,b.y)+MASK_SPAN-ORIGIN.y)*MASK_SCALE))
	for z in range(z0,z1):
		var offset:=ORIGIN+Vector2(.5,z+.5)/MASK_SCALE-a
		for x in range(x0,x1):
			var p:=offset+Vector2(float(x)/MASK_SCALE,0.)
			var q:=p-delta*clampf(p.dot(delta)/length2,0.,1.)
			if q.length_squared()<MASK_SPAN*MASK_SPAN:
				var idx:=z*MASK_W+x
				mask[idx]=mini(mask[idx],roundi(255.*q.length()/MASK_SPAN))

func surface(stage)->ShaderMaterial:
	var bytes:=FileAccess.get_file_as_bytes("res://ch02/env/field.bin")
	if bytes.size()!=1048576:bytes=bytes.decompress(1048576,FileAccess.COMPRESSION_DEFLATE)
	assert(bytes.size()==1048576)
	var noise:=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,bytes)
	noise.generate_mipmaps()
	field_tex=ImageTexture.create_from_image(noise)
	# A quarter-metre mask follows the actual control points and both fork arms,
	# independent of the 1.5 m terrain sampling. No edits to player or collision.
	mask.resize(MASK_W*MASK_H);mask.fill(255)
	stamp(stage.Cross.APPROACH[0],stage.CAMP)
	for v in [stage.CAMP,Vector2(268.4,-83.),Vector2(271.,-86.)]:lines.append(v)
	for v in stage.PATH:lines.append(Vector2(v.x,v.z))
	lines.append(stage.EXIT+stage.FW*18.)
	for i in range(1,lines.size()):stamp(lines[i-1],lines[i])
	for j in range(1,stage.FORK.size()):stamp(stage.p2(stage.FORK[j-1]),stage.p2(stage.FORK[j]))
	var sdf:=Image.create_from_data(MASK_W,MASK_H,false,Image.FORMAT_R8,mask)
	sdf.generate_mipmaps()
	terrain=ShaderMaterial.new()
	terrain.shader=preload("res://ch02/forest.gdshader")
	terrain.set_shader_parameter("tread_sdf",ImageTexture.create_from_image(sdf))
	terrain.set_shader_parameter("field",field_tex)
	terrain.set_shader_parameter("trail_color",preload("res://surfaces/rocky_trail_02_Diffuse.jpg"))
	terrain.set_shader_parameter("trail_arm",preload("res://surfaces/rocky_trail_02_arm.jpg"))
	terrain.set_shader_parameter("trail_norm",preload("res://surfaces/rocky_trail_02_nor_gl.jpg"))
	terrain.set_shader_parameter("alpine_color",preload("res://surfaces/aerial_grass_rock_Diffuse.jpg"))
	terrain.set_shader_parameter("alpine_arm",preload("res://surfaces/aerial_grass_rock_arm.jpg"))
	terrain.set_shader_parameter("alpine_norm",preload("res://surfaces/aerial_grass_rock_nor_gl.jpg"))
	terrain.set_shader_parameter("lichen_color",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	terrain.set_shader_parameter("lichen_arm",preload("res://surfaces/lichen_rock_arm.jpg"))
	terrain.set_shader_parameter("lichen_norm",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
	terrain.set_shader_parameter("range_color",preload("res://surfaces/rocky_terrain_02_Diffuse.jpg"))
	return terrain

func build(stage)->void:
	name="TreelineAir"
	world=stage.world
	sun=stage.sun
	player=stage.player
	var env:=WorldEnvironment.new()
	env.environment=world
	world.background_mode=Environment.BG_SKY
	world.sky=Sky.new()
	sky_mat.shader=preload("res://ch02/env/sky.gdshader")
	sky_mat.set_shader_parameter("field",field_tex)
	var raw:=FileAccess.get_file_as_bytes("res://ch02/env/mist.bin")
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
	world.fog_light_energy=.94
	add_child(env)
	sun.rotation_degrees=Vector3(-34,-63,0)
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
	rock.shader=preload("res://ch02/env/rock.gdshader")
	rock.set_shader_parameter("field",field_tex)
	rock.set_shader_parameter("granite",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	rock.set_shader_parameter("arm",preload("res://surfaces/lichen_rock_arm.jpg"))
	rock.set_shader_parameter("relief",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
	front.shader=preload("res://ch02/env/front.gdshader")
	front.set_shader_parameter("cloud",volume)
	front.render_priority=12
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	veil.mesh=quad
	veil.material_override=front
	veil.extra_cull_margin=16384.
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(veil)
	cover_mat.shader=preload("res://ch02/env/floorcover.gdshader")
	cover_mat.set_shader_parameter("field",field_tex)
	cover_mat.set_shader_parameter("sprays",preload("res://ch02/landmarks/sprays.png"))
	cover_mat.set_shader_parameter("grain",preload("res://ch02/landmarks/grain.png"))
	preload("res://ch02/env/Understory.gd").new().scatter(stage,self)
	mask.clear()
	flow(0.,-1.)

func pick(index:int)->void:
	manual=true
	mode=clampi(index,0,3)
	if mode==3:wet=1.
	if mode==0:wet=.13

func flow(dt:float,timer:float)->void:
	phase+=dt
	var pocket:=0. if manual or timer<0. or timer>26. else smoothstep(0.,6.,timer)*(1.-smoothstep(18.,26.,timer))*(1.-clear_view)
	var mist:=1. if mode==2 else .58*pocket
	var rain:=1. if mode==3 else 0.
	var white:=float(Scenario.reading.get("mountain_mist",0.))
	if white>0.:
		rain=Scenario.reading.rain
		mist=maxf(mist,white)
	var high:=smoothstep(115.,211.,player.position.y)
	var pass_blend:=1.-smoothstep(7.,108.,Vector2(player.position.x,player.position.z).distance_to(Vector2(490.,-510.)))
	sun.rotation_degrees=Vector3(-34,-63,0).lerp(Vector3(-25,39,0),pass_blend)
	sky_mat.set_shader_parameter("cloud_eye",player.position+Vector3.UP*1.65)
	var density:=clampf([.12,.84,.77,1.][mode]+high*.10+mist*.19,0.,1.)
	if white>0. or Scenario.reading.has("alpine_warning"):
		density=maxf(density,Scenario.reading.sky_density)
	if pass_blend>0.:
		var incoming:=float([.19,.81,.79,1.][mode])
		if Scenario.enabled():incoming=clampf(float(Scenario.weather_read().get("sky_density",.21)),.18,1.)
		density=lerpf(density,incoming,pass_blend)
	# After-rain wetness is carried across F2/F3, no automatic thunderstorm.
	wet=move_toward(wet,.13+.87*rain,dt*.033)
	var gust:=(.44+.31*density+.31*rain+.13*mist)*(1.+.24*sin(phase*1.5)+.11*sin(phase*3.8))
	drift+=dt*gust*3.1
	var state:=Vector4(density,wet,gust*(.22+1.18*exposure+.27*pocket),drift)
	for material in [terrain,sky_mat,cover_mat,rock]:
		material.set_shader_parameter("sun_dir",sun.basis.z)
		material.set_shader_parameter("weather_state",state)
		material.set_shader_parameter("bank",mist)
	# At the outcrop the cloud sea sits below the fir canopy.
	var deck:=(1.-smoothstep(34.,92.,Vector2(player.position.x,player.position.z).distance_to(Vector2(272,-300))))*(1.-mist)*(1.-rain)
	veil.visible=pocket>.001 or deck>.001
	if veil.visible:
		front.set_shader_parameter("deck",Vector3(density,deck,0.))
		front.set_shader_parameter("front",Vector4(pocket*.92,pocket,110.,drift))
		front.set_shader_parameter("squall",0.)
	spray.position=player.position+Vector3.UP*1.65
	spray.visible=rain>.01
	if spray.visible:
		rain_mat.set_shader_parameter("weather_state",state)
		rain_mat.set_shader_parameter("rainfall",rain)
		rain_mat.set_shader_parameter("snowfall",1. if Scenario.enabled() and Scenario.weather_read().id=="snow" else 0.)
	# The valley fork is ~89 m from the lookout. Preserve its contrast until
	# the player moves past D and triggers the chapter's one-off 26 s mist.
	world.fog_sky_affect=minf(1.,.045+.76*mist+.29*rain)
	world.fog_density=lerpf(.0031,.00084,high)+.0007*density+(.020 if mode==2 else .0012)*mist+.0029*rain
	world.fog_density+=.092*white
	world.fog_density*=1.-.38*smoothstep(134.,158.,player.position.y)*(1.-smoothstep(158.,173.,player.position.y))*(1.-mist)
	world.fog_light_color=Color("bfd0e0").lerp(Color("a6b7c4"),density).lerp(Color("bdcad5"),mist).lerp(Color("738ca5"),rain)
	sun.light_color=Color("ffe2ad").lerp(Color("dae5ff"),density)
	sun.light_energy=1.48-.90*density-.16*rain+.13*high
	world.ambient_light_energy=.67+.23*density-.18*rain-.06*high
	world.ambient_light_color=Color("a1bce5").lerp(Color("bfccde"),density)
	var opening:=pass_blend*(1.-smoothstep(.21,.74,maxf(density,mist)))
	sun.light_color=sun.light_color.lerp(Color("ffdfaf"),opening)
	sun.light_energy=lerpf(sun.light_energy,3.01-1.29*density,opening)
	world.ambient_light_energy=lerpf(world.ambient_light_energy,.78+.22*density,opening)
	world.ambient_light_color=world.ambient_light_color.lerp(Color("96b5e7"),opening)
	world.fog_light_color=world.fog_light_color.lerp(Color("bfd1e4"),opening).lerp(Color("bfd4e7"),white)

