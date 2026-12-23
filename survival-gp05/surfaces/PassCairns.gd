extends "res://surfaces/DryStone.gd"

# The upper cairn marks the offering site. Further down the slab apron a
# smaller, single standing stone is bound with remnants of several scarves.
const LOWER:=Vector2(-1.4,2.12)
const SCARLET:=Color(.352,.013,.035)
const WINE:=Color(.119,.009,.049)
const PINK:=Color(.391,.106,.218)
const LINEN:=Color(.386,.39,.441)
const INDIGO:=Color(.051,.101,.245)

func tint(value:float)->Color:
	# The slabs here are cooler than the lichen-covered blocks inland.
	return super.tint(value)*Color(.565,.691,.924)

func build(stage:Node3D)->Node3D:
	var origin:Vector2=stage.shift(240,-3.5)
	var root:=StaticBody3D.new()
	root.name="Cairn_saddle"
	root.position=stage.at(origin)
	stage.add_child(root)
	var low:Vector3=stage.at(origin+LOWER)-root.position
	for foot:Vector3 in [Vector3.ZERO,low]:
		var hit:=CollisionShape3D.new()
		var core:=CylinderShape3D.new()
		core.radius=.26
		core.height=1.04 if foot==Vector3.ZERO else .91
		hit.shape=core
		hit.position=foot+Vector3.UP*(.5*core.height-.1)
		root.add_child(hit)
	# A fractured pedestal, two flat courses and a split head below the knot.
	stone(Vector3(-.076,.009,-.035),Vector3(.88,.864,.92),.36,1.75,-.18,.085)
	stone(Vector3(.02,.445,.025),Vector3(.568,.208,.68),-.46,2.03,.035,-.12)
	stone(Vector3(-.017,.584,-.04),Vector3(.523,.19,.604),.18,1.52,-.11,.06)
	stone(Vector3(.023,.741,.093),Vector3(.47,.201,.367),.17,2.17,.112,-.12)
	stone(Vector3(-.036,.718,-.151),Vector3(.434,.178,.228),.09,1.52,.22,.31)
	stone(Vector3(-.014,.85,-.031),Vector3(.421,.126,.44),.23,2.15,-.048,.02)
	var neck:=Vector3(.013,.884,-.024)
	stone(neck+Vector3(.0,.142,-.024),Vector3(.18,.369,.185),.12,1.93,.072,.13)
	var high:=Vector3(-.011,.301,-.042)
	_wrap(neck,high,.163,[LINEN,WINE,Color(.262,.009,.022),SCARLET,SCARLET,Color(.366,.021,.049),LINEN,Color(.21,.171,.203),LINEN])
	_lap(neck,high,.163,Vector2(.18,.61),.22,SCARLET)
	_lap(neck,high,.163,Vector2(.96,.64),.081,LINEN)
	var knot:=neck+Vector3(.043,.076,-.148)
	_hitch(knot)
	_streamer(knot)
	# The second boulder is seated on its own terrain sample, downhill.
	stone(low+Vector3(.12,-.069,.03),Vector3(1.03,.621,.897),.31,1.75,.087,.14)
	stone(low+Vector3(-.036,.413,.018),Vector3(.472,.598,.442),-.41,1.89,.149,.106,1.,.73)
	stone(low+Vector3(-.024,.338,-.139),Vector3(.362,.383,.244),-.31,1.49,.22,-.45)
	stone(low+Vector3(.092,.264,.248),Vector3(.285,.181,.228),-.265,1.58,-.31,-.345)
	stone(low+Vector3(-.075,.843,-.042),Vector3(.159,.426,.178),-.31,1.86,-.051,.181)
	var tie:=low+Vector3(-.058,.645,.01)
	var rise:=Vector3(-.016,.343,-.069)
	_wrap(tie,rise,.174,[WINE,PINK,LINEN,PINK,WINE,INDIGO,Color(.15,.32,.441),LINEN,PINK,PINK,INDIGO,LINEN,WINE,WINE])
	_lap(tie,rise,.174,Vector2(.24,.1),.079,LINEN)
	_lap(tie,rise,.174,Vector2(.81,.31),.199,PINK)
	_lap(tie,rise,.174,Vector2(.43,.96),.143,WINE)
	cloth(low+Vector3(.189,.237,-.07),.058,.063,1.17)
	_apron(stage,origin,root.position)
	finish(root,"Stack")
	preload("res://surfaces/DryStone.gd").new(paint,1067).capstone(root,neck+Vector3(-.012,.316,-.041))
	return root

