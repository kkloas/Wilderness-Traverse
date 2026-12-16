extends RefCounted
# Joints are cut explicitly into the faceted rings; the ground and rocks share one height survey.
var rng:=RandomNumberGenerator.new()
var shafts:=FastNoiseLite.new()
var blades:=ArrayMesh.new()
var stones:Array[ArrayMesh]=[]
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
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 21:
		var theta:=rng.randf()*TAU
		var f:=Vector3(cos(theta),0.,sin(theta))
		var b:=f*sqrt(rng.randf())*.207
		var k:=Vector3(f.z,0.,-f.x)*rng.randf_range(.008,.021)
		var h:=rng.randf_range(.14,.49)
		var tip:=b+Vector3.UP*h+f*rng.randf_range(.06,.23)
		var q:=rng.randf()
		var y:=Vector3.UP
		var mid:=b.lerp(tip,.44)+Vector3.UP*.05
		put(st,b-k,y,q,0.);put(st,b+k,y,q,0.);put(st,mid+k*.65,y,q,.53)
		put(st,b-k,y,q,0.);put(st,mid+k*.65,y,q,.53);put(st,mid-k*.65,y,q,.53)
		put(st,mid-k*.65,y,q,.53);put(st,mid+k*.65,y,q,.53);put(st,tip,y,q,1.)
		if i%6==0:
			var seed:=tip-Vector3.UP*.075-f*.022
			put(st,seed-k*.52,y,1.,.85);put(st,seed+k*.52,y,1.,.85);put(st,tip+Vector3.UP*.055,y,1.,1.)
	st.set_material(weather.cover_mat)
	st.index()
	return st.commit()

func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var normal:=(b-a).cross(c-a).normalized()
	if normal.dot((a+b+c)/3.)<0:normal=-normal
	for q:Vector3 in [a,b,c]:put(st,q,normal,q.y*2.)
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
		var v:=Vector3(signf(x)*pow(absf(x),.66),0.,signf(z)*pow(absf(z),.66))*.5
		var corner:=v*rng.randf_range(.79,1.13)
		ps.append(corner*.86-Vector3.UP*.59)
		ps.append(corner+Vector3.UP*rng.randf_range(-.21,.17))
		ps.append(corner*rng.randf_range(.71,.97)+Vector3.UP*(.395+slope*x*.58+rng.randf_range(-.048,.043)))
	for i in n:
		var a:=i*3;var b:=((i+1)%n)*3
		for k in 2:
			tri(st,ps[a+k],ps[b+k],ps[b+k+1])
			tri(st,ps[a+k],ps[b+k+1],ps[a+k+1])
		tri(st,ps[a+2],ps[b+2],Vector3(.028,.494,-.019))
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

func flush()->void:
	for id:int in inst:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=blades if id<0 else stones[id]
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
		outcrop(q+side*d*t[2]*.208,Vector3(t[2]*.61,t[3],t[4]),ang,.70 if d<0. else 1.23,.09*d)
		outcrop(q-side*d*t[2]*.27,Vector3(t[2]*.405,t[3]*.80,t[4]*.87),ang,.87 if d<0. else 1.33,-.08*d)

	# Scree skirts under the split, then sparse avalanche fragments dragged along the gully.
	for j in range(1750):
		var left:=j%2==0
		var home:Vector2=[base-side*2.75-ahead*.65,base+side*2.85+ahead*.4,stage.TREE,stage.LOOK,Vector2(312,-418)][j%5]
		var p:=home+Vector2(rng.randfn(0.,3.4),rng.randfn(0.,3.4))
		var ds:float=stage.field(p).y
		if ds<.83 or p.distance_to(stage.TREE)<.84:continue
		var w:=.039+pow(rng.randf(),3.)*.43
		var h:=w*rng.randf_range(.18,.67)
		var tint:=Color(.67,.64,.62).lerp(Color(1.24,1.17,1.12),rng.randf())
		scatter(j%7,stage.at(p,.23*h),Vector3(w,h,w*.79),rng.randf()*TAU,tint,rng.randf_range(-.16,.2))
	for j in 740:
		var q:=rng.randf()*TAU
		var p:Vector2=stage.TREE+Vector2(cos(q),sin(q))*rng.randf_range(5.3,32.)
		var d:float=stage.field(p).y
		if d<2.7 or stage.fjord(p):continue
		var s:=.18+pow(rng.randf(),2.8)*1.43
		scatter(j%7,stage.at(p,s*.21),Vector3(1.35,.68,.94)*s,-.32+rng.randf_range(-.6,.6),Color(.93,.92,.84),rng.randf_range(-.44,.44),s>1.14)
	for i in 26:
		var p:Vector2=base+side*rng.randf_range(-16.,16.)+ahead*rng.randf_range(-12.,41.)
		if absf((p-base).dot(side))<3.4:continue
		outcrop(p,Vector3(1.8,.92,1.39)*rng.randf_range(.39,1.2),-.32,.88,.15)
	flush()

func build(level,sky)->void:
	stage=level;weather=sky
	stage.add_child(support)
	rng.seed=9422
	blades=tuft()
	for i in 7:stones.append(jointed(i))
	landmarks()
