extends Node3D
# First-chapter forest material pass. Uses v0.5.1's 512² RGBA noise field and
# 96³ density volume, but not the earlier ridge mesh or narrow character rail.
const ORIGIN := Vector2(-24,-180)
const MASK_W := 1280
const MASK_H := 1216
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
var phase := 0.
var wet := .13
var drift := 0.
var lines: Array[Vector2]=[]
var mask := PackedByteArray()
var cover_mat := ShaderMaterial.new()
var woodland_materials:Array[ShaderMaterial]=[cover_mat]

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
	var bytes:=FileAccess.get_file_as_bytes("res://ch01/env/field.bin")
	if bytes.size()!=1048576:bytes=bytes.decompress(1048576,FileAccess.COMPRESSION_DEFLATE)
	assert(bytes.size()==1048576)
	var noise:=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,bytes)
	noise.generate_mipmaps()
	field_tex=ImageTexture.create_from_image(noise)
	# A quarter-metre mask follows the actual control points and both fork arms,
	# independent of the 1.5 m terrain sampling. No edits to player or collision.
	mask.resize(MASK_W*MASK_H);mask.fill(255)
	for v in stage.PATH:lines.append(Vector2(v.x,v.z))
	for v in [stage.CAMP_E,stage.CAMP_NE,stage.EXIT]:lines.append(v)
	for i in range(1,lines.size()):stamp(lines[i-1],lines[i])
	stamp(stage.FORK_A,stage.FORK_M);stamp(stage.FORK_M,stage.FORK_C)
	for target in [Vector2(276,-106),Vector2(275,-114),Vector2(280,-120),Vector2(294,-126)]:
		stamp(lines[-1],target);lines.append(target)
	var sdf:=Image.create_from_data(MASK_W,MASK_H,false,Image.FORMAT_R8,mask)
	sdf.generate_mipmaps()
	terrain=ShaderMaterial.new()
	terrain.shader=preload("res://ch01/forest.gdshader")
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

# Ground contact follows actual planted trunks and stone footprints, even
# in overcast weather. Rasterize into the same quarter-metre grid as the path.
var shade_map:Image
var stamps:Dictionary={}
func contact(id:String,items:Array)->void:
	if DisplayServer.get_name()=="headless":return
	var tree:=id.begins_with("tree") or id.begins_with("far")
	var stone:=id.begins_with("slab")
	if not tree and not stone and id!="bramble":return
	if shade_map==null:
		shade_map=Image.create_empty(MASK_W,MASK_H,false,Image.FORMAT_RGBA8)
		shade_map.fill(Color.BLACK)
	for t:Transform3D in items:
		var p:=Vector2(t.origin.x,t.origin.z)
		var cell:=Vector2i(((p-ORIGIN)*MASK_SCALE).floor())
		var span:float=t.basis.x.length()*(3.1 if tree else (1.24 if stone else .74))
		var r:=clampi(ceili(span*MASK_SCALE),2,22)
		if not stamps.has(r):
			var img:=Image.create_empty(2*r+1,2*r+1,false,Image.FORMAT_RGBA8)
			for j in range(-r,r+1):
				for i in range(-r,r+1):
					var d2:=float(i*i+j*j)/(r*r)
					var opacity:=.62*exp(-21.*d2)+.38*exp(-3.6*d2)
					img.set_pixel(i+r,j+r,Color(1.,1.,1.,opacity))
			stamps[r]=img
		shade_map.blend_rect(stamps[r],Rect2i(0,0,2*r+1,2*r+1),cell-Vector2i(r,r))

func finish_contact()->void:
	if shade_map==null:return
	shade_map.convert(Image.FORMAT_R8)
	shade_map.generate_mipmaps()
	terrain.set_shader_parameter("forest_shade",ImageTexture.create_from_image(shade_map))
	shade_map=null
	stamps.clear()

