extends RefCounted
# Low, scalloped shrub mats. Each mound shares the grass batches and weather.
# Use an independent random stream so stand positions and proxies stay fixed.
var rng:=RandomNumberGenerator.new()
var st:=SurfaceTool.new()

static func glade(p:Vector2)->float:
	var offset:=p-Vector2(49.,-124.)
	var along:=offset.dot(Vector2(.82,-.573))
	var across:=offset.dot(Vector2(.573,.82))
	var edge:=Vector2(along/39.,(across+3.*sin(along*.15))/18.).length()
	return 1.-smoothstep(.64,1.1,edge+.078*sin(across*.55+along*.22))

func tip(p:Vector3,flower:=false)->void:
	var value:=smoothstep(.02,.58,p.y)
	var tint:=Color(.012,.031,.009).lerp(Color(.156,.238,.061),value)
	st.set_color(Color(.91,.83,.69) if flower else tint.darkened(rng.randf()*.16))
	st.set_uv(Vector2(.29*value,-2. if flower else -1.))
	st.set_normal(Vector3(.77*p.x,.85+p.y,.77*p.z).normalized())
	st.add_vertex(p)

func mound(flowers:bool)->ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[Vector2(.89,-.26),Vector2(1.,.12),Vector2(.72,.39),Vector2(.37,.54)]
	var last:=PackedVector3Array()
	for r:Vector2 in rings:
		var rim:=PackedVector3Array()
		for i in 13:
			var axis:=Vector3.BACK.rotated(Vector3.UP,i*TAU/13.+r.y*.5)
			rim.append(axis*r.x*rng.randf_range(.85,1.13)+Vector3.UP*(r.y+rng.randf_range(-.057,.054)))
		if not last.is_empty():
			for i in 13:
				tip(last[i-1]);tip(rim[i-1]);tip(rim[i])
				tip(last[i-1]);tip(rim[i]);tip(last[i])
		last=rim
	for i in 13:
		tip(last[i-1]);tip(Vector3.UP*.55);tip(last[i])
	# Low, outward-facing fans. Rounded tips break up the outline against the sky.
	for i in 73:
		var axis:=Vector3.BACK.rotated(Vector3.UP,i*2.4)
		var d:=sqrt(rng.randf())
		var root:=axis*d+Vector3.UP*(.54-.36*d*d)
		var side:=axis.cross(Vector3.UP)*rng.randf_range(.015,.036)
		var top:=root+axis*rng.randf_range(.024,.105)+Vector3.UP*rng.randf_range(.036,.10)
		tip(root-side);tip(top+Vector3.UP*.024);tip(root+side)
		tip(root);tip(top+axis*.03);tip(top-side*1.13)
		if (flowers and i%2==0) or (not flowers and i%7==0):
			var petal:=axis*.036
			for j in 5:
				var wing:=petal.cross(Vector3.UP)*.58
				var bud:=top+petal+Vector3.UP*(.011+.015*sin(float(i+j)))
				tip(top,true);tip(bud-wing,true);tip(bud+wing,true)
				petal=petal.rotated(Vector3.UP,TAU/5.)
	return st.commit()

