extends RefCounted

# The packed woodland assets encode a spray as three successive left/right
# pairs. Split these into a bent leader and offset lateral shoots at load time.
# Rebuild only leaf surfaces, once per species. Keep authored wood and UVs.
static func branch_mesh(source:ArrayMesh,key:String)->ArrayMesh:
	if source.get_surface_count()!=2:return source
	if key=="witness":return source.duplicate() as ArrayMesh
	var data:=source.surface_get_arrays(1)
	var pos:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	if pos.size()%6!=0:return source
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var uvs:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,pos.size(),6):
		var foot:=(pos[i]+pos[i+1])*.5
		var end:=(pos[i+4]+pos[i+5])*.5
		var axis:=(end-foot).normalized()
		var span:=pos[i+1]-pos[i]
		var phase:=sin(i*2.319+foot.z*4.13)
		var count:=2 if key.begins_with("far") else 3
		for j in count:
			var flank:=(1. if phase>0. else -1.)*(-1. if j==2 else 1.)
			var k:=.58 if j==0 else .37
			if count==2:k+=.12
			var bend:=.24*phase if j==0 else flank*(.73+.45*phase)
			var side:=span.rotated(axis,bend)*k*.5
			var height:=normals[i]*span.length()
			var start:=foot if j==0 else foot.lerp(end,.21+.09*flank)
			var finish:=end if j==0 else foot.lerp(end,.72+.13*phase)+span*(.265*flank)+height*flank*.14
			for n in 6:
				var t:=float(n>>1)*.5
				var g:=1. if n%2==1 else -1.
				var mid:=start.lerp(finish,t)+height*(t*(1.-t)*(.27+.15*phase))
				var p:=mid+side*g*(.83+.17*sin(PI*t))
				var normal:=(normals[i+n]+side.normalized()*.37*g+axis*t*.23).normalized()
				tool.set_uv(uvs[i+n])
				tool.set_uv2(tags[i+n])
				tool.set_normal(normal)
				tool.set_color(colors[i+n].darkened(.13*(1.-t)))
				tool.add_vertex(p)
			var idx:=i*count+j*6
			for index:int in [0,1,2,2,1,3,2,3,4,4,3,5]:
				tool.add_index(idx+index)
	var tree:=source.duplicate() as ArrayMesh
	tree.surface_remove(1)
	tool.commit(tree)
	return tree
