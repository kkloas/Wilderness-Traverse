extends RefCounted
# Joints are cut explicitly into the faceted rings; the ground and rocks share one height survey.
var rng:=RandomNumberGenerator.new()
var shafts:=FastNoiseLite.new()
var blades:=ArrayMesh.new()
var verge:=ArrayMesh.new()
var stones:Array[ArrayMesh]=[]
var crags:Array[ArrayMesh]=[]
var shelf:=ArrayMesh.new()
var stage
var inst:Dictionary={}
var colors:Dictionary={}
var support:=StaticBody3D.new()
var weather
var tufts:=0
var extended_sedge:=false
const GRASS_REACH:=58.
var fragments:=0
var started:=0

func put(st:SurfaceTool,p:Vector3,n:Vector3,t:float,s:float=0.)->void:
	st.set_normal(n)
	st.set_uv(Vector2(t,s))
	st.add_vertex(p)

func tuft()->ArrayMesh:
	var st:=SurfaceTool.new()
	var detail:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	detail.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Six random values per blade keep the rest of the survey on its original seed.
	for i in 21:
		var theta:=i*2.4+rng.randf()*1.45
		var f:=Vector3(cos(theta),0.,sin(theta))
		var b:=f*sqrt(rng.randf())*.124-Vector3.UP*.026
		var k:=Vector3(f.z,0.,-f.x)*rng.randf_range(.0048,.0102)
		var h:=rng.randf_range(.305,.514)
		var reach:=rng.randf_range(.11,.335)
		var q:=rng.randf_range(.01,.99)
		if i==0:
			h+=.087;reach*=.53;k*=.64;q=1.75
		elif i>=13:
			h*=.69;reach*=.85
		var steps:=4 if i<6 else (3 if i<13 else 2)
		blade(detail,b,k,f*reach,h,q,steps)
		blade(st,b,k*1.12,f*reach,h,q,2 if i<9 else 1)
	detail.set_material(weather.grass)
	detail.index()
	verge=detail.commit()
	st.set_material(weather.grass)
	st.index()
	return st.commit()

func blade(st:SurfaceTool,root:Vector3,width:Vector3,reach:Vector3,h:float,q:float,steps:int)->void:
	var y:=Vector3.UP
	var arch:=.24+reach.length()*1.73
	var a:=root;var u:=width*.83
	var lo:=0.
	for j in range(1,steps+1):
		var t:=float(j)/steps
		var b:=root+y*h*t*(1.+arch*(1.-t))+reach*t*(.22+.78*t)
		var v:=width.rotated(y,(fmod(q,1.)-.5)*1.65*t)*(1.-.76*t*t)
		var hi:=t*(.74 if h<.30 else 1.)
		_blade_edge(st,a,-u,-q,lo)
		_blade_edge(st,a,u,q,lo)
		if j==steps:
			_blade_edge(st,b,Vector3.ZERO,q,hi)
		else:
			_blade_edge(st,b,v,q,hi)
			_blade_edge(st,a,-u,-q,lo)
			_blade_edge(st,b,v,q,hi)
			_blade_edge(st,b,-v,-q,hi)
		a=b;u=v;lo=hi

func _blade_edge(st:SurfaceTool,center:Vector3,edge:Vector3,q:float,t:float)->void:
	if extended_sedge:st.set_uv2(Vector2(edge.x,edge.z))
	put(st,center+edge,Vector3.UP,q,t)

func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,shade:=Vector3.ONE)->void:
	var normal:=(c-a).cross(b-a).normalized()
	var points:=[a,b,c]
	for j in 3:
		var q:Vector3=points[j]
		var rounded:=normal.lerp(q.normalized(),.17).normalized()
		put(st,q,rounded,q.y*2.,shade[j])

# The single overhanging slab is seen from below at arm's length. Shared
# edges use the very same midpoint displacement, including across hard normals.
func worn_edge(a:Vector3,b:Vector3)->Vector3:
	var mid:=(a+b)*.5
	var wear:=sin(mid.dot(Vector3(37.,16.,24.)))*cos(mid.dot(Vector3(29.,31.,-18.)))
	return mid+mid.normalized()*wear*minf(.043,a.distance_to(b)*.19)

func erode(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,shade:Vector3,depth:int)->void:
	if depth==0:
		tri(st,a,b,c,shade)
		return
	var ab:=worn_edge(a,b);var bc:=worn_edge(b,c);var ca:=worn_edge(c,a)
	var s:=(shade+Vector3(shade.y,shade.z,shade.x))*.5
	erode(st,a,ab,ca,Vector3(shade.x,s.x,s.z),depth-1)
	erode(st,ab,b,bc,Vector3(s.x,shade.y,s.y),depth-1)
	erode(st,ca,bc,c,Vector3(s.z,s.y,shade.z),depth-1)
	erode(st,ab,bc,ca,s,depth-1)

func overhang(source:ArrayMesh)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrays:=source.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	for i in range(0,points.size(),3):
		var shade:=Vector3.ONE
		for k in 3:
			# This underside has no ground contact.
			shade[k]=uv[i+k].y*lerpf(1.83,1.,smoothstep(-.86,.37,uv[i+k].x))
		erode(st,points[i],points[i+1],points[i+2],shade,2)
	st.set_material(weather.rock)
	return st.commit()

# Reuse the original stone footprint. Only the landmark batch needs a chipped
# shoulder, a recessed joint and a closed underside on projecting ledges.
func crag(ps:PackedVector3Array,n:int,id:int)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chips:=RandomNumberGenerator.new()
	chips.seed=1507+id
	var ring:=PackedVector3Array()
	var crown:=Vector3(.067,.455,-.043)
	for i in n:
		var a:=i*3;var b:=((i+1)%n)*3
		for t:float in [0.,chips.randf_range(.31,.73)]:
			var foot:=ps[a].lerp(ps[b],t)
			var edge:=ps[a+1].lerp(ps[b+1],t)
			var cap:=ps[a+2].lerp(ps[b+2],t)
			var side:=Vector3(edge.x,0.,edge.z).normalized()
			var chip:=chips.randf_range(-.068,.039)
			var split:=chips.randf_range(.012,.089)
			var lip:=edge.lerp(cap,.28)+side*chip
			ring.append(foot+side*(chip-.077)+Vector3.UP*(.035+chip))
			ring.append(foot.lerp(edge,.31)+side*(chip+.042))
			ring.append(foot.lerp(edge,.72)+side*(chip+.067))
			ring.append(edge+side*(chip-split))
			ring.append(lip+side*split*.50)
			ring.append(lip.lerp(cap,.78)+side*chips.randf_range(.008,.068))
			ring.append(cap.lerp(crown,.18)+Vector3.UP*chips.randf_range(-.033,.031))
	var shade:=[.76,.96,1.,.54,1.06,1.,1.04]
	var levels:=shade.size()
	for i in n*2:
		var a:=i*levels;var b:=((i+1)%(n*2))*levels
		for j in levels-1:
			var u:float=shade[j];var v:float=shade[j+1]
			tri(st,ring[a+j],ring[b+j],ring[b+j+1],Vector3(u,u,v))
			tri(st,ring[a+j],ring[b+j+1],ring[a+j+1],Vector3(u,v,v))
		tri(st,ring[a+levels-1],ring[b+levels-1],crown)
		tri(st,ring[b],ring[a],Vector3(0.,-.59,0.),Vector3.ONE*.76)
	st.set_material(weather.rock)
	return st.commit()

func jointed(id:int)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ps:=PackedVector3Array()
	var n:=6+(id%4)
	var offset:=rng.randf()*.32
	var slope:=rng.randf_range(-.28,.25)
	var cut:=.62+.17*cos(id*2.69)
	var crown:=Vector3(.097*sin(id*2.),.367+.037*sin(id*2.4),-.076*cos(id*2.))
	for i in n:
		var theta:float=TAU*i/n+offset+rng.randf_range(-.081,.081)
		var x:=cos(theta);var z:=sin(theta)
		var v:=Vector3(signf(x)*pow(absf(x),cut),0.,signf(z)*pow(absf(z),cut))*.5
		var corner:=v*rng.randf_range(.79,1.13)
		var dip:=slope*x*.77+.084*sin(theta*2.+float(id))
		ps.append(corner*.86-Vector3.UP*.59)
		ps.append(corner*1.03+Vector3.UP*(rng.randf_range(-.11,.18)+dip*.68))
		ps.append(corner*rng.randf_range(.62,1.02)+Vector3(.062*sin(id*2.),.348+dip+rng.randf_range(-.055,.071),-.055*cos(id*2.)))
	crags.append(crag(ps,n,id))
	for i in n:
		var a:=i*3;var b:=((i+1)%n)*3
		for k in 2:
			tri(st,ps[a+k],ps[b+k],ps[b+k+1])
			tri(st,ps[a+k],ps[b+k+1],ps[a+k+1])
		tri(st,ps[a+2],ps[b+2],crown)
	st.set_material(weather.rock)
	return st.commit()

