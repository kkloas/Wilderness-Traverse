extends Node3D
# 天脊 • one measured surface, a windward and a leeward route, one physical landmark.
const M:=Vector2(687,-905)
const Pass=preload("res://Crossing.gd")
const GATE:=Pass.PASS
const FWD:=Pass.UPHILL
const LAT:=Pass.ACROSS_PASS
const Y0:=221.66
var world:=Environment.new()
var sun:=DirectionalLight3D.new()
var skyline:=preload("res://ch03/env/Skyline.gd").new()
var player:=CharacterBody3D.new()
var camera:=Camera3D.new()
var wind:=AudioStreamPlayer.new()
var feet:=AudioStreamPlayer.new()
var ring:=AudioStreamPlayer3D.new()
var prompt:=Label.new()
var saddle_cairn:Node3D
var upper:=PackedVector2Array()
var lee:=PackedVector2Array()
var approach:=PackedVector2Array()
var rel:=PackedFloat32Array()
var attr:=PackedByteArray()
var nx:=0
var nz:=0
var offset:=Vector2.ZERO
var cleared:=false
var manual:=false
var bank_t:=-1.
var event_t:=-1.
var bank_used:=false
var event_count:=0
var exposure:=0.
var step:=0.
var cadence:=0.
var cur_vel:=Vector2.ZERO
var waiting:=0.
var auto:=false
var fork:=false
var run_mode:=false
var reverse:=false
var alternate:=false
var route:=PackedVector2Array()
var cursor:=0
var seconds:=0.
var last_dist:=1e5
var stall:=0.
var last_ok:=Vector2.ZERO
var max_offset:=0.
var dense_frames:=0
var walk_s:=0.
var trial:=PackedStringArray()
var snowpack:Variant
var rig:Node3D
var bob_phase:=0.

func main(i:int)->Vector2:return upper[clampi(i+26,0,upper.size()-1)]
func tangent(i:int,low:bool=false)->Vector2:
	if low:return lee[mini(i+1,205)].direction_to(lee[maxi(i-1,0)])*-1.
	return main(i-1).direction_to(main(i+1))
func shift(i:int,d:float,low:bool=false)->Vector2:
	var t:=tangent(i,low)
	return (lee[i] if low else main(i))+Vector2(-t.y,t.x)*d
func p2(v:Vector3)->Vector2:return Vector2(v.x,v.z)
func ground_y(p:Vector2)->float:
	var d:=p-offset
	var col:=clampi(floori(d.x),0,nx-2);var row:=clampi(floori(d.y),0,nz-2)
	var x:=clampf(d.x-col,0,1);var z:=clampf(d.y-row,0,1)
	var i:=col+row*nx
	if x+z<1.:return rel[i]+(rel[i+1]-rel[i])*x+(rel[i+nx]-rel[i])*z
	return rel[i+nx+1]+(rel[i+nx]-rel[i+nx+1])*(1.-x)+(rel[i+1]-rel[i+nx+1])*(1.-z)
func at(p:Vector2,lift:float=0.)->Vector3:return Vector3(p.x,ground_y(p)+lift,p.y)
func idx(p:Vector2)->int:
	var d:=p-offset
	return clampi(roundi(d.x),0,nx-1)+clampi(roundi(d.y),0,nz-1)*nx
func granite(p:Vector2)->float:return attr[idx(p)+nx*nz]/255.
func footpath(p:Vector2)->float:return attr[idx(p)]*(8./255.)
func closest(q:Vector2)->Vector3:
	var best:=1e12
	var found:=0
	var low:=false
	for l in [false,true]:
		var p:PackedVector2Array=lee if l else upper
		for i in range(0,p.size(),6):
			var d:=q.distance_squared_to(p[i])
			if d<best:best=d;found=i;low=l
	var path:PackedVector2Array=lee if low else upper
	var k:=found
	for j in range(maxi(0,k-6),mini(path.size(),k+7)):
		var d:=q.distance_squared_to(path[j])
		if d<best:best=d;found=j
	var j:=clampi(found,1,path.size()-2)
	var advance:float=(q-path[found]).dot((path[j+1]-path[j-1]).normalized())
	var value:=found+advance
	if not approach.is_empty() and q.x>=main(920).x:
		return Vector3(920.,minf(sqrt(best),Pass.gap(q,approach)),0.)
	return Vector3(240.+value/205.*160. if low else value-26.,sqrt(best),1. if low else 0.)
# Shared by the metre survey and the adjacent map's lower resolution
# preview. Break the old round eastern shoulder into a pair of descending
# rock ribs. This lies east of the gate and south of the station approach.
static func carve_foothills(heights:PackedFloat32Array,width:int,origin:Vector2)->void:
	var noise:=FastNoiseLite.new()
	noise.seed=75239
	noise.frequency=.035
	noise.fractal_octaves=4
	for z in range(-589,-387):
		for x in range(544,831):
			var i:=(z-int(origin.y))*width+x-int(origin.x)
			var w:=smoothstep(544.,598.,x)*(1.-smoothstep(776.,831.,x))
			w*=smoothstep(-589.,-533.,z)*(1.-smoothstep(-437.,-388.,z))
			var side:=x-674.+.36*(z+481.)
			var chips:=noise.get_noise_2d(x,z)
			var cleft:=side+11.*chips+4.*sin(z*.072)
			var ledge:=absf(noise.get_noise_2d(.74*side,.38*z))
			var run:=smoothstep(-556.,-465.,z+13.*chips)
			var notch:=1.-smoothstep(1.,16.+run*11.,absf(cleft))
			var ravine:=1.-smoothstep(1.,8.+run*6.,absf(cleft-43.-.32*(z+493.)))
			var shoulder:=6.2*chips-13.*ledge-23.*notch-10.*ravine
			heights[i]+=w*(shoulder+3.1*noise.get_noise_2d(x*2.54,z*2.2))
	# Below the timberline only. Incised tributaries run across the long
	# undulations of the source surface, well below both walking lines.
	for z in range(-1048,-398):
		for x in range(220,688):
			var i:=(z-int(origin.y))*width+x-int(origin.x)
			if heights[i]>=192.:continue
			var bank:=smoothstep(0.,39.,minf(minf(x-220.,688.-x),minf(z+1048.,-398.-z)))
			bank*=1.-smoothstep(152.,192.,heights[i])
			var gully:=noise.get_noise_2d(.38*x+.19*z,.31*z)
			var rib:=noise.get_noise_2d(.66*x+.31*z+2.*gully,.46*z)
			var cut:=1.-smoothstep(.035,.39,absf(gully+.11*rib))
			heights[i]+=bank*(4.6*rib+7.4*gully-8.2*cut)

