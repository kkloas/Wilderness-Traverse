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

# Model space is in metres. The front axle points along -Z, the drive is on +X.
const REAR=Vector3(0,.35,.55)
const FRONT=Vector3(0,.35,-.57)
const BB=Vector3(0,.31,.05)
const SEAT=Vector3(0,.765,.19)
const HEAD=Vector3(0,.821,-.45)
const STEM=Vector3(0,1.042,-.385)
const BAR=Vector3(0,1.09,-.52)
const SIDES=[-1.,1.]
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const PAINT=Color("e8581b")
const EMBER=Color("9e3014")
const AMBER=Color("ffab37")
const INK=Color("151b1e")
const GRAPHITE=Color("30393f")
const EDGE=Color("536169")
const RUBBER=Color("1b1c1d")
const TREAD=Color("282827")
const LEATHER=Color("25292d")
const ALLOY=Color("acb9c1")
const STEEL=Color("738088")
const BRASS=Color("e1a14b")
const BONE=Color("e8debb")
static var parts:Dictionary={}

# Bicycle.gd writes yaw at the grip origin. Apply that angle about the inclined
# headset instead, so the fork, stem and both hand targets turn as one.
class Steering extends Node3D:
	func _notification(what:int)->void:
		if what==NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
			var turn:=Basis((STEM-HEAD).normalized(),rotation.y)
			get_parent().transform=Transform3D(turn*basis.transposed(),STEM+turn*(BAR-STEM))

class Crankset extends Node3D:
	var pedals:Array[Node3D]=[]
	func _notification(what:int)->void:
		if what==NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
			for pedal in pedals:pedal.basis=basis.transposed()

