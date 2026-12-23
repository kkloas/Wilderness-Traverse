extends RefCounted

# Undirected for returning and evacuating. The authored order describes the
# forward itinerary, not the distance travelled by the character.
const NAMES:={"start":"导向架后坡","saddle":"飞航梁","teeth":"双齿岩","scree":"九叠石海",
	"upper":"上缺口","lower":"下缺口","shoulder":"东驰马梁","sill":"湖前石槛",
	"view":"回望台","peak":"拔云台","station":"闻公旧站","spur":"碎石台","inlet":"取水点",
	"gate":"下山口","sky":"天方台","fork":"杉界","slabs":"板石坡","woods":"冷杉弯",
	"join":"下板坪","birch":"丹桦坪","valley":"棠峪林口"}
# Scenery on the high branch, never an additional routing vertex.
const CAIRNS:=Vector2(1608,-1048)
const LAKE_NAME:="大野海"
const CAIRN_NAME:="千仙阵"
const TYPES:={"common":"共线路段","high":"高线","low":"低线","cross":"横切","exit":"撤离线","spur":"支脊","water":"取水支路"}
const COLORS:={"common":"f0e7ca","high":"ff9c57","low":"68e3c6","cross":"ffe4ac","exit":"81ccff","water":"65e5ff"}
var nodes:={}
var edges:Array[Dictionary]=[]
var graph:={}
var summit:={}
var escape:={}
var current:=-1
var along:=0.
var offset:=0.
var forward:=true
var pivot:=0.
var last:=Vector2.INF

func _init(records:Array)->void:
	for row:Array in records:
		var a:String=row[0]
		var b:String=row[1]
		var points:=PackedVector2Array()
		var chain:=PackedFloat32Array([0.])
		for p:Array in row[3]:
			var q:=Vector2(p[0],p[1])
			if not points.is_empty():chain.append(chain[-1]+q.distance_to(points[-1]))
			points.append(q)
		nodes[a]=points[0]
		nodes[b]=points[-1]
		if not graph.has(a):graph[a]={}
		if not graph.has(b):graph[b]={}
		graph[a][b]=chain[-1]
		graph[b][a]=chain[-1]
		edges.append({"a":a,"b":b,"kind":row[2],"points":points,"chain":chain,"length":chain[-1]})
	summit=_distances("peak")
	# Rescue approaches from the forest road once the walker has left the cirque.
	escape=_distances("valley" if nodes.has("valley") else "station")

func _distances(target:String)->Dictionary:
	var result:={}
	var pending:=nodes.keys()
	for key:String in pending:result[key]=INF
	result[target]=0.
	while not pending.is_empty():
		var first:String=pending[0]
		for key:String in pending:
			if result[key]<result[first]:first=key
		pending.erase(first)
		for other:String in graph[first]:
			result[other]=minf(result[other],result[first]+graph[first][other])
	return result

func locate(p:Vector2)->Vector3:
	if p!=last:
		var best:=INF
		var chosen:=current
		var chainage:=0.
		for i in edges.size():
			var edge:=edges[i]
			var path:PackedVector2Array=edge.points
			for k in range(1,path.size()):
				var q:=Geometry2D.get_closest_point_to_segment(p,path[k-1],path[k])
				var gap:=p.distance_to(q)
				# Keep the previous leg through the overlap of two junction mouths.
				var cost:=gap-(.9 if i==current else 0.)
				if cost>=best:continue
				best=cost
				offset=gap
				chosen=i
				chainage=edge.chain[k-1]+path[k-1].distance_to(q)
		if chosen!=current:
			forward=chainage<edges[chosen].length*.5
			pivot=chainage
		elif absf(chainage-pivot)>.45:
			forward=chainage>pivot
			pivot=chainage
		along=chainage
		current=chosen
		last=p
	return Vector3(along,offset,1. if edges[current].kind=="low" else 0.)

func remaining(to_exit:=false)->float:
	var cost:=escape if to_exit else summit
	if current<0:return cost.peak if nodes.has("valley") else cost.start
	var edge:=edges[current]
	var onward:float=edge.length-along+cost[edge.b]
	var back:float=along+cost[edge.a]
	# Once on a ridge, quote the remaining path via that ridge, not a return
	# to the fork just because its alternative is shorter.
	if not to_exit and not nodes.has("valley") and edge.a not in ["peak","gate"] and edge.kind in ["high","low","common"]:return onward
	return minf(onward,back)

func valley_remaining()->float:
	if nodes.has("valley"):
		if current<0:return escape.peak
		var leg:=edges[current]
		return leg.length-along+escape[leg.b]
	# The courtyard is drawn on both sheets but traversed only once.
	if current>=0 and edges[current].a=="peak":return Scenario.DESCENT-along
	if current>=0 and edges[current].a=="gate":return Scenario.DESCENT-graph.peak.gate-along
	return Scenario.DESCENT+remaining()

func readout()->Dictionary:
	var edge:=edges[current]
	var dest:String=edge.b if forward else edge.a
	var junction:=""
	if along<3.:junction=NAMES[edge.a]
	elif edge.length-along<3.:junction=NAMES[edge.b]
	# The unmarked spur has no onward instruction, even when walking out.
	var distance:float=edge.length-along if forward else along
	if edge.kind=="spur" and along>=3.:
		junction=""
		dest=edge.a
		distance=along
	return {"junction":junction,"kind":TYPES[edge.kind],"next":NAMES[dest],"to_next":distance,
		"peak":remaining(),"station":remaining(true),"gap":offset,"valley":valley_remaining()}

func path_between(keys:Array)->PackedVector2Array:
	var result:=PackedVector2Array()
	for k in range(1,keys.size()):
		for edge in edges:
			var points:PackedVector2Array=edge.points
			if edge.b==keys[k-1] and edge.a==keys[k]:
				points=points.duplicate()
				points.reverse()
			elif edge.a!=keys[k-1] or edge.b!=keys[k]:
				continue
			result.append_array(points if k==1 else points.slice(1))
			break
		assert(not result.is_empty() and result[-1]==nodes[keys[k]],"Missing traversal leg to "+str(keys[k]))
	return result