func survey()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://ch03/env/lines.json"))
	nx=data.nx;nz=data.nz;offset=Vector2(data.x0,data.z0)
	for p:Array in data.main:upper.append(Vector2(p[0],p[1]))
	for p:Array in data.lee:lee.append(Vector2(p[0],p[1]))
	var f:=FileAccess.open("res://ch03/env/relief.bin",FileAccess.READ)
	rel=f.get_buffer(nx*nz*4).to_float32_array()
	carve_foothills(rel,nx,offset)
	attr=f.get_buffer(nx*nz*2)
	var centre:=Vector2i(GATE-offset)
	for z in range(centre.y-33,centre.y+34):
		for x in range(centre.x-33,centre.x+34):
			var i:=z*nx+x
			rel[i]=Pass.saddle(offset+Vector2(x,z),rel[i])
	_survey_approach()

# Walk the actual first turn of chapter 4 before handing off. The slope,
# tread and rock mask all feed the same rendered and collidable surface.
func _survey_approach()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://ch04/lines.json"))
	for point:Array in data.edges[0][3]:
		var p:=Vector2(point[0],point[1])
		approach.append(p)
		if p.x>Pass.STATION[3].x:break
	var file:=FileAccess.open("res://ch04/relief.bin",FileAccess.READ)
	var width:=int(data.nx)
	var count:int=width*data.nz
	var heights:=file.get_buffer(4*count).to_float32_array()
	var masks:=file.get_buffer(2*count)
	var corner:=Vector2i(data.x0,data.z0)
	var east:=int(offset.x)+nx-1
	var north:=int(offset.y)
	for z in range(north,-700):
		var weight:=1.-smoothstep(-812.,-700.,z)
		# Carry the next survey around the north face. The 16 m handoff
		# only fits on the walkable saddle, not the cliffs on either side.
		var north_face:=1.-smoothstep(-996.,-952.,z)
		var start:=696.-149.*north_face
		var end:=712.+89.*smoothstep(-854.,-793.,z)
		for x in range(floori(start),east+1):
			var fade:=smoothstep(start,end,x)*weight
			var i:=idx(Vector2(x,z))
			var j:=(z-corner.y)*width+x-corner.x
			rel[i]=lerpf(rel[i],heights[j],fade)
			attr[i]=roundi(lerpf(attr[i],masks[j],fade))
			attr[i+nx*nz]=roundi(lerpf(attr[i+nx*nz],masks[j+count],fade))
	build_land(RANGE_CENTER,335.)
	if DisplayServer.get_name()=="headless" and "--full" not in trial:return
	# Sample the next survey on the same triangles as the valley. Two
	# overlapping rectangular cutouts used to expose their ends above it.
	var sample:=func(p:Vector2,base:float,run:float,hollow:float)->Vector3:
		var d:=p-Vector2(corner)
		var edge:=minf(minf(d.x,width-1.-d.x),minf(d.y,data.nz-1.-d.y))
		if edge<=0.:return Vector3(base,0.,-1.-hollow)
		var i:=int(d.x)+int(d.y)*width
		var f:=d-d.floor()
		var y:=lerpf(lerpf(heights[i],heights[i+1],f.x),lerpf(heights[i+width],heights[i+width+1],f.x),f.y)
		# Preserve the first row exactly. East of the gate the two surveys
		# already agree. On the northern shoulder they need a wider blend.
		var apron:=lerpf(99.,8.,smoothstep(700.,824.,p.x)*smoothstep(-1075.,-965.,p.y))
		var fade:=smoothstep(0.,132.,edge)*smoothstep(0.,apron,run)
		# Use the same distance haze as the adjacent range. Retain the
		# survey's exposed scree and rock gullies in its alpine mask.
		var stone:=masks[i+count]/255.
		var cover:=fade*smoothstep(94.,196.,y)*(.36+.64*stone)
		return Vector3(lerpf(base,y,fade),cover,lerpf(-1.-hollow,stone,fade))
	# The foreground fog parameters belong to this approach alone.
	skyline.preview_terrain=skyline.range_mat.duplicate() as ShaderMaterial
	_valley_apron(self,$PassDivide.mesh,skyline.preview_terrain,RANGE_CENTER,false,sample)

func _land_piece(mat:Material,vertices:PackedVector3Array,normals:PackedVector3Array,mask:PackedVector2Array,triangles:PackedInt32Array)->void:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=triangles
	arrays[Mesh.ARRAY_TEX_UV]=mask
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	var layer:=MeshInstance3D.new()
	layer.mesh=mesh
	add_child(layer)

# Bearings (radians clockwise from north) and relief controls, before datum fitting.
# Give each long climb a short broken headwall, with open saddles between.
const SKY_RIDGE:=[
	Vector2(-PI,227),Vector2(-2.34,185),Vector2(-1.68,205),Vector2(-1.31,334),
	Vector2(-1.17,352),Vector2(-.95,253),Vector2(-.79,292),Vector2(-.54,404),
	Vector2(-.48,399),Vector2(-.41,368),Vector2(-.34,374),Vector2(-.13,316),
	Vector2(-.08,283),Vector2(.03,328),Vector2(.11,324),Vector2(.29,366),
	Vector2(.36,342),Vector2(.56,276),Vector2(.85,359),Vector2(1.05,422),
	Vector2(1.18,375),Vector2(1.53,207),Vector2(1.98,215),Vector2(2.31,369),
	Vector2(2.47,345),Vector2(2.59,279),Vector2(2.86,308),Vector2(PI,227)]
const EAST_RIDGE:=[
	Vector2(-PI,206),Vector2(-2.47,190),Vector2(-2.01,297),Vector2(-1.83,375),
	Vector2(-1.73,358),Vector2(-1.51,261),Vector2(-1.28,319),Vector2(-.91,209),
	Vector2(-.67,326),Vector2(-.48,348),Vector2(-.36,316),Vector2(-.18,272),
	Vector2(.19,397),Vector2(.28,407),Vector2(.41,331),Vector2(.48,344),
	Vector2(.62,272),Vector2(.83,429),Vector2(.91,418),Vector2(1.07,363),
	Vector2(1.16,368),Vector2(1.36,294),Vector2(1.57,373),Vector2(1.69,349),
	Vector2(1.85,233),Vector2(2.22,189),Vector2(PI,206)]