# Small ground shadows on the same terrain as the geometry. The immutable
# single-channel map also works on renderers without screen-space AO.
var shade_map:Image
var brushes:Array[Image]=[]
var scale_px:=2.
var patches:=RandomNumberGenerator.new()
var lakeside:=false
var alpine:=ArrayMesh.new()

func _underlay()->void:
	scale_px=minf(3.,3072./float(stage.nx))
	var w:=ceili(stage.nx*scale_px)
	var h:=ceili(stage.nz*scale_px)
	shade_map=Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	shade_map.fill(Color.BLACK)
	for r:int in [1,2,4,7]:
		var mask:=Image.create_empty(2*r+1,2*r+1,false,Image.FORMAT_RGBA8)
		for y in range(-r,r+1):
			for x in range(-r,r+1):
				var radius:=Vector2(x,y).length()/float(r+1)
				mask.set_pixel(x+r,y+r,Color(1.,0.,0.,.75*(1.-smoothstep(.08,1.,radius))))
		brushes.append(mask)
	patches.seed=370921
	lakeside=stage.has_method("water")
	alpine=_cushion()

func _contact(p:Vector2,size:float)->void:
	if shade_map==null or size<.27:return
	var brush:=brushes[0 if size<.63 else (1 if size<1.22 else (2 if size<2.65 else 3))]
	var pixel:=Vector2i(((p-stage.offset)*scale_px).floor())
	shade_map.blend_rect(brush,Rect2i(Vector2i.ZERO,brush.get_size()),pixel-brush.get_size()/2)

# Low evergreen rosettes between the stones. Use the same leaf palette
# coordinates and snow response as the flowering heath lower down.
func _cushion()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		var axis:=Vector3.FORWARD.rotated(Vector3.UP,2.4*i)
		var distance:=sqrt((i+.5)/26.)
		var root:=axis*distance*.32
		var stem:=axis*distance*.14+Vector3.UP*(.29-.14*distance+.052*sin(7.*i))
		for j in 7:
			var tilt:=float(j)/7.
			var radial:=axis.rotated(Vector3.UP,j*2.4)
			var edge:=radial.cross(Vector3.UP)*.043
			var a:=root+stem*tilt-Vector3.UP*.022
			var tip:=a+radial*(.15-.06*tilt)+Vector3.UP*(.08+.055*tilt)
			var mid:=a.lerp(tip,.56)+Vector3.UP*.025
			var color:=Color(.021,.042,.012).lerp(Color(.153,.201,.049),tilt*(.62+.34*sin(i*8.)))
			for point:Vector3 in [a,mid-edge,tip,a,tip,mid+edge]:
				var tint:=color.darkened(.58 if point==a else (.24 if point==mid-edge else 0.))
				st.set_normal((point+radial*.16+Vector3.UP*.23).normalized())
				st.set_uv(Vector2(tint.r,maxf(.0,point.y)))
				st.set_uv2(Vector2(tint.g,tint.b))
				st.add_vertex(point)
	st.set_material(weather.grass)
	st.index()
	return st.commit()

# Separate random stream. Keep plants off the tread and clear of the rig.
func _pocket(p:Vector2,exposure:float)->void:
	if p.distance_squared_to(stage.M)<81.:return
	var stone:float=stage.granite(p)
	var scale:=patches.randf_range(.63,1.21)
	for i in 19:
		var q:=p+Vector2(patches.randfn(0.,.72),patches.randfn(0.,.48))
		if stage.footpath(q)<.85 or (lakeside and stage.water(q)):continue
		var a:=patches.randf()*TAU
		if i<3 or stone>.72:
			var size:=patches.randf_range(.08,.39)*scale
			var v:=patches.randf_range(.79,1.29)
			scatter(i%7,stage.at(q,.04*size),Vector3(1.21,.49,.84)*size,a,Color(v,v*.94,v*.88),.21*sin(a))
		elif i<8:
			var r:=scale*patches.randf_range(.41,1.16)
			scatter(-3,stage.at(q,-.033),Vector3(r,r*(1.2-.46*exposure),r*.83),a,Color(patches.randf_range(.86,1.21),.4,.38,.35))
			_contact(q,r)
		else:
			var h:=patches.randf_range(.69,1.32)*scale
			scatter(-1,stage.at(q,-.018),Vector3(h*1.3,h*.79,h),a,Color(.86,.27+.1*sin(a),exposure))

func scatter(id:int,at:Vector3,dim:Vector3,angle:float,tint:Color,lean:float=0.,solid:bool=false)->void:
	if skip_pass and _shared_pass(Vector2(at.x,at.z)):return
	var pose:=Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,lean)
	var tr:=Transform3D(pose.scaled_local(dim),at)
	if not inst.has(id):inst[id]=[];colors[id]=[]
	inst[id].append(tr);colors[id].append(tint)
	if id<0:tufts+=1
	else:
		fragments+=1
		_contact(Vector2(at.x,at.z),maxf(dim.x,dim.z))
	if solid:
		var hit:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=dim*Vector3(.76,.82,.72)
		hit.shape=box
		hit.transform=Transform3D(pose,at)
		hit.set_meta("scramble",true)
		support.add_child(hit)

func flush(landmark:=false)->void:
	for id:int in inst:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		if id==-3:mm.mesh=alpine
		elif id<0:mm.mesh=verge if id==-2 else blades
		elif landmark:mm.mesh=shelf if id==7 else crags[id]
		else:mm.mesh=stones[id]
		mm.use_custom_data=true;mm.instance_count=inst[id].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,inst[id][i])
			mm.set_instance_custom_data(i,colors[id][i])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		if id<0:
			# The batch must survive until its last blade has faded.
			var limit:=GRASS_REACH if extended_sedge else 44.
			node.visibility_range_end=(59. if id==-3 else limit)+mm.get_aabb().size.length()*.5
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		stage.add_child(node)
	inst.clear();colors.clear()

func outcrop(p:Vector2,dim:Vector3,angle:float,pale:float,lean:float,solid:bool=true)->void:
	var q:Vector3=stage.at(p,dim.y*.345)
	var tint:=Color(pale,pale*.974,pale*.92)
	scatter(rng.randi()%7,q,dim,angle,tint,lean,solid)
	# A loose secondary stratum under the crest shares its inclination.
	var v:=Vector2(cos(angle),-sin(angle))
	for side:float in [-1.,1.]:
		var size:=dim*Vector3(.35,.52,.83)
		var point:=p+v*dim.x*side*.42
		scatter(rng.randi()%7,stage.at(point,size.y*.19),size,angle+.05,tint*.84,lean-.065)
# Two natural shelves. Keep their planting independent of the seeded scatter.
func shelves(p:Vector2)->void:
	var bench:Vector3=stage.at(p)
	scatter(4,bench+Vector3.UP*.26,Vector3(2.26,1.04,1.72),.02,Color(1.12,1.10,1.07),0.,true)
	scatter(2,bench+Vector3(.15,.69,-1.35),Vector3(2.45,2.26,2.12),-.03,Color(1.26,1.24,1.19),0.,true)
	for side:float in [-1.,1.]:
		scatter(3,bench+Vector3(side*1.16,.08,-.84),Vector3(.88,.82,1.8),side*.23,Color(.94,.92,.87),side*.24)

