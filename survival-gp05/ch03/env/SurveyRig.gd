extends Node3D
## Ridge survey stand. Call build() once after adding this node to the tree.
## Three surviving uprights, broken struts and a separate instrument group.

const SITE := Vector3(687.0, 280.66, -905.0)
const RIGHT := Vector3(0.894427191, 0.0, 0.447213595)
const FRONT := Vector3(0.447213595, 0.0, -0.894427191)
const FOOT := [Vector2(-1.82,-1.02), Vector2(1.82,-1.02), Vector2(0.0,2.04)]
const STEEL: int = 0
const RIVETS: int = 1
const DARK: int = 2
const STONE: int = 3
const PLATE: int = 4
const IVORY := 5
const PANEL := 6
# The heads no longer meet. Each offset is measured in the footing frame.
const HEADS := [Vector3(-2.02,4.21,-.91), Vector3(.39,5.83,-.68), Vector3(-.76,6.14,.67)]
const RUST := preload("res://ch03/env/rust.gdshader")

var _built := false
var _batches: Array[SurfaceTool] = []
var _mat: Array[ShaderMaterial] = []
var _loose: Node3D
var _wind_clock := 0.0
var _streamer:Node3D

func build() -> void:
	if _built:
		return
	_built = true
	global_position = SITE
	_mat = [
		_finish(Color("#1a1917"), Color("#514438"), Color("#332d25")),
		_finish(Color("#332c25"), Color("#8c5c3d"), Color("#644637")),
		_finish(Color("#181917"), Color("#4d392e"), Color("#372c27")),
		_finish(Color("#4b4b43"), Color("#a39b84"), Color("#75482e")),
		_finish(Color("#675e52"), Color("#d5ccb7"), Color("#a09d95")),
		_finish(Color("#b5b5ae"), Color("#fffef5"), Color("#ccd5dc")),
		_finish(Color("#0d1939"), Color("#264d7b"), Color("#11254d"))
	]
	_mat[STONE].set_shader_parameter("stone", true)
	for i in range(3):
		_mat[STONE].set_shader_parameter(["footing_a","footing_b","footing_c"][i], _foot(i) + Vector3.UP*.23)
	for i in range(_mat.size()):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches.append(tool)

	for i in range(3):
		var f := _foot(i)
		_foundation(i)
		_block(STEEL, f + Vector3.UP*.245, Vector3(.47,.037,.44), _site_basis())
		_block(DARK, f + Vector3.UP*.267, Vector3(.31,.022,.30), _site_basis())
		_beam(STEEL, _leg_at(i,.27), _leg_at(i,HEADS[i].y), .127, .136, .012)
		for s in [-1.0,1.0]:
			for t in [-1.0,1.0]:
				var bolt_root: Vector3 = f + .174 * s * RIGHT + .157 * t * FRONT + Vector3.UP*.264
				_bolt(RIVETS,bolt_root,Vector3.UP,.031,.043)
		var radial := f.normalized()
		for s in [-1.0,1.0]:
			var shoe: Vector3 = _leg_at(i,.60) + RIGHT*.115*s
			_beam(DARK, f + RIGHT*.147*s + Vector3.UP*.265, shoe,.088,.036,.005)
		_block(RIVETS, _leg_at(i,1.02)+radial*.099, Vector3(.135,.046,.047), _shaft(radial))
		_bolt(DARK, _leg_at(i,1.02)+radial*.125,radial,.028,.019)

	# Broken, bleached braces lie at different angles across the dark shafts.
	# The centre of the frame remains open beneath the surviving upper spar.
	_brace(_leg_at(0,3.46),_leg_at(2,2.41),_outside(0,2))
	_brace(_leg_at(2,3.91),_leg_at(1,2.72),_outside(1,2))
	var face := -FRONT
	var strut := _leg_at(1,4.49)+face*.10
	var heel := _foot(0)-RIGHT*.42+face*.51
	_beam(PLATE,heel,strut,.145,.112,.012)
	_beam(PLATE,heel+RIGHT*1.21,_leg_at(2,4.12),.117,.089,.008)
	_beam(DARK,_foot(1)+RIGHT*.38,_leg_at(2,5.37),.087,.096,.006)
	_beam(PLATE,_foot(1)-RIGHT*.41,_leg_at(1,2.12),.082,.073,.004)
	_beam(STEEL,_foot(2)-RIGHT*.22,_leg_at(2,3.51)+RIGHT*.82,.083,.109,.009)
	_beam(PLATE,strut,strut+Vector3.UP*.31-RIGHT*.074,.076,.062,.003)
	var spar := _leg_at(2,3.49)-RIGHT*.065
	_beam(PLATE,_foot(0)+RIGHT*1.45+face*.93,spar,.063,.053,.004)
	_beam(DARK,_foot(1)+RIGHT*.38,_leg_at(1,3.01)+RIGHT*.82,.091,.103,.007)
	_beam(STEEL,_leg_at(2,4.28),_leg_at(1,3.45),.096,.07,.005)
	_bolt(RIVETS,strut+face*.041,face,.042,.034)

	var out := _outside(0,1)
	var torn := _leg_at(0,3.59)
	var pin := _leg_at(1,5.21) + out*.114
	_block(DARK,torn+out*.085,Vector3(.16,.21,.028),_facing(out))
	_bolt(RIVETS,torn+out*.106+Vector3.UP*.049,out,.032,.023)
	# Visible vacant eye in the torn plate: dark recessed plug with tangent rim.
	_bolt(RIVETS,torn+out*.108-Vector3.UP*.047,out,.037,.013)
	_bolt(DARK,torn+out*.117-Vector3.UP*.047,out,.020,.013)
	_block(DARK,pin-out*.028,Vector3(.167,.18,.041),_facing(out))
	_bolt(RIVETS,pin-out*.054,out,.045,.135)
	_bolt(DARK,pin+out*.081,out,.034,.022)

	# Small survey datum plaque on the approach-side upright.
	var plaque := _leg_at(0,1.60)+face*.116
	_block(DARK,plaque,Vector3(.17,.214,.018),_facing(face))
	_block(PLATE,plaque+face*.012,Vector3(.153,.196,.009),_facing(face))
	for y in [-.072,.072]:
		_bolt(RIVETS,plaque+Vector3.UP*y+face*.016,face,.014,.009)
	var etch := plaque+face*.018
	_block(DARK,etch+Vector3.UP*.012,Vector3(.075,.005,.002),_facing(face))
	_block(DARK,etch-Vector3.UP*.005,Vector3(.053,.004,.002),_facing(face))
	_block(DARK,etch-Vector3.UP*.019,Vector3(.030,.004,.002),_facing(face))

	_instruments()
	for i in range(_batches.size()):
		var instance := MeshInstance3D.new()
		instance.name = ["OxidizedSteel","PinsAndFasteners","StructuralShadows","RustStainedStone","DatumPlaque","WeatherStation","SolarCells"][i]
		instance.mesh = _batches[i].commit()
		instance.material_override = _mat[i]
		add_child(instance)
	_batches.clear()

	_loose = Node3D.new()
	_loose.name = "LooseUpperDiagonalHinge"
	_loose.position = pin
	add_child(_loose)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.108,.76,.034)
	var strip := MeshInstance3D.new()
	strip.name = "BrokenFlatBar"
	strip.mesh = mesh
	strip.material_override = _mat[STEEL]
	strip.position = Vector3(.12,-.362,0.0)
	strip.rotation.z = .32
	_loose.add_child(strip)
	# The end was bent and sheared short; this dark lip reads in a close shot.
	var tip_mesh := BoxMesh.new()
	tip_mesh.size = Vector3(.094,.089,.034)
	var tip := MeshInstance3D.new()
	tip.mesh = tip_mesh
	tip.material_override = _mat[DARK]
	tip.position = Vector3(.251,-.751,-.017)
	tip.rotation = Vector3(.44,0.0,.51)
	_loose.add_child(tip)
	_loose.basis = _site_basis()
	_streamer=Node3D.new()
	_streamer.position=_leg_at(1,4.66)
	add_child(_streamer)
	var fabric:=StandardMaterial3D.new()
	fabric.albedo_color=Color("cc3031")
	var knot:=Vector3.ZERO
	for i in 3:
		var strip_mesh:=BoxMesh.new()
		strip_mesh.size=Vector3(.28,.146-i*.03,.012)
		strip_mesh.material=fabric
		var tail:=MeshInstance3D.new()
		tail.mesh=strip_mesh
		tail.rotation=Vector3(.12*i,.21*sin(i*2.),-.4+.18*i)
		tail.position=knot+tail.basis.x*-.135
		knot+=tail.basis.x*-.27
		_streamer.add_child(tail)
	set_process(true)