const RANGE_CENTER:=Vector2(506,-732)
const SUMMIT_Y:=(3740.-1480.)/7.9

# Copernicus N33 E107, relative metres below the high point at column 2754,
# row 162. Highest sample in each clockwise 15-degree sector, starting north.
# The three annuli are 1-2, 2-3 and 3-4 km. Only the relief is transferred.
const DIVIDE_DROP:=[
	[39,31,186,381,605,426,229,234,246,236,280,304,171,113,112,79,83,190,147,84,107,215,393,198],
	[186,145,381,499,836,600,618,788,552,465,484,493,342,330,256,84,84,278,308,578,624,674,609,461],
	[122,115,154,517,968,923,1060,814,717,485,490,648,595,440,361,245,226,361,581,753,820,843,620,300]]

static func _divide_drop(depth:int,angle:float)->float:
	var samples:Array=DIVIDE_DROP[depth]
	var sector:=angle*samples.size()/TAU-.5
	var i:=posmod(floori(sector),samples.size())
	return lerpf(samples[i],samples[(i+1)%samples.size()],smoothstep(0.,1.,sector-floorf(sector)))/7.9

static func _range_shift(depth:int,drop:float,crest:float,highest:float)->float:
	# Compress only the large folds. Move an entire cross-section including
	# its valley and all fracture detail by the same amount. Ease just the
	# outlying teeth under the summit without cutting a flat top across them.
	var target:=SUMMIT_Y-drop+.65*(crest-Vector3(400.,359.,339.)[depth])
	var shift:=target-crest
	var excess:=highest+shift-(SUMMIT_Y-20.)
	if excess>0.:
		shift-=excess*excess/(16.+excess)
	return shift

static func _skyline_height(knots:Array,angle:float)->float:
	for i in range(1,knots.size()):
		var b:Vector2=knots[i]
		if angle<=b.x:
			var a:Vector2=knots[i-1]
			return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,angle))
	return knots[-1].y

func build_land(center:Vector2,horizon:float,cells:=Vector2i.ZERO,peak:=Vector2.ZERO)->void:
	var ground:=StaticBody3D.new()
	var hm:=HeightMapShape3D.new()
	hm.map_width=nx;hm.map_depth=nz;hm.map_data=rel
	var hc:=CollisionShape3D.new();hc.shape=hm
	ground.add_child(hc)
	ground.position=Vector3(offset.x+(nx-1)*.5,0.,offset.y+(nz-1)*.5)
	add_child(ground)
	var mat:=skyline.surface(self)
	if DisplayServer.get_name()=="headless" and "--full" not in trial:return
	if mat.shader!=preload("res://mobile/Highland.gdshader"):
		# Sample the collision grid for rock exposure and snow pockets on every high slope.
		var elevation:=Image.create_from_data(nx,nz,false,Image.FORMAT_RF,rel.to_byte_array())
		mat.set_shader_parameter("pass_elevation",ImageTexture.create_from_image(elevation))
		mat.set_shader_parameter("pass_origin",offset)
		mat.set_shader_parameter("granite_normal",preload("res://surfaces/lichen_rock_nor_gl.jpg"))
		mat.set_shader_parameter("granite_arm",preload("res://surfaces/lichen_rock_arm.jpg"))
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var mask:=PackedVector2Array()
	var triangles:=PackedInt32Array()
	vertices.resize(rel.size()); normals.resize(rel.size());mask.resize(rel.size())
	# Adjacent pieces share the border heights, normals and wear samples.
	# Only the visible pieces need to be drawn into each sun shadow split.
	if cells.x<=0 or cells.y<=0 or (nx-1)%cells.x!=0 or (nz-1)%cells.y!=0:
		cells=Vector2i(nx-1,nz-1)
	var piece_width:=cells.x+1
	triangles.resize(cells.x*cells.y*6)
	var j:=0
	for z in nz:
		for x in nx:
			var i:=z*nx+x
			vertices[i]=Vector3(offset.x+x,rel[i],offset.y+z)
			normals[i]=Vector3(rel[i-1 if x>0 else i]-rel[i+1 if x<nx-1 else i],2.,rel[i-nx if z>0 else i]-rel[i+nx if z<nz-1 else i]).normalized()
			# 0-8 trail distance, 8-12 dry bank, 12-16 shallows and open water.
			var shore:=attr[i+nx*nz*3] if attr.size()>nx*nz*3 else 0
			var u:=8.+8.*shore/255. if shore>0 else attr[i]*8./255.
			mask[i]=Vector2(u,attr[i+nx*nz]/255.)
			if x<cells.x and z<cells.y:
				var a:=z*piece_width+x
				triangles[j]=a;triangles[j+1]=a+1;triangles[j+2]=a+piece_width
				triangles[j+3]=a+1;triangles[j+4]=a+piece_width+1;triangles[j+5]=a+piece_width;j+=6
	if piece_width==nx and cells.y==nz-1:
		_land_piece(mat,vertices,normals,mask,triangles)
	else:
		for z in range(0,nz-1,cells.y):
			for x in range(0,nx-1,cells.x):
				var vs:=PackedVector3Array()
				var ns:=PackedVector3Array()
				var uv:=PackedVector2Array()
				for row in range(z,z+cells.y+1):
					var first:=row*nx+x
					vs.append_array(vertices.slice(first,first+piece_width))
					ns.append_array(normals.slice(first,first+piece_width))
					uv.append_array(mask.slice(first,first+piece_width))
				_land_piece(mat,vs,ns,uv,triangles)
	vertices.clear();normals.clear();mask.clear();triangles.clear()
	skyline.range_mat=build_ranges(self,skyline.field_tex,Vector2(nx-1,nz-1)*.5,center,horizon,peak)

