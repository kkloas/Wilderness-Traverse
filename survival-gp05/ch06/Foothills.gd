extends RefCounted
# A single opaque batch for the hamlet, the power line and the exposed roots.
# Geometry is authored in metres so eaves and crossbars keep their silhouettes
# as the player comes down through the final stand of trees.
var faces:=SurfaceTool.new()
var rng:=RandomNumberGenerator.new()
var stage:Variant

func build(level:Variant,riffles:PackedVector3Array)->void:
	stage=level
	rng.seed=68916
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base:Vector2=stage.routes.nodes.valley
	for row in [[-16,-39,6.4,.33,1],[-3,-56,5.8,-.18,2],[9,-49,4.3,-.21,1],
			[24,-47,5.4,.86,2],[-30,-57,5.5,-.43,2],[11,-76,6.2,.42,2],[32,-64,6.,-.13,1]]:
		var at:Vector3=stage.at(base+Vector2(row[0],row[1]))
		_farmhouse(Transform3D(Basis(Vector3.UP,row[3]),at),row[2],row[4])
	_power(base)
	var plaster:=ShaderMaterial.new()
	plaster.shader=preload("res://ch06/masonry.gdshader")
	plaster.set_shader_parameter("grain",preload("res://ch01/landmarks/grain.png"))
	plaster.set_shader_parameter("season",float(Scenario.trail.season))
	faces.set_material(plaster)
	_finish("ValleyHouses",507.)
	_stream(riffles)
	_roots(plaster)
	_windthrow(plaster)

func _finish(label:String,limit:float)->void:
	var batch:=MeshInstance3D.new()
	batch.name=label
	batch.mesh=faces.commit()
	batch.visibility_range_end=limit
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	stage.add_child(batch)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color)->void:
	var n:=(c-a).cross(b-a).normalized()
	faces.set_normal(n)
	faces.set_color(tone.srgb_to_linear())
	for p in [a,b,c,a,c,d]:faces.add_vertex(p)

func _beam(frame:Transform3D,p:Vector3,size:Vector3,tone:Color)->void:
	var center:=frame*p
	var x:=frame.basis.x*size.x*.5
	var y:=frame.basis.y*size.y*.5
	var z:=frame.basis.z*size.z*.5
	for flip:float in [-1.,1.]:
		var u:=x*flip
		var v:=y*flip
		var w:=z*flip
		_quad(center-u-y+w,center-u+y+w,center+u+y+w,center+u-y+w,tone)
		_quad(center+u-y+w,center+u+y+w,center+u+y-w,center+u-y-w,tone)
		_quad(center-x+v-w,center-x+v+w,center+x+v+w,center+x+v-w,tone)

