extends RefCounted

# XZ distances for the map. Both junctions keep the existing 3D chapter chainage.
var line:=PackedVector2Array()
var main:=PackedVector2Array()
var lengths:=PackedFloat32Array([0.])
var bounds:Rect2
var start:float
var end:float
var rise:Vector2
var steps:=PackedFloat32Array()
var upper:bool
var trunks:=PackedVector2Array()
var timber:=PackedVector2Array()
var bed:=preload("res://ch01/StoneBed.gd").new()

func setup(w:Node,second:bool)->void:
	upper=second
	var a:Vector3
	var b:Vector3
	if upper:
		a=w.PATH[8]
		b=w.PATH[12]
		for i in range(8,13):main.append(w.p2(w.PATH[i]))
		start=w.length[8]
		end=w.length[12]
		line=PackedVector2Array([main[0],Vector2(316.5,-196),Vector2(325.5,-208),main[-1]])
		steps=PackedFloat32Array([15.,32.])
	else:
		# The root traverse spans the next switchback above the log fork.
		var turn:int=w.FORK_INDEX+2
		a=w.PATH[turn-1].lerp(w.PATH[turn],.60)
		b=w.PATH[turn].lerp(w.PATH[turn+1],.55)
		main=PackedVector2Array([w.p2(a),w.p2(w.PATH[turn]),w.p2(b)])
		start=lerpf(w.length[turn-1],w.length[turn],.60)
		end=lerpf(w.length[turn],w.length[turn+1],.55)
		line=PackedVector2Array([main[0],Vector2(66,-125),Vector2(78,-127),main[-1]])
		steps=PackedFloat32Array([24.6])
	rise=Vector2(a.y,b.y)
	bounds=Rect2(line[0],Vector2.ZERO)
	for i in range(1,line.size()):
		lengths.append(lengths[-1]+line[i-1].distance_to(line[i]))
		bounds=bounds.expand(line[i])
	bounds=bounds.grow(9.)
	bed.setup(upper)

func nearest(p:Vector2)->Vector2:
	var result:=Vector2(INF,0.)
	for i in range(1,line.size()):
		var a:=line[i-1]
		var q:=Geometry2D.get_closest_point_to_segment(p,a,line[i])
		var d:=q.distance_to(p)
		if d<result.x:result=Vector2(d,lengths[i-1]+a.distance_to(q))
	return result

func clear_lane(p:Vector2,width:float)->bool:
	return bounds.has_point(p) and nearest(p).x<width

func trim(id:String,p:Vector2)->bool:
	if bounds.has_point(p):
		var q:=nearest(p)
		if q.x<(2. if id!="tuft" else .72):return true
		if q.x<3.75 and id.begins_with("tree"):trunks.append(p)
	if id.begins_with("tree"):timber.append(p)
	return false

func sample(s:float)->Vector2:
	for i in range(1,line.size()):
		if s<=lengths[i]:return line[i-1].move_toward(line[i],s-lengths[i-1])
	return line[-1]

func field(p:Vector2,original:Vector3)->Vector3:
	if not bounds.has_point(p):return original
	var q:=nearest(p)
	if q.x>=original.y:return original
	var t:=q.y/lengths[-1]
	return Vector3(lerpf(rise.x,rise.y,t),q.x,lerpf(start,end,t))

# The first hill has a sharp crease where its two nearest trail projections
# switch sides. Blend the inner bank into a continuous ramp in the height grid.
func bank(p:Vector2,original:Vector3)->float:
	if not bounds.has_point(p):return original.x
	var q:=nearest(p)
	var mix1:=(1.-smoothstep(1.6,7.,q.x))*smoothstep(.95,3.5,original.y)
	var y:=lerpf(rise.x,rise.y,q.y/lengths[-1])
	return lerpf(original.x,y+.074*sin(q.y*1.07),mix1)

func build(w:Node)->void:
	var detail:=preload("res://ch01/RootDetails.gd").new()
	detail.begin(w,8202 if upper else 8201)
	bed.place(self,detail)
	detail.edge(self)
	detail.finish()
	# Both sides of the scene transfer use the same ensemble on the overlap.
	detail.begin(w,8603)
	detail.shelter()
	detail.finish()
	detail.network(self)
	timber.clear()