# Batch by finish within each moving assembly. Vertex colours keep stripes,
# bolts and individual tread blocks in the same draw as their neighbours.
class Builder:
	var surfaces:Array[SurfaceTool]=[]
	var counts:=[0,0,0]
	var st:SurfaceTool
	var slot:=0

	func _init()->void:
		for i in 3:
			var surface:=SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces.append(surface)

	func finish()->ArrayMesh:
		var result:=ArrayMesh.new()
		for i in 3:
			if counts[i]==0:continue
			var m:=H.mat(Color.WHITE,[.34,.84,.28][i])
			m.metallic=[.22,0.,.72][i]
			m.vertex_color_use_as_albedo=true
			m.vertex_color_is_srgb=true
			surfaces[i].set_material(m)
			surfaces[i].commit(result)
		return result

	func use(c:Color)->void:
		slot=1 if c in [RUBBER,TREAD,LEATHER] else (2 if c in [ALLOY,STEEL,BRASS] else 0)
		st=surfaces[slot]
		st.set_color(c)

	func vertex(p:Vector3,normal:Vector3)->void:
		st.set_normal(normal)
		st.add_vertex(p)
		counts[slot]+=1

	func quad(a:int,b:int,c:int,d:int)->void:
		st.add_index(a);st.add_index(b);st.add_index(c)
		st.add_index(a);st.add_index(c);st.add_index(d)

	func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
		var n:=(d-a).cross(b-a).normalized()
		var k:int=counts[slot]
		vertex(a,n);vertex(b,n);vertex(c,n);vertex(d,n)
		quad(k,k+1,k+2,k+3)

	func block(c:Color,p:Vector3,size:Vector3,axes:=Basis.IDENTITY,taper:=1.,base:=true)->void:
		use(c)
		var x:=axes.x*size.x*.5
		var y:=axes.y*size.y*.5
		var z:=axes.z*size.z*.5
		var low:=[p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z]
		var high:=[p+y-(x+z)*taper,p+y+(x-z)*taper,p+y+(x+z)*taper,p+y+(z-x)*taper]
		face(high[0],high[1],high[2],high[3])
		if base:face(low[3],low[2],low[1],low[0])
		for i in 4:face(low[i],low[(i+1)%4],high[(i+1)%4],high[i])

	func strip(first:int,last:int,n:int)->void:
		for i in n:
			var j:=(i+1)%n
			quad(first+i,last+i,last+j,first+j)

	# Sweep elliptical sections along a centreline with a continuous local frame.
	func sweep(c:Color,path:Array,radii:Array,n:=12,caps:=true)->void:
		use(c)
		var u:=X
		var previous:=0
		for i in path.size():
			var p:Vector3=path[i]
			var lo:=maxi(0,i-1)
			var hi:=mini(path.size()-1,i+1)
			var span:Vector3=path[hi]-path[lo]
			var axis:=span.normalized()
			if absf(axis.dot(u))>.98:u=Y if absf(axis.y)<.98 else Z
			var v:=axis.cross(u).normalized()
			u=v.cross(axis)
			var r:Vector2=radii[i]
			var slope:Vector2=(radii[hi]-radii[lo])/span.length()
			var k:int=counts[slot]
			for j in n:
				var a:=TAU*j/n
				var offset:=u*r.x*cos(a)+v*r.y*sin(a)
				var normal:=(u*cos(a)/r.x+v*sin(a)/r.y).normalized()
				var dr:=u*slope.x*cos(a)+v*slope.y*sin(a)
				vertex(p+offset,(normal-axis*normal.dot(dr)).normalized())
			if i>0:strip(previous,k,n)
			previous=k
			if caps and (i==0 or i==path.size()-1):
				var start:int=counts[slot]
				for j in n:
					var a:=TAU*j/n
					vertex(p+u*r.x*cos(a)+v*r.y*sin(a),-axis if i==0 else axis)
				for j in range(1,n-1):
					st.add_index(start)
					st.add_index(start+j+(0 if i==0 else 1))
					st.add_index(start+j+(1 if i==0 else 0))

	func rod(c:Color,a:Vector3,b:Vector3,r:float,tip:=-1.,n:=12,caps:=true)->void:
		sweep(c,[a,b],[Vector2.ONE*r,Vector2.ONE*(r if tip<0. else tip)],n,caps)

	func hose(c:Color,a:Vector3,b:Vector3,d:Vector3,e:Vector3,r:=.0028,steps:=16)->void:
		var path:=[]
		var radii:=[]
		for i in steps+1:
			path.append(a.bezier_interpolate(b,d,e,float(i)/steps))
			radii.append(Vector2.ONE*r)
		sweep(c,path,radii,7,false)

	# Closed section in (axial offset, radius), wound from left to right
	# across the outside. This leaves the centre of rims and rotors open.
	func lathe(c:Color,p:Vector3,section:Array,n:int)->void:
		use(c)
		var first:int=counts[slot]
		for i in section.size():
			var point:Vector2=section[i]
			var tangent:Vector2=(section[(i+1)%section.size()]-section[i-1]).normalized()
			for j in n:
				var radial:=Y.rotated(X,TAU*j/n)
				vertex(p+X*point.x+radial*point.y,radial*tangent.x-X*tangent.y)
			if i>0:strip(first+(i-1)*n,first+i*n,n)
		strip(counts[slot]-n,first,n)

	func ring(c:Color,p:Vector3,outer:float,inner:float,width:float,n:=32)->void:
		var h:=width*.5
		lathe(c,p,[Vector2(-h,outer),Vector2(h,outer),Vector2(h,inner),Vector2(-h,inner)],n)

	func bead(c:Color,side:float,inner:Vector2,outer:Vector2)->void:
		use(c)
		var start:int=counts[slot]
		for row:Vector2 in [outer,inner]:
			for i in 80:
				vertex(X*side*row.x+Y.rotated(X,side*TAU*i/80.)*row.y,X*side)
		strip(start,start+80,80)

	func bolt(p:Vector3,axis:Vector3,r:=.005)->void:
		rod(ALLOY,p,p+axis*r*.5,r,r*.91,12)
		rod(INK,p+axis*r*.49,p+axis*r*.54,r*.55,-1.,6)