func split_rocks()->void:
	var base:=preload("res://Crossing.gd").PASS
	var ahead:=Vector2(1,-2).normalized(); var side:=Vector2(2,1).normalized()
	for t:Array in [[-2.75,-.65,2.6,3.01,1.9],[2.85,.4,3.1,2.45,2.1]]:
		var q:Vector2=base+side*t[0]+ahead*t[1]
		var d:=signf(t[0])
		var ang:=-side.angle()
		outcrop(q+side*d*t[2]*.208,Vector3(t[2]*.61,t[3],t[4]),ang,.70,.09*d)
		outcrop(q-side*d*t[2]*.27,Vector3(t[2]*.405,t[3]*.80,t[4]*.87),ang,.87,-.08*d)
func landmarks()->void:
	split_rocks()
	var cleft:Vector2=stage.main(400)
	var ray:Vector2=(stage.M-cleft).normalized()
	var lat:=Vector2(-ray.y,ray.x)
	for d:float in [-1.,1.]:
		var point:=cleft+ray*8.+lat*d*2.86
		outcrop(point,Vector3(4.6,6.1 if d<0 else 5.6,3.5),-lat.angle(),1.65 if d<0 else 1.46,-d*.265)
		outcrop(point+lat*d*3.7+ray*1.32,Vector3(3.3,3.6,4.1),-lat.angle()-.23,1.31,d*.19)
		outcrop(point+lat*d*2.2-ray*2.1,Vector3(2.8,1.24,2.1),-lat.angle()-.08,1.23,d*.22)
	for i in range(418,435,4):
		outcrop(stage.shift(i,-5.),Vector3(5.6,rng.randf_range(3.1,5.6),4.3),-stage.tangent(i).angle(),.84,.20)
	for i in range(28,199,9):
		var q:Vector2=stage.shift(i,3.6,true)
		outcrop(q,Vector3(3.7,rng.randf_range(.94,2.3),2.6),-stage.tangent(i,true).angle(),1.32,.25)
	# Pale Cleft lookback terrace (shift 408, -7.5): low flat granite rim & framing flank rocks.
	var look_c:Vector2=stage.shift(408,-7.5)
	var look_ang:float=-stage.tangent(408).angle()
	var look_dir:Vector2=stage.tangent(408)
	var look_lat:=Vector2(-look_dir.y,look_dir.x)
	scatter(2,stage.at(look_c,-0.22),Vector3(3.4,0.55,2.8),look_ang,Color(1.42,1.38,1.31),0.,false)
	outcrop(look_c-look_lat*2.8-look_dir*1.4,Vector3(1.8,.85,1.6),look_ang+.3,1.28,.12,false)
	outcrop(look_c+look_lat*2.7-look_dir*1.7,Vector3(1.7,.78,1.5),look_ang-.2,1.25,-.10,false)
	# Back the alcove into the old windbreak and keep the pitching shelf clear.
	var rear:Vector2=stage.shift(452,7.55)
	var front:Vector2=rear.direction_to(stage.main(452))
	preload("res://surfaces/RidgeRelics.gd").new(weather.masonry,17039).alcove(stage,rear,front)
	_contact(rear,5.)
	# Low grass roots in joints along the foot, outside the bare camp pad.
	var edge:=Vector2(front.y,-front.x)
	for i in 43:
		var x:=-5.1+.234*i
		if x>-.52 and x<1.93:continue
		var q:=rear+edge*x+front*((3.01 if x<0. else 1.93)+.21*sin(5.7*i))
		var h:=.28+.17*cos(3.67*i)
		scatter(-1,stage.at(q,-.024),Vector3(.54,h,.46),i*2.37,Color(.78,.24,1.1))
	_contact(stage.shift(456,5.5),3.)
	# Preserve the six joint selections previously used by the two tors.
	for i in 6:rng.randi()
	# Upper C1 two short scree cross-cuts (274..292 and 346..364): angular flanking stones + flat scree.
	for band in [[274,292],[346,364]]:
		for k in range(band[0],band[1]+1,3):
			var kt:Vector2=stage.tangent(k)
			var ka:float=-kt.angle()
			for side_s:float in [-1.,1.]:
				var rp:Vector2=stage.shift(k,side_s*rng.randf_range(2.2,4.2))
				var rs:=Vector3(rng.randf_range(1.1,2.1),rng.randf_range(.55,1.25),rng.randf_range(.9,1.7))
				scatter(rng.randi()%7,stage.at(rp,rs.y*.22),rs,ka+rng.randf_range(-.4,.4),Color(.94,.91,.86),side_s*.14,true)
			for f_idx in 4:
				var fp:Vector2=stage.shift(k,rng.randf_range(-1.9,1.9))+kt*rng.randf_range(-.8,.8)
				var fs:=Vector3(rng.randf_range(.32,.68),rng.randf_range(.07,.13),rng.randf_range(.28,.55))
				scatter(rng.randi()%7,stage.at(fp,fs.y*.04),fs,ka+rng.randf(),Color(.92,.89,.84),rng.randf_range(-.12,.12),false)
	# Cull the lower landmarks separately from the upper ridge.
	flush(true)
	# Leeward lip. Frontmost underside stays within ~3 m of the test eye.
	var ledge:Vector2=stage.shift(718,3.84)
	var az:float=-stage.tangent(718).angle()
	outcrop(ledge,Vector3(3.85,3.02,2.70),az,.79,-.24)
	scatter(7,stage.at(ledge,2.51),Vector3(5.2,1.48,4.28),az,Color(.86,.88,.91),-.10,true)
	for i in range(679,794,2):
		# Broken pale ledges and detached flakes, on the same side of the trail.
		var group:=.5+.5*sin(i*.59)
		var q:Vector2=stage.shift(i,-2.32-.42*sin(i*.24)-.45*sin(i*1.21))
		q+=stage.tangent(i)*(.59*cos(i*.83))
		var azim:float=-stage.tangent(i).angle()+.11+.69*sin(i*1.38)
		var dim:=Vector3(rng.randf_range(1.67,3.2),rng.randf_range(.37,.95),rng.randf_range(.76,1.45))
		dim*=Vector3(.57+.46*group,.65+.54*group,.83+.20*group)
		var lean:=.21*sin(i*.92)
		var pos:Vector3=stage.at(q,dim.y*(.09+.21*group))
		var vein:=Color(1.41,1.34,1.18)
		var lateral:=Vector2(sin(azim),cos(azim))
		var flake:Vector2=q+lateral*dim.z*.47+stage.tangent(i)*dim.x*.22*cos(i)
		scatter(i%7,pos,dim,azim,Color(.69,.74,.78),lean)
		scatter((i+3)%7,stage.at(flake,dim.y*.085),dim*Vector3(.47,.46,.31),azim-.21,vein,lean+.10)
		if i>=706 and i<725:
			var chip:=q-lateral*dim.z*.56
			scatter(i%7,stage.at(chip,dim.y*.04),dim*Vector3(.38,.53,.48),azim+.47,vein,-.14)
	for i in range(790,901,3):
		var q:Vector2=stage.shift(i,3.83+sin(i*.109)*.40)
		var mag:=rng.randf_range(.76,1.41)
		var crown:=smoothstep(877.,899.,i)
		var scale_rock:=Vector3(3.7,2.1,2.36).lerp(Vector3(1.26,.29,.85),crown)
		outcrop(q,scale_rock*mag,-stage.tangent(i).angle()+.64,.81+.57*crown,.43-.26*crown,false)
	flush(true)

