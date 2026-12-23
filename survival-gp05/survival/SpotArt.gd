extends RefCounted

# One indexed mesh per find. Pickable fruit has its own visibility switch.
# UV2.x is the material slot in SpotArt.gdshader. UV2.y carries local detail.
enum { WOOD, LEAF, FRUIT, CAP, GILL, ROCK, WATER, CLOTH, TAPE, TIN, FILM }
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const PALE:=Color("ffedc7")
const INK:=Color("292b2b")
const RIM:=Color("d4dbd9")

var root:Node3D
var rng:=RandomNumberGenerator.new()
var tool:=SurfaceTool.new()
var count:=0
var facing:=Basis.IDENTITY
var surface:ShaderMaterial

func _init(anchor:Node3D,season:int)->void:
	root=anchor
	rng.seed=String(root.name).hash()
	var w:Variant=root.get_parent()
	var p:=Vector2(root.position.x,root.position.z)
	# Present the details to the path, without moving the interaction origin.
	var e:=Vector2(.1,0.)
	var n:=Vector2(0.,.1)
	var toward:=Vector3(w.field(p-e).y-w.field(p+e).y,0.,w.field(p-n).y-w.field(p+n).y)
	var axis:=root.basis.inverse()*toward
	facing=Basis(U,atan2(axis.x,axis.z)+rng.randf_range(-.24,.24))
	const SHADER=preload("res://survival/SpotArt.gdshader")
	for mat:ShaderMaterial in w.highland.woodland_materials:
		if mat.shader==SHADER:
			surface=mat
			break
	if not surface:
		surface=ShaderMaterial.new()
		surface.shader=SHADER
		surface.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
		surface.set_shader_parameter("lichen",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
		surface.set_shader_parameter("season_tint",float(season-1))
		w.highland.woodland_materials.append(surface)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func _ground(x:float,z:float)->Vector3:
	# Sampling the actual triangle also seats objects across a change of slope.
	var at:=root.transform*(facing*Vector3(x,0.,z))
	at.y=root.get_parent().ground_y(Vector2(at.x,at.z))
	return facing.inverse()*(root.transform.affine_inverse()*at)

func _v(p:Vector3,c:Color,slot:int,uv:=Vector2.ZERO,detail:=0.)->void:
	tool.set_color(c)
	tool.set_uv(uv)
	tool.set_uv2(Vector2(slot,detail))
	tool.add_vertex(facing*p)
	count+=1

func _join(width:int,closed:=true)->void:
	var base:=count-width*2
	for i in (width if closed else width-1):
		var a:=base+i
		var b:=base+(i+1)%width
		for k:int in [a,b,a+width,b,b+width,a+width]:tool.add_index(k)

func _finish(label:String)->MeshInstance3D:
	tool.generate_normals()
	var mesh:=MeshInstance3D.new()
	mesh.name=label
	mesh.mesh=tool.commit()
	mesh.material_override=surface
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mesh.visibility_range_end=48.
	mesh.visibility_range_end_margin=5.
	root.add_child(mesh)
	tool.clear()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	count=0
	return mesh

# The forest shadow map cannot resolve contact under a stem or a thin wrapper.
func _contact(patches:Array)->void:
	for patch in patches:
		var axes:Vector2=patch[1]
		for j in 5:
			var t:float=[.01,.31,.57,.76,1.][j]
			for i in 16:
				var v:Vector2=patch[0]+(Vector2.from_angle(TAU*i/16.)*axes*t).rotated(patch[2])
				var tint:=Color(.024,.018,.011,.56*(1.-smoothstep(.15,1.,t)))
				_v(_ground(v.x,v.y)+U*.003,tint,WOOD)
			if j>0:_join(16)
	var shade:=_finish("Contact")
	var m:=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	shade.material_override=m
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.visibility_range_end=9.
	shade.visibility_range_end_margin=1.

func _line(a:Vector3,b:Vector3,r:float,c:Color,tip:float=-1.,slot:=WOOD)->void:
	var rot:=Quaternion(U,(b-a).normalized())
	for j in 2:
		for i in 6:
			var t:=i*TAU/6.
			var delta:=rot*Vector3(cos(t),0.,sin(t))
			_v((a if j==0 else b)+delta*(r if j==0 or tip<0. else tip),c,slot)
	_join(6)

func _band(path:Array,width:Vector3,c:Color,slot:=TAPE)->void:
	for i in path.size():
		var pt:Vector3=path[i]
		_v(pt-width*.5,c,slot,Vector2(0,i))
		_v(pt+width*.5,c,slot,Vector2(1,i))
		if i>0:_join(2,false)

func _leaf(a:Vector3,d:Vector3,w:float,c:Color)->void:
	var side:=d.cross(U).normalized()*w
	for j in 11:
		var t:=j*.1
		var mid:=a+d*t+U*(sin(PI*t)*w*.59)
		var spread:=side*(.024+pow(sin(PI*t),.84)*(1. if j%2 else .77))
		var bend:=U*(w*.21*sin(PI*t))
		_v(mid-spread+bend,c.darkened(.16),LEAF,Vector2(-1,t))
		_v(mid,c,LEAF,Vector2(0,t))
		_v(mid+spread+bend,c.darkened(.08),LEAF,Vector2(1,t))
		if j>0:_join(3,false)

func _fruit(center:Vector3,r:float,c:Color)->void:
	# Tapered drupelet rows around a common core. The calyx stays on the cane.
	for j in 10:
		var t:=(float(j)+.07)/9.14
		for i in 20:
			var a:=TAU*(i+.23*j)/20.
			var knot:=1. if (i%2==1 and j%2==1) else (.76 if i%2==0 and j%2==0 else .87)
			var radius:=r*(.72+.33*t)*pow(sin(t*PI),.46)*knot
			_v(center+Vector3(radius*cos(a),r*(t-.5)*2.31,radius*sin(a)),c*(.54+.52*knot*knot),FRUIT,Vector2(a,t))
		if j>0:_join(20)

func berry(used:bool)->void:
	var fruit:Array=[]
	# Compound leaves along bowed, thorny shoots, fruit on pendant laterals.
	for i in 8:
		var a:=i*2.4+rng.randf_range(-.22,.22)
		var d:=Vector3(cos(a),0.,sin(a))
		var side:=d.cross(U)
		var foot:=_ground(d.x*.09,d.z*.09)-U*.065
		var h:=rng.randf_range(.41,.63)+(.12 if i%3==0 else 0.)
		var reach:=.39-(h-.4)*.48
		var prev:=foot
		for j in range(1,7):
			var t:=j/6.
			var pt:=foot+U*h*sin(1.85*t)+d*(reach*t*t)+side*(.023*sin(6.*t+a))
			_line(prev,pt,.0085-.005*t,Color("885836"),.0075-.005*t)
			prev=pt
			if j==1:
				_leaf(pt,d*.13+side*.055-U*.024,.039,Color("566c2b"))
				continue
			var out:=(side*(-1. if j%2 else 1.)+d*.71).normalized()
			var bud:=pt+out*.048+U*.02
			_line(pt,bud,.0028,Color("879045"),.0017)
			var c:=Color("416233").lerp(Color("99ad48"),rng.randf()*.62+.24*t)
			var tip:=out*.128+U*rng.randf_range(-.076,.067)
			_leaf(bud,tip,.049,c)
			for k:float in [-1.,1.]:
				_leaf(bud,tip.rotated(U,k*1.09)*.76-U*.024,.035,c.darkened(.11))
			if j!=6 and not (j==4 and d.z>.05):continue
			var end:=pt+d*.091+U*.012
			_line(pt,end,.003,Color("9f944b"),.002)
			for k in (3 if j==6 else 2):
				var neck:=end+side*((k-1)*.052)+d*(.027+.03*(k%2))-U*(.024+.043*(k%2))
				_line(end,neck,.0023,Color("829241"),.0018)
				var radius:=rng.randf_range(.023,.032)
				for l in 3:
					_leaf(neck,d.rotated(U,l*TAU/3.)*.022-U*.011,.007,c)
				fruit.append([neck-U*radius,radius,Color("c01631").lerp(Color("ff4836"),rng.randf())])
	_finish("Bramble")
	_contact([[Vector2.ZERO,Vector2(.31,.27),0.]])
	for f in fruit:_fruit(f[0],f[1],f[2])
	_finish("Berries").visible=not used

func _cap_pt(r:float,a:float,rise:float)->Vector3:
	var rim:=1.+.043*sin(3.*a)+.039*cos(5.*a+.41)+.017*sin(9.*a)
	return Vector3(r*rim*cos(a),rise*sqrt(maxf(0.,1.-r*r))+r*r*(.066*cos(3.*a+.43)+.031*sin(7.*a)),r*rim*sin(a))

func _fungus(base:Vector3,h:float,r:float,rise:float,tilt:float)->void:
	var rot:=Basis(Z,tilt)*Basis(X,rng.randf_range(-.16,.16))
	var center:=base+rot*U*h
	var cream:=Color("ffecc5")
	var red:=Color("ce2015").lerp(Color("ff531a"),rng.randf()*.6)
	# Bulbous foot, narrowing stipe and a thin, flared skirt below the gills.
	var stem:=[[-.18,.22],[.04,.30],[.18,.22],[.62,.15],[.59,.34],[.72,.19],[.78,.14],[1.,.17]]
	for j in stem.size():
		var t:float=stem[j][0]
		for i in 16:
			var a:=i*TAU/16.
			var k:float=stem[j][1]*(1.+.075*sin(5.*a+t))
			var offset:=Vector3(cos(a)*k+.099*sin(t*PI),0.,sin(a)*k)
			_v(base+rot*(U*h*t+r*offset),cream*(.51+.45*sin(2.8*t)),GILL,Vector2(a,t))
		if j>0:_join(16)
	for j in 3:
		var s:float=[.12,.64,.979][j]
		for i in 72:
			var a:=i*TAU/72.
			var p:=_cap_pt(s,a,0.)-U*((1.-s)*.14+.026*(i%2))
			_v(center+rot*p*r,cream*(.97-.24*(i%2)),GILL,Vector2(a,s))
		if j>0:_join(72)
	for j in 9:
		var s:=cos(.001+1.568*j/8.)
		for i in 40:
			var a:=i*TAU/40.
			var p:=_cap_pt(s,a,rise)
			if j==0:p.y-=.066
			var c:=red.lerp(Color("ffab42"),.55*pow(s,9.)).darkened(.17*(1.-s))
			_v(center+rot*p*r,c,CAP,Vector2(p.x,p.z))
		if j>0:_join(40)
	# Irregular flecks follow the cap, including its tilted outer rim.
	for i in 34:
		var a:=i*2.4+rng.randf_range(-.12,.12)
		var s:=.93*sqrt((i+.28)/34.)
		var pos:=Vector2.from_angle(a)*s
		var scale:=rng.randf_range(.032,.097)*(1.-s*.25)
		for j in 2:
			for k in 6:
				var q:=pos+Vector2.from_angle(k*TAU/6.+a)*scale*rng.randf_range(.71,1.17)*(.95 if j==0 else .001)
				var v:=_cap_pt(q.length(),q.angle(),rise)+U*(.008+.024*j)
				_v(center+rot*v*r,PALE,GILL)
			if j>0:_join(6)

func mushroom()->void:
	_fungus(_ground(-.062,-.018)-U*.012,.215,.125,.54,.135)
	_fungus(_ground(.139,.065)-U*.014,.135,.086,.8,-.20)
	_fungus(_ground(-.124,.137)-U*.012,.083,.063,.99,.21)
	_finish("FlyAgarics")
	_contact([[Vector2(-.062,-.018),Vector2(.17,.15),0.],[Vector2(.139,.065),Vector2(.11,.098),0.],[Vector2(-.124,.137),Vector2(.085,.076),0.]])

func _rock(at:Vector3,size:Vector3,shade:Color)->void:
	var phase:=rng.randf()*TAU
	var slant:=rng.randf_range(-.24,.24)
	# Offset fracture planes, with the bottom embedded into the ground.
	for j in 4:
		for i in 9:
			var a:=TAU*i/9.+phase
			var scale:float=[.77,1.,.91,.56][j]*(1.+.14*sin(4.*a+phase)+.12*cos(3.*a))
			var height:float=[-.55,.18,.76,.96][j]+.07*sin(3.*a)+slant*cos(a)
			var p:=Vector3(cos(a)*scale+slant*height,height,sin(a)*scale)*size
			_v(at+p,shade*(.66+j*.12),ROCK,Vector2.ZERO,clampf(height,0.,1.))
		if j>0:_join(9)
	var first:=count-9
	for i in range(1,8):
		for k:int in [first,first+i,first+i+1]:tool.add_index(k)

func _bank(t:float)->Vector2:
	return Vector2(.08*sin(t*6.-.6)+.032*sin(t*13.),-.51+1.23*t)

func _width(t:float)->float:
	return .061+.249*exp(-31.*(t-.55)*(t-.55))+.038*sin(t*14.)+.028*t

func spring()->void:
	# Orient the channel down the fall line. On shallow ground the outlet
	# faces the path. Each bank samples the ground under its own stones.
	var slope:=facing.inverse()*root.basis.inverse()*Vector3.DOWN
	if Vector2(slope.x,slope.z).length()>.09:
		# A diagonal run still drains downhill when seen from above the lip.
		var angle:=atan2(slope.x,slope.z)
		facing=facing*Basis(U,clampf(angle,-1.89,1.89))
	var source:=_bank(0.)
	for side:float in [-1.,1.]:
		var x:=source.x+.24*side
		_rock(_ground(x,-.48),Vector3(.233,.315+side*.065,.26),Color("999b86"))
		_rock(_ground(x*1.54,-.325),Vector3(.235,.173,.192),Color("7f8364"))
		for i in 11:
			var t:float=(i+rng.randf_range(.6,1.25))/12.
			var pt:=_bank(t)
			var r:=rng.randf_range(.044,.163)
			var bank:=pt.x+side*(_width(t)+r*.52)
			var at:=_ground(bank,pt.y)
			var c:=Color("71805b").lerp(Color("adb2a8"),rng.randf())
			_rock(at,Vector3(r,r*rng.randf_range(.42,1.26),r*1.22),c)
			for k in 3:
				var chip:=_ground(bank+side*rng.randf_range(-.063,.15),pt.y+rng.randf_range(-.12,.12))
				_rock(chip,Vector3(.047,.036,.066)*rng.randf_range(.34,1.2),c)
			if i%2==0:
				var tufts:=_ground(bank+side*r,pt.y)
				for k in 6:
					var tip:=Vector3(rng.randf_range(-.066,.066),rng.randf_range(.063,.20),rng.randf_range(-.096,.096))
					_leaf(tufts-U*.016,tip,.005,Color("909447"))
	_rock(_ground(source.x,-.64),Vector3(.24,.278,.14),Color("828374"))
	# Let the runnel disappear beneath gravel instead of ending on bare grass.
	var outlet:=_bank(.956)
	_rock(_ground(outlet.x+.044,outlet.y),Vector3(.11,.067,.096),Color("727864"))
	_rock(_ground(outlet.x-.092,outlet.y+.044),Vector3(.082,.043,.072),Color("949387"))
	for i in 11:
		var chip:=_ground(outlet.x+rng.randf_range(-.15,.14),outlet.y+rng.randf_range(-.034,.18))
		_rock(chip,Vector3(.043,.026,.051)*rng.randf_range(.41,1.14),Color("81816e"))
	# Narrow lip, short cascade, broken shallows. No changes to the terrain.
	for i in 41:
		var t:=i/40.
		var pt:=_bank(t)
		var lip:=.227*(1.-smoothstep(.028,.23,t))
		for j in 13:
			var u:=(j-6.)/6.
			var edge:=_width(t)*(1.+.12*sin(29.*t+signf(u)*2.))*(1.-.74*smoothstep(.84,1.,t))
			var at:=_ground(pt.x+u*edge,pt.y)
			var y:=.032+lip-.038*pow(absf(u),4.)-.058*smoothstep(.91,1.,t)
			_v(at+U*y,Color("598f91"),WATER,Vector2(u,t),lip)
		if i>0:_join(13,false)
	_finish("Seep")

func _can(base:Vector3,rot:Basis)->void:
	# A buckled waist, double rolled rims and a recessed aluminium top.
	var profile:=[[-.081,.003],[-.081,.033],[-.077,.037],[-.07,.037],[-.064,.043],
		[-.038,.043],[-.014,.041],[.002,.038],[.02,.043],[.063,.043],
		[.073,.035],[.077,.037],[.081,.037],[.081,.033],[.078,.032],[.078,.001]]
	for j in profile.size():
		var y:float=profile[j][0]
		var print_area:=j>=3 and j<=10
		for i in 36:
			var a:=TAU*i/36.
			var pinch:=exp(-pow((y+.009+.012*cos(a))/.023,2.))
			var r:float=profile[j][1]*(1.-pinch*(.26+.20*cos(a*2.+.35)+.077*sin(a*7.)))
			var pt:=Vector3(cos(a)*r,y,sin(a)*r*.87+.005*pinch)
			_v(base+rot*pt,Color("2886a8") if print_area else RIM,TIN,Vector2(a,y),float(print_area))
		if j>0:_join(36)
	for j in 2:
		var origin:=base+rot*Vector3(0.,.079+.003*j,.013-.018*j)
		for k in 2:
			for i in 18:
				var t:=TAU*i/18.
				var p:=Vector3(cos(t)*.009,0.,sin(t)*.013)
				_v(origin+rot*p*(1. if k==0 else (.01 if j==0 else .55)),INK if j==0 else RIM,TIN)
			if k>0:_join(18)

func _wrapper(at:Vector3,angle:float,size:Vector2,c:Color)->void:
	var rot:=Basis(U,angle)
	var phase:=rng.randf()*TAU
	for j in 19:
		var t:=j/18.
		for i in 21:
			var u:=(i-10.)/10.
			var fold:=.0033*sin(19.*u+4.*t+phase)+.0042*cos(8.*u-14.*t)
			var end:=maxf(0.,1.-minf(t,1.-t)*8.)
			var h:=.005+fold+.04*pow(1.-u*u,.62)*sin(PI*t)+.013*end*(1.+u*signf(t-.5))
			var pt:=at+rot*Vector3(size.x*u*.5,0.,size.y*(t-.5)+.006*sin(u*4.)+.003*end*(i%2))
			_v(_ground(pt.x,pt.z)+U*h,c*(.89+fold*24.),FILM,Vector2(u,t))
		if j>0:_join(21,false)

func lnt_trash()->void:
	var rot:=Basis(U,.71)*Basis(X,1.29)
	var packet:=Vector2(-.095,-.131) if root.name=="LntTrash_ch01_entry" else Vector2(.092,-.022)
	_can(_ground(-.13,.058)+U*.053,rot)
	_wrapper(_ground(packet.x,packet.y),-.64,Vector2(.155,.219),Color("ff8624"))
	_wrapper(_ground(.014,.164),1.36,Vector2(.074,.144),Color("e7ddbc"))
	_finish("SpentPackaging")
	_contact([[Vector2(-.13,.058),Vector2(.073,.13),-.71],[packet,Vector2(.114,.16),.64],[Vector2(.014,.164),Vector2(.061,.105),-1.36]])

func _squash(v:float)->float:
	return signf(v)*pow(absf(v),.68)

func _pack(u:float,a:float)->Vector3:
	var width:=.99-.25*smoothstep(.78,1.,absf(u))-.08*u
	var crease:=.031*sin(22.*u+3.*sin(3.*a))+.019*sin(41.*u-7.*a)
	var squeeze:=.073*exp(-pow((absf(u)-.56)*14.,2.))
	var r:=width*(1.+crease-squeeze)
	var x:=.291*u+.007*sin(6.*a+u)
	var z:=.168*_squash(cos(a))*r
	var y:=.119+.133*_squash(sin(a))*r
	return Vector3(x,y,z)

func _seam(u:float,offset:float,r:float,c:Color)->void:
	var prev:=_pack(u,0.)+Z*offset
	for i in range(1,25):
		var a:=i*TAU/24.
		var pt:=_pack(u,a)+Vector3(0.,sin(a),cos(a))*offset
		_line(prev,pt,r,c)
		prev=pt

func _web(u:float)->void:
	var path:Array[Vector3]=[]
	for i in range(-2,28):
		var a:=i*PI/24.
		path.append(_pack(u,a)+Vector3(0.,sin(a),cos(a))*.015)
	_band(path,X*.034,INK)
	for side:float in [-1.,1.]:
		var sewn:Array=[]
		for pt:Vector3 in path:sewn.append(pt+X*side*.012+(pt-U*.119).normalized()*.0009)
		_band(sewn,X*.0018,Color("777365"))
	var mid:Vector3=path[9]+Vector3(0.,.008,.008)
	var along:=(path[10]-path[8]).normalized()
	for k:float in [-1.,1.]:
		var edge:=mid+X*.022*k
		_line(edge-along*.034,edge+along*.034,.005,INK)
	for k:float in [-1.,-.38,.34,1.]:
		var bar:=mid+along*.032*k
		_line(bar-X*.022,bar+X*.022,.005,Color("373d40"))
	_band([mid-along*.013,mid+along*.013],X*.034,Color("737879"),TIN)
	_band([mid-along*.036,mid-along*.074+Z*.022,mid-along*.114+Z*.046-U*.009],X*.027,Color("383a37"))

func stash()->void:
	# A soft trail roll with an abrasion boot, taped zip and compression straps.
	var dye:=Color("db5d22").lerp(Color("e49335"),rng.randf()*.56)
	for j in 43:
		var u:=(j-21.)/21.
		for i in 48:
			var a:=TAU*i/48.
			var pt:=_pack(u,a)
			var cloth:=dye if absf(u)<.85 and pt.y>.043 else Color("3d4544")
			var shade:=.66+.34*smoothstep(.022,.141,pt.y)+.048*sin(7.*a+21.*u)
			_v(pt,cloth*shade,CLOTH,Vector2(u,a))
		if j>0:_join(48)
	for s:float in [-1.,1.]:
		for j in 5:
			for i in 48:
				var a:=TAU*i/48.
				var p:=_pack(s,a).lerp(Vector3(s*.307,.126,0.),j*.249)
				p.x+=.006*sin(j*.8)*cos(7.*a)
				_v(p,Color("404749"),CLOTH)
			if j>0:_join(48)
		_seam(s*.864,.004,.005,Color("242c2b"))
		_seam(s*.815,.002,.002,Color("ffc67c"))
		_web(s*.56)
	var zip:Array=[]
	var lip:Array=[]
	for j in 23:
		var u:=(j-11.)*.04
		zip.append(_pack(u,.57)+Vector3(0.,.008,.009))
		lip.append(_pack(u,.73)+Vector3(0.,.011,.012))
	_band(zip,Vector3(0.,.018,-.012),INK)
	_band(lip,Vector3(0.,.012,-.009),Color("f79748"))
	var tab:Vector3=zip[5]+Z*.009
	_line(tab-X*.008,tab+X*.018,.008,RIM,-1.,TIN)
	for s:float in [-1.,1.]:_line(tab+X*.007*s,tab+Z*.044-U*.052+X*.019,.003,INK)
	var handle:Array=[_pack(-.33,1.83),Vector3(-.078,.302,-.054),Vector3(-.033,.326,-.046),Vector3(.062,.315,-.052),_pack(.35,1.83)]
	_band(handle,Z*.032,INK)
	_band([handle[1]+U*.003,handle[2]+U*.003,handle[3]+U*.003],Z*.023,Color("5c605b"))
	var tag:=Vector3(.058,.263,.063)
	_band([tag-X*.049,tag+X*.049],Z*.052,Color("433f35"))
	for i in 3:
		var peak:=tag+X*(i-1)*.023+U*.002
		_band([peak-X*.016+Z*.011,peak-Z*.012,peak+X*.016+Z*.011],Z*.007,PALE)
	_finish("TrailRoll")
	_contact([[Vector2.ZERO,Vector2(.436,.245),0.]])
