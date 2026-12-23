extends RefCounted
# Separate visual layer, no player, terrain, actuator, or collision code.
const P := "res://ch01/landmarks/"
var prefabs:Dictionary={}
var groups:Dictionary={}
var rng:=RandomNumberGenerator.new()
var shade:=ShaderMaterial.new()
var spray:=ShaderMaterial.new()
var grove:Node3D
var shortcut:RefCounted

func _init(g:Node3D)->void:
	shortcut=g.shortcut
	grove=Node3D.new()
	grove.name="QinlingWoodlands"
	g.add_child(grove)
	rng.seed=97218
	shade.shader=preload("res://ch01/landmarks/timber.gdshader")
	g.highland.woodland_materials.append(shade)
	shade.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
	shade.set_shader_parameter("bank_roots",true)
	spray.shader=preload("res://ch01/landmarks/bough.gdshader")
	spray.set_shader_parameter("sprays",preload("res://ch01/landmarks/sprays.png"))
	spray.set_shader_parameter("valley_foliage",true)
	for id in ["rootplate","cup","ruin"]:
		var item:=MeshInstance3D.new()
		item.mesh=asset(id)
		item.name=id
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		grove.add_child(item)

func asset(key:String)->ArrayMesh:
	if not prefabs.has(key):
		var m:=preload("res://ch01/landmarks/Foliage.gd").branch_mesh(load(P+key+".res") as ArrayMesh,key)
		m.surface_set_material(0,shade)
		if m.get_surface_count()>1:m.surface_set_material(1,spray)
		prefabs[key]=m
	return prefabs[key]

func group(id:String,t:Transform3D,tint:Color)->void:
	var pos:=t.origin
	if shortcut.trim(id,Vector2(pos.x,pos.z)):return
	if id.begins_with("far") or id.begins_with("tree"):
		var warm:=clampf(.5+.5*sin(pos.x*.077+sin(pos.z*.034)*2.),0.,1.)
		tint*=Color("cedfd8").lerp(Color("ffe2bd"),warm)
	if not id.begins_with("tree") and not id.begins_with("far"):
		var p:=Vector2(pos.x,pos.z)
		var a:=Vector2(79,2)
		var b:=Vector2(28,-48)
		var f:=Vector2(17,-39)
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<2.95 and p.distance_to(a)<16.:return
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,f,b))<1.35 and p.distance_to(f)<10.:return
		if id=="bramble" and p.distance_to(Vector2(264,-83))<6. and pos.x<267.2:return
	var key:=id+"_"+str(floori(pos.x/48.))+"_"+str(floori(pos.z/48.))
	if not groups.has(key):groups[key]=[id,[],[]]
	groups[key][1].append(t)
	groups[key][2].append(tint)

# Keep the near side of the ravine open from the start and the first bend.
# Low foliage can frame the view, while full crowns resume on the far bank.
func open_view(p:Vector2)->bool:
	if p.y>99. or p.y<6. or p.x< -36. or p.x>12.:return false
	if p.y>49. and p.y<66. and p.x>1. and p.x<6.3:return true
	var t:=95.-p.y
	if p.x>1.-.08*t:return false
	return p.x> -3.8-1.54*t or (p.y>25. and p.y<82. and p.x< -6.)