func _farmhouse(f:Transform3D,w:float,floors:int)->void:
	var h:=floors*2.87+.29
	var d:=3.26
	var slate:=Color("444849").lightened(rng.randf_range(0.,.092))
	var chalk:=Color("d6cdb8").darkened(rng.randf_range(.12,.36))
	var eaves:=Color("403629")
	var pitch:=.39
	var rise:=tan(pitch)*d
	_beam(f,Vector3(0,h*.5-.86,0),Vector3(w*2.,h+1.72,2.*d),chalk)
	_beam(f,Vector3(0,-.8,0),Vector3(w*2.+.12,2.67,2.*d+.08),Color("686252"))
	for k in floors:
		var y:=1.54+2.87*k
		for side:float in [-1.,1.]:
			_beam(f,Vector3(w*side,y,.63),Vector3(.1,1.18,1.14),Color("4a504f"))
			_beam(f,Vector3((w+.02)*side,y,.63),Vector3(.12,1.19,.09),eaves)
		if k>0:
			_beam(f,Vector3(0,y-1.33,d+.64),Vector3(w*1.73,.17,1.31),slate)
			_beam(f,Vector3(0,y-.52,d+1.19),Vector3(w*1.73,.09,.11),eaves)
			for i in 21:
				_beam(f,Vector3((i-10)*w*.084,y-.92,d+1.19),Vector3(.06,.78,.089),eaves)
		for x:float in [-.72,-.37,0.,.37,.72]:
			var door:=x==0. and k==0
			var glass:=Color("54382c") if door else Color("324043")
			_beam(f,Vector3(x*w,y-(.39 if door else 0.),d+.035),Vector3(1.23,2.46 if door else 1.37,.085),glass)
			_beam(f,Vector3(x*w,y,d+.09),Vector3(.073,1.36,.08),eaves)
			_beam(f,Vector3(x*w,y+.27,d+.09),Vector3(1.25,.065,.08),eaves)
			_beam(f,Vector3(x*w,y+.74,d+.1),Vector3(1.46,.106,.34),slate)
	for side:float in [-1.,1.]:
		var roof:=f*Transform3D(Basis(Vector3.RIGHT,side*pitch),Vector3(0,h+rise,0))
		_beam(roof,Vector3(0,.015,side*2.16),Vector3(w*2.+1.16,.19,4.38),slate)
		_beam(roof,Vector3(0,-.129,side*4.23),Vector3(w*2.+1.13,.157,.17),eaves)
		for i in range(-int(w*4.)-1,int(w*4.)+2):
			_beam(roof,Vector3(i*.25,.113,side*2.16),Vector3(.07,.057,4.32),slate.lightened(.07))
		var a:=Vector3(w*side,h,d*side)
		var b:=Vector3(w*side,h,-d*side)
		var c:=Vector3(w*side,h+rise,0)
		_quad(f*a,f*c,f*b,f*b,chalk.darkened(.21))
	if floors==1:
		_beam(f,Vector3(-w*.62,h+.95,-1.),Vector3(.49,1.75,.43),Color("88634b"))
		_beam(f,Vector3(-w*.62,h+1.83,-1.),Vector3(.63,.13,.54),slate)
	_beam(f,Vector3(0,h+rise+.14,0),Vector3(2.*w+1.27,.22,.29),slate)

func _power(base:Vector2)->void:
	var grey:=Color("9c9588")
	var iron:=Color("473e32")
	var last:=Vector3.ZERO
	for offset:float in [-54.,-24.,8.,41.]:
		var foot:Vector3=stage.at(base+Vector2(offset,-4.7))
		var frame:=Transform3D(Basis.IDENTITY,foot)
		_beam(frame,Vector3(0,3.28,0),Vector3(.174,7.13,.174),grey)
		_beam(frame,Vector3(0,6.37,0),Vector3(.11,.117,1.72),iron)
		for z:float in [-.72,.72]:
			_beam(frame,Vector3(0,6.51,z),Vector3(.094,.24,.094),grey)
			if last==Vector3.ZERO:continue
			var a:=last+Vector3(0,6.63,z)
			for i in range(1,15):
				var t:=float(i)/14.
				var b:=last.lerp(foot,t)+Vector3(0,6.63-2.62*t*(1.-t),z)
				_quad(a,b,b+Vector3.UP*.024,a+Vector3.UP*.024,iron)
				a=b
		last=foot

# Per-stone wakes in stream coordinates. Positive u is upstream. A short
# bow wave clings to the stone, two longer streaks trail off downstream.
const START:=-22
const END:=43
const SCALE:=6
const EDGE:=13
const WIDTH:=EDGE*2+1
const ROWS:=(END-START)*SCALE+1

func _wakes(stones:PackedVector3Array)->PackedFloat32Array:
	var mask:=PackedFloat32Array()
	mask.resize(ROWS*WIDTH)
	for p in stones:
		var x:=roundi((p.x-START)*SCALE)
		var z:=roundi(p.y*SCALE)+EDGE
		var radius:=ceili(p.z*SCALE)
		for i in range(maxi(0,x-radius*2),mini(ROWS,x+radius+1)):
			var u:=((i/float(SCALE)+START)-p.x)/p.z
			var spread:=.34-.17*u
			for j in range(maxi(0,z-radius),mini(WIDTH,z+radius+1)):
				var v:=absf((j-EDGE)/float(SCALE)-p.y)/p.z
				var lip:=1.-smoothstep(.44,.87,Vector2(u,v).length())
				var wake:=(1.-smoothstep(.01,.29,absf(v-spread)))*smoothstep(-2.,-.3,u)*(1.-smoothstep(-.32,.24,u))
				var slot:=i*WIDTH+j
				mask[slot]=maxf(mask[slot],maxf(lip,wake)*smoothstep(.3,.66,p.z))
	return mask