func rig_grass()->void:
	# The lee shoulder straddles two surveys. Use its baked path mask on
	# both sides and keep the random stream separate from the rig itself.
	rng.seed=140953
	for i in 10500:
		var p:=Vector2(rng.randf_range(708.,826.),rng.randf_range(-988.,-871.))
		var d:float=stage.footpath(p)
		var seam:=sin(.097*p.x+p.y*.076)+.54*sin(.19*p.x-.14*p.y)
		var grit:=rng.randf()
		var size:=rng.randf_range(.32,.95)
		var angle:=rng.randf()*TAU
		if d<.26:continue
		if grit<.11+.24*stage.granite(p)+.076*seam:
			size*=smoothstep(.28,1.7,d)*(.84+.21*seam)
			if size<.1:continue
			scatter(i%7,stage.at(p,.072*size),Vector3(1.26,.61,.92)*size,angle,Color(1.46,1.42,1.35),.27*sin(p.x))
		elif d<4.8 or (seam>.28 and p.x<780.):
			scatter(-1,stage.at(p,-.019),Vector3(size,size*.68,size),angle,Color(.9,.59,1.12))
	flush()
	# The same patch of low turf continues through the chapter handoff.
	# Leave the footings bare and the approach visibly pressed down.
	rng.seed=89271
	for i in 6300:
		var q:Vector2=stage.M+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*16.
		var delta:Vector2=q-stage.M
		var patch:=sin(q.x*1.67+.3*q.y)+cos(q.y*1.9-.78*q.x)
		if delta.length_squared()<1.6 or patch<-.91:continue
		var pressed:=smoothstep(.14,.89,stage.footpath(q))
		var s:=rng.randf_range(.59,1.18)
		var h:=s*(.54+.15*patch)*lerpf(.33,1.,pressed)
		var gold:=rng.randf_range(.19,.54)
		for j in 3:
			var p:=q+Vector2.from_angle(rng.randf()*TAU)*(.13*j)
			scatter(-1,stage.at(p,-.013),Vector3(s,h,s),rng.randf()*TAU,Color(.9,gold,1.3))
	# Fractures fan out across the turf, well behind the instrument group.
	# Use the same footing frame on both sides of the handoff.
	for i in 3450:
		var x:=rng.randf_range(-36.,43.)
		var z:=rng.randfn(12.+.86*x+1.42*sin(x*.31),2.18+.77*sin(x*.49))
		if i%4==0:z=rng.randf_range(-13.,43.)
		var q:Vector2=stage.M+stage.LAT*x+stage.FWD*z
		var size:=rng.randf_range(.24,1.35)*smoothstep(.39,1.6,stage.footpath(q))
		if size<.12 or x*x+z*z<15.:continue
		# Wind-scoured plates lie almost flush outside the axial channel.
		var h:=size*(.18 if i%4==0 else rng.randf_range(.32,.59))
		var shade:=rng.randf_range(1.91,2.54)
		scatter(i%7,stage.at(q,.03*h),Vector3(size*1.19,h,size*.77),rng.randf()*PI,Color(shade*.96,shade*.98,shade),.34*sin(x))
	# Flat chips emerge from the turf in front of the frame.
	for i in 113:
		var x:=rng.randf_range(-9.,11.)
		var q:Vector2=stage.M+stage.LAT*x-stage.FWD*rng.randf_range(4.2,13.)
		if stage.footpath(q)<.74:continue
		var s:=rng.randf_range(.34,1.26)
		scatter(i%7,stage.at(q,.013*s),Vector3(1.27,.28,.81)*s,rng.randf()*PI,Color(2.12,2.09,2.05),.17*sin(x))
	# Low ballast is concentrated around the equipment and steel shoes.
	for center:Vector2 in [Vector2(-1.82,-1.02),Vector2(1.82,-1.02),Vector2(0.,2.04),Vector2(4.57,-2.65)]:
		for j in 22:
			var d:=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.3,.88)
			if center.x>4.:d.x*=1.96
			var q:Vector2=stage.M+stage.LAT*(center.x+d.x)+stage.FWD*(center.y+d.y)
			var s:=rng.randf_range(.14,.43)
			scatter(j%7,stage.at(q,.09*s),Vector3(s,.45*s,.81*s),rng.randf()*PI,Color(1.31,1.29,1.24),.19*sin(j))
	# The first channel thins into two narrow lobes in the turf. The rig
	# and the return approach use exactly the same stones.
	var chips:=RandomNumberGenerator.new()
	chips.seed=483790
	for j in 2490:
		var x:=chips.randf_range(-27.,23.)
		var y:=12.+.86*x+1.42*sin(x*.31)+chips.randfn(.0,1.63)
		if j%4==0:y+=5.74+.19*x
		var q:Vector2=stage.M+stage.LAT*x+stage.FWD*y
		if stage.footpath(q)<.62 or q.distance_squared_to(stage.M)<22.:continue
		var scale:=chips.randf_range(.18,.63)
		var tone:=chips.randf_range(1.51,2.71)
		scatter(j%7,stage.at(q,.029*scale),Vector3(1.41,.54,.72)*scale,chips.randfn(.27,.53),Color(tone*.96,tone*.98,tone),.39*sin(x+y))
	flush()

func _western_slopes(line:PackedVector2Array,path:Callable,preview:=false)->void:
	# Pale fans on the steep lip thin out into isolated slabs on the crown.
	# Each group is batched separately so unseen slopes can be culled.
	rng.seed=30751
	for interval in [[31,119],[682,761]]:
		if preview and interval[0]>119:break
		for i in range(interval[0],interval[1]):
			# The survey starts 26 m below the saddle.
			var index:=i+26
			var tangent:=line[index-1].direction_to(line[index+1])
			var flank:=Vector2(-tangent.y,tangent.x)
			for k in 65:
				var d:=rng.randfn(-14.+4.*sin(i*.15),4.6)
				if k%3==0:d=rng.randf_range(-19.,19.)
				var q:Vector2=line[index]+flank*d+tangent*(.46*d+rng.randf())
				var t:=1.-smoothstep(-.37,.31,shafts.get_noise_2d(q.x*.51,q.y*.51))
				if t<.12 or path.call(q)<1.:continue
				var s:=rng.randf_range(.26,1.18)*(.53+.67*t)*(.46+.54*smoothstep(2.,12.,absf(d)))
				var shade:=rng.randf_range(1.15,1.68)
				var angle:float=-tangent.angle()+rng.randf_range(-.6,.73)
				var h:=lerpf(.22,.54,smoothstep(3.,14.,absf(d)))
				scatter(k%7,stage.at(q,.021*s),Vector3(1.13,h,.81)*s,angle,Color(shade,shade*.99,shade*.95),rng.randf_range(-.43,.51))
				# Break the abrupt change from metre blocks to uninterrupted turf.
				# Small splinters trail obliquely down the flank in groups.
				if k%2==0 and t>.41 and absf(d)>2.:
					for j in 3:
						var chip:=q+flank*(.25+j*.44)*signf(d)+tangent*(.59*j+.17*sin(k))
						if path.call(chip)<.71:continue
						var r:=s*(.28+.11*cos(j*2.31+k))
						var grey:=shade*(1.16+.26*sin(i+k))
						scatter((i+j)%7,stage.at(chip,.054*r),Vector3(1.34,.59,.77)*r,angle+.32*j,Color(grey,grey,grey*.98),.27*sin(float(k)))
		flush()
	if preview:return
	# Split granite at the meadow lip, with a broken corner on the lower slab.
	var lip:Vector2=stage.shift(79,1.62)
	outcrop(lip,Vector3(1.89,1.18,1.38),-.18,1.54,.34,false)
	outcrop(lip+Vector2(-.52,.24),Vector3(.56,1.09,1.14),-.37,1.35,-.63,false)
	flush(true)
	_valley_firs()

