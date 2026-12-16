extends SceneTree
func block(f:FileAccess)->PackedByteArray:
	return f.get_buffer(f.get_32())
func _init():
	var f:=FileAccess.open("res://ch02/tools/meshes.raw",FileAccess.READ)
	while f.get_position()<f.get_length():
		var id:=block(f).get_string_from_utf8()
		var m:=ArrayMesh.new()
		for j in f.get_32():
			var a:Array=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=block(f).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=block(f).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV]=block(f).to_vector2_array()
			a[Mesh.ARRAY_TEX_UV2]=block(f).to_vector2_array()
			var c:=block(f).to_float32_array()
			var t:=PackedColorArray()
			t.resize(c.size()/4)
			for i in t.size():
				t[i]=Color(c[4*i],c[4*i+1],c[4*i+2],1.)
			a[Mesh.ARRAY_COLOR]=t
			a[Mesh.ARRAY_INDEX]=block(f).to_int32_array()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		var err:=ResourceSaver.save(m,"res://ch02/landmarks/"+id+".res",ResourceSaver.FLAG_COMPRESS)
		if err!=OK: push_error(err); quit(1); return
	quit()

