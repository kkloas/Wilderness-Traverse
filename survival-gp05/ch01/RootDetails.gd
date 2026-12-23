extends RefCounted

# One culled surface per site. Tags 0 and 2 use the existing bark, lichen,
# frost and granite code. Large outcrops share their silhouette with physics.
var w:Node
var mesh:=SurfaceTool.new()
var rng:=RandomNumberGenerator.new()
var material:=ShaderMaterial.new()

func begin(stage:Node,seed_value:int)->void:
	w=stage
	rng.seed=seed_value
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	if material.shader==null:
		material.shader=preload("res://ch02/landmarks/timber.gdshader")
		material.set_shader_parameter("grain",preload("res://ch02/landmarks/grain.png"))
		material.set_shader_parameter("granite",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
		material.set_shader_parameter("stone_norm",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
		w.highland.woodland_materials.append(material)
	mesh.set_material(material)

func finish()->void:
	var node:=MeshInstance3D.new()
	node.mesh=mesh.commit()
	node.visibility_range_end=75.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	w.add_child(node)

func face(a:Vector3,b:Vector3,c:Vector3,tone:Color,tag:=2.)->void:
	var n:=(c-a).cross(b-a).normalized()
	# The shader flips the viewing side of bark, but uses the upward normal
	# for the winter cap on exposed rock.
	if (tag==2. or tag==8.) and n.y<-.55:n=-n
	mesh.set_normal(n)
	mesh.set_color(tone)
	mesh.set_uv2(Vector2(tag,1.))
	for p:Vector3 in [a,b,c]:
		mesh.set_uv(Vector2(p.x*.79+p.z*.61,p.y*.71+p.z*.8))
		mesh.add_vertex(p)

func join(a:PackedVector3Array,b:PackedVector3Array,tint:Color,tag:=2.)->void:
	for i in a.size():
		var j:=(i+1)%a.size()
		var value:=tint*rng.randf_range(.84,1.08)
		face(a[i],a[j],b[i],value,tag)
		face(b[i],a[j],b[j],value,tag)

func block(top:Vector3,size:Vector3,pose:Basis,shade:float,bank:=false)->void:
	var base:=PackedVector3Array()
	var rim:=PackedVector3Array()
	var cap:=PackedVector3Array()
	var r:=.23
	var outline:=[Vector2(-.73,-1.),Vector2(.56,-1.),Vector2(1.,-.68),Vector2(.98,.61),Vector2(.69,1.),Vector2(-.72,.9),Vector2(-1.,.48),Vector2(-.96,-.57)]
	for edge:Vector2 in outline:
		var pt:=Vector3(edge.x*size.x,0.,edge.y*size.z)*.5*rng.randf_range(1.-r,1.+r)
		base.append(top+pose*(pt*.91-Vector3.UP*size.y))
		rim.append(top+pose*(pt*1.09-Vector3.UP*size.y*rng.randf_range(.10,.44)))
		pt*=rng.randf_range(.51,.94)
		pt.y=-size.y*rng.randf_range(.0,.16)
		cap.append(top+pose*pt)
	if bank:
		# Ribs lean over each other but taper back underground. Keep a
		# walkable waist even when two convex bases overlap at a bend.
		var xz:=Vector2(top.x,top.z)
		var near:Vector2=w.shortcut.nearest(xz)
		var axis:Vector2=(xz-w.shortcut.sample(near.y)).normalized()
		for ring:PackedVector3Array in [base,rim,cap]:
			for i in ring.size():
				var v:=ring[i]-top
				var inset:=Vector2(v.x,v.z).dot(axis)
				if inset<.65-near.x:
					var k:=(near.x-.65)/-inset
					ring[i]=top+Vector3(v.x*k,v.y,v.z*k)
	var grey:=Color(.39,.415,.46)*shade
	join(base,rim,grey*(.76 if bank else .57))
	join(rim,cap,grey)
	for i in cap.size():face(top,cap[i],cap[(i+1)%cap.size()],grey*1.14)
	if bank:
		var hull:=ConvexPolygonShape3D.new()
		var points:=PackedVector3Array([Vector3.ZERO])
		for p in base+rim+cap:points.append(p-top)
		hull.points=points
		var hit:=CollisionShape3D.new()
		hit.shape=hull
		hit.position=top
		hit.set_meta("scramble",true)
		hit.set_meta("flank",true)
		w.support.add_child(hit)

func leaflet(base:Vector3,tip:Vector3,width:Vector3,tone:Color)->void:
	# Keep the midrib above the two folded, slightly drooping edges.
	var rise:=Vector3.UP*width.length()
	var mid:=base.lerp(tip,.49)+rise*.65
	for side:float in [-1.,1.]:
		var shoulder:=base.lerp(tip,.32)+rise*.34+width*side*.91
		var edge:=base.lerp(tip,.71)+rise*.24+width*side*.66
		var half_tone:=tone*(.94+side*.08)
		face(base,shoulder,mid,half_tone*.78,9.)
		face(mid,shoulder,edge,half_tone,9.)
		face(mid,edge,tip,half_tone*1.08,9.)

func thicket(p:Vector3,size:float)->void:
	# Clumps of folded blades, curved stems and opposite pairs of leaflets.
	for i in 17:
		var axis:=Vector3.FORWARD.rotated(Vector3.UP,i*2.4+rng.randf_range(-.8,.8))
		var stretch:=rng.randf_range(.24,.61)*size
		var across:=axis.cross(Vector3.UP)
		var a:=p+axis*rng.randf_range(.01,.19)-Vector3.UP*.085
		var tint:=Color(.084,.166,.031).lerp(Color(.37,.51,.085),rng.randf())
		var lift:=rng.randf_range(.61,1.26)
		var rank:=rng.randf_range(.42,1.02)
		for j in range(1,6):
			var u:=float(j)*.2
			var b:=a+stretch*.2*(axis*rank+Vector3.UP*(lift+1.02-u*1.99))
			var side:=across*(.004 if i%3==0 else .017-.012*u)*size
			face(a-side,a+side,b-side,tint*(.27+.74*u),9.)
			face(b+side,a+side,b-side,tint*(.24+.75*u),9.)
			if i%3==0 and j>1:
				for sign_side:float in [-1.,1.]:
					var tip:=b+(across*sign_side+axis*.51+Vector3.UP*(.22-.16*cos(i+u*7.)))*stretch*(.45-.29*u)
					leaflet(b,tip,axis*stretch*(.073-.04*u),tint*(.59+.4*u))
			a=b
	# Low leaf litter and the basal whorl hide the crease around the stems.
	var phase:=p.dot(Vector3(.62,.35,.7))
	for i in 23:
		var axis:=Vector3.FORWARD.rotated(Vector3.UP,phase+i*2.4)
		var swing:=sin(phase+i*5.15)
		var base:=p+axis*(.11+.067*swing)-Vector3.UP*.056
		var end:=base+(axis*(.23+swing*.044)+Vector3.UP*(.13+.077*cos(i*1.8)))*size
		var side:=axis.cross(Vector3.UP)*(.046+.014*swing)*size
		var colour:=Color(.058,.145,.032).lerp(Color(.24,.31,.049),swing*.5+.5)
		if i%4==0:colour=Color(.26,.127,.032)
		leaflet(base,end,side,colour)

func stone(p:Vector2,width:float,h:float,light:float)->void:
	var y:float=w.ground_y(p)
	var n:=Vector3(y-w.ground_y(p+Vector2(.21,0)),.21,y-w.ground_y(p+Vector2(0,.21))).normalized()
	var pose:=Basis(Quaternion(Vector3.UP,n))*Basis(Vector3.UP,rng.randf()*PI)
	block(Vector3(p.x,y+h,p.y),Vector3(width,h*2.4+.1,width*rng.randf_range(.53,.93)),pose,light)

func tube(a:Vector3,b:Vector3,r:float,end_r:float,tone:Color,tag:=0.)->void:
	var axis:=(b-a).normalized()
	var side:=axis.cross(Vector3.FORWARD if absf(axis.z)<.86 else Vector3.RIGHT).normalized()
	var lo:=PackedVector3Array()
	var hi:=PackedVector3Array()
	for i in 7:
		var ray:=side.rotated(axis,i*TAU/7.)
		lo.append(a+ray*r)
		hi.append(b+ray*end_r)
	join(lo,hi,tone,tag)

func root(p:Vector2,target:Vector2,width:float,branch:=true)->void:
	var side:=(target-p).normalized().orthogonal()
	var cross:=Vector3(side.x,0.,side.y)
	var bend:=rng.randf_range(-.31,.31)
	var n:=maxi(5,ceili(p.distance_to(target)/.23))
	var bark:=Color(.19,.103,.055)*rng.randf_range(.78,1.36)
	var last:=PackedVector3Array()
	# Shared cross sections keep the outer edge closed around each bend.
	for i in range(n+1):
		var f:=float(i)/n
		var at:=p.lerp(target,f)+side*(bend*sin(f*PI)+.057*sin(f*11.)+rng.randf_range(-.024,.024)) if i>0 else p
		var r:=width*lerpf(1.,.07,pow(f,.78))
		var next:Vector3=w.at(at,r*.08-.04*smoothstep(.83,1.,f))
		if i==0:next.y-=width
		var ring:=PackedVector3Array()
		for j in 7:
			var angle:=j*TAU/7.
			ring.append(next+cross*cos(angle)*r+Vector3.UP*sin(angle)*r*.82)
		if i>0:join(last,ring,bark,0.)
		if branch and i==n/2:root(at,target+side*rng.randf_range(.32,.91),r*.72,false)
		last=ring

func marker(p:Vector2,dir:Vector2)->void:
	# A broken sapling, with one faded cloth tail at the turn.
	var foot:Vector3=w.at(p,-.12)
	var side:=Vector3(dir.x,0.,dir.y)
	var tip:=foot+side*.24+Vector3.UP*1.44
	tube(foot,tip,.081,.043,Color(.142,.085,.043))
	var base:=foot.lerp(tip,.71)
	var spur:=base+side*.32+Vector3.UP*.27
	tube(base,spur,.038,.011,Color(.155,.102,.062))
	var tie:=base.lerp(spur,.69)
	var red:=Color(.61,.086,.043)
	tube(tie-Vector3.UP*.045,tie+Vector3.UP*.042,.043,.04,red,6.)
	var a:=tie
	var b:=tie+side*.067
	for i in 6:
		var c:=a+Vector3.DOWN*.078+side*(.018+.017*sin(i*1.6))
		var d:=c+side.rotated(Vector3.UP,.61*sin(i))*.072
		if i==5:d.y+=.041
		face(a,b,c,red,6.)
		face(b,d,c,red*.89,6.)
		a=c
		b=d
	root(p,p+dir*1.22,.094)

func edge(path:Variant)->void:
	var total:float=path.lengths[-1]
	for pos:Vector2 in path.trunks:
		var s:float=path.nearest(pos).y
		if not path.upper and s<14.:continue
		var target:Vector2=path.sample(s)
		var dir:=(target-pos).normalized()
		root(pos,target+dir*rng.randf_range(-1.75,.54),rng.randf_range(.11,.21))
		root(pos,pos+dir.rotated(.77)*1.34,.094)
	for i in 112:
		var s:=rng.randf_range(2.4,total-1.7)
		var p:Vector2=path.sample(s)
		var side:Vector2=(path.sample(s+.1)-p).normalized().orthogonal()
		var offset:=rng.randf_range(.52,2.17)*(-1. if i%2==0 else 1.)
		if not path.upper and s<12. and (i%3!=0 or offset<0.):continue
		var width:=rng.randf_range(.13,.59)
		if i%4==0:
			# Small exposed plates in the soil can be stepped over normally.
			offset*=.36
			width*=.84
		stone(p+side*offset,width,width*(.085 if absf(offset)<.8 else .24),rng.randf_range(.71,1.36))
		for j in 2:
			var chip:=p+side*offset+Vector2.from_angle(rng.randf()*TAU)*width*.63
			stone(chip,width*.29,.024,.83)
	var bend:float=5. if path.upper else 8.8
	var point:Vector2=path.sample(bend)
	var right:Vector2=(point-path.sample(bend+.2)).normalized().orthogonal()
	marker(point+right*1.57,-right)
	outcrops(path)
	# Chips wedged into the seams sit on the actual tread at the side,
	# where the earth can be more than half a metre below the exposed face.
	for i in range(1,path.bed.joints.size()-1):
		var joint:Vector4=path.bed.joints[i]
		if joint.z>.35 or i%5==0:continue
		var axis:Vector2=path.sample(joint.x-.1).direction_to(path.sample(joint.x+.1))
		var sign_side:=signf(joint.w)
		var lateral:=axis.orthogonal()*sign_side
		var skew:=sin(3.57*i)
		var anchor:Vector2=path.sample(joint.x)+lateral*(.84+skew*.09)
		var pose:=Basis(Vector3.UP,atan2(axis.x,axis.y)+skew*.85)*Basis(Vector3.RIGHT,-.21-.29*skew)
		pose*=Basis(Vector3.BACK,-sign_side*.43)
		var top:=Vector3(anchor.x,joint.y+joint.z+.14+.13*skew,anchor.y)
		block(top,Vector3(.61+.14*skew,.96,1.13-.21*skew),pose,1.76,true)
		for k in 3:
			var q:=anchor+axis*rng.randf_range(-.50,-.19)+lateral*rng.randf_range(-.24,.12)
			var r:=rng.randf_range(.09,.23)
			block(Vector3(q.x,joint.y+r*.19,q.y),Vector3(r,.42,r*1.19),pose,1.39)
		if i%3==0:thicket(top-pose.z*.33-Vector3.UP*.14,.77)

# Tilt the jointed stone banks across the hill. Shift each fracture group
# downhill on one side, with gaps between the groups for soil and exposed roots.
func outcrops(path:Variant)->void:
	var beds:=[Vector3(18.,-1.,.68),Vector3(22.8,1.,.92),Vector3(25.,-1.,.96),Vector3(30.,1.,.7)]
	if path.upper:
		beds=[Vector3(6.8,1.,.64),Vector3(9.6,-1.,.9),Vector3(12.7,1.,.85),
			Vector3(14.5,-1.,1.34),Vector3(16.1,1.,1.08),Vector3(19.,-1.,1.04),
			Vector3(21.,1.,.84),Vector3(25.,-1.,.72),Vector3(27.,1.,.88),
			Vector3(29.8,-1.,1.1),Vector3(32.1,1.,1.36),Vector3(34.,-1.,.88),
			Vector3(36.8,1.,1.06),Vector3(41.,-1.,.73)]
	for bed:Vector3 in beds:
		for j in 4:
			var s:float=bed.x+[-.23,1.07,-1.14,.84][j]*bed.z
			var centre:Vector2=path.sample(s)
			var axis:Vector2=(path.sample(s+.25)-centre).normalized()
			var flank:=axis.orthogonal()*bed.y
			var scale:float=bed.z*[1.,.71,.59,.86][j]
			var width:=scale*rng.randf_range(1.38,1.82)
			var depth:=scale*rng.randf_range(1.37,2.06)
			var height:=scale*rng.randf_range(.53,1.28)
			var offset:=.83+width*.67+(.86 if j==3 else 0.)
			var p:=centre+flank*offset
			var main:Vector3=w.field(p,true) if path.upper else w.main_field(p)
			if main.y<2.4+scale:continue
			var yaw:=atan2(axis.x,axis.y)+bed.y*rng.randf_range(-.35,.27)
			var pose:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,rng.randf_range(-.51,.06))
			pose*=Basis(Vector3.BACK,bed.y*rng.randf_range(-.32,.24))
			var top:Vector3=w.at(p,height)
			block(top,Vector3(width,height+1.16,depth),pose,rng.randf_range(1.08,2.04),true)
			if j in [1,3]:
				thicket(top-pose.x*width*.28-pose.y*.13,rng.randf_range(.82,1.73))
			for i in 4:
				var q:=centre+flank*rng.randf_range(.79,1.46)+axis*rng.randf_range(-.91,.91)
				stone(q,rng.randf_range(.35,.89),rng.randf_range(.09,.21),rng.randf_range(1.1,1.8))
	# A few skew ribs rise above the sloping shoulders and split the tread.
	var ribs:=[Vector3(19.4,1.,.48),Vector3(22.,-1.,.72),Vector3(25.1,1.,.61)]
	if path.upper:
		ribs=[Vector3(7.,1.,.58),Vector3(10.6,-1.,.75),Vector3(12.,1.,1.04),
			Vector3(15.45,-1.,1.21),Vector3(18.,1.,.61),Vector3(23.,-1.,.4),
			Vector3(26.,1.,.84),Vector3(28.6,-1.,.85),Vector3(32.,1.,1.31),
			Vector3(36.,-1.,.77),Vector3(39.,1.,.71)]
	for rib:Vector3 in ribs:
		var centre:Vector2=path.sample(rib.x)
		var axis:Vector2=(path.sample(rib.x+.1)-centre).normalized()
		var p:=centre+axis.orthogonal()*rib.y*(.77+rib.z*.66)
		var pose:=Basis(Vector3.UP,atan2(axis.x,axis.y))*Basis(Vector3.RIGHT,-.33)
		pose*=Basis(Vector3.BACK,-.31*rib.y)
		var top:Vector3=w.at(p,rib.z*1.12)
		block(top,Vector3(rib.z*1.28,1.39+rib.z,rib.z*2.11),pose,1.91,true)
		thicket(top-pose.z*rib.z*.71-Vector3.UP*.19,1.05)

func shelter()->void:
	var cross:=preload("res://Crossing.gd")
	# Only the shared stand is present in both chapters at these positions.
	var shared:=PackedVector2Array()
	for p:Vector2 in w.shortcut.timber:
		if p.distance_to(cross.SEAM)<22.:shared.append(p)
	shared.sort()
	for j in range(1,6):
		var centre:Vector2=cross.MAIN[j-1].lerp(cross.MAIN[j],.61)
		var axis:Vector2=(cross.MAIN[j]-cross.MAIN[j-1]).normalized()
		var trunk:=nearest_trunk(shared,centre)
		if trunk.is_finite():root_fan(trunk,centre,axis)
	for p:Vector2 in [Vector2(266.7,-85.5),Vector2(271.2,-90.),Vector2(275.4,-97.4),Vector2(274.,-102.4),Vector2(278.,-108.5)]:
		var side:=Vector2.RIGHT if p.x<273. or p.x==274. else Vector2.LEFT
		root(p,p+side*2.55+Vector2.UP*.76,.13)
		for i in 9:
			var q:=p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.13,.95)
			var width:=rng.randf_range(.18,.62)
			stone(q,width,width*.22,rng.randf_range(.74,1.26))

