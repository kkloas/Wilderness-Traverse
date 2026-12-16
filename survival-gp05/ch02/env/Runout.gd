extends RefCounted
# Metres across the fall line, metres below the shoulder, characteristic width.
# Broad blocks break direct descents. The gaps are wide enough to turn on foot.
const BLOCKS:=[
	Vector3(-6.4,1.2,2.2),Vector3(4.1,1.9,1.45),Vector3(8.9,3.7,2.5),
	Vector3(-3.9,6.6,1.2),Vector3(5.1,6.3,2.1),Vector3(-7.2,9.5,2.9),
	Vector3(2.7,10.2,1.7),Vector3(7.4,11.8,1.5),Vector3(-4.8,13.8,2.),
	Vector3(5.6,15.9,2.7),Vector3(-7.6,18.7,2.2),Vector3(-2.8,18.2,1.45),
	Vector3(3.2,20.6,1.55),Vector3(7.9,22.,2.2),Vector3(-5.6,23.4,2.4),
	Vector3(.15,25.6,2.45),Vector3(6.9,27.,1.2),Vector3(-7.5,28.7,2.1),
	Vector3(-3.9,30.8,1.5),Vector3(2.3,32.5,2.),Vector3(6.1,34.,2.1),
	Vector3(-4.1,36.8,1.8),Vector3(4.5,39.4,1.4)]
const Cross=preload("res://Crossing.gd")

static func surface(p:Vector2,original:float)->float:
	var q:=Cross.gully_frame(p)
	var s:=q.y
	var edge:=absf(q.x+.74*sin(s*.33))
	var blend:=smoothstep(-6.,.6,s)*(1.-smoothstep(32.,46.,s))*(1.-smoothstep(8.,16.,edge))
	if blend<=0.:return original
	# Shallow shelves under the talus, with a flatter apron at the bottom.
	var y:=157.25-.68*s+.20*sin((s-5.)*.59+.10*q.x)
	y+=.009*q.x*q.x+.14*sin(q.x*.72+s*.29)+.075*cos(q.x*1.41-s*.45)
	y+=.022*pow(maxf(s-29.,0.),2.)
	return lerpf(original,y,blend)

static func scatter(w:Variant)->void:
	var random:=RandomNumberGenerator.new()
	random.seed=58903
	for b:Vector3 in BLOCKS:
		var p:=Cross.gully_point(b.x,b.y)
		var size:=Vector3(b.z,b.z*random.randf_range(.46,.71),b.z*random.randf_range(.65,.96))
		w.rock(p,size,random.randf_range(-.72,.35),random.randf_range(1.09,1.7),random.randi_range(0,2))
	# The smaller fragments share the existing slab batches and have no physics bodies.
	for i in 430:
		var q:=Vector2(random.randf_range(-10.3,10.3),random.randf_range(-1.8,41.))
		if i%2==0:
			var block:Vector3=BLOCKS[i%BLOCKS.size()]
			q=Vector2(block.x,block.y)+Vector2.from_angle(random.randf()*TAU)*random.randf_range(.66,2.8)
		var p:=Cross.gully_point(q.x,q.y)
		if p.distance_squared_to(Cross.EXIT)<2.25:continue
		var scale:=random.randf_range(.085,.44)
		var tint:=random.randf_range(.86,1.62)
		var rot:=Basis(Vector3.UP,random.randf()*TAU)
		var shape:=Vector3(scale,scale*.72,scale*random.randf_range(.6,1.32))
		w.pine.group("slab"+str(i%3),Transform3D(rot.scaled_local(shape),w.at(p,.025*scale)),Color(tint,tint*.96,tint*.89))