# Continue every perimeter vertex into the foothills. Both chapters sample
# the same Qinling relief in world coordinates, independently of camera and
# weather. The extra surface is scenery outside the collision rectangle.
static func _valley_apron(host:Variant,band:ArrayMesh,mat:ShaderMaterial,center:Vector2,preview:bool,sample:=Callable())->void:
	var grid:PackedFloat32Array=host.h if preview else host.rel
	var origin:Vector2=host.ORIGIN if preview else host.offset
	var step_m:float=host.STEP if preview else 1.
	var width:int=host.NX if preview else host.nx
	var height:int=host.NZ if preview else host.nz
	var knots:=[Vector2i.ZERO,Vector2i(width-1,0),Vector2i(width-1,height-1),Vector2i(0,height-1)]
	var rim:=PackedVector3Array()
	for k in 4:
		var a:Vector2i=knots[k]
		var b:Vector2i=knots[(k+1)%4]
		var delta:=(b-a).sign()
		for i in maxi(abs(b.x-a.x),abs(b.y-a.y)):
			var cell:=a+i*delta
			var p:=origin+step_m*Vector2(cell)
			rim.append(Vector3(p.x,grid[cell.y*width+cell.x],p.y))
	var relief:=FileAccess.get_file_as_bytes("res://ch01/env/hills.bin").to_float32_array()
	var erosion:=FastNoiseLite.new()
	erosion.seed=97512
	erosion.frequency=.009
	erosion.fractal_octaves=4
	const ROWS:=36
	var count:=rim.size()
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var facets:=PackedVector2Array()
	var boundary:=PackedVector2Array()
	var tris:=PackedInt32Array()
	boundary.resize(count*ROWS)
	points.resize(count*ROWS)
	normals.resize(points.size())
	facets.resize(points.size())
	tris.resize(count*(ROWS-1)*6)
	for col in count:
		var base:=rim[col]
		var foot:=Vector2(base.x,base.z)
		var axis:=center.direction_to(foot)
		# The first rows follow the measured lip. Increase spacing towards
		# the rear divide, past the furthest extent of the eastern preview.
		for row in ROWS:
			var id:=row*count+col
			var t:=float(row)/(ROWS-1)
			var run:=(1640.-center.distance_to(foot))*t*(.073+.927*t)
			var at:=foot+axis*run
			var q:=(at-center)*Vector2(.091,.086)+Vector2(159.,151.)
			var j:=int(q.x)+322*int(q.y)
			var f:=q-q.floor()
			var ridge:=lerpf(lerpf(relief[j],relief[j+1],f.x),lerpf(relief[j+322],relief[j+323],f.x),f.y)
			var fold:=erosion.get_noise_2dv(at)
			var rib:=absf(erosion.get_noise_2d(at.x*1.74+.47*at.y,at.y+fold*36.))
			var hollow:=smoothstep(.18,.71,rib)
			var basin:=33.+.55*ridge+36.*fold-19.*rib
			var blend:=smoothstep(0.,166.+48.*fold,run)
			var y:=lerpf(base.y-.43*run,basin,blend)
			y+=smoothstep(0.,44.,run)*(11.*fold-8.*hollow)
			var terrain:=Vector3(y,0.,-1.-hollow)
			if sample.is_valid():terrain=sample.call(at,y,run,hollow)
			points[id]=Vector3(at.x,terrain.x,at.y)
			facets[id]=Vector2(terrain.y,terrain.z)
			boundary[id]=Vector2(1.-smoothstep(0.,166.,run),0.)
	for row in ROWS:
		for col in count:
			var i:=row*count+col
			var right:=row*count+(col+1)%count
			var left:=row*count+(col+count-1)%count
			var down:=points[mini(row+1,ROWS-1)*count+col]-points[maxi(row-1,0)*count+col]
			normals[i]=(points[right]-points[left]).cross(down).normalized()
			if row==ROWS-1:continue
			tris[6*i]=i;tris[6*i+1]=i+count;tris[6*i+2]=right
			tris[6*i+3]=right;tris[6*i+4]=i+count;tris[6*i+5]=right+count
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=facets
	arrays[Mesh.ARRAY_TEX_UV2]=boundary
	arrays[Mesh.ARRAY_INDEX]=tris
	band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	band.surface_set_material(1,mat)