func nearest_trunk(trees:PackedVector2Array,p:Vector2)->Vector2:
	var result:=Vector2.INF
	var dist:=41.
	for tree in trees:
		var gap:=p.distance_squared_to(tree)
		if gap>dist or gap<2.25:continue
		dist=gap
		result=tree
	return result

func root_fan(trunk:Vector2,centre:Vector2,axis:Vector2)->void:
	var across:=(centre-trunk).normalized()
	var toe:=centre+across*rng.randf_range(.54,1.44)
	root(trunk,toe,.224)
	root(trunk,toe+axis*1.48-across*.29,.16)
	root(trunk,centre-axis*1.51-across*.43,.17)
	# Mossy chips and a dead branch follow the exposed roots. The
	# centreline remains below ankle height and clear for the bicycle.
	var shoulder:=centre-across*1.22
	var fork:=shoulder+axis*.56
	tube(w.at(shoulder-axis*.42,.054),w.at(fork,.036),.039,.021,Color(.17,.092,.046))
	tube(w.at(fork,.036),w.at(fork+axis*.53+across*.34),.021,.009,Color(.125,.067,.042))
	for j in 9:
		var pad:=shoulder+axis*rng.randf_range(-1.5,1.5)+across*rng.randf_range(-.93,.33)
		var width:=rng.randf_range(.16,.48)
		stone(pad,width,width*.22,rng.randf_range(.81,1.29))
		if j%4==0:thicket(w.at(pad,.06),rng.randf_range(.48,.91))

func network(path:Variant)->void:
	# Anchor each patch to a retained tree. Batch by trail section so distant
	# roots are culled even if another section is close to the player.
	var last:=Vector2.INF
	for j in range(2,15 if path.upper else w.PATH.size()):
		var a:Vector2=w.p2(w.PATH[j-1])
		var b:Vector2=w.p2(w.PATH[j])
		var axis:=(b-a).normalized()
		var sections:=ceili(a.distance_to(b)/7.8)
		var made:=false
		for k in sections:
			var centre:=a.lerp(b,(.5+k)/sections)
			if preload("res://Crossing.gd").forest_edge(centre)<23. or path.clear_lane(centre,4.5):continue
			var tree:=nearest_trunk(path.timber,centre)
			if not tree.is_finite() or tree.distance_to(last)<3.:continue
			if not made:begin(w,9623+j)
			root_fan(tree,centre,axis)
			last=tree
			made=true
		if made:finish()