func plant(pos:Vector3,kind:int,height:float,width:float,yaw:float,near:bool,solid:=false)->void:
	# Change the crown after placement. Keep the same RNG stream and trunk proxies.
	var p:=Vector2(pos.x,pos.z)
	var patch:=sin(p.x*.097)+.63*cos(p.y*.169)+.46*sin(p.dot(Vector2(.36,.21)))
	if p.distance_to(Vector2(264,-83))>23.:
		# Irregular oak, birch and fir stands follow the height of each bank.
		var grove_edge:=pos.y-9.*patch-5.*cos(p.y*.19+p.x*.14)
		kind=0 if grove_edge<48. else (1 if grove_edge<84. else 2)
		if kind!=2:
			height=minf(height,14.3)
			width*=1.08
	var value:=rng.randf_range(.69,1.22)
	var tint:=Color(value*rng.randf_range(.80,1.10),value*rng.randf_range(.90,1.08),value,1.)
	var id:=("tree"+str(kind)+str(rng.randi()%2)) if near else ("far"+str(kind)+"0")
	# The sunny clearing is fringed by young, uneven fir clumps. Leave
	# every solid trunk visible and consume the same random draws as before.
	var opening:=preload("res://ch01/env/Heath.gd").glade(p)
	if pos.y<40. and kind==0:
		# Cooler crowns on sheltered banks, ochre ones along the open lip.
		var shade_edge:=smoothstep(-1.,1.42,patch+.47*cos(p.x*1.03-p.y*.68))
		tint*=Color(.55,1.22,1.07).lerp(Color(1.19,1.07,.78),shade_edge)
		# The lower oak canopy spreads horizontally above the branches.
		if not solid:
			height*=.72+.16*shade_edge
			width*=1.16
	if opening>.46:
		if not solid and patch<1.18:return
		var k:=lerpf(1.,.38 if solid else .23,opening)
		height*=k
		width*=maxf(.49 if solid else .22,k)
		kind=2
		id="tree20" if near else "far20"
		tint*=Color(.86,1.13,.74)
	elif p.distance_to(Vector2(49,-124))<51. and sin(p.x*.51+p.y*.12)+cos(p.x*.19-p.y*.57)>.12:
		# Irregular dark fir stands behind the brighter larch edge.
		kind=2
		id="tree21" if near else "far20"
		height*=1.18
		tint*=Color(.86,.97,.76)
	var sc:=Vector3(width/.69,height/float([11.,12.,16.][kind]),width/.69)
	group(id,Transform3D(Basis(Vector3.UP,yaw).scaled_local(sc),pos),tint)

# Sample the measured length so short control segments at the entrance do
# not receive as many plants as a whole hillside elsewhere on the route.
func _beside(g,inner:float,outer:float)->Vector2:
	var chain:=rng.randf()*float(g.length[-1])
	var k:=maxi(1,g.length.bsearch(chain))
	var a:Vector2=g.p2(g.PATH[k-1])
	var b:Vector2=g.p2(g.PATH[k])
	var p:=a.lerp(b,inverse_lerp(g.length[k-1],g.length[k],chain))
	var across:=rng.randf_range(inner,outer)*(1. if rng.randf()<.5 else -1.)
	return p+a.direction_to(b).orthogonal()*across

func _valley(g)->void:
	# Low crowns in the incision, deeper closed stands on the opposite slope.
	# The outer strip follows the slope to the western edge of the height grid.
	var local:=RandomNumberGenerator.new()
	local.seed=632013
	for i in 680:
		var p:=Vector2(local.randf_range(-88.,-14.),local.randf_range(-94.,125.))
		var fold:float=g.terrain_noise.get_noise_2dv(p*.87)
		var hill:=smoothstep(26.,57.,-p.x+fold*11.)
		if local.randf()>.26+.55*hill+.37*fold:continue
		var height:=local.randf_range(4.3,8.8)*(1.+.59*hill)
		if open_view(p):
			height*=.57
			if g.ground_y(p)+height> -1.:continue
		var w:=local.randf_range(.49,.88)*(.7+.42*hill)
		var pose:=Basis(Vector3.UP,local.randf()*TAU).scaled_local(Vector3(w,height/11.,w))
		var warm:=smoothstep(-.44,.58,fold+.31*sin(p.y*.36))
		var id:="far10" if hill>.55 and warm>.73 else "far00"
		var tint:=Color(.58,.98,.78).lerp(Color(1.16,1.05,.89),warm)
		group(id,Transform3D(pose,g.at(p,-.08)),tint)
	# A broken stand of low, slanting broadleaves. Their stems start
	# below the lip with lateral branches reaching back over the verge.
	for row:Vector4 in [Vector4(-4.8,92.,.51,.25),Vector4(-5.6,91.,.29,.4),
			Vector4(-9.2,81.5,.39,.46),Vector4(-9.85,79.,.21,.47),Vector4(-6.8,70.,.17,.36),
			Vector4(-5.5,44.,.42,.29),Vector4(-6.3,43.,.29,.34),Vector4(9.2,36.,.48,-.26)]:
		var p:=Vector2(row.x,row.y)
		var pose:=Basis(Vector3.BACK,-row.w)*Basis(Vector3.UP,local.randf()*TAU)
		pose=pose.scaled_local(Vector3(row.z*1.08,row.z*.76,row.z*1.13))
		group("tree01",Transform3D(pose,g.at(p,-.09)),Color(.73,1.22,.88))