static func build_ranges(host:Node3D,field:Texture2D,extent:Vector2,center:Vector2,horizon:float,peak:Vector2,preview:=false)->ShaderMaterial:
	# Real faceted ranges, with weather and shadow falloff, continue past the last shoulder.
	var n:=FastNoiseLite.new();n.seed=53153;n.frequency=.004
	n.fractal_octaves=4
	# Both sides of the summit use the same world-space divides. The gate
	# and the return view must agree even when looking back over the valley.
	var summit:=peak!=Vector2.ZERO
	if summit:center=peak
	var azimuth:=PackedVector2Array()
	var rim:=PackedFloat32Array()
	var ridge_mat:=ShaderMaterial.new()
	ridge_mat.shader=preload("res://ch03/env/ranges.gdshader")
	ridge_mat.set_shader_parameter("field",field)
	ridge_mat.set_shader_parameter("granite_map",preload("res://surfaces/lichen_rock_Diffuse.jpg"))
	# Share one index grid across all three belts.
	var width:=1050
	var stride:=width+1
	var ridge_index:=PackedInt32Array()
	for col in width:
		var a:=TAU*col/width
		var dir:=Vector2(sin(a),-cos(a))
		azimuth.append(dir)
		# A rounded rectangle with no abrupt turn in the corner normals.
		var span:=extent
		if summit:
			# Rounded envelope of the two terrain grids measured from the peak.
			span=Vector2(1420. if dir.x<0. else 760.,830. if dir.y<0. else 490.)
		var q:=dir.abs()/span
		rim.append(1./pow(pow(q.x,6.)+pow(q.y,6.),1./6.))
	azimuth.append(azimuth[0])
	rim.append(rim[0])
	ridge_index.resize(width*34*6)
	for row in 34:
		for col in width:
			var first:=row*stride+col
			var slot:=(row*width+col)*6
			ridge_index[slot]=first;ridge_index[slot+1]=first+stride;ridge_index[slot+2]=first+1
			ridge_index[slot+3]=first+1;ridge_index[slot+4]=first+stride;ridge_index[slot+5]=first+stride+1
	for depth in 3:
		var points:=PackedVector3Array()
		var slopes:=PackedVector3Array()
		var facets:=PackedVector2Array()
		points.resize(stride*35);slopes.resize(stride*35)
		facets.resize(points.size())
		# Successive divides run at different angles. The crest meanders
		# with the large folds, while their smaller spurs drain into the valley.
		for col in stride:
			var bearing:=azimuth[col]
			var angle:=atan2(bearing.x,-bearing.y)
			var south:=smoothstep(.06,.46,bearing.dot(Vector2(.47,.882))) if summit else 0.
			var axis:=bearing*(horizon*.43+454.+depth*87.)+Vector2(723.,-197.)*depth
			var fold:=n.get_noise_2dv(axis*.49)
			var arm:=n.get_noise_2dv(axis*1.17+Vector2(86.,-352.))
			var crown:=19.8+4.1*fold+2.9*arm
			# Fit the last crest within the far plane when looking back
			# across the long axis of the traverse.
			var spacing:=lerpf(267.,222.,smoothstep(626.,789.,rim[col]))
			var reach:=rim[col]+spacing*depth+56.+87.*fold
			# Clear the eastward sight line through the next verified terrain.
			if not summit:
				reach+=828.*smoothstep(.24,.74,bearing.x)
				# Move the southern belt beyond the whole forest, including
				# its approach. Cutting out sectors leaves hanging side edges.
				if bearing.y>0.:
					var edge:=1./maxf(bearing.y/692.,absf(bearing.x)/(401. if bearing.x<0. else 317.5))
					reach=maxf(reach,edge+87.+spacing*depth+48.*fold)
			# Long tilted ledges interrupt the crest. The same fracture
			# continues onto the steeper slope below the shoulder.
			var fault:=n.get_noise_2dv(axis*1.46+Vector2(44.,71.))
			var ledge:=smoothstep(-.12,.07,fault)
			var crest:=195.+37.*depth+fold*85.+arm*21.+ledge*11.
			# Each divide dips into the next in a different direction. Work
			# in azimuth so the two edges of the wrap are exactly coincident.
			var sweep:=bearing.dot(Vector2.from_angle(.79+depth*1.97))
			crest+=sweep*(43.-8.*depth)+(fold-arm)*19.
			var buttress:=0.
			if summit and depth==0:
				# Split eastern wall and two unequal shoulders above the descent.
				buttress=1.-smoothstep(.045,.33,bearing.distance_to(Vector2(.737,-.676)))
				buttress=maxf(buttress,1.-smoothstep(.075,.38,bearing.distance_to(Vector2(.901,-.434))))
				buttress+=.81*(1.-smoothstep(.045,.29,bearing.distance_to(Vector2(-.115,-.993))))
			# A split summit with a projecting shoulder and a scalloped face.
			# Beyond the rim only. Leave the foot of the skirt buried.
			crest=lerpf(crest,327.+42.*fold+23.*arm+14.*ledge,buttress)
			reach-=buttress*(34.+24.*arm)
			# Displace only the visible upper slopes. The next divide rises in
			# the gaps, leaving one distant blue belt behind the main peaks.
			var lift:=0.
			if depth<2:
				var top:=_skyline_height(EAST_RIDGE if summit else SKY_RIDGE,angle)
				var target:=lerpf(crest,top+32.*fold+18.*arm+7.*ledge,smoothstep(208.,285.,top))
				if south>0.:
					# Preserve the two lobes above the southern saddle.
					var shoulder:=maxf(0.,1.-absf(angle-2.39)*2.33)
					var spur:=maxf(0.,1.-absf(angle-2.97)*3.8)
					target=lerpf(target,250.+148.*shoulder+82.*spur+38.*fold+16.*arm,south)
				if depth==1:
					target=lerpf(crest,342.+54.*fold+21.*arm,smoothstep(236.,303.,target)*(1.-smoothstep(309.,386.,target)))
				lift=maxf(0.,target-crest)
			var alpine:=smoothstep(12.,119.,lift)
			var along:=Vector2(-bearing.y,bearing.x)
			var rake:=5.7*sin(angle*3.+.3)+3.9*fold
			var foot:=center+bearing*lerpf(reach,483.+depth*237.+87.*fold,south)
			var highest:=-INF
			for row in 35:
				var below:=crown-row
				var op:=foot+bearing*(row*10.+alpine*(row-9.)*6.)
				var ravine:=n.get_noise_2d(op.x*1.63+below*4.1,op.y*1.09-below*3.6)
				var joint:=n.get_noise_2d(op.x*4.32,op.y*3.76)
				var cut:=below+1.94*ravine
				var y:=crest-absf(below)*(.28+.021*absf(below))*10.
				y-=(12.+ledge*11.)*smoothstep(1.4,3.4,cut)
				y-=absf(ravine)*minf(53.,14.+absf(below)*3.9)
				y+=joint*10.7-106.*(1.-smoothstep(0.,9.,row))
				if buttress>.0:
					var gully:=1.-smoothstep(.03,.26,absf(ravine+.24*arm))
					y-=buttress*(smoothstep(1.,4.,cut)*(26.+21.*ledge)+gully*minf(43.,8.+3.*absf(below)))
					y-=buttress*90.*(1.-smoothstep(0.,9.,row))
				# Follow the same slanting clefts from the crest to the scree.
				var chute:=0.
				if lift>0.:
					var run:=clampf(row/crown,0.,1.)
					var rake_axis:=axis*3.12+along*(12.*below+21.*ravine)+bearing*(7.*below)
					var flute:=absf(n.get_noise_2dv(rake_axis))
					chute=1.-smoothstep(.02,.28,flute+.15*joint)
					y+=lift*run*(1.45-.45*run)
					y+=alpine*run*(15.*joint+16.*flute-chute*(7.+17.*smoothstep(.1,6.,below)))
					op+=along*(rake*below*alpine)
				var index:=row*stride+col
				points[index]=Vector3(op.x,y,op.y)
				facets[index]=Vector2(alpine,chute)
				highest=maxf(highest,y)
			var drop:=_divide_drop(depth,angle) if summit else 6.+depth*16.
			if summit and depth<2:
				# Keep a view of the next divide between the north-facing spurs.
				drop+=(66.-42.*depth)*(1.-smoothstep(.02,.35,bearing.distance_to(Vector2(.39,-.921))))
			var shift:=_range_shift(depth,drop,crest+lift,highest)
			for row in 35:
				var index:=row*stride+col
				points[index].y+=shift
				if not summit and row<10:
					# Bury the range toe and slope the shaded side into the
					# intervening valley. The crest remains below the summit.
					var apron:=1.-smoothstep(0.,10.,row)
					var runout:=(96.+43.*arm)*apron
					points[index].x-=bearing.x*runout
					points[index].z-=bearing.y*runout
					points[index].y=lerpf(points[index].y,-92.+27.*fold,apron)
		# Wrap the horizon seam, and use the adjacent strip at either open edge.
		for row in 35:
			for col in stride:
				var left:=row*stride+((col+width-1)%width)
				var right:=row*stride+((col+1)%width)
				var outward:=points[mini(row+1,34)*stride+col]-points[maxi(row-1,0)*stride+col]
				slopes[row*stride+col]=(points[right]-points[left]).cross(outward).normalized()
		var surface:=[];surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX]=points;surface[Mesh.ARRAY_NORMAL]=slopes
		surface[Mesh.ARRAY_TEX_UV]=facets
		surface[Mesh.ARRAY_INDEX]=ridge_index
		var band:=ArrayMesh.new()
		band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		band.surface_set_material(0,ridge_mat)
		var hills:=MeshInstance3D.new()
		if depth==0 and not summit:
			hills.name="PassDivide"
			if preview:_valley_apron(host,band,ridge_mat,center,true)
		hills.mesh=band
		hills.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(hills)
	return ridge_mat