# A separate near layer follows the curved cushion. Lower vertices are
# rooted in the mat, upper pairs sit at different angles to the wind.
func leaflets()->ArrayMesh:
	var local:=RandomNumberGenerator.new()
	local.seed=987772
	var shoots:=SurfaceTool.new()
	shoots.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cursor:=0
	for i in 98:
		var span:=local.randf_range(.063,.114)
		var axis:=Vector3.BACK.rotated(Vector3.UP,i*2.4)
		var d:=sqrt(local.randf())*1.02
		var normal:=(axis*d+Vector3.UP*(1.17-.77*d)).normalized()
		var side:=axis.cross(Vector3.UP).rotated(normal,local.randf_range(-1.4,1.4))*span
		var root:=axis*d+Vector3.UP*(.47-.37*d*d)
		var end:=root+normal*local.randf_range(.181,.33)+Vector3.LEFT*.059
		var tint:=Color(.024,.064,.031).lerp(Color(.178,.257,.064),local.randf())
		var curl:=side.cross(normal)*local.randf_range(-.36,.52)
		var start:=cursor
		for n in 6:
			var u:=float(n%2)
			var v:=float(n>>1)*.5
			shoots.set_color(tint)
			shoots.set_uv(Vector2(.506+.488*u,.994-.488*v))
			shoots.set_uv2(Vector2(0.,.41+.59*v))
			shoots.set_normal((normal+side*(u-.5)*5.+curl*v*8.).normalized())
			shoots.add_vertex(root.lerp(end,v)+side*(2.*u-1.)+curl*4.*v*(1.-v))
		for index:int in [0,1,2,2,1,3,2,3,4,4,3,5]:shoots.add_index(start+index)
		cursor+=6
		# A small whorl of individually oriented leaves on alternate shoots.
		if i%2==1:continue
		for j in 3:
			var out:=axis.rotated(Vector3.UP,2.4*j+float(i))
			var a:=root.lerp(end,.65)+curl*.91
			var b:=a+normal*(.056+.022*j)+out*.106
			var rib:=a.lerp(b,.57)+Vector3.UP*.016
			var edge:=out.cross(Vector3.UP)*.036
			for point:Vector3 in [a,rib-edge,b,rib+edge]:
				var high:=point==b
				shoots.set_color(tint.darkened(.62 if point==a else (.21 if point==rib-edge else 0.)))
				shoots.set_uv(Vector2(.75,.72))
				shoots.set_uv2(Vector2(1.,1.12 if high else .82))
				shoots.set_normal((normal+out*.35+6.*(point-rib)).normalized())
				shoots.add_vertex(point)
			for index:int in [0,1,2,0,2,3]:shoots.add_index(cursor+index)
			cursor+=4
	return shoots.commit()

func blade(p:Vector3,t:float,tint:Color)->void:
	st.set_color(tint*(.16+.84*t))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(t*.68,0.))
	st.add_vertex(p)

func sward()->ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 37:
		var axis:=Vector3.BACK.rotated(Vector3.UP,i*2.4)
		var side:=axis.cross(Vector3.UP)*rng.randf_range(.006,.016)
		var foot:=axis*rng.randf_range(.02,.31)-Vector3.UP*.054
		var h:=rng.randf_range(.1,.29)
		var mid:=foot+axis*h*.3+Vector3.UP*h*.66
		var tip_at:=foot+axis*h*.79+Vector3.UP*h
		var tint:=Color(.148,.224,.048).lerp(Color(.46,.405,.144),rng.randf())
		blade(foot-side,0.,tint);blade(foot+side,0.,tint);blade(mid+side,.68,tint)
		blade(foot-side,0.,tint);blade(mid+side,.68,tint);blade(mid-side,.68,tint)
		blade(mid-side,.68,tint);blade(mid+side,.68,tint);blade(tip_at,1.,tint)
	return st.commit()

# Concentrate short-blade clusters in the sheltered hollow and in bare seams
# between the windward cushions. The existing trail mask presses their tips.
func verge(stage,area,cover,upper:bool)->int:
	var count:=0
	for i in (7700 if upper else 10600):
		var p:Vector2
		if upper:
			if i<4300:
				p=Vector2(rng.randf_range(307.,362.),rng.randf_range(-456.,-400.))
			else:
				p=Vector2(272.,-300.)+Vector2(rng.randfn(0.,8.5),rng.randfn(0.,7.4))
		else:
			p=Vector2(49.,-124.)+Vector2(rng.randf_range(-35.,35.),rng.randfn(0.,6.)).rotated(-.61)
			if glade(p)<.08:continue
		var uv:Vector2=(p-area.ORIGIN)*area.MASK_SCALE
		var idx:int=floori(uv.y)*area.MASK_W+floori(uv.x)
		var dist:float=area.mask[idx]/255.*area.MASK_SPAN
		if dist<.12:continue
		var patch:float=stage.terrain_noise.get_noise_2dv(p*3.7)
		if patch<-.45:continue
		var pos:Vector3=stage.at(p)
		var rise:=Vector3(pos.y-stage.ground_y(p+Vector2(.31,0)),.31,pos.y-stage.ground_y(p+Vector2(0,.31)))
		if rise.y/rise.length()<.62:continue
		var size:=Vector3(1.,1.15*smoothstep(.11,.92,dist),.85)*rng.randf_range(.81,1.46)
		size.y*=clampf(.89+patch,.32,1.42)
		if not upper:size.y*=maxf(.02,smoothstep(.32,.91,dist))
		var basis:=Basis(Quaternion(Vector3.UP,rise.normalized()))*Basis(Vector3.UP,rng.randf()*TAU)
		var tint:=Color(.63,1.03,.91).lerp(Color(.97,1.09,.79),clampf(.44+patch,0.,1.))
		cover.add(4,pos,basis.scaled_local(size),tint.darkened(rng.randf()*.31))
		count+=1
	return count