# Discontinuous granite slabs at the divide. Long axes follow the
# fractured shoulder instead of tracking each change in trail direction.
func _pass_outcrops()->void:
	var local:=RandomNumberGenerator.new()
	local.seed=77241
	for rib in [[145,4.1,2.3],[162,3.6,2.9],[169,-4.7,1.3],[184,3.86,1.93],
			[191,2.5,1.62],[204,5.8,2.73],[219,3.8,1.45],[231,-4.8,.93],
			[253,-4.2,1.65],[262,3.24,2.37],[270,5.1,2.71],[278,-4.3,1.54],
			[297,3.7,1.85],[308,4.71,3.8],[316,3.31,2.08],[326,4.6,2.34]]:
		var origin:Vector2=stage.shift(rib[0],rib[1])
		var axis:=Vector2.from_angle(-1.97+local.randf_range(-.33,.37))
		var side:=axis.orthogonal()
		var count:=local.randi_range(3,8)
		var pitch:=local.randf_range(-.68,-.33)
		for j in count:
			var x:=j-(count-1)*.5
			var p:=origin+axis*x*.95+side*local.randfn(0.,.72)
			var scale:float=rib[2]*(1.-.99*absf(x)/count)*local.randf_range(.67,1.17)
			var width:=minf(scale*.79,_scree_gap(p)-1.28)
			if width<.35:continue
			var tilt:=pitch+local.randf_range(-.13,.17)
			var pale:=local.randf_range(1.37,1.96)
			var dim:=Vector3(width*.84,scale*1.32,width*1.34)
			var rise:Vector3=stage.at(p,scale*.35)
			var angle:=-axis.angle()+local.randf_range(-.27,.27)
			var solid:=scale>.89 and _scree_gap(p)>2.06+.49*scale
			# Split the high stones across the bedding plane. Keep the lip
			# chipped and the top course slightly out of register.
			if j%3==1:
				var up:=Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,tilt)*Vector3.UP*scale
				scatter(j%7,rise-up*.16,dim*Vector3(1.,.76,1.),angle,Color(pale,pale,pale),tilt,solid)
				scatter((j+3)%7,rise+up*.249,dim*Vector3(.93,.394,.86),angle+.11,Color(pale,pale,pale),tilt+.055,solid)
			else:
				scatter(j%7,rise,dim,angle,Color(pale,pale,pale),tilt,solid)
			for chip in 7:
				var q:=p+axis*local.randfn(0.,1.9)+side*local.randfn(.76,1.24)
				var s:=minf(local.randf_range(.17,.82),_scree_gap(q)-.83)
				if s<.15:continue
				scatter(chip,stage.at(q,.07*s),Vector3(s,s*.68,s*.92),angle,Color(1.5,1.58,1.68),tilt*.62)
	flush()

	if shade_map==null:return
	# Slabs calved from the crags continue into the diagonal talus fans.
	# Place a coarse block layer on the same material mask as the fine scree.
	for i in 23500:
		var p:Vector2
		if i<18500:
			p=Vector2(local.randf_range(263.,425.),local.randf_range(-802.,-641.))
		else:
			p=Vector2(local.randf_range(421.,472.),local.randf_range(-676.,-589.))
		var vein:float=stage.granite(p)
		if local.randf()>.04+.87*smoothstep(.38,.84,vein) or stage.footpath(p)<7.5:continue
		var slope:=_downslope(p)
		# On the opposite wall the fine granite is a continuous deposit.
		# Keep its loose stones low, and leave only embedded fins on cliffs.
		var distant:=1.-smoothstep(331.,404.,p.x)
		var fin:=distant*smoothstep(.91,1.64,slope.length())
		var scale:=local.randf_range(.16,1.12)*(.72+.68*vein)
		scale*=1.-.45*distant+.38*fin
		var dim:=Vector3(scale,scale*local.randf_range(.45,.96),scale*.89)
		dim*=Vector3(1.+1.84*fin,1.-.26*distant+.4*fin,1.-.27*fin)
		var grade:=atan(slope.length())
		var grey:=local.randf_range(.75,1.58)*(1.-.28*fin)
		scatter(i%7,stage.at(p,dim.y*.062),dim,-slope.angle()+local.randfn(0.,.39),
			Color(grey,grey,grey,.5 if scale<.71 else 1.),grade+local.randfn(0.,.32))
	flush()

# Lower fir islands break up at the scree margins. Tree height, density and
# the height of the treeline vary independently. No stems on the crest.
func _valley_firs()->void:
	var local:=RandomNumberGenerator.new()
	local.seed=51129
	var transforms:Array[Transform3D]=[]
	for i in 22100:
		var p:=Vector2(local.randf_range(239.,431.),local.randf_range(-788.,-604.))
		if i>=13300:
			# Continue the timberline in broken stands down both side gullies.
			p=Vector2(local.randf_range(213.,445.),local.randf_range(-956.,-478.))
			if Rect2(239.,-788.,192.,184.).has_point(p):continue
			if shafts.get_noise_2dv(p*.31)+.41*shafts.get_noise_2dv(p*.79)<-.05:continue
		var h:float=stage.ground_y(p)
		var sheltered:=shafts.get_noise_2dv(p*.21)
		var line:=188.+14.*sin(p.y*.065+p.x*.037)+28.*sheltered
		line+=10.*smoothstep(21.,57.,381.-p.x)*(1.-stage.granite(p))
		if h>line+5. or stage.footpath(p)<7.7:continue
		var exposed:=smoothstep(line-22.,line+4.,h)
		if local.randf()<exposed*.86+stage.granite(p)*.66 or _downslope(p).length()>1.12:continue
		var size:=local.randf_range(.15,.397)*(1.-.61*exposed)
		var tr:=Basis(Vector3.UP,local.randf()*TAU).scaled_local(Vector3(1.38,1.,1.38)*size)
		transforms.append(Transform3D(tr,stage.at(p,-.49)))
	if transforms.is_empty():return
	var bark:=StandardMaterial3D.new()
	bark.albedo_color=Color("302b21")
	var needles:=ShaderMaterial.new()
	needles.shader=preload("res://ch01/landmarks/bough.gdshader")
	needles.set_shader_parameter("sprays",preload("res://ch02/landmarks/sprays.png"))
	weather.fir_material(needles,-.74)
	var mesh:=preload("res://ch02/landmarks/far20.res").duplicate() as ArrayMesh
	mesh.surface_set_material(0,bark)
	mesh.surface_set_material(1,needles)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=mesh
	batch.instance_count=transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
		var v:=local.randf_range(.61,1.16)
		batch.set_instance_color(i,Color(.76*v,1.18*v,.79*v))
	var node:=MultiMeshInstance3D.new()
	node.name="PassTimberline"
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(node)

# A broken slab has a long cut face, a chipped return and a tilted top.
# Flat normals keep the dark joints readable even on the smallest wedges.
func _fracture(id:int)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut:=RandomNumberGenerator.new()
	cut.seed=1982+id
	var base:=PackedVector3Array()
	var edge:=PackedVector3Array()
	var crown:=PackedVector3Array()
	var lip:=PackedVector3Array()
	var dip:=cut.randf_range(-.42,.37)
	var count:=5+id%3
	for k in count:
		var theta:=k*TAU/count+id*.39+cut.randf_range(-.19,.19)
		var pt:=Vector3(cos(theta),0.,sin(theta))
		# Rounded plan on some fragments, narrow blade-like return on others.
		pt/=lerpf(1.,maxf(absf(pt.x),absf(pt.z)),.36+.29*cos(id))
		pt*=cut.randf_range(.43,.61)
		base.append(pt*.79+Vector3.DOWN*.54)
		edge.append(pt+Vector3.UP*cut.randf_range(-.21,.19))
		var offset:=Vector3(.076*sin(id*2.4),.39+dip*pt.x-.12*pt.z,.09*cos(id))
		var top:=pt*cut.randf_range(.58,.97)+offset
		var rim:=edge[k].lerp(top,.76+.18*sin(k*2.4+id))
		lip.append(rim+pt*(.13+.12*cos(id+k*1.7)))
		crown.append(top-pt*(.12+.13*sin(k+id)))
	for i in count:
		var j:=(i+1)%count
		_facet(st,base[i],edge[i],edge[j])
		_facet(st,base[i],edge[j],base[j])
		_facet(st,edge[i],lip[i],lip[j])
		_facet(st,edge[i],lip[j],edge[j])
		_facet(st,lip[i],crown[i],crown[j])
		_facet(st,lip[i],crown[j],lip[j])
		if i>0 and j>0:
			_facet(st,crown[0],crown[i],crown[j])
			_facet(st,base[0],base[j],base[i])
	st.set_material(weather.rock)
	return st.commit()

