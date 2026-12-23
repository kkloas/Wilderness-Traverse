extends RefCounted

# Each joint records distance along the shortcut, elevation below the lip,
# rise onto the next rock, and lateral displacement of the upper surface.
# The same vertices form the exposed stone and its convex support.
var joints:Array[Vector4]
var rng:=RandomNumberGenerator.new()

func setup(upper:bool)->void:
	rng.seed=52977 if upper else 851616
	if upper:
		joints=[
			Vector4(5.1,127.58,.17,-.29),Vector4(7.2,128.34,.21,.12),
			Vector4(8.7,129.02,.19,-.31),Vector4(10.4,129.80,.23,.24),
			Vector4(12.,130.51,.22,-.29),Vector4(13.5,131.23,.22,.12),
			Vector4(15.,131.84,.56,-.17),Vector4(17.1,132.94,.21,.29),
			Vector4(18.65,133.68,.20,-.18),Vector4(20.,134.30,.22,.24),
			Vector4(21.42,134.97,.22,-.17),Vector4(24.25,135.25,.18,.21),
			Vector4(26.1,135.99,.20,-.32),Vector4(27.4,136.49,.19,.25),
			Vector4(29.15,137.10,.23,-.32),Vector4(30.68,137.65,.17,.14),
			Vector4(32.,138.12,.61,.23),Vector4(34.18,139.04,.17,-.26),
			Vector4(36.6,139.69,.21,.29),Vector4(38.3,140.19,.17,-.12),
			Vector4(40.,140.73,.19,.31),Vector4(42.5,141.50,.16,-.21),
			Vector4(44.7,142.03,.0,.0)]
	else:
		joints=[
			Vector4(17.2,39.99,.19,-.18),Vector4(19.2,40.78,.20,.30),
			Vector4(21.5,41.46,.18,-.30),Vector4(23.1,41.95,.16,.22),
			Vector4(24.6,42.33,.50,-.18),Vector4(26.7,43.04,.18,.23),
			Vector4(28.35,43.61,.18,-.29),Vector4(30.2,44.16,.15,.13),
			Vector4(31.8,44.52,.0,.0)]

func ground(path:Variant,p:Vector2,old:float)->float:
	if not path.bounds.has_point(p):return old
	var q:Vector2=path.nearest(p)
	if q.x>3.1 or q.y<joints[0].x or q.y>joints[-1].x:return old
	var fade:=smoothstep(0.,2.2,minf(q.y-joints[0].x,joints[-1].x-q.y))
	for i in range(1,joints.size()):
		var a:=joints[i-1]
		var b:=joints[i]
		if b.x<q.y:continue
		# Set the earth below the tread, not inside it. A broad bench in
		# the second forest continues beyond both sides of the resting stone.
		var t:=(q.y-a.x)/(b.x-a.x)
		var y:=lerpf(a.y,b.y,t)-.27
		var wide:bool=path.upper and q.y>=21. and q.y<25.
		if wide:y=134.94
		return lerpf(old,y,fade*(1.-smoothstep(1.16 if wide else .85,3.1,q.x)))
	return old

func place(path:Variant,art:Variant)->void:
	for i in range(1,joints.size()):
		var a:=joints[i-1]
		var b:=joints[i]
		var front:Vector2=path.sample(a.x)
		var back:Vector2=path.sample(b.x)
		var forward:=(back-front).normalized()
		var right:=-forward.orthogonal()
		var length:=front.distance_to(back)
		var grade:=(b.y-a.y-a.z)/length
		var level:=grade<.06
		var large:=a.z>.35
		var radius:=(1.58 if level else rng.randf_range(.82,1.16))
		var left:=minf(-.65,a.w*1.42-radius)
		var end:=maxf(.65,a.w*1.42+radius)
		var bias:=.17*signf(a.w) if large else rng.randf_range(-.54,.54)
		var tilt:=rng.randf_range(-.115,.115) if not level else .009
		# The broken flanks alternate along the trail. The inner portion
		# overlaps the preceding stone so the player can turn on a seam.
		var plan:=[Vector2(-.54,-.54*bias+.114),Vector2(a.w*.48,-.053),
			Vector2(.54,.54*bias+.132),Vector2(end+rand_edge(),length*.24),
			Vector2(end+rand_edge(),length*rng.randf_range(.48,.86)),
			Vector2(.59,length+.35),Vector2(-.6,length+.32),
			Vector2(left-rand_edge(),length*.74),Vector2(left-rand_edge(),length*.25)]
		var cap:=PackedVector3Array()
		var rim:=PackedVector3Array()
		var bottom:=PackedVector3Array()
		var center:=front.lerp(back,.5)+right*a.w*.51
		var peak:=Vector3(center.x,a.y+a.z+grade*length*.5+tilt*a.w*.51,center.y)
		for j in plan.size():
			var pt:Vector2=plan[j]
			var p:=front+forward*pt.y+right*pt.x
			var top:=Vector3(p.x,a.y+a.z+grade*pt.y+tilt*pt.x,p.y)
			if j in [3,4,7,8] and not level:
				top.y-=rng.randf_range(.063,.39)*absf(pt.x)
			cap.append(top)
			var bevel:=rng.randf_range(.017,.049) if j<3 else rng.randf_range(.045,.17)
			var across:=Vector3(p.x-center.x,0.,p.y-center.y).normalized()
			rim.append(top+across*bevel-Vector3.UP*bevel*1.24)
			bottom.append(top-Vector3.UP*(1.10+a.z)+across*bevel*.9)
		var tint:=Color(.87,.81,.72).lerp(Color(.64,.71,.79),rng.randf())*rng.randf_range(.68,1.22)
		art.join(bottom,rim,tint*.56,8.)
		art.join(rim,cap,tint*.95,8.)
		for j in cap.size():art.face(peak,cap[j],cap[(j+1)%cap.size()],tint,8.)
		var hull:=ConvexPolygonShape3D.new()
		var points:=PackedVector3Array()
		for v in bottom+rim+cap:points.append(v-peak)
		hull.points=points
		var shape:=CollisionShape3D.new()
		shape.shape=hull
		shape.position=peak
		shape.set_meta("scramble",true)
		shape.set_meta("foothold",true)
		if large:shape.set_meta("ledge",true)
		art.w.support.add_child(shape)
		# Plants emerge at the broken shoulders, with open landings on both sides.
		var j:=7 if a.w<0. else 4
		art.thicket(cap[j].lerp(rim[j],.68),rng.randf_range(.74,1.31))

func rand_edge()->float:
	return rng.randf_range(-.05,.31)