func _stream(riffles:PackedVector3Array)->void:
	var p:Vector2=stage.CULVERT
	var water:=ShaderMaterial.new()
	water.shader=preload("res://ch06/brook.gdshader")
	water.set_shader_parameter("noise_tex",stage.skyline.field_tex)
	water.set_shader_parameter("shingle",preload("res://surfaces/rocky_trail_02_Diffuse.jpg"))
	var ribbon:=SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	ribbon.set_material(water)
	var wakes:=_wakes(riffles)
	# BakeDescent's west-flowing profile. Sample the actual ground triangles
	# for water depth and the wet margins, keeping the road crown dry.
	var zero:float=stage.ground_y(p)-.664
	for i in ROWS:
		var u:=START+i/float(SCALE)
		var bend:float=stage.creek_offset(u)
		var level:=zero+.026*u+.19*u*smoothstep(5.,26.,u)
		level+=.032*sin(u*1.76+.92*sin(u*.93))*smoothstep(6.,16.,u)
		for j in WIDTH:
			var v:=(j-EDGE)/float(SCALE)
			var q:=p+Vector2(u,bend+v)
			var ground:float=stage.ground_y(q)
			var slot:=i*WIDTH+j
			ribbon.set_uv(Vector2(u,v))
			ribbon.set_uv2(Vector2(level-ground,wakes[slot]))
			ribbon.add_vertex(Vector3(q.x,maxf(ground+.012,level),q.y))
			if i==0 or j==0:continue
			for index in [slot-WIDTH-1,slot-1,slot-WIDTH,slot-WIDTH,slot-1,slot]:ribbon.add_index(index)
	ribbon.generate_normals()
	var run:=MeshInstance3D.new()
	run.name="ValleyBrook"
	run.mesh=ribbon.commit()
	run.visibility_range_end=104.
	run.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(run)
	# Filtered noise with brief rising bubble resonances and a de-clicked loop.
	var hz:=16000
	var samples:=PackedByteArray()
	samples.resize(hz*2*3)
	var wash:=0.
	var deep:=0.
	var chirp:=0.
	for i in hz*3:
		var t:=float(i)/hz
		wash=lerpf(wash,rng.randf_range(-1.,1.),.35)
		deep=lerpf(deep,wash,.085)
		if i%720==0:chirp=rng.randf_range(690.,2560.)
		var u:=float(i%720)/hz
		var bubble:=sin(TAU*chirp*u*(1.+2.7*u))*exp(-108.*u)
		var value:=(wash-deep)*.55+deep*.81+.057*bubble
		var fade:=smoothstep(0.,.004,minf(t,3.-t))
		samples.encode_s16(2*i,int(23800.*value*fade))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=hz
	stream.data=samples
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_end=hz*3
	var sound:=AudioStreamPlayer3D.new()
	sound.stream=stream
	sound.position=stage.at(p+Vector2(-3.7,0.),.5)
	sound.max_distance=29.
	sound.volume_db=-11.
	sound.unit_size=5.
	sound.bus=&"Ambience"
	stage.add_child(sound)
	stage.brook=sound

func _stem(start:Vector3,end:Vector3,base:float,tip:float)->void:
	var forward:=(end-start).normalized()
	var radial:=forward.cross(Vector3.UP).normalized()
	var normal:=radial.cross(forward)
	var previous:=PackedVector3Array()
	var sides:=21 if base>.2 else 8
	var spans:=15 if base>.2 else 4
	for step in spans+1:
		var f:=float(step)/spans
		var center:=start.lerp(end,f)+radial*base*sin(f*PI)*sin(f*7.)*.42
		var ring:=PackedVector3Array()
		for j in sides:
			var a:=TAU*j/sides
			var radius:=lerpf(base,tip,f)*(.97+.07*sin(j*11.27)+.04*sin(j*5.21+step))
			var v:=center+radius*(cos(a)*radial+sin(a)*normal)
			if step==0:v-=forward*base*(.21+.66*pow(.5+.5*cos(3.*a),4.))
			ring.append(v)
		for j in sides:
			var k:=(j+1)%sides
			if step==0 or step==spans:
				var inner:=ring[j].lerp(center,.21)
				var next:=ring[k].lerp(center,.21)
				_quad(ring[j],ring[k],next,inner,Color("533d25"))
				_quad(inner,next,center,center,Color("b29062").darkened(.14*sin(j*2.)))
			if step==0:continue
			var tint:=Color("564134").darkened(.15+.12*sin(21.*j)+.12*sin(step*1.8+j))
			var moss:=clampf(.54*sin(TAU*(j+.5)/sides)+.35*sin(step*1.13+j*.74)-.08,0.,1.)
			tint=tint.lerp(Color("667031"),moss)
			_quad(previous[j],previous[k],ring[k],ring[j],tint)
		previous=ring

