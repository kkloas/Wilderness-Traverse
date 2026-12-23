extends Node3D
# A single R8 field shared by terrain, grass and the surface under the boots.
# Values are relative storage, not a measurement in centimetres.
const CELL:=4.
const LIMIT:=24
var ridge:Variant
var field:Image
var depth:=0.
var prints:MultiMesh
var born:=PackedFloat32Array()
var active:=0
var burial:=0.
var cursor:=0
var count:=0

func setup(world:Variant,core:Variant,previous:Dictionary={})->void:
	ridge=world
	field=Image.create_empty(ceili(world.nx/CELL),ceili(world.nz/CELL),false,Image.FORMAT_R8)
	field.fill(Color(.64,0,0))
	# Keep a broad wind-scoured shoulder and a drift in the sheltered hollow.
	if world.has_method("shelter"):
		for z in field.get_height():
			for x in field.get_width():
				var site:Vector2=world.offset+Vector2(x+.5,z+.5)*CELL
				field.set_pixel(x,z,Color(.12+.88*world.shelter(site),0,0))
	else:
		for i in range(251,392,4):_stamp(world.main(i),.22,24.)
		for i in range(12,196,4):_stamp(world.lee[i],1.,21.)
	var tex:=ImageTexture.create_from_image(field)
	for mat:ShaderMaterial in [world.skyline.terrain,world.skyline.grass,ridge.skyline.rock,world.skyline.preview_terrain,world.skyline.underfoot]:
		if not mat:continue
		mat.set_shader_parameter("drift_field",tex)
		mat.set_shader_parameter("drift_origin",world.offset)
		mat.set_shader_parameter("drift_extent",Vector2(field.get_size())*CELL)
	# A full traverse may reach the pass well after an earlier storm.
	# On a return from the forest keep earlier local storms. Only integrate
	# the part of the regional weather plan elapsed away from the ridge.
	depth=previous.get("depth",.14 if core.season==2 else 0.)
	var since:=float(previous.get("elapsed",0.))
	var elapsed:=float(core.state.elapsed)
	for i in core.plan.size():
		var start:=float(core.plan[i][0])
		if start>=elapsed:break
		var end:=minf(elapsed,float(core.plan[i+1][0])) if i+1<core.plan.size() else elapsed
		if end<=since:continue
		start=maxf(start,since)
		var wx:Dictionary=core.WX[core.plan[i][1]].duplicate()
		wx["id"]=core.plan[i][1]
		wx.wind*=[.82,1.,1.26][clampi(core.season,0,2)]
		wx.temperature+=[7.,1.,-7.][clampi(core.season,0,2)]
		_accumulate(wx,end-start)
	_sync()

func _stamp(p:Vector2,value:float,radius:float)->void:
	var center:=Vector2i((p-ridge.offset)/CELL)
	var cells:=ceili(radius/CELL)
	for z in range(center.y-cells,center.y+cells+1):
		for x in range(center.x-cells,center.x+cells+1):
			var d:=p.distance_to(ridge.offset+Vector2(x+.5,z+.5)*CELL)
			if d>=radius:continue
			var k:=lerpf(value,.64,smoothstep(3.,radius,d))
			var old:=field.get_pixel(x,z).r
			field.set_pixel(x,z,Color(maxf(k,old) if value>.64 else minf(k,old),0.,0.))

func _accumulate(wx:Dictionary,dt:float)->void:
	var fresh:=float(wx.rain)*dt/60. if wx.get("snowing",wx.id=="snow") else 0.
	var thaw:=maxf(0.,float(wx.temperature))*.00062
	var scour:=maxf(0.,float(wx.wind)-4.)*.00018
	depth=clampf(depth+fresh-dt*(thaw+scour+.00028),0.,1.)
	burial+=fresh+dt*(.0015+thaw)

func tick(wx:Dictionary,dt:float)->void:
	var before:=depth
	_accumulate(wx,dt)
	if before!=depth:_sync()
	if active==0:return
	for i in count:
		if born[i]<0.:continue
		var fade:=smoothstep(.12,.39,burial-born[i])
		var t:=prints.get_instance_transform(i)
		var p:=Vector2(t.origin.x,t.origin.z)
		var size:=minf(1.-fade,smoothstep(.26,.42,cover(p)))
		prints.set_instance_color(i,Color("53657b").lerp(Color("ced7d8"),1.-size))
		if size<=0.:
			active-=1
			born[i]=-1.
			t.basis=Basis.IDENTITY.scaled(Vector3.ONE*.001)
			prints.set_instance_transform(i,t)
	if active==0:
		prints.visible_instance_count=0
		cursor=0
		count=0