func _facet(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var n:=(c-a).cross(b-a).normalized()
	if n.dot(a+b+c)<0.:n=-n
	for p:Vector3 in [a,b,c]:
		put(st,p,n.lerp(p.normalized(),.12).normalized(),p.y*2.,.8+.28*p.y)

# Measure the fall line across several cells to follow bends in the hollows.
func _downslope(p:Vector2)->Vector2:
	var dx:float=stage.ground_y(p-Vector2(1.5,0))-stage.ground_y(p+Vector2(1.5,0))
	var dz:float=stage.ground_y(p-Vector2(0,1.5))-stage.ground_y(p+Vector2(0,1.5))
	return Vector2(dx,dz)/3.

func _scree_gap(p:Vector2)->float:
	# This survey stores distance at the nearest metre grid point.
	return maxf(0.,stage.footpath(p)-.54)

# A pulse leaves an exposed shoulder, spreads below the lip and accumulates
# with neighbouring flows. A rise or a flat hollow arrests individual stones.
func _runout(spine:Curve2D,local:RandomNumberGenerator)->Image:
	var deposits:=Image.create_empty(stage.nx,stage.nz,false,Image.FORMAT_RGBA8)
	deposits.fill(Color.TRANSPARENT)
	var stamp:=Image.create_empty(7,7,false,Image.FORMAT_RGBA8)
	for y in 7:
		for x in 7:
			var d:=Vector2(x-3,y-3).length()
			stamp.set_pixel(x,y,Color(1.,1.,1.,.31*(1.-smoothstep(.19,3.12,d))))
	var length:=spine.get_baked_length()
	for pulse in ceili(length*.24):
		var chain:=local.randf_range(17.,length-17.)
		var origin:=spine.sample_baked(chain)
		var along:=spine.sample_baked(chain-2.).direction_to(spine.sample_baked(chain+2.))
		var side:=along.orthogonal()*(1. if pulse%2 else -1.)
		var source:=origin
		var score:=.0
		for k in 7:
			var reach:=local.randf_range(1.8,13. if k<5 else 35.)
			var q:=origin+side*reach+along*local.randfn(0.,2.9)
			var rock:float=stage.granite(q)
			var exposure:=(.23+.77*rock)*smoothstep(.13,.73,_downslope(q).length())
			if exposure>score:
				source=q
				score=exposure
		if score<.09:continue
		var spread:=local.randf_range(.82,4.3)
		for k in local.randi_range(4,13):
			var p:=source+along*local.randfn(0.,spread)+side*local.randfn(0.,1.6)
			var heading:=_downslope(p).normalized()
			for step in local.randi_range(11,28):
				var fall:=_downslope(p)
				if fall.length_squared()<.009:break
				heading=heading.lerp(fall.normalized(),.48).normalized().rotated(local.randfn(0.,.19))
				var next:=p+heading*local.randf_range(1.56,2.38)
				if stage.ground_y(next)>stage.ground_y(p)+.08:break
				var center:=Vector2i((p-stage.offset).floor())
				deposits.blend_rect(stamp,Rect2i(0,0,7,7),center-Vector2i(3,3))
				p=next
	return deposits

# Fine chips run across the tread wherever rock breaks through the soil.
# Keep the centre flush. Bent straw and low shrubs occupy the grassy gaps.
func _verge_pockets(spine:Curve2D,local:RandomNumberGenerator)->void:
	var length:=spine.get_baked_length()
	for i in ceili(length*2.6):
		var chain:=local.randf_range(4.,length-4.)
		var axis:=spine.sample_baked(chain-1.).direction_to(spine.sample_baked(chain+1.))
		var center:=spine.sample_baked(chain)+axis.orthogonal()*local.randfn(0.,3.05)
		var rock:float=stage.granite(center)
		var fall:=_downslope(center)
		var warm:=local.randf_range(.55,.89)
		var stony:=local.randf()<.43+.56*rock
		for j in local.randi_range(6,17):
			var q:=center+axis*local.randfn(0.,.83)+axis.orthogonal()*local.randfn(0.,.46)
			var edge:=smoothstep(.19,1.14,_scree_gap(q))
			var yaw:=local.randf()*PI
			if stony or j<2:
				var s:=local.randf_range(.047,.29)*(.63+.56*edge)
				var tone:=local.randf_range(.78,1.56)
				var dim:=Vector3(s,s*(.25+.23*edge),s*local.randf_range(.46,.97))
				scatter(j%7,stage.at(q,.02*s),dim,yaw,Color(tone,tone*.96,tone*.9,.25),local.randfn(0.,.24))
			elif edge>.12 and fall.length_squared()<.94:
				var s:=local.randf_range(.53,1.24)
				var h:=s*edge*(1.-.47*rock)
				if j==3 and edge>.9:
					scatter(-3,stage.at(q,-.03),Vector3(s,h,s*.8),yaw,Color(.85,.4,.43,.35))
					_contact(q,s)
				else:
					scatter(-1,stage.at(q,-.02),Vector3(s,h*.72,s),yaw,Color(.73,warm,1.04))

	# Broken turf follows the contour between talus fingers. Avoid the
	# walking line, bare cliff faces and the freshly deposited rock.
	for i in ceili(length*6.):
		var chain:=local.randf_range(6.,length-6.)
		var center:=spine.sample_baked(chain)+Vector2.from_angle(local.randf()*TAU)*local.randf_range(1.5,12.)
		var fall:=_downslope(center)
		var cell:=Vector2i((center-stage.offset).floor())
		var cover:=runout.get_pixelv(cell).a
		if cover>.41 or fall.length()>1.18:continue
		var patch:float=.63*stage.granite(center)+cover+.13*fall.length()
		if patch>local.randf_range(.24,.98):continue
		var across:=fall.normalized().orthogonal()
		var hue:=local.randf_range(.48,.74)
		for j in local.randi_range(8,23):
			var q:=center+across*local.randfn(0.,.67)+across.orthogonal()*local.randfn(0.,.32)
			var edge:=smoothstep(.54,1.13,_scree_gap(q))
			if edge<.16:continue
			var scale:=local.randf_range(.72,1.48)
			var h:=edge*scale*(.86-.51*patch)
			var tint:=Color(.67,hue,.85)
			scatter(-1,stage.at(q,-.034),Vector3(scale,h,scale),local.randf()*PI,tint)

# Alpha records accumulated cover at survey resolution. Sample once per
# square metre to limit the amount of geometry where streams converge.
var runout:Image
func _rock_slide(path:PackedVector2Array)->void:
	var local:=RandomNumberGenerator.new()
	local.seed=hash(path[0])
	var spine:=Curve2D.new()
	for point in path:spine.add_point(point)
	runout=_runout(spine,local)
	var area:=runout.get_used_rect()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cover:=runout.get_pixel(x,y).a
			if cover<.032:continue
			var p:=Vector2(x+.5,y+.5)+Vector2(stage.offset)
			var fall:=_downslope(p)
			var grade:=fall.length()
			var toe:=1.-smoothstep(.21,.86,grade)
			var yaw:=-fall.angle()
			var density:=cover*(1.08+1.92*cover)*(1.-.68*smoothstep(.99,1.84,grade))
			for k in int(density+local.randf()):
				var q:=p+Vector2(local.randf()-.5,local.randf()-.5)
				var tread:=smoothstep(.27,2.16,_scree_gap(q)+.21*sin(q.y+.51*q.x))
				var size:=.11+pow(local.randf(),1.76)*(.47+.48*cover+.34*toe)
				size=minf(size,.23+1.26*tread)
				var h:=size*local.randf_range(.28,.66)*(.33+.67*tread)
				var pale:=local.randf_range(.89,1.56)*(.84+.21*cover)
				var lod:=.25 if size<.31 else (.5 if size<.92 else 1.)
				var dim:=Vector3(size,h,size*local.randf_range(.53,1.21))
				var angle:=yaw+local.randfn(0.,.18+.52*toe)
				var pitch:=atan(grade)+local.randfn(0.,.17)*tread
				scatter(local.randi()%7,stage.at(q,.076*h),dim,angle,Color(pale,pale*.994,pale*.97,lod),pitch)
			# Wind-dried tufts survive on the margins of the finer deposits.
			if cover>.55 or grade>.84 or local.randf()>.14 or _scree_gap(p)<1.32:continue
			var amber:=local.randf_range(.56,.87)
			for j in 4:
				var q:=p+Vector2(local.randfn(0.,.22),local.randfn(0.,.34))
				var s:=local.randf_range(.66,1.37)
				scatter(-1,stage.at(q,-.023),Vector3(s,s*(.71-.45*cover),s),local.randf()*PI,Color(.78,amber,1.14))
	_verge_pockets(spine,local)
	flush()

# Pack only after all contact stamps, including the last grass and slab
# batches. Red remains the original contact shadow, green feeds the rock bed.
func _pack_runout()->void:
	var area:=runout.get_used_rect()
	if not area.has_area():return
	var origin:=Vector2i((Vector2(area.position)*scale_px).floor())
	var end:=Vector2i((Vector2(area.end)*scale_px).ceil())
	var crop:=runout.get_region(area)
	crop.resize(end.x-origin.x,end.y-origin.y,Image.INTERPOLATE_BILINEAR)
	for y in crop.get_height():
		for x in crop.get_width():
			var cover:=crop.get_pixel(x,y).a
			if cover==0.:continue
			var p:=origin+Vector2i(x,y)
			var color:=shade_map.get_pixelv(p)
			color.g=cover
			shade_map.set_pixelv(p,color)

# Loose, bleached plates spill over the lip, with short ribs left intact
# on the uphill side. A private stream keeps the landmarks and rig unchanged.
func _shoulder_stones()->void:
	var local:=RandomNumberGenerator.new()
	local.seed=95433
	for i in range(55,173):
		var axis:Vector2=stage.tangent(i)
		var down:=axis.orthogonal()
		var center:Vector2=stage.main(i)+down*(6.7+1.91*sin(.105*i)+.73*cos(.4*i))
		var width:=1.86+.83*sin(.165*i)+.41*cos(.57*i)
		var edge:=smoothstep(55.,79.,i)*(1.-smoothstep(144.,173.,i))
		for k in ceili(52.*edge):
			var d:=local.randfn(0.,width)
			var p:=center+down*d+axis*(.32*d+local.randf())
			if stage.footpath(p)<1.73:continue
			var s:=local.randf_range(.19,1.08)*lerpf(1.,.35,smoothstep(.38,2.2,absf(d)/width))
			var pale:=local.randf_range(1.58,2.36)
			var tilt:=local.randf_range(-.51,.38)
			scatter(k%7,stage.at(p,.07*s),Vector3(1.31,.56,.78)*s,-axis.angle()+.23+tilt,Color(pale,pale*.99,pale*.965),tilt)
	flush()

# Keep the same grass, loose stones and worn centre when looking either way.
const Cross=preload("res://Crossing.gd")
var skip_pass:=false

func _shared_pass(p:Vector2)->bool:
	return p.distance_squared_to(Cross.PASS)<22.*22. or p.distance_squared_to(Cross.STATION[2])<24.*24.

func pass_cover()->void:
	if DisplayServer.get_name()=="headless" and "--full" not in OS.get_cmdline_user_args():return
	var local:=RandomNumberGenerator.new()
	local.seed=7031
	for i in 13600:
		var q:=Vector2.from_angle(local.randf()*TAU)*sqrt(local.randf())*(22. if i<6700 else 24.)
		var p:=Cross.PASS+Cross.ACROSS_PASS*q.x+Cross.UPHILL*q.y
		var path:=absf(q.x)
		if i>=6700:
			p+=Cross.STATION[2]-Cross.PASS
			if p.distance_squared_to(Cross.PASS)<22.*22.:continue
			path=stage.footpath(p) if stage.has_method("footpath") else stage.ridge_path.call(p)
		var patch:=shafts.get_noise_2dv(p)
		var k:=local.randf_range(.49,1.19)
		if i%5==0:
			k*=.035+.35*pow(local.randf(),3.)*smoothstep(.6,2.,path)
			scatter(i%7,stage.at(p,k*.07),Vector3(1.3,.57,.94)*k,local.randf()*TAU,Color(.96,.95,.89))
		elif path>.45+.25*patch and local.randf()>.26*patch:
			var h:=k*smoothstep(.36,1.18,path)*(.87-.35*patch)
			scatter(-2 if path<4.2 else -1,stage.at(p,-.047),Vector3(k*1.25,h,k*1.25),local.randf()*TAU,Color(.93,.62+.34*patch,.85))
	flush()

func fringe(lee:bool)->void:
	var total:=206 if lee else 920
	var lookout_w:Vector2=stage.shift(408,-7.5)
	var camp_w:Vector2=stage.shift(452,2.5)
	for i in range(-20 if not lee else 0,total):
		var mid:Vector2=stage.lee[i] if lee else stage.main(i)
		var tangent:Vector2=stage.tangent(i,lee)
		var side:=Vector2(-tangent.y,tangent.x)
		var strip:float=stage.granite(mid)
		var windy:=.22 if lee else (.85)
		if not lee:
			if i>=240 and i<=400:
				windy=1.75 if ((i>=270 and i<=295) or (i>=342 and i<=368)) else 1.45
			elif i>400 and i<=465:
				windy=.25
		for k in 2:
			var edge:=patches.randf_range(1.8,10.)*(1. if k==0 else -1.)
			var q:=mid+side*edge
			if shafts.get_noise_2dv(q*.43)>-.14 and q.distance_to(camp_w)>5. and q.distance_to(lookout_w)>4.:
				_pocket(q,minf(windy,1.))
		for j in 133:
			var t:=rng.randf()
			var off:float=(.17+24.*pow(t,1.71))*(-1. if rng.randi()%2==0 else 1.)
			var q:=mid+tangent*rng.randf()+side*off
			if q.distance_to(camp_w)<3.6 or q.distance_to(lookout_w)<2.8:continue
			var amount:float=stage.granite(q)
			var patch:=shafts.get_noise_2d(q.x,q.y)
			var bank:=shafts.get_noise_2d(.35*q.x,.35*q.y)
			var path:float=stage.footpath(q)
			if path<.19+patch*.27 or q.distance_squared_to(stage.M)<8. or rng.randf()<amount*.62+patch*.72+bank*.88:continue
			var dim:=rng.randf_range(.46,1.27)
			var shelter:=1. if lee else smoothstep(.38,.70,-bank+.33)*(1.-amount)
			var hue:=clampf(.66+.36*patch+.16*rng.randfn()-.24*shelter,.1,1.)
			var col:=Color(rng.randf_range(.63,1.11),hue,windy)
			var growth:=clampf(.93+.23*shelter-.22*amount-.12*maxf(0.,windy-1.),.57,1.16)
			growth*=lerpf(.19,1.,smoothstep(.25,1.06,path))
			# Assign once at load so motion never switches a clump between meshes.
			scatter(-2 if path<4.2 else -1,stage.at(q,-.047),Vector3(1.25*dim,dim*(.87-.42*patch-.48*bank)*growth,1.25*dim),rng.randf()*TAU,col)
		for j in 28:
			var off:float=(.20+21.*pow(rng.randf(),2.07))*(-1. if rng.randi()%2==0 else 1.)
			var q:=mid+tangent*rng.randf()+side*off
			if q.distance_to(camp_w)<3.6 or q.distance_to(lookout_w)<2.8:continue
			var near_path:float=stage.footpath(q)
			var patch:=shafts.get_noise_2d(q.x,q.y)
			var size:float=(.036+pow(rng.randf(),3.55)*(.36+1.13*strip))*smoothstep(-.90,2.75,near_path)
			if near_path<1.2:size=minf(size,.095+.22*smoothstep(.34,1.15,near_path))
			if q.distance_squared_to(stage.M)<8. or rng.randf()>.39+strip*.6+patch*.35:continue
			var k:=rng.randf_range(.62,1.28)
			if not lee and near_path>2. and i>=240:
				# Fan the loose blocks down the slope at the two cross-cuts and upper rib.
				var tongue:=minf(absf(i-283.-off*.41),absf(i-355.+off*.35))
				var fan:=maxf(1.-smoothstep(4.,13.,tongue),smoothstep(765.,824.,i)*strip)
				size*=lerpf(.82,1.41,fan)
			# Keep the equipment visible over shallow flakes on the summit.
			var summit:=1.-smoothstep(10.,21.,q.distance_to(stage.M))
			size*=lerpf(1.,.41,summit)
			var shape:=Vector3(1.59,rng.randf_range(.34,1.08)*(1.-.49*summit),1.18)*size
			scatter(rng.randi()%7,stage.at(q,shape.y*.067),shape,-tangent.angle()+rng.randf_range(-1.22,.75),Color(k,k*.96,k*.92),rng.randf_range(-.37,.38))
		if i%28==0:flush()
	flush()
# Short sedge and chips use a fixed rendering budget. The shader places
# each patch on the same two survey triangles that the player stands on.
func _underfoot()->void:
	var elevation:Texture2D=weather.terrain.get_shader_parameter("pass_elevation")
	if not elevation:return
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://ch03/env/underfoot.gdshader")
	mat.set_shader_parameter("field",weather.field_tex)
	mat.set_shader_parameter("elevation",elevation)
	mat.set_shader_parameter("granite",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	mat.set_shader_parameter("origin",stage.offset)
	const SIDE:=78
	mat.set_shader_parameter("side",SIDE)
	var count:int=stage.nx*stage.nz
	var bytes:PackedByteArray=stage.attr.slice(0,count*2)
	if stage.attr.size()>=4*count:
		bytes.append_array(stage.attr.slice(count*3,count*4))
	else:bytes.resize(count*3)
	var mask:=Image.create_from_data(stage.nx,stage.nz*3,false,Image.FORMAT_R8,bytes)
	mat.set_shader_parameter("masks",ImageTexture.create_from_image(mask))
	weather.underfoot=mat
	weather.terrain.set_shader_parameter("sedge_enabled",true)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for j in 21:
		var a:=j*2.4
		var radial:=Vector3(cos(a),0.,sin(a))
		var base:=radial*(.021+.0047*j)
		var width:=Vector3.UP.cross(radial)*(.0054+.0021*cos(3.7*a))
		var tip:=base+radial*(.052+.045*sin(2.84*a))+Vector3.UP*(.087+.041*cos(1.71*a))
		_sedge(st,base,tip,width,0.)
	# A low tilted stone and its much smaller broken tip.
	for k in 2:
		var offset:=Vector3(.046,0.,-.062) if k else Vector3.ZERO
		var s:=.41 if k else 1.
		var ring:=PackedVector3Array()
		var sides:=4 if k else 7
		for j in sides:
			var angle:=TAU*j/sides
			var q:=Vector3(.061*cos(angle),0.,.046*sin(angle))*(1.+.21*sin(4.7*j))
			ring.append(q-Vector3.UP*.021)
			ring.append(q*(.71+.18*cos(5.8*j))+Vector3.UP*(.021+.013*cos(j*1.84)))
		for j in sides:
			var a:=2*j
			var b:=2*((j+1)%sides)
			var tris:=[[a,a+1,b],[b,a+1,b+1]]
			if j>0 and b>0:tris.append([1,b+1,a+1])
			for tri_idx in tris:
				var p:=ring[tri_idx[0]]
				var normal:Vector3=(ring[tri_idx[1]]-p).cross(ring[tri_idx[2]]-p).normalized()
				for i:int in tri_idx:put(st,offset+ring[i]*s,normal,1. if i%2 else .02,1.)
	_carpet(st,SIDE*SIDE,"SedgeAndChips")
	# Two more world grids share a lighter seven-blade clump and one draw.
	# Pebbles stay in the fine mesh; a far cell never pays for stones.
	const FIELD_SIDE:=128
	mat.set_shader_parameter("field_side",FIELD_SIDE)
	var field:=SurfaceTool.new()
	field.begin(Mesh.PRIMITIVE_TRIANGLES)
	field.set_material(mat)
	for j in 7:
		var angle:=j*2.4
		var out:=Vector3(cos(angle),0.,sin(angle))
		var root:=out*(.025+.013*j)
		var half_width:=Vector3.UP.cross(out)*(.014+.004*cos(4.1*angle))
		var tip:=root+out*(.078+.048*cos(1.92*angle))+Vector3.UP*(.137+.058*sin(2.19*angle))
		_sedge(field,root,tip,half_width,-1.)
	_carpet(field,2*FIELD_SIDE*FIELD_SIDE,"MeadowSedge")

# UV2 stores the edge relative to the blade centreline. At distance only
# this width fades, so looking up a slope never stretches blades upward.
func _sedge(st:SurfaceTool,base:Vector3,tip:Vector3,width:Vector3,layer:float)->void:
	st.set_uv2(Vector2(-width.x,-width.z))
	put(st,base-width,Vector3.UP,0.,layer)
	st.set_uv2(Vector2(width.x,width.z))
	put(st,base+width,Vector3.UP,0.,layer)
	st.set_uv2(Vector2.ZERO)
	put(st,tip,Vector3.UP,1.,layer)

func _carpet(st:SurfaceTool,count:int,label:String)->void:
	var mm:=MultiMesh.new()
	mm.mesh=st.commit()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.instance_count=count
	for i in mm.instance_count:mm.set_instance_transform(i,Transform3D.IDENTITY)
	mm.custom_aabb=AABB(Vector3(stage.offset.x,170.,stage.offset.y),Vector3(stage.nx,150.,stage.nz))
	var carpet:=MultiMeshInstance3D.new()
	carpet.name=label
	carpet.multimesh=mm
	carpet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(carpet)

func build(level,sky)->void:
	stage=level;weather=sky
	extended_sedge=DisplayServer.get_name()!="headless" and weather.terrain.shader!=preload("res://mobile/Highland.gdshader")
	if extended_sedge:weather.grass.set_shader_parameter("sedge_range",GRASS_REACH)
	if DisplayServer.get_name()!="headless" or "--full" in OS.get_cmdline_user_args():_underlay()
	staged_geometry()
	if shade_map!=null:
		if runout!=null:_pack_runout()
		if extended_sedge:_underfoot()
		shade_map.convert(Image.FORMAT_RG8 if runout!=null else Image.FORMAT_R8)
		shade_map.generate_mipmaps()
		weather.terrain.set_shader_parameter("talus_shade",ImageTexture.create_from_image(shade_map))
		weather.terrain.set_shader_parameter("talus_bounds",Vector4(stage.offset.x,stage.offset.y,scale_px/shade_map.get_width(),scale_px/shade_map.get_height()))
func build_pass(level,sky)->void:
	stage=level
	var grass:=ShaderMaterial.new()
	grass.shader=preload("res://ch03/env/grass.gdshader")
	grass.set_shader_parameter("field",sky.field_tex)
	sky.ridge_materials.append(grass)
	sky.woodland_materials.append(grass)
	weather={"grass":grass,"rock":sky.rock}
	prepare_stones()
	split_rocks()
	flush(true)
	pass_cover()
	if DisplayServer.get_name()!="headless" or "--full" in OS.get_cmdline_user_args():
		_western_slopes(level.ridge_line,level.ridge_path,true)

func prepare_stones()->void:
	shafts.seed=829;shafts.frequency=.145
	stage.add_child(support)
	rng.seed=9422
	blades=tuft()
	for i in 7:stones.append(jointed(i))
	shelf=overhang(crags[3])

func staged_geometry()->void:
	prepare_stones()
	landmarks()
	# Independent seed keeps all existing landmark, verge and grass placements.
	var saved:=rng.state
	shelves(Vector2(439,-788))
	rng.seed=83731
	for band in [[773,798],[811,845],[859,887]]:
		for i in range(band[0],band[1],2):
			var tangent:Vector2=stage.tangent(i)
			var angle:=-tangent.angle()
			var side:=1. if i%4<2 else -1.
			var p:Vector2=stage.shift(i,side*rng.randf_range(2.6,4.7))
			var size:=rng.randf_range(.95,1.87)
			scatter(i%7,stage.at(p,.14*size),Vector3(1.18,.67,1.)*size,angle+.32,Color(1.2,1.18,1.16),side*.17,true)
			for j in 9:
				var q:Vector2=stage.shift(i,rng.randf_range(-2.4,2.4))+tangent*rng.randf_range(-1.,1.)
				scatter(j%7,stage.at(q,.016),Vector3(rng.randf_range(.22,.84),.12,.47),angle+rng.randf(),Color(1.12,1.08,1.01))
	flush()
	rng.state=saved
	if DisplayServer.get_name()!="headless" or "--full" in OS.get_cmdline_user_args():
		pass_cover()
		skip_pass=true
		fringe(false);fringe(true)
		skip_pass=false
		_western_slopes(stage.upper,stage.footpath)
		_shoulder_stones()
		load("res://ch04/TraverseRocks.gd").new().preview_saddle(self)
	var original:=stones
	stones=[]
	for id in 7:stones.append(_fracture(id))
	_pass_outcrops()
	if shade_map!=null:_rock_slide(stage.upper.slice(120+26,401+26))
	stones=original
	if shade_map!=null:rig_grass()
	print("SCREE tufts=",tufts," stones=",fragments," published_solids=",support.get_child_count())
