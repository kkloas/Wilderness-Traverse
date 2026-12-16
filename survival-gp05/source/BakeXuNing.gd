extends SceneTree

# Godot 4.6 --headless --script res://source/BakeXuNing.gd -- --hiker-preview
# Fit a second skin to the CC0 Trek rig. Preserve its UVs, garment zones,
# bind weights and boot sockets. The game supplies the shared fabric material.
const OUT:="res://characters/rig/XuNing.res"
const HEAD:=17
const CHEST:=11

func shape(p:Vector3)->Vector3:
	var x:=absf(p.x)
	var y:=p.y
	var z:=p.z
	var waist:=exp(-pow((y-1.098)/.151,2.))
	var shoulders:=exp(-pow((y-1.392)/.135,2.))
	var hip:=exp(-pow((y-.877)/.126,2.))
	var torso:=1.-smoothstep(.225,.35,x)
	var front:=smoothstep(-.065,.045,z)
	var side:=signf(p.x)
	p.x*=1.+(.055*hip-.17*waist-.093*shoulders)*torso
	p.z-=front*(z-.048)*(.15*waist+.052*hip)*torso
	# Keep the chest strap seated against the shell and taper the sleeves.
	p.z+=.014*exp(-pow((y-1.282)/.075,2.))*torso*front
	p.x-=side*.026*smoothstep(.22,.33,x)*(1.-smoothstep(.34,.53,x))
	p.z-=(z-.04)*.115*smoothstep(.22,.33,x)
	var leg:=smoothstep(.25,.6,y)*(1.-smoothstep(.69,.85,y))*torso
	p.x-=(p.x-side*.108)*leg*.124
	p.z-=(z-.055)*leg*.09
	# Taper jaw and bridge, open the eye sockets and relax the inner brow.
	var face:=smoothstep(1.53,1.62,y)*smoothstep(.052,.14,z)
	var eye:=exp(-pow((x-.034)/.021,2.))*face
	p.x*=1.-face*(.065+.085*(1.-smoothstep(1.58,1.654,y)))
	p.x+=side*(x-.034)*eye*.22
	p.y+=eye*(y-1.654)*.11+.002*exp(-pow((y-1.671)/.013,2.))*face
	p.z-=face*(.005+.012*exp(-pow(x/.015,2.))+.004*smoothstep(1.66,1.68,y))
	return p

func fit(src:Mesh)->ArrayMesh:
	var a:=src.surface_get_arrays(0)
	var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	for i in verts.size():
		var p:=verts[i]
		var v:=shape(p)
		# Transform seam normals and tangent directions with the local deformation.
		var frame:=Basis(shape(p+Vector3(.0005,0,0))-v,shape(p+Vector3(0,.0005,0))-v,shape(p+Vector3(0,0,.0005))-v)
		normals[i]=(frame.inverse().transposed()*normals[i]).normalized()
		var t:=(frame*Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])).normalized()
		for k in 3:tangents[4*i+k]=t[k]
		colors[i].a=1.-smoothstep(1.596,1.625,p.y)*smoothstep(.076,.138,p.z)
		verts[i]=v
	a[Mesh.ARRAY_VERTEX]=verts
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TANGENT]=tangents
	a[Mesh.ARRAY_COLOR]=colors
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return result

# Swept strands follow the head at the roots and settle on the jacket below.
var strand_vertices:=0

func strand(st:SurfaceTool,path:Array[Vector4],tint:Color)->void:
	const N:=8
	for i in path.size():
		var v:=path[i]
		var delta:=path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]
		var axis:=Vector3(delta.x,delta.y,delta.z).normalized()
		var u:=axis.cross(Vector3.RIGHT).normalized()
		var w:=axis.cross(u)
		var head:=smoothstep(1.443,1.63,v.y)
		for j in N:
			var normal:=u*cos(TAU*j/N)+w*sin(TAU*j/N)
			st.set_color(tint.srgb_to_linear())
			st.set_bones(PackedInt32Array([HEAD,CHEST,0,0]))
			st.set_weights(PackedFloat32Array([head,1.-head,0.,0.]))
			st.set_normal(normal)
			st.add_vertex(Vector3(v.x,v.y,v.z)+normal*v.w)
			strand_vertices+=1
			if i>0:
				var idx:=strand_vertices-1
				var next:=idx+1 if j<N-1 else idx+1-N
				for k in [idx-N,idx,next-N,next-N,idx,next]:st.add_index(k)

func braids(result:ArrayMesh)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s:float in [-1.,1.]:
		for j in 7:
			var f:=j/6.
			var lock:Array[Vector4]=[
				Vector4(s*(.035+f*.046),1.715,.158-f*.126,.017),
				Vector4(s*(.064+f*.026),1.672,.141-f*.093,.014),
				Vector4(s*(.076+f*.026),1.639,.131-f*.074,.013),
				Vector4(s*(.093+f*.014),1.595,.128-f*.051,.015),
				Vector4(s*(.096+f*.02),1.558,.15-f*.031,.014),
				Vector4(s*.11,1.511,.177,.014)]
			strand(st,lock,Color("20191c").lightened(.034*(j%3)))
		strand(st,[Vector4(s*.044,1.697,.162,.008),Vector4(s*.061,1.671,.16,.006),Vector4(s*.07,1.646,.145,.004),Vector4(s*.063,1.625,.158,.0005)],Color("392720"))
		for j in 3:
			var plait:Array[Vector4]=[]
			for i in 53:
				var f:=i/52.
				var a:=f*TAU*3.+TAU*j/3.
				var x:=.108+.018*sin(f*PI+s*.21)-.016*f
				var z:=.168+.053*smoothstep(0.,.36,f)
				plait.append(Vector4(s*(x+.009*cos(a)),1.527-.222*f,z+.006*sin(2.*a),.013-.005*f))
			strand(st,plait,[Color("20191b"),Color("342222"),Color("402e29")][j])
		var end:=s*(.092+.018*sin(PI+s*.21))
		strand(st,[Vector4(end,1.32,.221,.01),Vector4(end,1.313,.221,.021),Vector4(end,1.30,.221,.02),Vector4(end,1.297,.221,.01)],Color("227b7b"))
		strand(st,[Vector4(end,1.31,.221,.01),Vector4(end,1.28,.224,.017),Vector4(end+s*.007,1.255,.218,.002)],Color("30201d"))
	var hair:=StandardMaterial3D.new()
	hair.vertex_color_use_as_albedo=true
	hair.roughness=.63
	st.set_material(hair)
	st.commit(result)

func _initialize()->void:
	var actor:=preload("res://characters/rig/Trek.glb").instantiate()
	var skin:MeshInstance3D=actor.get_node("Armature/Skeleton3D/char1")
	assert(skin.skin.get_bind_name(HEAD)=="Head" and skin.skin.get_bind_name(CHEST)=="Spine")
	var fitted:=fit(skin.mesh)
	braids(fitted)
	var err:=ResourceSaver.save(fitted,OUT,ResourceSaver.FLAG_COMPRESS)
	print("Xu Ning skin ",fitted.get_surface_count()," surfaces, save ",error_string(err))
	actor.free()
	quit(err)