func _windthrow(material:Material)->void:
	# Split fir against the downhill opening. Both pieces stay beyond
	# the handlebars and point towards the pale opposite shoulder.
	faces=SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eye:Vector2=stage.FIR_WINDOW
	var dir:=Vector2(-39.,10.).normalized()
	var side:=dir.orthogonal()
	var a:Vector3=stage.at(eye+dir*3.1+side*2.18,.31)
	var b:Vector3=stage.at(eye+dir*10.4+side*2.65,.24)
	_stem(a,b,.36,.22)
	for i in 8:
		var split:=a.lerp(b,.13+i*.098)
		var reach:=side*(.45+.35*cos(i*4.))+dir*.37
		_stem(split,split+Vector3(reach.x,.41+.39*sin(i*2.1),reach.y),.095,.041)
	var root:Vector3=stage.at(eye+dir*4.8-side*2.31,-.14)
	_stem(root+Vector3(.24,1.39,-.31),root,.31,.5)
	for i in 6:
		var twig:=root+Vector3(.27*cos(i*1.1),.13,.27*sin(i*1.1))
		_stem(twig+Vector3(.27+.13*sin(i),1.03+.52*absf(sin(i*3.7)),-.28),twig,.024,.082)
	faces.set_material(material)
	_finish("BrokenFir",92.)

func _roots(material:Material)->void:
	# Draw roots at the shaded edges of the forest zigzags. The central tyre
	# strip is kept bare and uses the original terrain collider.
	for site:String in ["woods","birch","window","fork"]:
		faces=SurfaceTool.new()
		faces.begin(Mesh.PRIMITIVE_TRIANGLES)
		var line:PackedVector2Array
		if site=="window":line=PackedVector2Array([stage.FIR_WINDOW,stage.FIR_WINDOW+Vector2(-39.,10.)])
		elif site=="fork":line=stage.routes.path_between(["fork","woods"])
		else:line=stage.routes.path_between([site,"join" if site=="woods" else "valley"])
		var dir:=line[0].direction_to(line[1])
		for j in 12:
			var side:float=1. if j%3 else -1.
			var start:=5.5 if site=="fork" else (-8. if site=="window" else 1.1)
			var origin:=line[0]+dir*(1.63*j+start+rng.randf_range(-.57,.58))+dir.orthogonal()*side*rng.randf_range(2.06,2.71)
			for k in 4:
				var q:=origin+dir*rng.randf_range(-.36,.35)
				var shade:=Color("60482f").lerp(Color("3f4623"),rng.randf_range(.08,.62))
				var last:=PackedVector3Array()
				var thick:=rng.randf_range(.045,.113)
				for i in 12:
					var r:=thick*pow(1.-i/12.,1.22)
					var center:Vector3=stage.at(q,-.018+.025*sin(i*.96+j))
					var ring:=PackedVector3Array()
					for m in 9:
						var t:float=m*PI/8.
						var across:=r*cos(t)*1.26
						ring.append(center+Vector3(dir.x*across,1.01*r*sin(t)-.008,dir.y*across))
					if i>0:
						for m in 8:
							var tint:=shade.lightened(.04*sin(m*7.+k))
							_quad(last[m],ring[m],ring[m+1],last[m+1],tint)
					last=ring
					q+=dir*(.13*sin(.69*i+j)+.061*k)-dir.orthogonal()*side*rng.randf_range(.131,.189)
		faces.set_material(material)
		_finish(site+"Roots",52.)