static func _wheel(rear:bool)->ArrayMesh:
	var g:=Builder.new()
	var o:=Vector3.ZERO
	g.lathe(RUBBER,o,[Vector2(-.016,.296),Vector2(-.027,.307),Vector2(-.031,.321),
		Vector2(-.027,.334),Vector2(-.017,.341),Vector2(0,.344),Vector2(.017,.341),
		Vector2(.027,.334),Vector2(.031,.321),Vector2(.027,.307),Vector2(.016,.296)],80)
	g.lathe(GRAPHITE,o,[Vector2(-.017,.301),Vector2(.017,.301),Vector2(.017,.29),
		Vector2(.009,.277),Vector2(-.009,.277),Vector2(-.017,.29)],80)
	for side:float in SIDES:
		# Thin sidewall beads lie flush with the casing and rim.
		g.bead(EDGE,side,Vector2(.0174,.296),Vector2(.0174,.298))
		g.bead(TREAD,side,Vector2(.0284,.31),Vector2(.0301,.316))
		# Offset shoulder lugs from the central chevrons.
		for i in 64:
			var tread:=Basis(X,TAU*i/64.)
			var h:=.346 if i%2 else .345
			g.block(TREAD,tread*Vector3(side*.009,h,0),Vector3(.017,.012,.014 if i%2 else .019),tread*Basis(Y,side*.37),.79,false)
			var shoulder:=Basis(X,TAU*(i+.46)/64.)
			g.block(TREAD,shoulder*Vector3(side*.025,.337,0),Vector3(.015,.013,.017),shoulder*Basis(Z,-side*.77),.8,false)
		for phase:float in [.39,3.53]:
			for j in 4:
				var angle:=phase+j*.057
				var axes:=Basis(X,angle)
				g.block(AMBER if j<2 else BONE,axes*Vector3(side*.031,.323,0),Vector3(.0016,.008,.014),axes*Basis(Y,.18))
			for j in 6:
				var axes:=Basis(X,phase+.5+j*.061)
				g.block(PAINT if j<4 else EDGE,axes*Vector3(side*.016,.292,0),Vector3(.0026,.009,.016),axes)
	# Alternating leading and trailing spokes, two crossings on each flange.
	g.rod(INK,-X*.068,X*.068,.014,-1.,20)
	for side:float in SIDES:
		var flange:=X*side*(.026 if rear and side>0. else .036)
		g.rod(GRAPHITE,flange-X*.003,flange+X*.003,.026,-1.,24)
		g.rod(PAINT,flange*.74,flange*.91,.016,-1.,16)
		for i in 14:
			var a:=TAU*(i+(.5 if side>0. else 0.))/14.
			var inward:=Y.rotated(X,a)
			var hub:=flange+Y.rotated(X,a+(.86 if i%2 else -.86))*.022
			var rim:=inward*.279+X*side*.006
			g.rod(STEEL,hub,rim,.00115,-1.,5,false)
			g.rod(ALLOY,rim-inward*.012,rim,.002,-1.,6,false)
	g.rod(INK,-Y*.253,-Y*.28,.0032,-1.,8)
	g.rod(BRASS,-Y*.252,-Y*.262,.0036,-1.,8)
	g.block(INK,Vector3(-.012,.221,.004),Vector3(.017,.014,.012))
	g.block(AMBER,Vector3(-.012,.221,.004),Vector3(.01,.017,.061),Basis.IDENTITY,.84)
	# Floating rotor with a slotted braking track and six swept arms.
	var disc:=-X*.05
	g.ring(ALLOY,disc,.09,.085,.0026,56)
	g.ring(STEEL,disc,.081,.076,.0026,56)
	g.ring(STEEL,disc,.031,.016,.003,24)
	for i in 24:
		var a:=TAU*i/24.
		var radial:=Y.rotated(X,a)
		g.block(ALLOY,disc+radial*.083,Vector3(.0026,.008,.009),Basis(X,a+.44))
		if i%4==0:
			g.rod(STEEL,disc+radial*.024,disc+Y.rotated(X,a+.38)*.079,.006,.004,6,false)
			g.rod(ALLOY,disc+radial*.023,disc+radial*.023-X*.004,.0035,-1.,6)
	if rear:
		for i in 8:
			var center:=X*(.033+i*.0048)
			var r:=.081-i*.0078
			g.ring(STEEL if i%2==0 else ALLOY,center,r,r-.011,.0025,32)
			for j in 5:
				var radial:=Y.rotated(X,TAU*j/5.)
				g.rod(STEEL,center+radial*.011,center+radial*(r-.005),.005,.003,5,false)
			if i==0 or i==4:
				var teeth:=40-i*4
				for j in teeth:
					var a:=TAU*j/teeth
					g.block(STEEL,center+Y.rotated(X,a)*r,Vector3(.0025,.006,.007),Basis(X,a),.67)
	return g.finish()