func reset()->void:
	player.position=at(GATE-FWD*6.,.105)
	player.velocity=Vector3.ZERO
	player.rotation.y=atan2(-FWD.x,-FWD.y)
	camera.rotation=Vector3.ZERO
	bank_t=-1.;event_t=-1.;bank_used=false;event_count=0;manual=false
	last_ok=GATE-FWD*6.
	skyline.pick(0)
	waiting=7.;cleared=false
	cur_vel=Vector2.ZERO
	camera.fov=53.;camera.rotation.z=0.
	prompt.text="03    天脊   /   看得见的远方\nWASD  行走     Shift  慢跑     R  回岩门     Esc  释放鼠标"
func accept_handoff(state:Dictionary)->void:
	var target:Vector3=state.get("position",player.position)
	if state.has("position"):
		target.y=maxf(ground_y(p2(target))+.014,target.y)
		player.position=target
	player.velocity=state.get("velocity",Vector3.ZERO)
	cur_vel=Vector2(player.velocity.x,player.velocity.z)
	player.rotation.y=state.get("yaw",player.rotation.y)
	camera.rotation.x=state.get("pitch",0.)
	skyline.pick(int(state.get("weather",0)))
	# Keep the projected clouds in place through the rock gate, including the first frame.
	skyline.phase=float(state.get("phase",skyline.phase))
	skyline.drift=float(state.get("drift",skyline.drift))
	skyline.wet=float(state.get("wet",skyline.wet))
	skyline.flow(0.,exposure,0.,0.,Scenario.atmosphere if Scenario.enabled() else {})
	manual=bool(state.get("manual",false))
	waiting=0.;prompt.hide()

func setup()->void:
	var cap:=CapsuleShape3D.new();cap.height=1.79;cap.radius=.29
	var c:=CollisionShape3D.new();c.shape=cap;c.position.y=.91
	player.add_child(c)
	player.floor_snap_length=.50;player.floor_max_angle=deg_to_rad(49.)
	player.floor_constant_speed=true
	camera.position.y=1.65;camera.fov=53.;camera.near=.065;camera.far=2250.
	player.add_child(camera);add_child(player)
	add_child(wind);add_child(feet);add_child(ring)
	wind.stream=preload("res://sound/ridge.wav");wind.volume_db=-25.
	feet.stream=preload("res://sound/tread.wav");feet.volume_db=-15.
	ring.stream=preload("res://sound/rattle.wav");ring.position=Vector3(M.x,284.,M.y)
	ring.unit_size=16.;ring.max_distance=79.;ring.volume_db=-16.
	var layer:=CanvasLayer.new();add_child(layer);layer.add_child(prompt)
	prompt.position=Vector2(31.,28.);prompt.add_theme_font_size_override("font_size",20)
	prompt.add_theme_color_override("font_shadow_color",Color(.02,.027,.022,.96))
	prompt.add_theme_constant_override("shadow_offset_x",2);prompt.add_theme_constant_override("shadow_offset_y",2)

# The next chapter can build its terrain off-tree. Player state, audio and
# the active viewport belong to the game thread at the moment of entry.
func prepare_terrain()->void:
	add_child(skyline)
	survey()
	setup()
	skyline.build(self)
	preload("res://ch03/env/Scree.gd").new().build(self,skyline)
	saddle_cairn=preload("res://surfaces/PassCairns.gd").new(skyline.masonry,"saddle".hash()).build(self)

func enter_terrain()->void:
	if rel.is_empty():prepare_terrain()
	reset()
	skyline.flow(0.,0.,-.1,0.)
	if not auto and not Scenario.enabled():wind.play()

func _ready()->void:
	trial=OS.get_cmdline_user_args()
	fork="--fork" in trial;run_mode="--jog" in trial;reverse="--reverse" in trial
	alternate="--right" in trial
	auto=fork or "--walk" in trial or "--audit" in trial or Array(trial).any(func(s:String)->bool:return s.begins_with("--shots="))
	if Scenario.qaa:
		auto=true;fork=Scenario.qa=="fork"
	enter_terrain()
	rig=preload("res://ch03/env/SurveyRig.gd").new()
	add_child(rig);rig.build()
	print("CH03 READY base=",ground_y(GATE)," crown=",ground_y(M)," verts=",rel.size()," vis=53deg")
	if not auto:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;return
	if "--audit" in trial:
		set_physics_process(false);audit();return
	for arg in trial:
		if arg.begins_with("--shots="):set_physics_process(false);capture(arg.trim_prefix("--shots="));return
	for i in range(0,241,2):route.append(main(i))
	if fork:
		for i in range(2,205,2):route.append(lee[i])
		if reverse:
			for i in range(204,-1,-2):route.append(lee[i])
	if not fork or reverse:
		for i in range(242,400,2):route.append(main(i))
	for i in range(400,901,2):route.append(main(i))
	if alternate:
		for q:Vector2 in [Vector2(-2.6,-4.),Vector2(2.,-3.5),Vector2(4.,-.6),Vector2(4.5,4.)]:route.append(M+LAT*q.x+FWD*q.y)
	else:
		for i in range(902,920,2):route.append(main(i))
	route.append(main(920))
	if Scenario.five and Scenario.qaa:route.append_array(approach.slice(1))