func build(stage)->void:
	name="UpperForest"
	if DisplayServer.get_name()!="headless" or "--full" in OS.get_cmdline_user_args():
		preload("res://ch01/env/WoodedHills.gd").new().build(stage,field_tex)
	world=stage.world
	sun=stage.sun
	player=stage.player
	var env:=WorldEnvironment.new()
	env.environment=world
	world.background_mode=Environment.BG_SKY
	world.sky=Sky.new()
	sky_mat.shader=preload("res://ch01/env/sky.gdshader")
	sky_mat.set_shader_parameter("field",field_tex)
	var raw:=FileAccess.get_file_as_bytes("res://ch01/env/mist.bin")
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
	preload("res://surfaces/Daylight.gd").configure(world,sun)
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
	cover_mat.shader=preload("res://ch01/env/floorcover.gdshader")
	cover_mat.set_shader_parameter("field",field_tex)
	cover_mat.set_shader_parameter("sprays",preload("res://ch01/landmarks/sprays.png"))
	cover_mat.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
	cover_mat.set_shader_parameter("season_tint",float(Scenario.trail.season-1))
	preload("res://ch01/env/Understory.gd").new().scatter(stage,self)
	mask.clear()

func pick(index:int)->void:
	mode=clampi(index,0,3)
	if mode==3:wet=1.
	if mode==0:wet=.13

func flow(dt:float,timer:float)->void:
	phase+=dt
	var pocket:=0. if timer<0. or timer>26. else sin(timer/26.*PI)
	var sky:=Scenario.atmosphere
	var fog:=float(sky.get("fog",float(mode==2)))
	var mist:=lerpf(.32*pocket,1.,fog)
	var rain:=float(sky.get("rain",float(mode==3)))
	var cover:=float(sky.get("low_clouds",[.12,.84,.77,1.][mode]))
	var high:=smoothstep(66.,106.,player.position.y)
	var density:=clampf(cover+high*.10+mist*.19,0.,1.)
	var handoff:=1.-smoothstep(12.,40.,preload("res://Crossing.gd").forest_edge(Vector2(player.position.x,player.position.z)))
	density=lerpf(density,cover,handoff)
	# After-rain wetness is carried across F2/F3, no automatic thunderstorm.
	wet=preload("res://surfaces/Daylight.gd").surface_wetness(wet,rain,density,dt)
	var gust:=(.44+.31*density+.31*rain+.13*mist)*(1.+.24*sin(phase*1.5)+.11*sin(phase*3.8))
	drift+=dt*gust*3.1
	var state:=Vector4(density,wet,gust,drift)
	sky_mat.set_shader_parameter("cloud_eye",player.position+Vector3.UP*1.65)
	for material in [terrain,sky_mat,cover_mat]:
		material.set_shader_parameter("sun_dir",sun.basis.z)
		material.set_shader_parameter("weather_state",state)
		material.set_shader_parameter("bank",mist)
	spray.position=player.position+Vector3.UP*1.65
	spray.visible=rain>.001
	if spray.visible:
		rain_mat.set_shader_parameter("weather_state",state)
		rain_mat.set_shader_parameter("rainfall",rain)
		rain_mat.set_shader_parameter("snowfall",sky.get("snowfall",0.))
	# The valley fork is ~89 m from the lookout. Preserve its contrast until
	# the player moves past D and triggers the chapter's one-off 26 s mist.
	world.fog_sky_affect=.045+.76*mist+.29*rain
	world.fog_density=.00190+.00116*high+.00115*density+.013*mist+.0029*rain
	world.fog_light_color=Color("bfd0e0").lerp(Color("a6b7c4"),density).lerp(Color("bdcad5"),mist).lerp(Color("738ca5"),rain)
	sun.light_color=Color("ffe2ad").lerp(Color("dae5ff"),density)
	sun.light_energy=1.60-.99*density-.16*rain-.16*high
	world.ambient_light_energy=.67+.23*density-.18*rain-.06*high
	world.ambient_light_color=Color("a1bce5").lerp(Color("bfccde"),density)
	world.fog_density=lerpf(world.fog_density,.0031+.0007*density+.020*mist+.0029*rain,handoff)
	sun.light_energy=lerpf(sun.light_energy,1.48-.90*density-.16*rain,handoff)
	world.ambient_light_energy+=.06*handoff*high
	# Keep the existing rain and whiteout curves, with cooler clear-air fill.
	var daylight:float=1.-clampf(maxf(mist,rain),0.,1.)
	world.fog_density+=.00083*daylight
	sun.light_color=sun.light_color.lerp(Color("fff1db"),.43*daylight)
	world.ambient_light_energy*=1.-.13*daylight
	world.ambient_light_color=world.ambient_light_color.lerp(Color("a5bfce"),.48*daylight)
