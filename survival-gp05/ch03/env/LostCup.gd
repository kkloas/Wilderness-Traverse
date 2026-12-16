extends MeshInstance3D
# A chipped enamel mug suspended from a faded tie. One surface, no interaction.
var tool:=SurfaceTool.new()
var n:=0

func _join(ring:PackedVector3Array,color:Color,first:bool)->void:
	var size:=ring.size()
	for i in size:
		tool.set_color(color.srgb_to_linear())
		tool.add_vertex(ring[i])
		if not first:
			var b:=n-i+(i+1)%size
			for j in [n-size,b-size,n,b-size,b,n]:tool.add_index(j)
		n+=1

func _cord(path:PackedVector3Array,width:float,color:Color)->void:
	for j in path.size():
		var axis:=path[maxi(j-1,0)].direction_to(path[mini(j+1,path.size()-1)])
		var x:=axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.RIGHT).normalized()
		var y:=axis.cross(x)
		var ring:=PackedVector3Array()
		for i in 8:ring.append(path[j]+width*(cos(i*PI*.25)*x+sin(i*PI*.25)*y))
		_join(ring,color.lightened(.065*(j%2)),j==0)

func _ready()->void:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pivot:=Vector3(.041,.515,.071)
	var tilt:=Basis(Vector3.FORWARD,.99)*Basis(Vector3.RIGHT,.34)
	for row in [[.001,-.064,"4e4432"],[.052,-.064,"77705f"],[.061,-.055,"c5b492"],[.063,-.036,"eccf9b"],[.064,-.033,"9b3924"],[.064,-.027,"bf4a29"],[.064,-.024,"f8dead"],[.066,.046,"e4cca7"],[.067,.054,"203748"],[.069,.06,"284a57"],[.064,.063,"52606a"],[.061,.056,"344148"],[.06,.05,"cab58d"],[.058,-.046,"97886e"],[.001,-.05,"867761"]]:
		var rim:=PackedVector3Array()
		for i in 32:
			var theta:=TAU*i/32.
			rim.append(pivot+tilt*Vector3(cos(theta)*row[0],row[1],sin(theta)*row[0]))
		_join(rim,Color(row[2]),n==0)
	var handle:=PackedVector3Array()
	for i in 15:
		var a:=PI*i/14.
		handle.append(pivot+tilt*Vector3(-.061-.041*sin(a),.04*cos(a),0.))
	_cord(handle,.007,Color("958974"))
	var red:=Color("ac432e")
	_cord([Vector3(-.033,.754,-.101),Vector3(.049,.745,-.094),Vector3(.048,.741,-.003),Vector3(-.046,.757,-.012),Vector3(-.044,.764,-.101),Vector3(.039,.766,-.096),Vector3(.044,.754,-.021),Vector3(.007,.738,-.003),Vector3(-.021,.60,.056),Vector3(-.01,.584,.077),Vector3(-.007,.61,.087),Vector3(.022,.748,-.007)],.008,red)
	for i in 9:
		var ring:=PackedVector3Array()
		for k in 4:
			var x:=.018-.022*i+.028*sin(.86*i)
			ring.append(Vector3(x+(.024 if k in [0,1] else -.024),.75-.055*i+.009*sin(i+k),.009*i+(.004 if k in [0,3] else 0.)))
		_join(ring,red.lightened(.05*(i%3)),i==0)
	tool.generate_normals()
	tool.index()
	var enamel:=StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo=true
	enamel.roughness=.68
	enamel.cull_mode=BaseMaterial3D.CULL_DISABLED
	tool.set_material(enamel)
	mesh=tool.commit()
	visibility_range_end=28.
	tool=null