func _input(e:InputEvent)->void:
	if auto:return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.rotation.y-=e.relative.x*.002
		camera.rotation.x=clampf(camera.rotation.x-e.relative.y*.002,-1.18,1.38)
	if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if Scenario.enabled():return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		if e.keycode==KEY_R:reset()
		if e.keycode>=KEY_F1 and e.keycode<=KEY_F4:take_weather(e.keycode-KEY_F1)

func take_weather(mode:int)->void:
	skyline.pick(mode);manual=true;event_t=-1.;bank_t=-1.
	skyline.veil.hide()
func weather(dt:float,s:float,off:float,low:bool)->void:
	var target:=.57
	if s>188 and s<240:target=.25
	if s>=240 and s<400:
		target=.16 if low else (.78+.54*exp(-pow((s-282.)/12.,2.))+.51*exp(-pow((s-354.)/13.,2.)))
	if s>=400 and s<462:target=.15
	if s>640:target=.89
	if p2(player.position).distance_to(shift(718,2.5))<3.:target=.15
	exposure=move_toward(exposure,target,dt*1.3)
	var dense:=0.;var cloud:=0.
	var sim_dt:=dt
	if Scenario.enabled() and Scenario.phase=="play" and Scenario.rest_until>0.:sim_dt=dt*4.
	if Scenario.enabled() and Scenario.phase=="play":
		# The saddle catches passing cloud. A clear crossing stays clear.
		var mist:=maxf(Scenario.atmosphere.get("fog",0.),Scenario.atmosphere.get("mountain_mist",0.))
		cloud=mist*smoothstep(530.,620.,s)*(1.-smoothstep(750.,820.,s))
		dense=.5*cloud*cloud*smoothstep(691.,712.,s)*(1.-smoothstep(731.,758.,s))*(1.-smoothstep(8.,16.,off))
	elif not manual:
		if bank_t<0. and s>565. and not bank_used:bank_t=0.
		if bank_t>=0.:bank_t+=sim_dt
		cloud=smoothstep(0.,8.,bank_t)*(1.-smoothstep(756.,807.,s))
		if not bank_used and s>=700. and s<758. and off<=13.:
			event_t=0.;bank_used=true;event_count+=1
		if event_t>=0.:
			event_t+=sim_dt
			if event_t>25.5 or s>=760. or s<691. or off>=16.:
				event_t=-1.;bank_t=-1.;cloud=0.
			else:dense=skyline.whiteout(event_t,s,off)
	if Scenario.enabled() and Scenario.phase=="play":
		var sample:Dictionary=Scenario.atmosphere
		skyline.flow(sim_dt,clampf(float(sample.get("local_wind",3.))/10.,0.,1.4),dense,cloud,sample)
	else:skyline.flow(dt,exposure,dense,cloud)
	if dense>.85:dense_frames+=1
	if auto:return
	wind.volume_db=-31.+15.*exposure
	if Scenario.enabled() and Scenario.phase=="play":wind.volume_db=-35.+20.*clampf(float(Scenario.atmosphere.get("local_wind",3.))/12.,0.,1.)
	if not wind.playing:wind.play()
	if s>797 and not ring.playing:ring.play()
	if not player.is_on_floor():return
	if Scenario.enabled() and not auto:return
	step+=Vector2(player.velocity.x,player.velocity.z).length()*dt
	if step>.96:
		step=0.;cadence+=1.
		var stony:=granite(p2(player.position))>.66
		if not Scenario.enabled():
			stony=stony or low or (s>534. and s<663.) or s>757.
		feet.stream=preload("res://sound/stone.wav") if stony else preload("res://sound/tread.wav")
		feet.pitch_scale=.89+.135*absf(sin(cadence*3.41));feet.volume_db=-17.+3.*float(low)
		feet.play()

func _physics_process(dt:float)->void:
	var v:=Vector3.ZERO
	var speed:=4.6 if (run_mode if auto else Input.is_physical_key_pressed(KEY_SHIFT)) else 2.3
	var q:=p2(player.position)
	if auto:
		if cursor>=route.size():return
		if Scenario.qaa and Scenario.qa=="fail":
			Scenario.movement(dt,Vector3.ZERO,closest(q),player.is_on_floor())
			Scenario.step(dt,0.)
			return
		if Scenario.qaa and Scenario.rest_until>0.:
			Scenario.movement(dt,Vector3.ZERO,closest(q),player.is_on_floor())
			Scenario.step(dt,0.)
			return
		seconds+=dt
		var dist:=q.distance_to(route[cursor])
		stall=stall+dt if dist>=last_dist-.002 else 0.
		last_dist=dist
		if dist<.27:
			cursor+=1;last_dist=1e5
			if cursor>=route.size():
				if Scenario.qaa:
					if Scenario.five and Scenario.chapter_id!=6:
						push_error("Itinerary ended before reaching the descent")
						get_tree().quit(3)
						return
					Scenario.finish("success" if cleared else "failed");return
				var ok:=cleared and event_count==1 and dense_frames>0
				print("CH03 TRAVERSED fork=",fork," jog=",run_mode," reverse=",reverse," right=",alternate," elapsed=",seconds," cloud_count=",event_count," peak_seconds=",dense_frames/60.," offset=",max_offset," cleared=",cleared)
				get_tree().quit(0 if ok else 3);return
		if stall>(10. if Scenario.qaa else 3.) or seconds>(2400. if Scenario.five and Scenario.qaa else (1500. if Scenario.qaa else 720.)):
			push_error("Traversal stalled at "+str(cursor)+" "+str(player.position)+" target "+str(route[cursor]));get_tree().quit(2);return
		var towards:=route[cursor]-q
		v=Vector3(towards.x,0.,towards.y)
	else:
		var x:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		var z:=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
		v=player.basis*Vector3(x,0.,z)
	var intended:=v.length_squared()>.0001
	if Scenario.enabled():speed=Scenario.movement(dt,v,closest(q),player.is_on_floor())
	v=v.normalized()*speed
	if not auto and Scenario.enabled():
		var target_vel:=Vector2(v.x,v.z)
		var accel:=8.2 if target_vel.length_squared()>cur_vel.length_squared() else 11.
		cur_vel=cur_vel.move_toward(target_vel,accel*dt)
		player.velocity.x=cur_vel.x;player.velocity.z=cur_vel.y
	else:
		player.velocity.x=v.x;player.velocity.z=v.z
	player.velocity.y=-.42 if player.is_on_floor() else player.velocity.y-18.*dt
	if Scenario.enabled():Scenario.trail.drive(dt)
	constrain_step(dt)
	player.move_and_slide()
	if Scenario.enabled() and Scenario.chapter_id==3 and Scenario.full_route and not auto:
		Pass.guard_pass(player,true,Scenario.rescue.stage!="" or Scenario.core.state.down,true,q)
	if Scenario.enabled():Scenario.trail.resolve(dt)
	var pos:=p2(player.position)
	var moved:=pos.distance_to(q)
	var state:=closest(pos)
	max_offset=maxf(state.y,max_offset)
	if state.y<1.52:last_ok=pos
	if auto and (state.y>34. or player.position.y<(12. if Scenario.chapter_id==6 else 152.)):
		get_tree().quit(4)
		return
	weather(dt,state.x,state.y,state.z>.5)
	if Scenario.enabled():
		Scenario.step(dt,pos.distance_to(q),intended,player.is_on_floor())
		if not auto:get_node("/root/Campaign").check_return(self,q,pos)
	check_arrival(pos,state,dt)

