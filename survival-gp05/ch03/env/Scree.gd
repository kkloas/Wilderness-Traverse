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
		put(st,a-u,y,-q,lo);put(st,a+u,y,q,lo)
		if j==steps:
			put(st,b,y,q,hi)
		else:
			put(st,b+v,y,q,hi)
			put(st,a-u,y,-q,lo);put(st,b+v,y,q,hi);put(st,b-v,y,-q,hi)
		a=b;u=v;lo=hi

func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,shade:=Vector3.ONE)->void:
	var normal:=(c-a).cross(b-a).normalized()
	var points:=[a,b,c]
	for j in 3:
		var q:Vector3=points[j]
		var rounded:=normal.lerp(q.normalized(),.43).normalized()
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
	for i in n:
		var theta:float=TAU*i/n+offset+rng.randf_range(-.081,.081)
		var x:=cos(theta);var z:=sin(theta)
		var v:=Vector3(signf(x)*pow(absf(x),.83),0.,signf(z)*pow(absf(z),.83))*.5
		var corner:=v*rng.randf_range(.79,1.13)
		var dip:=slope*x*.77+.084*sin(theta*2.+float(id))
		ps.append(corner*.86-Vector3.UP*.59)
		ps.append(corner*1.03+Vector3.UP*(rng.randf_range(-.11,.18)+dip*.68))
		ps.append(corner*rng.randf_range(.49,.93)+Vector3(.062*sin(id*2.),.348+dip+rng.randf_range(-.055,.071),-.055*cos(id*2.)))
	crags.append(crag(ps,n,id))
	for i in n:
		var a:=i*3;var b:=((i+1)%n)*3
		for k in 2:
			tri(st,ps[a+k],ps[b+k],ps[b+k+1])
			tri(st,ps[a+k],ps[b+k+1],ps[a+k+1])
		tri(st,ps[a+2],ps[b+2],Vector3(.067,.455,-.043))
	st.set_material(weather.rock)
	return st.commit()

func scatter(id:int,at:Vector3,dim:Vector3,angle:float,tint:Color,lean:float=0.,solid:bool=false)->void:
	var pose:=Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,lean)
	var tr:=Transform3D(pose.scaled_local(dim),at)
	if not inst.has(id):inst[id]=[];colors[id]=[]
	inst[id].append(tr);colors[id].append(tint)
	if id<0:tufts+=1
	else:fragments+=1
	if solid:
		var hit:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=dim*Vector3(.76,.82,.72)
		hit.shape=box
		hit.transform=Transform3D(pose,at)
		support.add_child(hit)

func flush(landmark:=false)->void:
	for id:int in inst:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		if id<0:mm.mesh=verge if id==-2 else blades
		elif landmark:mm.mesh=shelf if id==7 else crags[id]
		else:mm.mesh=stones[id]
		mm.use_custom_data=true;mm.instance_count=inst[id].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,inst[id][i])
			mm.set_instance_custom_data(i,colors[id][i])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		if id<0:node.visibility_range_end=54.;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
func landmarks()->void:
	var base:=Vector2(490,-510)
	var ahead:=Vector2(1,-2).normalized(); var side:=Vector2(2,1).normalized()
	for t:Array in [[-2.75,-.65,2.6,3.01,1.9],[2.85,.4,3.1,2.45,2.1]]:
		var q:Vector2=base+side*t[0]+ahead*t[1]
		var d:=signf(t[0])
		var ang:=-side.angle()
		outcrop(q+side*d*t[2]*.208,Vector3(t[2]*.61,t[3],t[4]),ang,.70,.09*d)
		outcrop(q-side*d*t[2]*.27,Vector3(t[2]*.405,t[3]*.80,t[4]*.87),ang,.87,-.08*d)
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
	# 452m leeward shelter rock & low hearth cairn framing a flat camp pad at shift(452, 2.5).
	var camp_c:Vector2=stage.shift(452,2.5)
	var camp_ang:float=-stage.tangent(452).angle()
	outcrop(stage.shift(452,6.4),Vector3(4.2,3.3,3.1),camp_ang,.84,-.22,true)
	outcrop(stage.shift(456,4.8),Vector3(3.4,2.5,2.6),camp_ang+.18,.88,-.18,true)
	scatter(4,stage.at(stage.shift(452,4.4),.12),Vector3(1.1,.45,.9),camp_ang,Color(1.05,1.02,.96),0.,false)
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
		var h:=size*(.32 if i%4==0 else rng.randf_range(.38,.71))
		var shade:=rng.randf_range(1.91,2.54)
		scatter(i%7,stage.at(q,.05*h),Vector3(size*1.27,h,size*.88),rng.randf()*PI,Color(shade,shade*.99,shade*.96),.27*sin(x))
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
	flush()

