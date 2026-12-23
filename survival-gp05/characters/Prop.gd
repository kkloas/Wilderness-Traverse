extends Node3D

const H=preload("res://characters/Hiker.gd")
var parts:Node3D
var prop_id:="tent"
var deployed:=false

func setup(id:String,opened:bool=false)->void:
	prop_id=id
	deployed=opened
	if parts!=null:
		remove_child(parts)
		parts.queue_free()
	parts=H.pivot(self,"Geometry",Vector3.ZERO)
	var fabric:=H.mat(Color("#656e57"))
	var lining:=H.mat(Color("#343b36"))
	var silver:=H.mat(Color("#788283"),.35)
	var orange:=H.mat(Color("#a67f48"),.73)
	match id:
		"tent","collapsed_tent":
			if opened:
				var broken:=id=="collapsed_tent"
				var st:=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				fabric=H.mat(Color("ae5624"),.84)
				var trim:=H.mat(Color("e39843"))
				var a:=Vector3(-.74,0,-1.07)
				var b:=Vector3(.74,0,-1.07)
				var c:=Vector3(0,1.03,-1.07)
				var d:=Vector3(-.74,0,1.07)
				var e:=Vector3(.74,0,1.07)
				var f:=Vector3(.28,.46,1.07) if broken else Vector3(0,1.03,1.07)
				if broken:
					fabric.albedo_color=Color("ad6138")
					var fold:=Vector3(-.21,.36,.16)
					for v in [a,c,fold,c,f,fold,f,d,fold,d,a,fold,b,e,c,c,e,f,d,f,e,a,c,Vector3(-.17,.02,-1.2)]:
						st.add_vertex(v)
					H.bar(parts,silver,c,fold,.011)
					H.bar(parts,silver,fold,f,.011)
					for i in 6:
						H.box(parts,silver,Vector3(-.18+i*.09,.049,-1.14),Vector3(.13,.021,.70),Vector3(-.22,.09,.26 if i%2 else -.29))
					H.bar(parts,trim,c,Vector3(-.17,.02,-1.2),.008)
					H.box(parts,lining,Vector3(.15,.26,-.71),Vector3(.44,.18,.31),Vector3(.28,.23,-.14))
					var frost:=H.ball(parts,H.mat(Color("ccd4d6")),Vector3(.27,.461,.97),Vector3(.36,.09,.51))
					frost.name="Frost"
					frost.hide()
				if not broken:
					for v in [a,c,d,d,c,f,b,e,c,c,e,f,d,f,e]:
						st.add_vertex(v)
				st.generate_normals()
				fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
				H.mesh(parts,st.commit(),fabric,Vector3.ZERO)
				for segment in [[a,c],[c,b],[d,f],[f,e],[f,c],[a,Vector3(-1.04,0,-1.38)],[b,Vector3(1.04,0,-1.38)],[e,Vector3(1.04,0,1.38)],[d,Vector3(-1.04,0,1.38)]]:
					if broken and (segment[0]==f and segment[1]==c or absf(segment[1].x)>1.):continue
					H.bar(parts,lining,segment[0],segment[1],.012)
				H.box(parts,lining,Vector3(0,.009,0),Vector3(1.43,.018,2.10))
				for base in [a,b]:
					var foot:Vector3=base+Vector3(0,0,2.14)
					H.tape(parts,lining,base+Vector3.UP*.06,foot+Vector3.UP*.06,.065,.08)
					H.bar(parts,trim,base,c,.021)
					if broken:
						H.bar(parts,trim,base,base+Vector3(.31*signf(base.x),-.22,-.21),.006)
						H.bar(parts,trim,foot,foot+Vector3(.21*signf(base.x),-.24,.18),.006)
						continue
					H.bar(parts,lining,base.lerp(c,.17),foot.lerp(f,.17),.01)
					H.bar(parts,lining,base.lerp(c,.72),foot.lerp(f,.72),.008)
					H.bar(parts,trim,base,base+Vector3(.46*signf(base.x),-.01,-.42),.006)
					H.bar(parts,trim,foot,foot+Vector3(.46*signf(base.x),-.01,.42),.006)
				if not broken:H.bar(parts,trim,c,f,.016)
				H.bar(parts,lining,c,c+Vector3.DOWN*.16,.008)
				H.ball(parts,trim,c+Vector3.DOWN*.165,Vector3(.054,.072,.052))
			else:
				_roll(fabric,lining,.46,.087)
		"sleeping_bag":
			if opened:
				for i in 11:
					var z:=-.91+i*.171
					H.ball(parts,orange,Vector3(0,.065,z),Vector3(.69-.015*i,.14,.26))
				H.ball(parts,lining,Vector3(0,.090,-.933),Vector3(.33,.17,.24))
			else:
				_roll(orange,lining,.39,.102)
		"water","water_500ml","drinking_water","water_bottle":
			var enamel:=H.mat(Color("367887"),.43)
			H.bar(parts,enamel,Vector3(0,.002,0),Vector3(0,.164,0),.049)
			H.bar(parts,silver,Vector3.ZERO,Vector3(0,.013,0),.05)
			H.bar(parts,enamel,Vector3(0,.16,0),Vector3(0,.184,0),.049,.034)
			H.bar(parts,silver,Vector3(0,.184,0),Vector3(0,.198,0),.034)
			var cap:=H.pivot(parts,"Cap",Vector3(0,.198,0))
			H.bar(cap,lining,Vector3(0,-.005,0),Vector3(0,.020,0),.041)
			H.bar(cap,H.mat(Color("d67529")),Vector3(0,.002,0),Vector3(0,.006,0),.042)
			H.bar(parts,H.mat(Color("0d181a")),Vector3(0,.198,0),Vector3(0,.1987,0),.0306)
			for y in [.183,.187,.191]:H.bar(parts,silver,Vector3(0,y,0),Vector3(0,y+.002,0),.0355)
			H.bar(cap,silver,Vector3(0,.02,0),Vector3(0,.021,0),.036)
			H.bar(cap,lining,Vector3(0,.021,0),Vector3(0,.022,0),.033)
			for j in 5:H.box(parts,silver,Vector3(.018,.043+.02*j,.046),Vector3(.016,.002,.002))
			var loop:=[Vector3(.028,.213,0),Vector3(.065,.23,0),Vector3(.076,.229,0),Vector3(.082,.213,0),Vector3(.081,.199,0),Vector3(.037,.18,0)]
			for j in loop.size()-1:H.bar(cap,lining,loop[j]-cap.position,loop[j+1]-cap.position,.0036)
			var ridge:=[Vector3(-.032,.122,.038),Vector3(-.012,.149,.049),Vector3(.009,.122,.05)]
			var ivory:=H.mat(Color("e7e5d6"),.62)
			for j in 2:H.bar(parts,ivory,ridge[j],ridge[j+1],.0016)
			H.bar(parts,ivory,Vector3(-.004,.139,.05),Vector3(.004,.145,.05),.0016)
			H.bar(parts,ivory,Vector3(.004,.145,.05),Vector3(.022,.122,.045),.0016)
		"trekking_pole","trekking_poles","pole","poles":
			H.bar(parts,silver,Vector3.ZERO,Vector3(0,.89,0),.0085,.013)
			H.bar(parts,lining,Vector3(0,.835,0),Vector3(0,1.02,0),.026)
			H.bar(parts,lining,Vector3(0,.069,0),Vector3(0,.084,0),.036)
		"headlamp":
			H.ball(parts,lining,Vector3(0,.037,0),Vector3(.091,.075,.056))
			H.box(parts,H.mat(Color("#d6d1aa"),.2),Vector3(0,.039,-.026),Vector3(.053,.032,.009))
		"medkit","first_aid","first_aid_kit":
			var canvas:=H.fabric(Color("ae3427"),.38)
			padded(canvas,.124,.079,.0,.108)
			padded(lining,.126,.081,.049,.064)
			padded(canvas,.108,.066,.099,.116)
			var patch:=H.mat(Color("e4dfcb"))
			H.box(parts,patch,Vector3(0,.117,0),Vector3(.073,.002,.022))
			H.box(parts,patch,Vector3(0,.117,0),Vector3(.022,.002,.073))
			for sign_x in [-1,1]:
				H.box(parts,lining,Vector3(sign_x*.082,.115,0),Vector3(.012,.009,.123))
				H.box(parts,fabric,Vector3(sign_x*.082,.12,-.025),Vector3(.022,.007,.032))
			var slider:=H.pivot(parts,"Zip",Vector3(-.065,.058,-.079))
			H.box(slider,silver,Vector3.ZERO,Vector3(.022,.016,.012))
			H.bar(slider,lining,Vector3.ZERO,Vector3(.037,.026,-.009),.004)
			H.bar(slider,orange,Vector3(.033,.023,-.008),Vector3(.052,.037,-.011),.005)
		"compression_biscuit","biscuits","energy_bar","bar","biscuit":
			var w:=.056 if id in ["energy_bar","bar"] else .094
			var foil:=H.mat(Color("da8026") if w<.06 else Color("bfa572"),.53)
			padded(foil,.076,w*.5,0.,.028)
			H.box(parts,lining,Vector3(-.075,.014,0),Vector3(.018,.011,w))
			H.box(parts,lining,Vector3(0,.029,0),Vector3(.104,.002,.029))
			var label:=Label3D.new()
			label.text="ENERGY" if w<.06 else "RATIONS"
			label.font_size=40
			label.pixel_size=.00049
			label.outline_size=0
			label.modulate=Color("ffecd2")
			label.rotation=Vector3(-PI*.5,0,0)
			label.position=Vector3(0,.031,0)
			parts.add_child(label)
			var end:=H.pivot(parts,"Seal",Vector3(.076,.014,0))
			H.box(end,lining,Vector3.ZERO,Vector3(.019,.011,w))
			for j in 4:H.box(end,silver,Vector3(-.007+j*.004,.006,0),Vector3(.001,.001,w))
			var snack:=H.pivot(parts,"Food",Vector3(.073,.014,0))
			H.box(snack,H.mat(Color("86512e")),Vector3.ZERO,Vector3(.045,.019,w*.70))
			for j in 8:H.ball(snack,orange,Vector3(.006*sin(j*2.)+.012,.009,(j-3.5)*w*.08),Vector3(.006,.003,.005))
			snack.hide()
		"paper_map","map_compass":
			H.box(parts,H.mat(Color("#b5aa86")),Vector3(0,.012,0),Vector3(.232,.024,.172))
			for i in 4:
				H.bar(parts,fabric,Vector3(-.101,.027,-.07+i*.036),Vector3(.102,.027,-.050+i*.036),.002)
			H.bar(parts,lining,Vector3(.058,.025,.043),Vector3(.058,.047,.043),.029)
		_:
			H.box(parts,lining,Vector3(0,.057,0),Vector3(.118,.113,.059))
			H.box(parts,silver,Vector3(0,.084,-.032),Vector3(.074,.019,.006))