func scatter(stage,area,cover,meshes:Array,upper:bool)->int:
	rng.seed=97276 if upper else 24158
	meshes.append(mound(not upper))
	meshes.append(sward())
	var tips:=leaflets()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://ch01/landmarks/bough.gdshader")
	mat.set_shader_parameter("sprays",preload("res://ch01/landmarks/sprays.png"))
	mat.set_shader_parameter("season_tint",float(Scenario.trail.season-1))
	mat.set_shader_parameter("shrub",true)
	mat.set_shader_parameter("valley_foliage",not upper)
	area.woodland_materials.append(mat)
	tips.surface_set_material(0,mat)
	meshes.append(tips)
	var count:=0
	for i in (10700 if upper else 7400):
		var p:Vector2
		var scale_factor:float
		var grass:=not upper and i>=1640
		if upper:
			p=Vector2(rng.randf_range(222.,393.),rng.randf_range(-436.,-291.))
			# A contiguous mat along the curved shoulder. Keep open seams below it.
			if i>=8680:p=Vector2(rng.randf_range(309.,354.),rng.randf_range(-455.,-418.))
			elif i>=6300:p=Vector2(rng.randf_range(292.,360.),rng.randf_range(-421.,-370.))
			var patch:float=stage.terrain_noise.get_noise_2dv(p*1.72)
			var edge:=((p-Vector2(305.,-366.))/Vector2(87.,78.)).length()
			edge=minf(edge,((p-Vector2(330.,-429.))/Vector2(32.,27.)).length())
			if edge>1.+patch*.24 or patch<-.34 or p.y> -310. or stage.fjord(p):continue
			# A sinuous strip of finer turf splits the upper mat.
			var seam:=absf(p.y+427.+.37*(p.x-330.)+2.2*sin(p.x*.33))
			if p.y< -415. and seam<1.87+patch*2.3:continue
			scale_factor=rng.randf_range(.67,1.63)*clampf(1.+patch,.55,1.42)
		else:
			p=Vector2(rng.randf_range(13.,85.),rng.randf_range(-154.,-95.))
			if glade(p)<.12:continue
			var patch:float=stage.terrain_noise.get_noise_2dv(p*1.95)
			if not grass and patch<-.026:continue
			scale_factor=rng.randf_range(.56,1.38)
		var uv:Vector2=(p-area.ORIGIN)*area.MASK_SCALE
		var idx:int=floori(uv.y)*area.MASK_W+floori(uv.x)
		var dist:float=area.mask[idx]/255.*area.MASK_SPAN
		if dist<(.14 if grass else (.64 if upper else .89)):continue
		if not grass:scale_factor=minf(scale_factor,dist-.38)
		var pos:Vector3=stage.at(p)
		var up:=Vector3(pos.y-stage.ground_y(p+Vector2(.35,0)),.35,pos.y-stage.ground_y(p+Vector2(0,.35))).normalized()
		if up.y<.71:continue
		if not grass and up.y<.91:scale_factor*=.65
		var yaw:=rng.randf()*TAU if grass else rng.randf_range(-1.1,.27)
		var basis:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,yaw)
		var size:=Vector3(1.,rng.randf_range(.63,1.12),rng.randf_range(.58,.94))*scale_factor
		var tint:=Color(.91,1.02,.82).darkened(rng.randf_range(.03,.42))
		if upper:
			var fold:float=stage.terrain_noise.get_noise_2dv(p*2.7)
			size.y*=clampf(.71+fold,.38,1.13)
			size.z*=1.21
			tint*=Color(.74,.84,.96).lerp(Color(1.31,1.02,.83),clampf(.48+fold*1.18,0.,1.))
		elif not grass:
			size.x*=1.23
			size.y*=1.36
		if grass:
			size.y*=maxf(.02,smoothstep(.36,.95,dist))
			tint*=Color(.65,1.28,.73)
		if not grass:
			var sunward:=sin(p.x*.61+p.y*.83)+.57*cos(p.x*1.56-p.y*.64)
			size.y*=.93+.24*sunward
			tint*=Color(.63,.78,.81).lerp(Color(1.18,.96,.67),.5+.31*sunward)
		var root:=pos-Vector3.UP*(.029 if grass else .072)
		cover.add(0 if grass else 3,root,basis.scaled_local(size),tint)
		if not grass:cover.add(5,root,basis.scaled_local(size),tint)
		count+=1
	return count+verge(stage,area,cover,upper)