static func _down_tube(g:Builder,foot:Vector3)->void:
	var lower:=Vector2(.032,.04)
	var upper:=Vector2(.027,.035)
	g.sweep(PAINT,[BB,BB.lerp(foot,.13),BB.lerp(foot,.58),BB.lerp(foot,.91),foot],
		[Vector2(.034,.033),lower,upper,Vector2(.03,.045),Vector2(.028,.045)],20)
	# A chevron livery wrapped around the same elliptical sections as the tube.
	var top:=X.cross((foot-BB).normalized())
	for band:Vector3 in [Vector3(.19,.365,0),Vector3(.378,.414,0),Vector3(.426,.45,1)]:
		g.use(INK if band.z==0. else BONE)
		var start:int=g.counts[g.slot]
		for t:float in [band.x,band.y]:
			for i in 20:
				var a:=TAU*i/20.
				var k:=t+.067*absf(sin(a))
				var r:=lower.lerp(upper,(k-.13)/.45)+Vector2.ONE*.0006
				var normal:=(X*cos(a)/r.x-top*sin(a)/r.y).normalized()
				g.vertex(BB.lerp(foot,k)+X*r.x*cos(a)-top*r.y*sin(a),normal)
		g.strip(start,start+20,20)
	for t:float in [.30,.39]:
		var base:=BB.lerp(foot,t)+top*.037
		g.rod(INK,base-top*.003,base+top*.004,.006,-1.,10)
		g.bolt(base+top*.004,top,.0045)

static func _frame()->ArrayMesh:
	var g:=Builder.new()
	var up:=(STEM-HEAD).normalized()
	var tube:=(SEAT-BB).normalized()
	var joint:=BB.lerp(SEAT,.84)
	var neck:=HEAD+up*.088
	var foot:=HEAD+up*.027
	# Hydroformed down tube, flattened top tube and flared bottom bracket.
	_down_tube(g,foot)
	g.sweep(PAINT,[joint,joint.lerp(neck,.21)-Y*.01,neck+Z*.06-Y*.03,neck],
		[Vector2(.02,.016),Vector2(.019,.015),Vector2(.026,.02),Vector2(.026,.017)],16)
	g.rod(PAINT,BB,SEAT,.023,.018,20)
	g.rod(PAINT,BB-X*.041,BB+X*.041,.032,-1.,24)
	g.rod(PAINT,HEAD,HEAD+up*.146,.035,.028,24)
	for side:float in SIDES:
		var dx:=X*side
		g.rod(INK,BB+dx*.041,BB+dx*.049,.027,-1.,20)
		var dropout:=REAR+dx*.074
		g.sweep(PAINT,[joint+dx*.009,Vector3(.047*side,.622,.257),Vector3(.053*side,.56,.32),dropout],
			[Vector2(.012,.016),Vector2(.011,.013),Vector2(.01,.012),Vector2(.009,.013)])
		g.sweep(GRAPHITE,[BB+dx*.029,Vector3(side*.038,.315,.155),Vector3(side*.046,.32,.256),dropout],
			[Vector2(.011,.023),Vector2(.009,.018),Vector2(.009,.016),Vector2(.011,.013)])
		g.rod(GRAPHITE,dropout-dx*.009,dropout+dx*.009,.021,-1.,16)
		g.bolt(dropout+dx*.009,dx,.008)
		for i in 2:
			var mark:=dropout.lerp(Vector3(.053*side,.56,.32),.18+i*.062)
			g.rod(INK,mark,mark+Vector3(-side*.001,.009,-.01),.0135)
	# Headset cups, bearing cover, seat collar and setback seatpost.
	g.rod(INK,HEAD-up*.014,HEAD,.034,-1.,24)
	g.rod(INK,HEAD+up*.146,HEAD+up*.165,.029,.022,24)
	g.rod(EMBER,HEAD+up*.12,HEAD+up*.13,.03,-1.,24)
	g.rod(GRAPHITE,SEAT,SEAT+tube*.126,.0158,-1.,18)
	g.rod(INK,SEAT-tube*.009,SEAT+tube*.01,.021,-1.,20)
	g.block(GRAPHITE,SEAT+Z*.02,Vector3(.024,.016,.016))
	g.bolt(SEAT+Z*.02+X*.012,X)
	var clamp:=SEAT+tube*.124
	g.rod(GRAPHITE,clamp-X*.026,clamp+X*.026,.014,-1.,16)
	for side:float in SIDES:
		var rail:=X*side*.022
		g.sweep(STEEL,[Vector3(0,.897,.115)+rail*.54,clamp+rail-Z*.038,
			clamp+rail+Z*.041,Vector3(0,.904,.321)+rail*2.],
			[Vector2.ONE*.004,Vector2.ONE*.004,Vector2.ONE*.004,Vector2.ONE*.004],8)
		g.bolt(clamp+X*side*.026,X*side,.006)
	# Narrow nose, flared wings, raised tail and a contrast lower shell.
	for shell:bool in [true,false]:
		var path:=[]
		var radii:=[]
		for row:Vector4 in [Vector4(.081,.907,.006,.006),Vector4(.089,.907,.018,.013),
			Vector4(.138,.904,.021,.016),Vector4(.218,.904,.033,.018),
			Vector4(.272,.911,.063,.022),Vector4(.313,.918,.074,.021),
			Vector4(.34,.923,.066,.018),Vector4(.354,.924,.044,.012),Vector4(.358,.923,.007,.005)]:
			path.append(Vector3(0,row.y-(.012 if shell else 0.),row.x))
			radii.append(Vector2(row.z*(.98 if shell else 1.),row.w*(.57 if shell else 1.)))
		g.sweep(GRAPHITE if shell else LEATHER,path,radii,20)
	g.block(EMBER,Vector3(0,.908,.35),Vector3(.061,.008,.009),Basis.IDENTITY,.82)
	# Rear caliper and hose exit on the left stay.
	g.block(GRAPHITE,REAR+Vector3(-.056,.059,-.056),Vector3(.032,.032,.074),Basis(X,-.77),.78)
	g.rod(INK,REAR+Vector3(-.062,.076,-.065),REAR+Vector3(-.061,.084,-.106),.008)
	g.hose(RUBBER,REAR+Vector3(-.062,.08,-.076),Vector3(-.057,.52,.365),
		Vector3(-.065,.59,.289),Vector3(-.04,.636,.242))
	_drivetrain(g)
	return g.finish()