func _western_slopes()->void:
	# Pale fans on the steep lip thin out into isolated slabs on the crown.
	# Each group is batched separately so unseen slopes can be culled.
	rng.seed=30751
	for interval in [[31,119],[682,761]]:
		for i in range(interval[0],interval[1]):
			var tangent:Vector2=stage.tangent(i)
			var flank:=Vector2(-tangent.y,tangent.x)
			for k in 65:
				var d:=rng.randfn(-14.+4.*sin(i*.15),4.6)
				if k%3==0:d=rng.randf_range(-19.,19.)
				var q:Vector2=stage.main(i)+flank*d+tangent*(.46*d+rng.randf())
				var t:=1.-smoothstep(-.37,.31,shafts.get_noise_2d(q.x*.51,q.y*.51))
				if t<.12 or stage.footpath(q)<1.:continue
				var s:=rng.randf_range(.26,1.18)*(.53+.67*t)*(.46+.54*smoothstep(2.,12.,absf(d)))
				var shade:=rng.randf_range(1.15,1.68)
				var angle:float=-tangent.angle()+rng.randf_range(-.6,.73)
				scatter(k%7,stage.at(q,.021*s),Vector3(1.13,.54,.81)*s,angle,Color(shade,shade*.99,shade*.95),rng.randf_range(-.43,.51))
		flush()
	# Split granite at the meadow lip, with a broken corner on the lower slab.
	var lip:Vector2=stage.shift(79,1.62)
	outcrop(lip,Vector3(1.89,1.18,1.38),-.18,1.54,.34,false)
	outcrop(lip+Vector2(-.52,.24),Vector3(.56,1.09,1.14),-.37,1.35,-.63,false)
	flush(true)
	# Angular bedrock projecting from the uphill side of the grass traverse.
	# The low side gets only occasional broken flakes and hummocks.
	for interval in [[131,181],[247,316]]:
		for i in range(interval[0],interval[1],3):
			var sign_side:=1. if rng.randf()>.22 else -1.
			var d:=sign_side*rng.randf_range(2.1,7.3)
			var p:Vector2=stage.shift(i,d)
			var v:Vector2=stage.tangent(i)
			var face:=Vector2(-v.y,v.x)
			var angle:=-v.angle()+rng.randf_range(-.58,.37)
			var s:=rng.randf_range(.84,2.18)*(.61 if d<0. else 1.)
			var tilt:=rng.randf_range(.27,.69)*sign_side
			scatter(i%7,stage.at(p,.13*s),Vector3(.79,1.28,1.07)*s,angle,Color(1.56,1.51,1.43),tilt)
			for k in 18:
				var q:=p+v*rng.randfn(0.,1.24)+face*rng.randfn(0.,2.21)
				if stage.footpath(q)<.88:continue
				var r:=s*rng.randf_range(.14,.63)
				scatter(k%7,stage.at(q,.04*r),Vector3(.83,.78,1.08)*r,angle+.47*sin(k),Color(1.31,1.29,1.27),tilt-.14)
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
func build(level,sky)->void:
	stage=level;weather=sky
	staged_geometry()
func staged_geometry()->void:
	shafts.seed=829;shafts.frequency=.145
	stage.add_child(support)
	rng.seed=9422
	blades=tuft()
	for i in 7:stones.append(jointed(i))
	shelf=overhang(crags[3])
	landmarks()
	# Independent seed keeps all existing landmark, verge and grass placements.
	var saved:=rng.state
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
		fringe(false);fringe(true)
		_western_slopes()
		rig_grass()
	print("SCREE tufts=",tufts," stones=",fragments," published_solids=",support.get_child_count())