# Ease normals around a winding but preserve the sharp shadow under each
# turn. Two neighbouring rings share the same tangent at a panel boundary.
func _seam(last:PackedVector3Array,ring:PackedVector3Array,lo:float,hi:float)->void:
	var n:=ring.size()
	var normals:=PackedVector3Array()
	for i in n:
		var tangent:=ring[(i+1)%n]-ring[(i+n-1)%n]
		normals.append((ring[i]-last[i]).cross(tangent).normalized())
	for i in n:
		var k:=(i+1)%n
		vertex(last[i],normals[i],lo,.035)
		vertex(ring[k],normals[k],hi,.035)
		vertex(ring[i],normals[i],hi,.035)
		vertex(last[i],normals[i],lo,.035)
		vertex(last[k],normals[k],lo,.035)
		vertex(ring[k],normals[k],hi,.035)

# Taper the cloth round each stone. The edges of one winding form the
# troughs of the next, with raised creases and a changing diagonal bias.
func _wrap(base:Vector3,rise:Vector3,radius:float,bands:Array[Color])->void:
	const STEPS:=32
	const FOLD:=[-.009,.024,.063,.04]
	const SHADE:=[.48,.79,1.08,.93]
	tool.set_uv2(Vector2(1.,0.))
	var last:=PackedVector3Array()
	for j in bands.size()*4+1:
		var t:=float(j)/(bands.size()*4)
		# Narrow bunches alternate with stretches pulled flat against the rock.
		t+=.018*sin(3.*TAU*t)+.006*(1.-cos(5.*TAU*t))
		var ring:=PackedVector3Array()
		for i in STEPS:
			var a:=TAU*i/STEPS
			var sag:=(.06+.081*sin(PI*t))*sin(a-4.55*t)+.042*sin(2.*a+3.*t)+.016*cos(3.*a-2.*t)
			var u:=t+sag+.007*sin(21.*t+a*4.)
			var fold:float=FOLD[j%4]*(.84+.59*cos(4.*a+11.*t))+.037*cos(7.*a+4.*t)+.038*sin(3.*a-t)
			var r:=radius*(1.-.41*u*u+fold+.056*cos(2.*a-10.*t))
			ring.append(base+rise*u+Vector3(cos(a)*r*.91,0.,sin(a)*r))
		# Turn the exposed edges back into the stone, including the view from above.
		if j==0 or j==bands.size()*4:
			var tuck:=base+rise*(.09 if j==0 else .93)
			tool.set_color(bands[0] if j==0 else bands[-1])
			for i in STEPS:
				face(tuck,ring[i],ring[(i+1)%STEPS],Vector3(.41,.96,.96),.045)
		if j>0:
			tool.set_color(bands[(j-1)>>2])
			_seam(last,ring,SHADE[(j-1)%4],SHADE[j%4])
		last=ring

# A loose outer turn crosses the tight folds and tucks under at both ends.
func _lap(base:Vector3,rise:Vector3,radius:float,ends:Vector2,width:float,color:Color)->void:
	const EDGE:=[.49,.84,1.03,.92,.76,1.09,.79,.46]
	var hem:=color.lerp(LINEN,.13)
	var last:=PackedVector3Array()
	for i in 33:
		var t:=i/32.
		var a:=lerpf(-2.16,2.35,t)
		var ring:=PackedVector3Array()
		for j in 8:
			var v:=j/7.
			var u:=lerpf(ends.x,ends.y,t)+.048*cos(a*2.)+width*(v-.5)*(.91+.32*sin(4.*a))
			var tuck:=.39*pow(2.*t-1.,4.)+.19*pow(2.*v-1.,6.)
			var r:=radius*(1.156-.41*u*u-tuck+.042*sin(v*9.+a*2.)+.027*sin(4.*a))
			ring.append(base+rise*u+Vector3(cos(a)*r*.91,0.,sin(a)*r))
		if i>0:
			for j in 7:
				tool.set_color(hem if j==5 else color)
				face(last[j],ring[j],ring[j+1],Vector3(EDGE[j],EDGE[j],EDGE[j+1]),.035)
				face(last[j],ring[j+1],last[j+1],Vector3(EDGE[j],EDGE[j+1],EDGE[j+1]),.035)
		last=ring