static func _drivetrain(g:Builder)->void:
	var line:=X*.0522
	var guide:=Vector3(0,.258,.571)
	var idler:=Vector3(0,.177,.483)
	# Chain wraps the selected sprocket, both jockey wheels and the chainring.
	var path:=[]
	for arc:Array in [[REAR,.052,-.035,2.59,11],[guide,.021,-.62,-2.26,6],
			[idler,.022,.84,3.32,9],[BB,.073,3.32,TAU-.035,15]]:
		for i in arc[4]:
			var angle:=lerpf(arc[2],arc[3],float(i)/(arc[4]-1))
			path.append(arc[0]+line+Y.rotated(X,angle)*arc[1])
	path.append(path[0])
	var pitch:=.0127
	var offset:=0.
	for i in path.size()-1:
		var a:Vector3=path[i]
		var b:Vector3=path[i+1]
		var dir:=(b-a).normalized()
		g.rod(INK,a,b,.0036,-1.,6,false)
		while offset<a.distance_to(b):
			var p:=a+dir*offset
			g.block(STEEL,p,Vector3(.007,.007,.0108),Basis(X,dir.cross(X),dir))
			g.rod(ALLOY,p+X*.0035,p+X*.0042,.0019,-1.,6)
			offset+=pitch
		offset-=a.distance_to(b)
	for wheel:Vector3 in [guide,idler]:
		g.ring(INK,wheel+line,.02,.009,.006,16)
		g.rod(GRAPHITE,wheel+X*.044,wheel+X*.068,.01,-1.,12)
		g.bolt(wheel+X*.068,X,.0055)
	g.rod(GRAPHITE,guide+X*.064,idler+X*.064,.009,.012)
	g.rod(INK,REAR+X*.078,guide+Vector3(.076,.03,.017),.011,.014)
	g.block(GRAPHITE,guide+Vector3(.074,.017,.007),Vector3(.032,.046,.052),Basis(X,.5),.8)
	g.bolt(guide+Vector3(.09,.018,.002),X,.007)
	g.hose(INK,REAR+Vector3(.074,0,-.016),Vector3(.091,.382,.667),Vector3(.094,.27,.669),guide+Vector3(.084,.009,.022))