func _bank(g)->void:
	# The old wall had world-space vertices on the former flat road. Expose
	# chipped ledges in the uphill face instead. Each plate follows the bank.
	var detail:=preload("res://ch01/RootDetails.gd").new()
	detail.begin(g,78819)
	var local:=detail.rng
	for site:Vector2 in [Vector2(3.5,89.),Vector2(2.1,75.),Vector2(4.,66.),Vector2(8.8,33.),Vector2(9.8,18.)]:
		for j in 19:
			var p:=site+Vector2(local.randfn(0.,.98),local.randfn(0.,2.6))
			var gap:float=g.main_field(p).y
			if gap<1.65:continue
			var size:=local.randf_range(.85,2.4) if j<7 else local.randf_range(.16,.78)
			size=minf(size,gap-1.04)
			var foot:Vector3=g.at(p)
			var rise:=Vector3(g.ground_y(p-Vector2(.52,0.))-g.ground_y(p+Vector2(.52,0.)),1.04,
					g.ground_y(p-Vector2(0.,.52))-g.ground_y(p+Vector2(0.,.52))).normalized()
			var pose:=Basis(Quaternion(Vector3.UP,rise))*Basis(Vector3.UP,local.randf_range(-.51,-.14))
			var cap:=foot+rise*size*local.randf_range(.13,.31)
			detail.block(cap,Vector3(.74,.75,1.47)*size,pose,local.randf_range(.83,1.39))
			if j%4==0:detail.thicket(foot-Vector3.RIGHT*.38,local.randf_range(.7,1.32))
	# Press loose flakes into the ground near the exposed toes of the slabs.
	for site:Vector2 in [Vector2(1.8,91.),Vector2(.2,77.),Vector2(.18,69.),Vector2(4.,39.),Vector2(7.4,27.)]:
		for j in 59:
			var p:=site+Vector2(local.randfn(0.,.57),local.randfn(0.,1.8))
			var gap:float=g.main_field(p).y
			if gap<.35:continue
			var size:=.036+pow(local.randf(),2.)*.27*smoothstep(.37,1.33,gap)
			detail.stone(p,size,size*local.randf_range(.16,.4),local.randf_range(.67,1.43))
	detail.finish()

# The meadow ends at a broken fringe, not at the last flowering plant.
# Project clusters along the contour and keep all shoots below the tread.
func _meadow_fringe(g)->void:
	var local:=RandomNumberGenerator.new()
	local.seed=71205
	for i in 308:
		var p:=Vector2(local.randf_range(-6.,141.),local.randf_range(-207.,-75.))
		# The upper edge of the clearing folds over a steep, shaded bank.
		if i>=242:p=Vector2(local.randfn(78.,11.),local.randfn(-163.,5.))
		var patch:float=g.terrain_noise.get_noise_2dv(p*1.32)
		if g.field(p).y<8. or p.distance_to(g.LOG_P)<31. or patch<-.36:continue
		var dx:float=g.ground_y(p-Vector2.RIGHT)-g.ground_y(p+Vector2.RIGHT)
		var dz:float=g.ground_y(p-Vector2.DOWN)-g.ground_y(p+Vector2.DOWN)
		var slope:=Vector2(dx,dz)*.5
		var side:=slope.normalized().orthogonal()
		var stone:=slope.length()>.63+.24*patch
		for j in local.randi_range(4,10):
			var q:=p+side*local.randfn(0.,3.6)+Vector2(local.randfn(0.,1.6),local.randfn(0.,1.6))
			if g.field(q).y<5.1 or q.y< -219. or q.y> -72.:continue
			var opening:=preload("res://ch01/env/Heath.gd").glade(q)
			if opening>.42:continue
			var pose:=Basis(Vector3.UP,local.randf()*TAU)
			var tone:=local.randf_range(.68,1.13)
			var size:=local.randf_range(.73,1.47)
			if stone and j%3!=1 and (i<242 or j!=0):
				var normal:=Vector3(dx,2.,dz).normalized()
				pose=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,-side.angle()+local.randfn(0.,.32))
				var bulk:=Vector3(1.67,1.38,1.14)*size
				group("slab"+str(i%3),Transform3D(pose.scaled_local(bulk),g.at(q,-.14*size)),Color(1.38,1.36,1.34)*tone)
			elif j%3==0 and (not stone or i>=242):
				var h:=size*(.48+.22*patch)*(1.-opening)
				if i>=242:h*=.66
				var species:="far20" if g.ground_y(q)+patch*21.>44. else "far10"
				var scale_tree:=Vector3(1.39,1.,1.08)*h
				group(species,Transform3D(pose.scaled_local(scale_tree),g.at(q,-.21)),Color(.73,.98,.82)*tone)
			else:
				group("bramble",Transform3D(pose.scaled_local(Vector3(2.1,1.32,1.7)*size),g.at(q,-.08)),Color(.79,1.04,.69)*tone)