func _instruments()->void:
	# Low remote station on the common part of the summit shelf. Avoid
	# the incoming trail and the eastbound exit on the far side.
	var base:=RIGHT*4.67-FRONT*2.65
	var axes:=_site_basis()
	# Weather cabinet, wind mast and free-standing flared intake shield.
	_block(STONE,base,Vector3(1.05,.26,.87),axes)
	_block(IVORY,base+Vector3.UP*.62,Vector3(.54,.95,.38),axes)
	_block(DARK,base+Vector3.UP*.64-FRONT*.198,Vector3(.44,.82,.021),axes)
	_block(IVORY,base+Vector3.UP*.64-FRONT*.216,Vector3(.417,.79,.028),axes)
	var mast:=base-RIGHT*1.23+FRONT*.24
	var top:=mast+Vector3.UP*2.42
	_block(STONE,mast,Vector3(.51,.24,.54),axes)
	_beam(IVORY,mast,top,.057,.057,.005)
	_block(IVORY,mast+Vector3.UP*.81-RIGHT*.21,Vector3(.41,.69,.31),axes)
	for h:float in [.21,1.09]:
		_beam(IVORY,mast+Vector3.UP*h,base+Vector3.UP*h,.048,.054,.003)
	_bolt(IVORY,top,Vector3.UP,.131,.16)
	_bolt(DARK,top+Vector3.UP*.16,Vector3.UP,.104,.039)
	var neck:=base+Vector3.UP*1.12
	var rim:=neck+Vector3.UP*.57
	_bolt(IVORY,neck-Vector3.UP*.065,Vector3.UP,.32,.09)
	for i in 14:
		var a:=i*TAU/14.
		var rad:=RIGHT*cos(a)+FRONT*sin(a)
		var next:=RIGHT*cos(a+TAU/14.)+FRONT*sin(a+TAU/14.)
		_beam(IVORY,neck+rad*.253,rim+rad*.49,.075,.056,.006,rad)
		_beam(IVORY,rim+rad*.49,rim+next*.49,.049,.052,.004)
	for s:float in [-1.,1.]:
		var leg:=base+RIGHT*s*.54
		var arm:=leg+Vector3.UP*1.18
		_beam(IVORY,leg,arm,.05,.05,.004)
		_beam(IVORY,arm,neck,.05,.05,.004)
		_beam(IVORY,arm,arm+Vector3.UP*.87,.033,.033,.002)
		_block(IVORY,arm+Vector3.UP*.87,Vector3(.22,.067,.14),axes)
		_block(DARK,arm+Vector3.UP*.907,Vector3(.175,.021,.096),axes)
	# Tilt the four solar modules toward the approach. Their supports
	# connect to the back face, leaving the blue cells unobstructed.
	var panel:=base+RIGHT*1.36+Vector3.UP*.56
	var mount:=axes*Basis(Vector3.UP,-.64)
	var tilt:=mount*Basis(Vector3.RIGHT,.86)
	_block(IVORY,panel,Vector3(1.53,.062,1.032),tilt)
	for i in 4:
		_block(PANEL,panel+tilt*Vector3((i-1.5)*.37,.036,0.),Vector3(.351,.019,.989),tilt)
	for s:float in [-1.,1.]:
		var foot:=panel+mount.x*s*.57-Vector3.UP*.56
		_block(STONE,foot,Vector3(.32,.25,.93),mount)
		for side:float in [-1.,1.]:
			_beam(IVORY,foot+mount.z*.31*side,panel+tilt*Vector3(.57*s,-.04,.34*side),.046,.046,.004)
		_beam(IVORY,foot+mount.z*.31,panel+tilt*Vector3(.57*s,-.04,-.34),.041,.041,.003)
	var housing:=StaticBody3D.new()
	housing.name="Equipment"
	add_child(housing)
	for part in [[base+Vector3.UP*.62,Vector3(.73,1.26,.54)],[panel,Vector3(1.39,1.,.65)]]:
		var hit:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=part[1]
		hit.shape=box
		hit.transform=Transform3D(axes,part[0])
		housing.add_child(hit)