func _sync()->void:
	var sky:Variant=ridge.skyline
	for mat:ShaderMaterial in [sky.terrain,sky.grass,sky.rock,sky.range_mat,sky.masonry,sky.preview_terrain,sky.underfoot]:
		if not mat:continue
		mat.set_shader_parameter("snow_depth",depth)
	for mat:ShaderMaterial in sky.fir_tints:
		mat.set_shader_parameter("snow_depth",depth)

func cover(p:Vector2)->float:
	if depth<=0.:return 0.
	var uv:Vector2=(p-ridge.offset)/CELL-Vector2(.5,.5)
	var x:=clampi(floori(uv.x),0,field.get_width()-2)
	var z:=clampi(floori(uv.y),0,field.get_height()-2)
	var tx:=clampf(uv.x-x,0.,1.)
	var a:=lerpf(field.get_pixel(x,z).r,field.get_pixel(x+1,z).r,tx)
	var b:=lerpf(field.get_pixel(x,z+1).r,field.get_pixel(x+1,z+1).r,tx)
	return depth*(.12+lerpf(a,b,clampf(uv.y-z,0.,1.)))

func _make_prints()->void:
	# Two pieces per sole, a broken heel and toe. All impressions in one batch.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for outline in [
		[Vector2(-.047,.018),Vector2(-.063,-.066),Vector2(-.049,-.126),Vector2(-.019,-.15),Vector2(.032,-.144),Vector2(.057,-.117),Vector2(.063,-.061),Vector2(.048,.018)],
		[Vector2(-.048,.037),Vector2(.048,.037),Vector2(.055,.112),Vector2(.034,.142),Vector2(-.033,.142),Vector2(-.055,.112)]]:
		var center:=Vector2(0.,-.059 if outline.size()==8 else .089)
		for i in outline.size():
			var a:Vector2=outline[i]
			var b:Vector2=outline[(i+1)%outline.size()]
			for v:Vector2 in [center,a,b]:
				st.set_normal(Vector3.UP)
				st.set_color(Color.WHITE if v==center else Color("a2b1c7"))
				st.add_vertex(Vector3(v.x,0.,v.y))
			for v:Vector2 in [a,b,b.lerp(center,-.19),a,b.lerp(center,-.19),a.lerp(center,-.19)]:
				st.set_normal(Vector3.UP)
				st.set_color(Color("ecf4ff"))
				st.add_vertex(Vector3(v.x,0.,v.y))
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=1.
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	prints=MultiMesh.new()
	prints.transform_format=MultiMesh.TRANSFORM_3D
	prints.use_colors=true
	prints.mesh=st.commit()
	prints.instance_count=LIMIT
	prints.visible_instance_count=0
	born.resize(LIMIT)
	var batch:=MultiMeshInstance3D.new()
	batch.multimesh=prints
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

func stamp(player:CharacterBody3D,left:bool)->void:
	var vel:=Vector2(player.velocity.x,player.velocity.z)
	if vel.length_squared()<.01:return
	var f:=vel.normalized()
	var side:=Vector2(-f.y,f.x)
	var p:=Vector2(player.position.x,player.position.z)+side*(-.102 if left else .102)
	if cover(p)<.38:return
	var center:Vector3=ridge.at(p,.012)
	if absf(player.position.y-center.y)>.14:return
	if prints==null:_make_prints()
	var z:Vector3=(ridge.at(p-f*.15)-ridge.at(p+f*.15))/.30
	var x:Vector3=(ridge.at(p+side*.08)-ridge.at(p-side*.08))/.16
	prints.set_instance_transform(cursor,Transform3D(Basis(x,z.cross(x).normalized(),z),center))
	prints.set_instance_color(cursor,Color("53657b"))
	if count<LIMIT or born[cursor]<0.:active+=1
	born[cursor]=burial
	cursor=(cursor+1)%LIMIT
	count=mini(count+1,LIMIT)
	prints.visible_instance_count=count