static func _crank()->ArrayMesh:
	var g:=Builder.new()
	var spider:=X*.0522
	g.ring(INK,spider,.071,.059,.005,48)
	for i in 34:
		var axes:=Basis(X,TAU*i/34.)
		g.block(STEEL,spider+axes.y*.071,Vector3(.004,.007,.006),axes,.65)
	for i in 4:
		var radial:=Y.rotated(X,TAU*(i+.5)/4.)
		g.rod(GRAPHITE,spider,spider+radial*.064,.011,.007,8)
		g.bolt(spider+radial*.058+X*.006,X,.004)
	g.rod(INK,-X*.082,X*.082,.018,-1.,20)
	for side:float in SIDES:
		var dx:=X*side
		var arm:=Y*.168*side
		g.sweep(GRAPHITE,[dx*.069,dx*.075+arm*.29,dx*.085+arm],
			[Vector2(.011,.019),Vector2(.008,.014),Vector2(.009,.012)])
		g.rod(INK,arm+dx*.074,arm+dx*.104,.011,-1.,14)
		g.bolt(dx*.082,dx,.009)
		g.bolt(arm+dx*.074,-dx,.006)
	return g.finish()

static func _pedal()->ArrayMesh:
	var g:=Builder.new()
	g.rod(GRAPHITE,-X*.05,X*.05,.009,-1.,12)
	for side:float in SIDES:
		g.block(INK,Z*side*.042,Vector3(.096,.015,.013),Basis.IDENTITY,.86)
		g.block(GRAPHITE,X*side*.044,Vector3(.012,.014,.082))
		g.block(AMBER,Z*side*.049,Vector3(.055,.008,.003))
		for i in 4:
			var p:=Vector3(i*.024-.036,0,side*.041)
			g.rod(STEEL,p-Y*.01,p+Y*.01,.002,-1.,5)
	return g.finish()

static func _fork(g:Builder)->void:
	var up:=(STEM-HEAD).normalized()
	var crown:=HEAD-up*.029
	g.rod(INK,crown,HEAD-up*.011,.027,-1.,20)
	for side:float in SIDES:
		var dx:=X*side
		var cap:=crown+dx*.064
		var hub:=FRONT+dx*.066
		var seal:=hub.lerp(cap,.64)
		g.rod(GRAPHITE,crown,cap,.024,.02,16)
		g.rod(BRASS,cap+up*.012,seal,.016,-1.,20)
		g.rod(INK,cap,cap+up*.021,.02,-1.,18)
		g.rod(PAINT if side>0. else EDGE,cap+up*.021,cap+up*.027,.016,.014,12)
		g.bolt(cap+up*.027,up,.006)
		var ankle:=hub.lerp(seal,.18)-Z*.009
		var slide:=(seal-ankle).normalized()
		g.sweep(GRAPHITE,[hub,ankle,seal-slide*.03,seal],
			[Vector2(.016,.022),Vector2(.019,.025),Vector2(.023,.024),Vector2(.023,.023)],16)
		g.rod(RUBBER,seal-up*.008,seal+up*.007,.025,.023,20)
		g.rod(AMBER,seal+up*.007,seal+up*.01,.018,-1.,20)
		for i in 3:
			var stripe:=seal-slide*(.047+i*.024)
			g.sweep(PAINT if i==0 else EDGE,[stripe,stripe-slide*(.022 if i==0 else .01)],
				[Vector2(.0235,.025),Vector2(.0232,.025)],16,false)
		g.rod(INK,hub-dx*.012,hub+dx*.017,.019,-1.,18)
		g.bolt(hub+dx*.017,dx,.008)
	# A single continuous fork arch clears the tyre at full steering lock.
	g.sweep(GRAPHITE,[Vector3(-.066,.608,-.503),Vector3(-.059,.694,-.532),
		Vector3(-.04,.723,-.538),Vector3(0,.734,-.54),Vector3(.04,.723,-.538),
		Vector3(.059,.694,-.532),Vector3(.066,.608,-.503)],
		[Vector2(.013,.018),Vector2(.012,.014),Vector2(.01,.014),Vector2(.009,.013),
		Vector2(.01,.014),Vector2(.012,.014),Vector2(.013,.018)])
	var caliper:=FRONT+Vector3(-.056,.05,.063)
	g.block(INK,caliper,Vector3(.035,.031,.071),Basis(X,.9),.86)
	g.rod(GRAPHITE,caliper-X*.009,FRONT+Vector3(-.067,.071,.015),.01)
	g.rod(GRAPHITE,caliper+Vector3(-.01,-.016,.017),FRONT+Vector3(-.066,.022,.009),.008)
	for i in [-1.,1.]:g.bolt(caliper-X*.018+Vector3(0,-.017,.013)*i,-X,.004)
	g.hose(RUBBER,caliper+Y*.009,Vector3(-.099,.487,-.471),Vector3(-.085,.581,-.508),Vector3(-.085,.631,-.508))