func _process(delta: float) -> void:
	if _loose == null:
		return
	_wind_clock += delta
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > 85.0*85.0:
		return
	var angle := .019*sin(_wind_clock*1.62) + .007*sin(_wind_clock*4.08) + .004*sin(_wind_clock*7.0)
	_loose.basis = _site_basis().rotated(-FRONT,angle)
	_streamer.rotation=Vector3(.29*sin(_wind_clock*8.),.31*sin(_wind_clock*3.2),.21*sin(_wind_clock*5.1))

func _finish(d: Color, l: Color, w: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = RUST
	m.set_shader_parameter("dark_tone",d)
	m.set_shader_parameter("light_tone",l)
	m.set_shader_parameter("weather_tone",w)
	return m

func _site_basis() -> Basis:
	return Basis(RIGHT,Vector3.UP,-FRONT)

func _foot(i: int) -> Vector3:
	var p: Vector2 = FOOT[i]
	return RIGHT*p.x + FRONT*p.y

func _leg_at(i: int, y: float) -> Vector3:
	var f := _foot(i)
	var head: Vector3 = HEADS[i]
	return f.lerp(RIGHT*head.x+FRONT*head.z,inverse_lerp(.27,head.y,y))+Vector3.UP*y

func _outside(i: int,j: int) -> Vector3:
	return (_foot(i)+_foot(j)).normalized()

func _shaft(axis: Vector3) -> Basis:
	var y := axis.normalized()
	var guide := Vector3.UP if absf(y.y) < .97 else FRONT
	var x := y.cross(guide).normalized()
	return Basis(x,y,x.cross(y))

func _facing(outward: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(outward),Vector3.UP,outward)

func _block(batch: int, p: Vector3, size: Vector3, orientation: Basis) -> void:
	var a := p-orientation.y*size.y*.5
	var b := p+orientation.y*size.y*.5
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var v: Vector3 = orientation.x*corner.x*size.x*.5+orientation.z*corner.y*size.z*.5
		lower.append(a+v)
		upper.append(b+v)
	_shell(batch,lower,upper,a,b)

func _bolt(batch: int, p: Vector3, axis: Vector3, radius: float, height: float) -> void:
	var orient := _shaft(axis)
	var b := p+axis*height
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for i in range(6):
		var theta := TAU*i/6.0
		var v := (orient.x*cos(theta)+orient.z*sin(theta))*radius
		lower.append(p+v)
		upper.append(b+v*.88)
	_shell(batch,lower,upper,p,b)

func _brace(a: Vector3, b: Vector3, out: Vector3) -> void:
	var start := a+out*.080
	var end := b+out*.080
	_beam(STEEL,start,end,.105,.049,.006,out)
	for t in [.051,.949]:
		var p := start.lerp(end,t)
		_bolt(RIVETS,p+out*.026,out,.025,.023)

func _beam(batch: int, a: Vector3, b: Vector3, width: float, deep: float, bevel: float, face := Vector3.ZERO) -> void:
	var orient := _shaft(b-a)
	if face != Vector3.ZERO:
		var x_axis := face.cross(orient.y).normalized()
		orient = Basis(x_axis,orient.y,x_axis.cross(orient.y))
	var x := width*.5
	var z := deep*.5
	var r := bevel
	var profile := [Vector2(-x+r,-z),Vector2(x-r,-z),Vector2(x,-z+r),Vector2(x,z-r),
		Vector2(x-r,z),Vector2(-x+r,z),Vector2(-x,z-r),Vector2(-x,-z+r)]
	var base := PackedVector3Array()
	var top := PackedVector3Array()
	for p in profile:
		var offset: Vector3 = orient.x*p.x+orient.z*p.y
		base.append(a+offset)
		top.append(b+offset)
	_shell(batch,base,top,a,b)

func _foundation(foot_index: int) -> void:
	var f := _foot(foot_index)
	var rings: Array[PackedVector3Array] = []
	var outline := [.426,.438,.435,.415,.435,.409,.433,.425]
	var heights := [-.083,.021,.202,.229]
	var scales := [.93,1.0,.94,.81]
	var center := f + Vector3.UP*.23
	for r in range(4):
		var ring := PackedVector3Array()
		for corner in range(8):
			var theta := TAU*corner/8.0 + .17 + .17*foot_index
			var radius: float = outline[(corner+foot_index*3)%8] * scales[r]
			var v := (RIGHT*cos(theta)+FRONT*sin(theta))*radius
			ring.append(f + v + Vector3.UP*(heights[r] + sin(theta*3.0 + foot_index)*.009))
		rings.append(ring)
	for r in range(3):
		_shell(STONE,rings[r],rings[r+1],f+Vector3.UP*heights[r],center,
			r==0,r==2)
	var body := StaticBody3D.new()
	body.name = "AnchorFooting%d" % (foot_index+1)
	body.position = f + Vector3.UP*.106
	var capsule := CollisionShape3D.new()
	var footing := CylinderShape3D.new()
	footing.radius = .44
	footing.height = .28
	capsule.shape = footing
	body.add_child(capsule)
	add_child(body)

func _shell(batch: int, bottom: PackedVector3Array, top: PackedVector3Array,
		ca: Vector3, cb: Vector3, lower_cap := true, upper_cap := true) -> void:
	for i in range(bottom.size()):
		var j := (i+1)%bottom.size()
		var outward := (bottom[i]+bottom[j]+top[i]+top[j])*.25-(ca+cb)*.5
		_triangle(batch,bottom[i],top[i],top[j],outward)
		_triangle(batch,bottom[i],top[j],bottom[j],outward)
		if lower_cap:
			_triangle(batch,ca,bottom[i],bottom[j],ca-cb)
		if upper_cap:
			_triangle(batch,cb,top[i],top[j],cb-ca)

func _triangle(batch: int, a: Vector3, b: Vector3, c: Vector3, face_hint: Vector3) -> void:
	var tool := _batches[batch]
	var normal := (b-a).cross(c-a).normalized()
	# Godot expects clockwise front faces. Preserve outward normal explicitly.
	var swap := normal.dot(face_hint)>0.0
	if not swap:
		normal = -normal
	var points := [a,c,b] if swap else [a,b,c]
	for v in points:
		tool.set_normal(normal)
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(v)