# A folded strip cinches the two ends where they leave the last winding.
func _hitch(start:Vector3)->void:
	const SHADE:=[.46,.87,1.08,.7,.55,.9,1.04,.65,.42]
	tool.set_uv2(Vector2(1.,0.))
	tool.set_color(Color(.283,.01,.023))
	var last:=PackedVector3Array()
	for j in 9:
		var ring:=PackedVector3Array()
		for i in 16:
			var a:=TAU*i/16.
			var bunch:float=.032+.017*SHADE[j]+.004*sin(3.*a+j*.5)
			var x:=cos(a)*bunch*1.34+.014
			var y:=sin(a)*bunch+.19*x
			var z:=.008*(j-4)+.29*x-.46*y-.018
			ring.append(start+Vector3(x,y,z))
		if j==0 or j==8:
			var fold:=start+Vector3(.014,0.,-.018)
			for i in 16:
				face(fold,ring[i],ring[(i+1)%16],Vector3(.32,.49,.49),.035)
		if j>0:_seam(last,ring,SHADE[j-1],SHADE[j])
		last=ring

# Two loose ends loop over the edge of the projecting slab.
func _streamer(start:Vector3)->void:
	tool.set_uv2(Vector2(1.,0.))
	for k in 2:
		var dye:=SCARLET if k==0 else Color(.214,.006,.023)
		var last:=PackedVector3Array()
		for j in 25:
			var t:=j/24.
			var spread:=smoothstep(0.,.55,t)
			var ring:=PackedVector3Array()
			for i in 11:
				var u:=(i-5.)*.1
				var pleat:=sin(u*12.+t*6.+k)
				var x:=(.061+.083*spread)*u+.052*sin(3.8*t)+(.019+.054*spread)*k
				var y:=-(.424-.113*k)*pow(t,1.39)+.057*t*u+.014*pleat*(1.-t)
				var z:=-.181*sin(t*2.03)-.035*k*t+.023*pleat+.012*sin(11.*t)
				if j==24:y+=.008*sin(i*2.5)+.017*absf(u)
				ring.append(start+Vector3(x,y,z))
			if j>0:
				for i in 10:
					var wear:=.096 if i==0 or i==9 or j==24 else .0
					tool.set_color(dye.lerp(LINEN,wear))
					var shade:=.77+.24*sin((i-5.)*1.2+t*6.+k)
					face(last[i],ring[i],ring[i+1],Vector3(.96,1.,1.)*shade,.04)
					face(last[i],ring[i+1],last[i+1],Vector3(.96,1.,.96)*shade,.04)
			last=ring

func _apron(stage:Node3D,origin:Vector2,foot:Vector3)->void:
	# Angular debris fans downhill, leaving the approach to the knot open.
	for q:Vector2 in [Vector2(-.62,.51),Vector2(-.43,1.22),Vector2(-.11,1.87),Vector2(.63,1.15),Vector2(.83,1.92),Vector2(-1.66,.81)]:
		var where:Vector3=stage.at(origin+q,-.048)-foot
		stone(where,Vector3(1.07,.66,.918),rng.randf_range(-.83,.36),rng.randf_range(1.39,2.14),.24,-.14)
	for i in 176:
		var q:=Vector2(-1.09,.96)+Vector2.from_angle(rng.randf()*TAU)*Vector2(3.34,4.26)*sqrt(rng.randf())
		var size:=.084+.88*pow(rng.randf(),2.3)
		if stage.footpath(origin+q)<2.03+size*.57:continue
		if q.length()<.4+size*.54 or q.distance_to(LOWER)<.39+size*.55:continue
		if q.x>0. and absf(q.y)<.81:size*=.34
		var where:Vector3=stage.at(origin+q,-.028)-foot
		stone(where,Vector3(size,size*rng.randf_range(.41,.86),size*.81),
			-.43+rng.randf_range(-.84,.8),rng.randf_range(1.21,2.16),
			rng.randf_range(-.44,.53),rng.randf_range(-.45,.36))
	for i in 73:
		var q:=Vector2(rng.randf_range(-2.1,1.6),rng.randf_range(.42,2.61))
		var where:Vector3=stage.at(origin+q,.013)-foot
		var size:=rng.randf_range(.14,.54)
		stone(where,Vector3(size,size*.62,size*.79),rng.randf()*PI,rng.randf_range(1.47,2.15),.38*sin(i),.52*cos(i))