func scatter(g)->void:
	_valley(g)
	_bank(g)
	_meadow_fringe(g)
	# Local replanting avoids both trail surfaces, rootplate, and both sightlines.
	for i in 2800:
		var p:=_beside(g,3.1,21.)
		if open_view(p):continue
		var q:Vector3=g.main_field(p)
		if q.y<3.35 or g.seg(p,g.CAMP,g.EXIT).x<4.4 or p.distance_to(g.CAMP)<6.6 or p.distance_to(g.LOG_P)<6.5 or p.distance_to(g.LOOK)<5.:continue
		if g.seg(p,g.LOOK,g.LOG_P).x<6.4 or g.seg(p,g.FORK_A,g.LOG_P).x<4.4:continue
		if g.terrain_noise.get_noise_2dv(p*.63)<-.42:continue
		var kind:=0 if q.x<21. else (1 if q.x<65. else 2)
		if q.x>32. and q.x<84. and rng.randf()<.46:kind=2
		if rng.randf()>(.27 if kind!=2 else .48):continue
		var h:=rng.randf_range(8.3,13.7) if kind!=2 else rng.randf_range(13.8,21.5)
		plant(g.at(p),kind,h,rng.randf_range(.42,.96),rng.randf()*TAU,q.y<13.)
	# Framing trunks and irregular dark fir grove, positioned against sampled shelf.
	for v in [Vector2(-4.2,-5.7),Vector2(-3.6,-7.6),Vector2(-1.3,-7.3),Vector2(.3,-8.7),Vector2(2.8,-7.),Vector2(4.2,-6.9),Vector2(-4.4,-1.1),Vector2(5.9,3.5),Vector2(-4.8,4.3),Vector2(7.,6.8)]:
		plant(g.at(g.CAMP+v),2,rng.randf_range(16.5,21.),rng.randf_range(.72,1.04),rng.randf()*TAU,true)
	plant(g.at(g.LOOK+Vector2(-4.5,.078)),1,16.,.87,1.2,true)
	plant(g.at(Vector2(24.5,-53.5)),1,14.,.74,1.7,true)
	for i in 24000:
		var p:=_beside(g,.1,11.)
		if i%13==0:p=g.CAMP+Vector2(rng.randf_range(-6.,6.),rng.randf_range(-7.5,8.))
		if i%23==0:p=g.LOG_P+Vector2(rng.randf_range(-6.,6.),rng.randf_range(-7.,8.))
		if p.x> -1. and p.x<5.8 and p.y>50. and p.y<57.:continue
		var aux:Vector3=g.main_field(p)
		var d:=aux.y
		var dc:float=p.distance_to(g.CAMP)
		var at:Vector3=g.at(p)
		var dx:float=g.ground_y(p+Vector2(.17,0))-at.y
		var dz:float=g.ground_y(p+Vector2(0,.17))-at.y
		var up:=Vector3(-dx,.17,-dz).normalized()
		var rot:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng.randf()*TAU)
		var value:=rng.randf_range(.47,1.14)
		var tint:=Color(value,value,value*.96,1.)
		var s:=rng.randf_range(.26,1.12)
		var camp_lane:bool=(p.x>266.6 and p.x<271.6 and absf(p.y+83.)<5.45) or dc<3.2 or (p.x>=263. and p.x<270. and absf(p.y+83.)<1.5) or g.seg(p,g.CAMP_NE,g.EXIT).x<1.5
		if d<1.72 or camp_lane:
			if dc<5. and i%4==0 and up.y>.94:group("litter",Transform3D(rot.scaled_local(Vector3.ONE*s*.83),at),tint)
			if dc<5. and i%8==0:group("slab0",Transform3D(rot.scaled_local(Vector3.ONE*s*.16),at),tint)
			continue
		if p.y> -32. and p.x<24. and i%7==0:
			# Keep the west bank soft. Chips concentrate below the uphill slabs.
			if p.x<0. or g.terrain_noise.get_noise_2dv(p*4.)<.24:continue
			s*=.53
		if d>2.65 and i%7==0:
			group("slab"+str(i%3),Transform3D(rot.scaled_local(Vector3.ONE*s*rng.randf_range(.6,2.4)),at-up*.087*s),tint)
		elif i%8==1 and d>2.75 and up.y>.55:
			group("bramble",Transform3D(rot.scaled_local(Vector3.ONE*s*1.55),at),tint)
		elif i%7==2 and up.y>.93:
			group("litter",Transform3D(rot.scaled_local(Vector3.ONE*s),at),tint)
		elif up.y>.5 and g.terrain_noise.get_noise_2dv(p*4.)>-.16:
			group("tuft",Transform3D(rot.scaled_local(Vector3.ONE*s*.96),at),tint)
	# Uneven patch edges: seedlings in groups on both sides of the opening.
	var young:=RandomNumberGenerator.new()
	young.seed=51699
	for centre:Vector2 in [Vector2(35,-122),Vector2(42,-130),Vector2(56,-141),Vector2(59,-136),Vector2(62,-125),Vector2(53,-113),Vector2(39,-107),Vector2(25,-104)]:
		for j in 13:
			var p:=centre+Vector2(young.randfn(0.,2.),young.randfn(0.,1.65))
			if g.main_field(p).y<3.84:continue
			var h:=young.randf_range(1.54,5.09)
			var s:=h/14.
			var pose:=Basis(Vector3.UP,young.randf()*TAU).scaled_local(Vector3(s*1.18,s,s*1.18))
			group("tree2"+str(j%2),Transform3D(pose,g.at(p,-.08)),Color(1.17,1.57,.84).darkened(young.randf()*.19))
	for key in groups:
		var batch:Array=groups[key]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		# The wood shader tucks broad roots into steep banks.
		var is_tree:bool=batch[0].begins_with("tree") or batch[0].begins_with("far")
		mm.use_custom_data=is_tree
		mm.mesh=asset(batch[0])
		mm.instance_count=batch[1].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batch[1][i])
			mm.set_instance_color(i,batch[2][i])
			if is_tree:
				var origin:Vector3=batch[1][i].origin
				var p:=Vector2(origin.x,origin.z)
				if p.distance_to(g.CAMP)>23. and p.distance_to(g.EXIT)>27.:
					var dx:float=g.ground_y(p+Vector2(.5,0.))-g.ground_y(p-Vector2(.5,0.))
					var dz:float=g.ground_y(p+Vector2(0.,.5))-g.ground_y(p-Vector2(0.,.5))
					mm.set_instance_custom_data(i,Color(Vector2(dx,dz).length(),0.,1.,1.))
		g.highland.contact(batch[0],batch[1])
		var node:=MultiMeshInstance3D.new()
		node.name=key
		node.multimesh=mm
		node.visibility_range_end=225. if is_tree else 95.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if (is_tree and not batch[0].begins_with("far")) or batch[0].begins_with("slab") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grove.add_child(node)
	g.highland.finish_contact()
	print("WOODLANDS groups=",groups.size()," prefab_count=",prefabs.size())