static func _stem(g:Builder)->void:
	var up:=(STEM-HEAD).normalized()
	var clamp:=BAR-Y*.026
	g.rod(INK,HEAD+up*.164,STEM,.021,-1.,24)
	for i in 3:
		var spacer:=STEM-up*(.03+i*.011)
		g.rod(PAINT if i==1 else GRAPHITE,spacer,spacer+up*.008,.023,-1.,24)
	g.rod(GRAPHITE,STEM-up*.021,STEM+up*.022,.026,-1.,24)
	g.rod(INK,STEM+up*.022,STEM+up*.026,.024,.021,28)
	g.rod(PAINT,STEM+up*.026,STEM+up*.028,.02,-1.,28)
	g.rod(INK,STEM+up*.028,STEM+up*.031,.018,.017,28)
	g.bolt(STEM+up*.031,up,.0065)
	g.sweep(GRAPHITE,[STEM,STEM.lerp(clamp,.34),STEM.lerp(clamp,.8),clamp],
		[Vector2(.026,.023),Vector2(.021,.018),Vector2(.025,.018),Vector2(.03,.022)],12)
	# Two split clamp bands, an inset centre badge and bar alignment marks.
	var slope:=Basis(X,atan2(clamp.y-STEM.y,STEM.z-clamp.z))
	var badge:=clamp+slope*Vector3(0,.016,.05)
	g.block(INK,badge,Vector3(.025,.007,.04),slope,.87)
	for side:float in SIDES:
		var dx:=X*side
		var joint:=clamp+dx*.022
		g.rod(INK,joint-dx*.009,joint+dx*.009,.024,-1.,24)
		g.rod(EDGE,joint+dx*.009,joint+dx*.01,.023,-1.,24)
		for j:float in SIDES:
			var axis:=Vector3(0,j*.866,-.5)
			var lug:=joint+axis*.021
			g.rod(GRAPHITE,lug-axis*.005,lug+axis*.005,.009,-1.,12)
			g.bolt(lug+axis*.005,axis,.0055)
		for j in 5:
			var p:=clamp+dx*(.034+j*.003)
			g.rod(BONE if j==2 else EDGE,p,p+dx*.0009,.0174,-1.,20,false)
		for j in 2:
			var p:=badge+slope*Vector3(.0045*side,.0035,-.005+j*.01)
			g.block(PAINT if j==0 else BONE,p,Vector3(.012,.001,.004),slope*Basis(Y,-side*.61))
		g.bolt(STEM+dx*.025,dx,.005)
	g.rod(INK,clamp-X*.052,clamp+X*.052,.017,-1.,24)

