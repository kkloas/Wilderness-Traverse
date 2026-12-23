extends RefCounted

# BakeFoothills samples the same valley at 1.5 m underfoot and 6 m
# outside the walkable rectangle. Join the two rings at their true edges.
const WIDTH:=322
const DEPTH:=309
const STEP:=6.
const PAD:=105
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var indices:=PackedInt32Array()

# Walk two polylines in order. The last interval on each side can be
# shorter than four ground cells, so join by fraction, not a fixed ratio.
func stitch(stage,first:int,stride:int,count:int,start:int,step:int,steps:int)->void:
	var base:=points.size()
	for k in count:
		var cell:=first+stride*k
		@warning_ignore("integer_division")
		var p:Vector2=stage.ORIGIN+Vector2(cell%stage.NX,cell/stage.NX)*stage.STEP
		points.append(Vector3(p.x,stage.h[cell],p.y))
		normals.append(Vector3.UP)
	var i:=0
	var j:=0
	while i<count-1 or j<steps:
		indices.append(base+i)
		indices.append(start+j*step)
		if j>=steps or (i+1)*steps<=(j+1)*(count-1):
			i+=1
			indices.append(base+i)
		else:
			j+=1
			indices.append(start+j*step)

func build(stage,field:Texture2D)->void:
	var h:=FileAccess.get_file_as_bytes("res://ch01/env/hills.bin").to_float32_array()
	assert(h.size()==WIDTH*DEPTH)
	var lo:=PAD-1
	var right:=PAD+ceili((stage.NX-1)*stage.STEP/STEP)+1
	var bottom:=PAD+ceili((stage.NZ-1)*stage.STEP/STEP)+1
	points.resize(h.size())
	normals.resize(h.size())
	for z in DEPTH:
		for x in WIDTH:
			var i:=z*WIDTH+x
			points[i]=Vector3(stage.ORIGIN.x+(x-PAD)*STEP,h[i],stage.ORIGIN.y+(z-PAD)*STEP)
			var dx:=h[maxi(0,x-1)+z*WIDTH]-h[mini(WIDTH-1,x+1)+z*WIDTH]
			var dz:=h[maxi(0,z-1)*WIDTH+x]-h[mini(DEPTH-1,z+1)*WIDTH+x]
			normals[i]=Vector3(dx,2.*STEP,dz).normalized()
			if x>=WIDTH-1 or z>=DEPTH-1 or (x>=lo and x<right and z>=lo and z<bottom):continue
			indices.append(i)
			indices.append(i+1)
			indices.append(i+WIDTH)
			indices.append(i+1)
			indices.append(i+WIDTH+1)
			indices.append(i+WIDTH)
	stitch(stage,0,1,stage.NX,lo*WIDTH+lo,1,right-lo)
	stitch(stage,(stage.NZ-1)*stage.NX,1,stage.NX,bottom*WIDTH+lo,1,right-lo)
	stitch(stage,0,stage.NX,stage.NZ,lo*WIDTH+lo,WIDTH,bottom-lo)
	stitch(stage,stage.NX-1,stage.NX,stage.NZ,lo*WIDTH+right,WIDTH,bottom-lo)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var canopy:=ShaderMaterial.new()
	canopy.shader=preload("res://ch01/env/wooded_hills.gdshader")
	canopy.set_shader_parameter("field",field)
	canopy.set_shader_parameter("season_tint",float(Scenario.trail.season-1))
	stage.highland.woodland_materials.append(canopy)
	mesh.surface_set_material(0,canopy)
	var node:=MeshInstance3D.new()
	node.name="ForestWatershed"
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(node)
