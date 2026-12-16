extends RefCounted
# Local -Z is forward. A single shared mesh includes the horns, hooves and coat.
var st:=SurfaceTool.new()
var used:=0
var rng:=RandomNumberGenerator.new()

func _tube(rings:Array,axis:Vector3,sides:int,part:=0,shag:=false)->void:
	var u:=Vector3.RIGHT if absf(axis.x)<.9 else Vector3.UP
	u=(u-axis*u.dot(axis)).normalized()
	var v:=axis.cross(u)
	for j in rings.size():
		var row:Array=rings[j]
		var width:float=row[1]
		var radius:float=row[2]
		var color:=Color(row[3])
		for i in sides:
			var a:=TAU*i/sides
			var p:Vector3=row[0]+u*width*sin(a)+v*radius*cos(a)
			var tint:=color
			if shag:
				var dusk:=smoothstep(.06,.86,-cos(a))
				tint=color.lerp(Color("74513c"),dusk*.64).lightened(maxf(cos(a),0.)*.19)
				if j!=0 and j!=rings.size()-1:
					p.y-=rng.randf_range(.0,.067)*dusk
					tint=tint.darkened(rng.randf_range(.0,.095))
			var weight:=1.-smoothstep(.10,.86,p.y) if part>0 else (float(row[4]) if row.size()>4 else 1.)
			st.set_uv(Vector2(part,weight))
			st.set_color(tint.srgb_to_linear())
			st.add_vertex(p)
			if j>0:
				var b:=used-i+(i+1)%sides
				for k in [used-sides,b-sides,used,b-sides,b,used]:st.add_index(k)
			used+=1

func _bead(p:Vector3,r:Vector3,color:String)->void:
	var rings:=[]
	for i in 6:
		var a:=PI*i/5.
		rings.append([p-Vector3.BACK*r.z*cos(a),r.x*sin(a),r.y*sin(a),color])
	_tube(rings,Vector3.BACK,8,-1)

func build()->ArrayMesh:
	rng.seed=191
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sloped rump, saddle, high shoulders and long throat fringe.
	var trunk:=[]
	for r in [[-.76,1.03,.025,.04,"a67a48"],[-.65,1.01,.216,.303,"d5ab65"],[-.48,.99,.307,.43,"ebca83"],[-.34,.986,.339,.47,"ebc986"],[-.165,.932,.36,.425,"d0a35f"],[.08,.893,.363,.414,"ba8745"],[.31,.901,.353,.383,"c39150"],[.51,.952,.309,.339,"c99b59"],[.675,.95,.207,.269,"b68549"],[.74,.936,.004,.012,"795539"]]:
		trunk.append([Vector3(0,r[1],r[0]),r[2],r[3],r[4]])
	_tube(trunk,Vector3.BACK,22,0,true)
	var neck:=[]
	for r in [[-1.266,.926,.005,.007,"231e1c",1.],[-1.252,.93,.106,.082,"322d27",1.],[-1.185,.928,.125,.113,"44392f",1.],[-1.12,.956,.119,.138,"9a7348",1.],[-1.05,1.011,.13,.172,"b98e55",1.],[-.94,1.078,.163,.206,"d4af74",1.],[-.855,1.089,.193,.235,"e3c384",1.],[-.776,1.04,.202,.289,"d5ac69",.9],[-.66,1.03,.257,.366,"ebcc8e",.41],[-.49,1.083,.24,.31,"e6bf79",0.]]:
		neck.append([Vector3(0,r[1],r[0]),r[2],r[3],r[4],r[5]])
	_tube(neck,Vector3.BACK,20,-1,true)
	for s:float in [-1.,1.]:
		_bead(Vector3(s*.069,.96,-1.247),Vector3(.027,.016,.012),"100e0b")
		_bead(Vector3(s*.154,1.126,-.983),Vector3(.026,.025,.038),"493221")
		_bead(Vector3(s*.173,1.125,-.986),Vector3(.015,.014,.022),"110e0c")
		_bead(Vector3(s*.185,1.131,-.991),Vector3(.005,.005,.006),"e8d5b5")
		_bead(Vector3(s*.225,1.137,-.815),Vector3(.118,.057,.058),"a87a48")
		_bead(Vector3(s*.252,1.135,-.856),Vector3(.072,.033,.021),"63432e")
		var horn:=[]
		for r in [[.083,1.221,-.914,.087,"4c4031"],[.15,1.27,-.92,.077,"2d2820"],[.227,1.25,-.926,.062,"4d4033"],[.305,1.216,-.902,.052,"312e27"],[.352,1.249,-.841,.041,"342d27"],[.362,1.319,-.778,.028,"483b2c"],[.315,1.424,-.697,.002,"221e18"]]:
			horn.append([Vector3(s*r[0],r[1],r[2]),r[3],r[3],r[4]])
		_tube(horn,Vector3(s,.39,.5).normalized(),10,-1)
		for rear in [false,true]:
			var leg:=[]
			var z:=.466 if rear else -.43
			var part:=(3 if rear else 1)+(1 if s>0. else 0)
			for r in [[1.11,.085,.12,.0,"cfac6a"],[.87,.116,.169,.0,"b38a53"],[.63,.123,.131,-.058,"927046"],[.481,.104,.109,.0,"835934"],[.374,.081,.086,.087,"60412d"],[.194,.052,.054,.065,"483225"],[.087,.066,.074,.039,"392b22"]]:
				leg.append([Vector3(s*(.205-.042*smoothstep(.55,.94,r[0])),r[0],z+(r[3] if rear else r[3]*.3)),r[1],r[2],r[4]])
			_tube(leg,Vector3.DOWN,12,part)
			for digit:float in [-1.,1.]:
				var hoof:=Vector3(s*.205+digit*.036,.0,z+(.037 if rear else .014))
				_tube([[hoof+Vector3.UP*.116,.034,.059,"403329"],[hoof+Vector3(0,.041,-.035),.039,.099,"261f1d"],[hoof+Vector3(0,.0,-.042),.037,.091,"151517"]],Vector3.DOWN,8,part)
	_tube([[Vector3(0,1.18,.628),.053,.057,"dfb773"],[Vector3(0,1.022,.748),.053,.049,"b68749"],[Vector3(0,.884,.783),.059,.061,"634327"],[Vector3(.021,.765,.79),.012,.016,"36291d"]],Vector3.DOWN,8)
	st.generate_normals()
	st.index()
	return st.commit()