static func _controls(g:Builder,side:float)->void:
	var dx:=X*side
	var clamp:=BAR-Y*.026
	var grip:=BAR+Z*.043
	# Low rise with backsweep, keeping ride and push grip coordinates unchanged.
	g.sweep(GRAPHITE,[clamp+dx*.049,clamp+dx*.075+Z*.005,
		grip+dx*.122-Vector3(0,.007,.009),grip+dx*.156,grip+dx*.215],
		[Vector2.ONE*.0168,Vector2.ONE*.015,Vector2.ONE*.0125,Vector2.ONE*.0112,Vector2.ONE*.0112],20)
	g.rod(RUBBER,grip+dx*.188,grip+dx*.336,.016,.017,24)
	for j in 26:
		var p:=grip+dx*(.198+j*.0051)
		g.rod(TREAD,p,p+dx*.0022,.0167+j*.00004,-1.,16,false)
	for j in [.186,.33]:
		var p:Vector3=grip+dx*j
		g.rod(INK,p-dx*.003,p+dx*.01,.018,-1.,24)
		g.rod(PAINT,p,p+dx*.007,.0186,-1.,24)
		g.bolt(p+dx*.0035+Y*.017,Y,.0028)
	g.rod(INK,grip+dx*.34,grip+dx*.344,.017,.014,20)
	g.bolt(grip+dx*.344,dx,.006)
	# Hydraulic master cylinder, bleed screw, reach adjuster and hooked blade.
	var mount:=grip+dx*.155
	var pivot:=mount+dx*.012+Vector3(0,-.015,-.059)
	g.rod(INK,mount-dx*.012,mount+dx*.008,.015,-1.,20)
	g.rod(EDGE,mount+dx*.006,mount+dx*.009,.0156,-1.,20)
	g.sweep(INK,[mount,mount-Z*.022,pivot],[Vector2(.014,.014),Vector2(.016,.015),Vector2(.011,.012)],12)
	var reservoir:=mount+Vector3(-side*.007,.007,-.028)
	g.block(GRAPHITE,reservoir,Vector3(.038,.021,.037),Basis.IDENTITY,.84)
	g.block(INK,reservoir+Y*.011,Vector3(.033,.003,.031),Basis.IDENTITY,.9)
	for j:float in SIDES:g.bolt(reservoir+Y*.012+Vector3(side*.011*j,0,j*.009),Y,.003)
	g.bolt(pivot+Y*.01,Y,.005)
	g.rod(BRASS,pivot+dx*.009,pivot+dx*.018,.005,-1.,10)
	g.sweep(EDGE,[pivot,pivot+dx*.032-Y*.011-Z*.004,pivot+dx*.074-Y*.019+Z*.007,
		pivot+dx*.102-Y*.022+Z*.01,pivot+dx*.112-Y*.023+Z*.005],
		[Vector2(.008,.009),Vector2(.006,.007),Vector2(.004,.006),Vector2(.005,.006),Vector2(.006,.007)],12)
	var outlet:=reservoir-dx*.018-Z*.008
	g.rod(STEEL,outlet,outlet-dx*.014,.005,-1.,8)
	g.rod(INK,outlet-dx*.011,outlet-dx*.022,.006,.004)
	var start:=outlet-dx*.021
	if side<0.:
		g.hose(RUBBER,start,start-dx*.21-Y*.008-Z*.163,Vector3(-.085,.78,-.695),Vector3(-.085,.631,-.508),.0028,32)
	else:
		# Enter through the round headset cover so the cables stay seated in a turn.
		var entry:=HEAD+(STEM-HEAD).normalized()*.154
		g.hose(RUBBER,start,start-dx*.21+Y*.017-Z*.174,Vector3(.025,.887,-.668),entry+X*.016,.0028,32)
		# Right thumb shifter beneath the lever.
		g.rod(INK,mount-Y*.036,mount-Y*.012,.02,.016,14)
		g.rod(GRAPHITE,mount-Y*.03,mount-Y*.029,.021,-1.,16)
		g.rod(INK,mount-Y*.031,mount+Vector3(.024,-.041,.022),.006)
		var paddle:=mount+Vector3(.032,-.042,.024)
		var tilt:=Basis(Y,-.4)*Basis(X,-.23)
		g.block(GRAPHITE,paddle,Vector3(.026,.008,.023),tilt,.84)
		for i in 4:
			g.block(EDGE,paddle+tilt*Vector3(0,.004,.004*i-.006),Vector3(.02,.002,.002),tilt)
		g.hose(INK,mount-Y*.022,mount+Vector3(-.065,-.02,-.23),Vector3(-.105,.876,-.601),entry-X*.016,.0023)

func build()->void:
	# The shop and chapter transitions reuse the same immutable meshes.
	if parts.is_empty():
		var front:=Builder.new()
		_fork(front)
		_stem(front)
		for side:float in SIDES:_controls(front,side)
		parts={"frame":_frame(),"steering":front.finish(),"rear":_wheel(true),
			"front":_wheel(false),"crank":_crank(),"pedal":_pedal()}
	H.mesh(self,parts.frame,null,Vector3.ZERO)
	var mount:=H.pivot(self,"Headset",BAR)
	bars=Steering.new()
	bars.name="Handlebar"
	mount.add_child(bars)
	bars.set_notify_local_transform(true)
	H.mesh(bars,parts.steering,null,-BAR)
	wheels.append(H.pivot(self,"RearWheel",REAR))
	wheels.append(H.pivot(bars,"FrontWheel",FRONT-BAR))
	H.mesh(wheels[0],parts.rear,null,Vector3.ZERO)
	H.mesh(wheels[1],parts.front,null,Vector3.ZERO)
	var drive:=Crankset.new()
	crank=drive
	crank.name="Crank"
	add_child(crank)
	crank.position=BB
	H.mesh(crank,parts.crank,null,Vector3.ZERO)
	for side:float in SIDES:
		var pedal:=H.pivot(crank,"Pedal",Vector3(.144,.168,0)*side)
		drive.pedals.append(pedal)
		H.mesh(pedal,parts.pedal,null,Vector3.ZERO)
	drive.set_notify_local_transform(true)
