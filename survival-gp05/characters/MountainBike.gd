extends Node3D
const H=preload("res://characters/Hiker.gd")
var wheels:Array[Node3D]=[]
var bars:Node3D
var crank:Node3D

static func thumbnail(host:Node)->Texture2D:
	var preview:=SubViewport.new()
	preview.size=Vector2i(256,256)
	preview.transparent_bg=true
	preview.own_world_3d=true
	preview.msaa_3d=Viewport.MSAA_4X
	preview.render_target_update_mode=SubViewport.UPDATE_ONCE
	host.add_child(preview)
	var frame:=new()
	preview.add_child(frame)
	frame.build()
	var camera:=Camera3D.new()
	preview.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.96
	camera.position=Vector3(-3.1,1.73,-1.65)
	camera.look_at(Vector3(0,.54,0))
	for angle:float in [.65,-2.2]:
		var light:=DirectionalLight3D.new()
		preview.add_child(light)
		light.rotation=Vector3(-.83,angle,0.)
		light.light_energy=2. if angle>0. else 1.1
	return preview.get_texture()

func hoop(parent:Node3D,material:Material,r:float,tube:float)->void:
	var ring:=TorusMesh.new()
	ring.inner_radius=r-tube
	ring.outer_radius=r+tube
	ring.rings=48
	ring.ring_segments=10
	H.mesh(parent,ring,material,Vector3.ZERO,Vector3(0,0,PI*.5))

func build()->void:
	var paint:=H.mat(Color("df5920"),.34)
	var dark:=H.mat(Color("202729"),.42)
	var tire:=H.mat(Color("181919"),.92)
	var metal:=H.mat(Color("abb9bb"),.29)
	metal.metallic=.78
	var gold:=H.mat(Color("dfa449"),.33)
	var rear:=Vector3(0,.35,.55)
	var axle:=Vector3(0,.31,.05)
	var seat:=Vector3(0,.75,.19)
	var stem:=Vector3(0,.8,-.41)
	for center in [rear,Vector3(0,.35,-.57)]:
		var wheel:=H.pivot(self,"Wheel",center)
		wheels.append(wheel)
		hoop(wheel,tire,.32,.032)
		hoop(wheel,dark,.289,.014)
		hoop(wheel,metal,.082,.006)
		H.bar(wheel,metal,Vector3(-.083,0,0),Vector3(.083,0,0),.019)
		for i in 20:
			var rim:=Vector3(0,.283,0).rotated(Vector3.RIGHT,TAU*i/20.)
			H.bar(wheel,metal,Vector3(.038 if i%2 else -.038,0,0),rim,.0015)
		H.box(wheel,gold,Vector3(0,.215,0),Vector3(.013,.022,.069))
	H.bar(self,paint,axle,stem,.036,.045)
	H.bar(self,paint,seat,stem,.024)
	H.bar(self,paint,axle,seat,.023)
	H.bar(self,dark,seat,Vector3(0,.90,.24),.018)
	H.ball(self,tire,Vector3(0,.91,.22),Vector3(.16,.062,.29))
	H.bar(self,dark,stem,Vector3(0,1.06,-.35),.03)
	H.bar(self,dark,Vector3(0,1.06,-.35),Vector3(0,1.09,-.52),.019)
	crank=H.pivot(self,"Crank",axle)
	hoop(crank,dark,.088,.012)
	bars=H.pivot(self,"Handlebar",Vector3(0,1.09,-.52))
	for side:float in [-1.,1.]:
		var dx:=Vector3.RIGHT*side
		H.bar(self,paint,seat,rear+dx*.062,.015)
		H.bar(self,dark,axle,rear+dx*.062,.014)
		var fork:=Vector3(0,.59,-.48)+dx*.066
		H.bar(self,gold,stem+dx*.066,fork,.019)
		H.bar(self,dark,fork,Vector3(0,.35,-.57)+dx*.066,.026)
		H.bar(self,dark,stem,stem+dx*.08,.025)
		var pedal:=dx*.095+Vector3.UP*.16*side
		H.bar(crank,metal,dx*.095,pedal,.016)
		H.box(crank,dark,pedal+dx*.045,Vector3(.11,.018,.086))
		var mount:=dx*.17+Vector3.BACK*.043
		H.bar(bars,dark,Vector3.ZERO,mount,.018,.013)
		H.bar(bars,tire,mount,mount+dx*.164,.019)
		H.bar(bars,paint,mount+dx*.028,mount+dx*.04,.021)
		H.bar(bars,metal,mount,mount+Vector3(0,-.026,-.056),.009)
		H.bar(bars,dark,mount+Vector3(0,-.026,-.056),mount+Vector3(side*.136,-.021,-.061),.009,.005)
		H.bar(bars,gold,mount+dx*.162,mount+dx*.169,.018)
		var last:=mount
		for i in range(1,13):
			var t:=float(i)/12.
			var q:=mount.lerp(Vector3(0,-.24,.07),t)+Vector3(-side*.06,-.042,-.22)*sin(PI*t)
			H.bar(bars,tire,last,q,.003)
			last=q
	H.box(bars,dark,Vector3.ZERO,Vector3(.068,.046,.075))
	for x in [-.022,.022]:
		H.bar(bars,metal,Vector3(x,.021,0),Vector3(x,.025,0),.006)
	H.bar(self,dark,rear+Vector3(.075,.045,0),axle+Vector3(.075,.08,0),.006)
	H.bar(self,dark,rear+Vector3(.075,-.045,0),axle+Vector3(.075,-.08,0),.006)