func constrain_step(_dt:float)->void:
	pass

func check_arrival(pos:Vector2,state:Vector3,dt:float)->void:
	waiting-=dt
	if not cleared and ((pos-M).dot(FWD)>4.48 and pos.distance_to(M)<12. or (Scenario.five and Pass.crossing(3,pos))):
		cleared=true;waiting=9.
		prompt.text="03    天脊  /  已抵达架后石座\n山脊还在向远处延伸。  R  重走本章"
	if Scenario.enabled() and (not auto or Scenario.five) and state.x>0. and cleared and Scenario.phase=="play":
		if Scenario.five:
			if Pass.crossing(3,pos) and not Scenario.core.state.down:
				get_node("/root/Campaign").advance(self,3)
		else:Scenario.finish("success")
	prompt.visible=waiting>0. and not auto and not Scenario.enabled()

func audit()->void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ok:=true
	for i:int in [-6,0,107,124,212,342,-87,-134,400,700,714,790,885]:
		var q:Vector2=main(i) if i>=-6 else lee[-i]
		var p:=at(q,1.65)
		var state:=""
		for lift:float in [.5,3.6,6.44]:
			var ray:=PhysicsRayQueryParameters3D.create(p,Vector3(M.x,280.66+lift,M.y),4294967295,[player.get_rid()])
			var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
			state+="+" if hit.is_empty() else "-"
		print("VIS ",i," foot / mid / tip ",state," y=",ground_y(q)," d=",q.distance_to(M))
		if (state.ends_with("+"))!=(i>=-6 and i!=212):ok=false
	# Follow the last shoulder at walking intervals. A static shot of
	# the whole rig at the end cannot detect a lost reveal on the way up.
	var last:=""
	var reveal:=0
	for metre in range(842,890):
		var eye:=at(main(metre),1.65)
		var parts:=""
		for lift:float in [.5,3.6,6.44]:
			var sight:=PhysicsRayQueryParameters3D.create(eye,at(M,lift),4294967295,[player.get_rid()])
			parts+="+" if get_world_3d().direct_space_state.intersect_ray(sight).is_empty() else "-"
		if parts!=last:print("REVEAL ",metre," foot / mid / tip ",parts)
		last=parts
		if reveal<3 and parts==["--+","-++","+++"][reveal]:reveal+=1
	ok=ok and reveal==3
	var terrace:=at(shift(408,-7.5),1.65)
	for low:bool in [false,true]:
		var count:=0
		for j in range(130 if low else 300,196 if low else 391,5):
			var point:=at(lee[j] if low else main(j),.65)
			var ray:=PhysicsRayQueryParameters3D.create(terrace,point,4294967295,[player.get_rid()])
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():count+=1
		print("LOOKBACK lee=",low," visible samples=",count)
		ok=ok and count>0
	for test:int in [0,1,2,3,4]:
		reset()
		var peak:=0;var max_s:=0.
		for j in 3600:
			var t:=j/60.
			var s:float=[709.,697.+4.6*t,710.-2.3*t if t<10. else 687.+2.3*(t-10.),714.,753.+10.*sin(t)][test]
			if test==3 and j==500:take_weather(2)
			weather(1./60.,s,.5,false)
			if skyline.visible_distance<=5.:peak+=1
			if skyline.visible_distance<25.:max_s=maxf(max_s,s)
		print("CLOUD ",test," peak_s=",peak/60.," last_section_under25=",max_s," triggers=",event_count," clear=",event_t<0.," manual=",manual)
		ok=ok and event_count==1 and max_s<760. and event_t<0.
	get_tree().quit(0 if ok else 5)

func capture(dir:String)->void:
	prompt.hide()
	var horizon:=Vector3(687,285.9,-905)
	var shots:Array=[
		["Gate",GATE-FWD*6.,horizon,0.],
		["A-lip",main(121),horizon,-.275],
		["A-down",main(133),horizon,-.275],
		["B",main(235),at(main(260).lerp(lee[21],.50),1.13),-.164],
		["C1",main(342),horizon,-.113],
		["C2",lee[134],at(lee[161],1.8),-.088],
		["D",main(400),horizon,-.079],
		["E",main(609),at(main(643),3.8),-.044],
		["F-before",main(715),horizon,-.392],
		["F-cloud",main(715),horizon,-.392],
		["G",main(882),horizon,-.144],
		["H",M-FWD*3.9+LAT*.53,Vector3(687,282.45,-905),.035],
		["H-rig",Vector2(678.50,-899.32),Vector3(687,283.6,-905),-.072]]
	for shot in shots:
		var id:String=shot[0]
		player.position=at(shot[1]);player.rotation.y=0.
		camera.look_at(shot[2]);camera.rotation.x+=float(shot[3])
		skyline.flow(0.,.72,1. if id=="F-cloud" else 0.,1. if id.begins_with("F-") or id=="E" else 0.)
		for j in 6:await RenderingServer.frame_post_draw
		var img:=get_viewport().get_texture().get_image()
		print("FRAME ",id," ",img.get_size()," ",img.save_png(dir.path_join(id+".png")))
		img.resize(800,450,Image.INTERPOLATE_LANCZOS)
		img.save_jpg(dir.path_join(id+"-small.jpg"),.90)
	get_tree().quit()

func _exit_tree()->void:
	for voice in [wind,feet,ring]:
		voice.stop()
