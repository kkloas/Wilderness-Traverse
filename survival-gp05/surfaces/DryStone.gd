extends RefCounted

# All the stones of a local group share one draw, including the fabric and wire.
# Dimensions are in metres. Local +Z faces the walker.
var tool:=SurfaceTool.new()
var rng:=RandomNumberGenerator.new()
var paint:ShaderMaterial
var weathering:=FastNoiseLite.new()
var relief:=0.
var divisions:=0
var center:=Vector3.ZERO
var axes:=Basis.IDENTITY
var radii:=Vector3.ONE

func _init(material:ShaderMaterial,seed_value:int)->void:
	paint=material
	rng.seed=seed_value
	weathering.seed=seed_value
	weathering.frequency=1.76
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

static func material()->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://surfaces/dry_stone.gdshader")
	mat.set_shader_parameter("granite",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	mat.set_shader_parameter("relief",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
	mat.set_shader_parameter("grain",preload("res://ch02/landmarks/grain.png"))
	return mat

func finish(parent:Node3D,label:String)->MeshInstance3D:
	tool.set_material(paint)
	var node:=MeshInstance3D.new()
	node.name=label
	node.mesh=tool.commit()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(node)
	return node

func capstone(root:Node3D,top:Vector3)->void:
	stone(top+Vector3(.009,.046,0.),Vector3(.206,.098,.144),-.29,2.06,.06)
	finish(root,"Capstone").visible=false

func vertex(p:Vector3,n:Vector3,light:float,snow:float)->void:
	if divisions>0:
		var delta:=axes.transposed()*(p-center)
		var radial:Vector3=axes*(delta/radii).normalized()
		n=n.lerp(radial,.39 if divisions==2 else .29).normalized()
	tool.set_normal(n)
	tool.set_uv(Vector2(light,snow))
	tool.add_vertex(p)

func face(a:Vector3,b:Vector3,c:Vector3,light:Vector3,snow:float,rounding:=Vector3.ZERO)->void:
	if divisions>0:
		fracture(a,b,c,light,snow,rounding,divisions)
		return
	triangle(a,b,c,light,snow,rounding)

func erode(p:Vector3)->Vector3:
	var grain:=weathering.get_noise_3dv(p)+.3*weathering.get_noise_3dv(p*5.3)
	return p+(p-center).normalized()*grain*relief

func fracture(a:Vector3,b:Vector3,c:Vector3,light:Vector3,snow:float,r:Vector3,depth:int)->void:
	if depth==0:
		triangle(a,b,c,light,snow,r)
		return
	# The same edge midpoint is displaced on both incident faces.
	var ab:=erode((a+b)*.5)
	var bc:=erode((b+c)*.5)
	var ac:=erode((a+c)*.5)
	var u:=(light.x+light.y)*.5
	var v:=(light.y+light.z)*.5
	var w:=(light.z+light.x)*.5
	fracture(a,ab,ac,Vector3(light.x,u,w),snow,r,depth-1)
	fracture(ab,b,bc,Vector3(u,light.y,v),snow,r,depth-1)
	fracture(ac,bc,c,Vector3(w,v,light.z),snow,r,depth-1)
	fracture(ab,bc,ac,Vector3(u,v,w),snow,r,depth-1)

func triangle(a:Vector3,b:Vector3,c:Vector3,light:Vector3,snow:float,rounding:Vector3)->void:
	var n:=(b-a).cross(c-a).normalized()
	n=(n+rounding).normalized()
	vertex(a,n,light.x,snow)
	vertex(c,n,light.z,snow)
	vertex(b,n,light.y,snow)

func tint(value:float)->Color:
	var warm:=rng.randf_range(-.055,.095)
	return Color(1.+warm,1.,1.-warm)*value

# Four rings around a split block. An irregular footprint is carried through
# all the rings so the arrises line up. The bearing faces stay nearly flat.
func stone(pos:Vector3,dim:Vector3,yaw:float,tone:float,lean:=0.,pitch:=0.,shelter:=1.,squareness:=.48)->void:
	var pose:=Basis.from_euler(Vector3(pitch,yaw,lean))
	var half:=dim*.5
	var size:=minf(half.x,half.z)
	var chip:=minf(size*.37,half.y*.54)
	center=pos
	axes=pose
	radii=half
	# Only the large granite outcrops warrant extra geometry at arm's length.
	divisions=2 if size>.79 else (1 if size>.43 and half.y>.14 else 0)
	relief=minf(.182,half.y*.29)
	var steps:=16 if size>.45 else (12 if size>.14 else 8)
	var verts:=PackedVector3Array()
	verts.resize(steps*4)
	var cut:=rng.randf_range(.81,1.19)
	var tilt:=rng.randf_range(-.13,.13)
	var skew:=rng.randf_range(-.16,.16)
	var wedge:=rng.randf_range(-.32,.32)
	var shift:=rng.randf_range(.03,.34)
	tool.set_color(tint(tone*.38))
	tool.set_uv2(Vector2(0.,rng.randf()*8.))
	for i in steps:
		var rot:=TAU*(i+shift+rng.randf_range(-.17,.17))/steps
		var cx:=cos(rot)
		var cz:=sin(rot)
		var x:=signf(cx)*pow(absf(cx),squareness)
		var z:=signf(cz)*pow(absf(cz),squareness)
		var edge:=rng.randf_range(.86,1.083)
		var q:=Vector3((x+tilt*z)*edge*half.x,0.,(z+skew*x)*edge*half.z)
		var bevel:=chip*rng.randf_range(.38,1.28)
		if divisions==2:bevel=minf(bevel*1.31,half.y*.71)
		for j in 4:
			var side:float=1. if j>1 else -1.
			var inset:float=bevel if j==0 or j==3 else .0
			var r:=q-Vector3(x*inset,0.,z*inset)
			r.x+=side*skew*chip
			r.z+=side*tilt*chip
			r.y=side*(half.y*(.95+x*wedge*.5)-(.0 if inset>0. else bevel*cut))
			r.y+=rng.randf_range(-.15,.15)*chip
			verts[4*i+j]=pos+pose*r
	var base:=pos-pose.y*half.y
	var top:=pos+pose.y*half.y
	const LIGHT:=[.175,.52,1.,1.07]
	for i in steps:
		var first:=4*i
		var next:=4*((i+1)%steps)
		face(base,verts[first+0],verts[next],Vector3(.32,.36,.36),0.)
		face(top,verts[next+3],verts[first+3],Vector3(1.,1.,1.),shelter)
		for j in 3:
			var a:=verts[first+j]
			var b:=verts[next+j]
			var c:=verts[next+j+1]
			var d:=verts[first+j+1]
			var r:Vector3=((a+c)*.5-pos).normalized()*.24
			# Occlusion under projecting courses, strongest on the big tors.
			var lo:float=LIGHT[j]
			var hi:float=LIGHT[j+1]
			if divisions==2:
				lo*=.34 if j==0 else (.71 if j==1 else 1.)
				hi*=.71 if j==0 else 1.
			face(a,d,c,Vector3(lo,hi,hi),shelter,r)
			face(a,c,b,Vector3(lo,hi,lo),shelter,r)
	divisions=0

func tube(points:PackedVector3Array,radius:float,color:Color,wood:=false)->void:
	tool.set_color(color)
	tool.set_uv2(Vector2(3. if wood else 2.,0.))
	var last:=PackedVector3Array()
	var normal:=Vector3.FORWARD
	for i in points.size():
		var tangent:=points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
		normal=normal.slide(tangent).normalized()
		if normal.length_squared()<.1:normal=tangent.cross(Vector3.UP).normalized()
		var ring:=PackedVector3Array()
		for j in 8:
			var r:=radius*(1.+.11*sin(3.*j+i*.8)) if wood else radius
			var chip:=tangent*(.085*sin(2.5*j)) if wood and i==points.size()-1 else Vector3.ZERO
			ring.append(points[i]+normal.rotated(tangent,j*PI*.25)*r+chip)
		if i>0:
			for j in 8:
				var k:=(j+1)%8
				face(last[j],last[k],ring[k],Vector3(.8,1.,.94),.12)
				face(last[j],ring[k],ring[j],Vector3(.8,.94,1.),.12)
				if i==points.size()-1:face(points[i],ring[j],ring[k],Vector3.ONE,.3)
		last=ring

# A knot pinned between courses with two differently folded ends.
func cloth(at:Vector3,width:float,drop:float,yaw:float)->void:
	var b:=Basis(Vector3.UP,yaw)
	tool.set_uv2(Vector2(1.,0.))
	for k in 2:
		tool.set_color(Color(.52,.013,.009) if k==0 else Color(.34,.004,.012))
		var last:=PackedVector3Array()
		for i in 11:
			var t:=i*.1
			var ring:=PackedVector3Array()
			for j in 6:
				var u:=(j-2.5)/5.
				var x:=(u*(1.+.16*sin(t*4.))+(1.96*t if k else -.58*t)+.09*sin(6.*t))*width
				var y:=-drop*t*(.51 if k else 1.)+.24*x*u
				var z:=width*(.19*sin(u*9.+t*3.2)+.91*sin(t*1.7)+.12*sin(t*9.)+.21*k)
				ring.append(at+b*Vector3(x,y,z))
			if i>0:
				for j in 5:
					face(last[j],last[j+1],ring[j],Vector3(.86,.91,1.),.12)
					face(ring[j],last[j+1],ring[j+1],Vector3(1.,.91,1.),.12)
			last=ring

# An uneven bed of capstones with one of three different constructions:
# a split footing, a square column or a stack of thin flagstones.
func pile(base:Vector3,span:float,height:float,count:int,style:int)->Vector3:
	var bearing:=rng.randf_range(-.57,.57)
	var y:=-height*.12
	var head:=Vector3.ZERO
	var weights:=PackedFloat32Array()
	var total:=0.
	for i in count:
		var weight:=(1.9 if i==0 else rng.randf_range(.64,1.44))*(.68 if i==count-1 else 1.)
		weights.append(weight)
		total+=weight
	for i in count:
		var t:=float(i)/(count-1)
		var rise:=height*1.12*weights[i]/total
		var scale:=lerpf(1.,.34,pow(t,1.39 if style==1 else .76))
		var width:=scale*span*rng.randf_range(.88,1.1)
		var depth:=width*rng.randf_range(.63,.92)
		var off:=Vector3(sin(i*2.5)*.051+t*bearing*.136,0.,cos(i*1.8)*.032)*span
		var p:=base+off+Vector3.UP*(y+rise*.5)
		var angle:=bearing+rng.randf_range(-.67,.67)
		var tilt:=rng.randf_range(-.13,.13)*(1.-t)
		var value:=rng.randf_range(.84,1.78)
		if style==0 and i==1 and count>4:
			var dir:=Vector3(cos(bearing),0.,-sin(bearing))
			stone(p-dir*width*.24,Vector3(width*.58,rise*1.18,depth),bearing,value,-.085)
			stone(p+dir*width*.26,Vector3(width*.5,rise*1.09,depth*.88),bearing+.08,1.14,.06)
		else:
			stone(p,Vector3(width,rise*1.13,depth),angle,value,tilt,-tilt*.35,1.,.31 if style==2 else .54)
		y+=rise
		head=base+off+Vector3.UP*y
	return head