func _roll(m:Material,straps:Material,length:float,r:float)->void:
	H.bar(parts,m,Vector3(-length/2.,r,0),Vector3(length/2.,r,0),r)
	for x in [-length*.29,length*.29]:
		H.bar(parts,straps,Vector3(x-.011,r,0),Vector3(x+.011,r,0),r+.005)

# Rounded pockets, local Y is the face normal.
func padded(m:Material,x:float,z:float,base:float,top:float)->void:
	var h:=top-base
	var part:=H.garment(parts,m,[Vector4(base,.001,.001,0),Vector4(base+h*.02,x*.88,z*.84,0),Vector4(base+h*.16,x*.99,z*.97,0),Vector4(base+h*.5,x,z,0),Vector4(base+h*.83,x*.98,z*.96,0),Vector4(base+h*.95,x*.91,z*.9,0),Vector4(top,x*.72,z*.68,0),Vector4(top,.0001,.0001,0)])
	var a:=part.mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	for i in pts.size():
		var v:=pts[i]
		var r:=Vector2(v.x/x,v.z/z).length()
		if r>.01:
			v.x=x*signf(v.x)*pow(absf(v.x/x)/r,.39)*r
			v.z=z*signf(v.z)*pow(absf(v.z/z)/r,.39)*r
		pts[i]=v
	a[Mesh.ARRAY_VERTEX]=pts
	var shape:=ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	part.mesh=shape
