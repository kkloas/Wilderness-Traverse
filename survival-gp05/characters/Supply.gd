extends Node3D
# One active supply at a time. Small moving parts and left hand share contact points.
const H=preload("res://characters/Hiker.gd")
const PACKS={
	"latiao":["CHILI","ac2d20"],"white_rabbit":["CANDY","4782af"],"laoganma":["CHILI","8e3528"],
	"watermelon":["MELON","497433"],"seaweed_soup":["SOUP","336c66"],"toothpaste":["MINT","69a9ad"],
	"energy_gel":["GEL","ef9b26"],"jerky":["JERKY","9e3920"],"zhacai":["PICKLES","749651"],
	"trail_mix":["MIX","977548"],"snickers":["CHOCO","67362a"],"egg_sausage":["SNACK","b85c42"],
	"naan":["NAAN","bc8040"],"cherry_tomatoes":["FRESH","42775b"],"electrolyte":["IONS","3677b3"]
}
const WEAR={
	"shell":"bb5721","hiking_poncho":"4d6954","disposable_poncho":"82a8b5","down":"416986",
	"fleece":"657659","gaiters":"303d38","buff_gaiter":"7e4931","wool_socks":"77736a",
	"warmer":"c47434","foot_warmer":"ce7d50","blister_plaster":"b59371"
}
var duration:=2.3
var kind:=""
var id:=""
var metal:=H.mat(Color("bcc2bb"),.28)
var black:=H.mat(Color("192326"),.56)
var ivory:=H.mat(Color("e7dec6"),.65)
var accent:=H.mat(Color("db692a"),.48)
var lids:Node3D
var portion:Node3D
var origin:Vector3
var grip:=0
var droplets:Node3D
var steam:Node3D

func tube(parent:Node3D,m:Material,y:float,h:float,r:float,tip:float=-1.)->void:
	H.bar(parent,m,Vector3(0,y,0),Vector3(0,y+h,0),r,tip)

func imprint(word:String,p:Vector3,sz:float,col:Color=Color("fff0d2"))->void:
	var mark:=Label3D.new()
	mark.text=word;mark.font_size=48;mark.pixel_size=sz/48.
	mark.outline_size=0;mark.modulate=col;mark.double_sided=false
	add_child(mark);mark.position=p

func build(key:String)->void:
	id=key
	metal.metallic=.65
	position=Vector3(-.053,0.,-.087)
	lids=H.pivot(self,"Contact",Vector3.ZERO)
	portion=H.pivot(self,"Contents",Vector3.ZERO)
	match id:
		"redbull","cola":
			kind="can"
			var soda:=H.mat(Color("ae271f" if id=="cola" else "bc8a34"),.31)
			soda.metallic=.37
			tube(self,soda,-.063,.124,.035)
			tube(self,metal,-.067,.006,.03,.035)
			tube(self,black,-.045,.012,.0352)
			imprint("330 ml",Vector3(0,-.039,.036),.008)
			imprint("MOUNTAIN",Vector3(0,-.019,.036),.009)
			tube(self,soda,.061,.009,.035,.029)
			tube(self,metal,.07,.003,.03)
			tube(self,black,.073,.0008,.025)
			tube(self,metal,.074,.001,.024)
			tube(self,metal,-.069,.006,.03,.035)
			H.ball(self,black,Vector3(0,.075,.013),Vector3(.019,.001,.014))
			lids.position=Vector3(0,.076,0)
			H.box(lids,metal,Vector3(0,.001,-.01),Vector3(.013,.002,.026))
			tube(lids,metal,0.,.003,.0035)
			H.ball(lids,black,Vector3(0,.0025,-.015),Vector3(.007,.001,.008))
			imprint("COLA" if id=="cola" else "RUSH",Vector3(0,.033,.035),.017)
			for y in [.011,.016]:tube(self,ivory,y,.002,.0354)
		"thermos","pocari","water_filter","glucose","painkiller","altitude_med","baiyao_spray":
			kind="bottle"
			var small:=id in ["glucose","painkiller","altitude_med"]
			var hue:String={"thermos":"364846","pocari":"356ba8","water_filter":"477c66","glucose":"976238","painkiller":"d7d3c1","altitude_med":"d7d3c1","baiyao_spray":"923531"}[id]
			var body:=H.mat(Color(hue),.38)
			var radius:=.026 if small else .037
			var high:=.05 if small else (.116 if id=="thermos" else .086)
			var neck:=radius*(.98 if id=="thermos" else .63)
			tube(self,body,-.066,high+.05,radius)
			tube(self,body,high-.016,.016,radius,neck)
			tube(self,metal,high,.009,neck)
			tube(self,black,high+.009,.001,neck*.82)
			tube(self,metal,-.07,.006,radius)
			lids.position.y=high+.01
			var casing:=black if id in ["thermos","water_filter"] else accent if small else ivory
			tube(lids,casing,-.004,.032,neck+.002)
			tube(lids,metal,.019,.002,neck+.0025)
			var text_id:String={"thermos":"SUMMIT","pocari":"ION","water_filter":"FILTER","glucose":"GLU","painkiller":"MED","altitude_med":"ALT","baiyao_spray":"SPORT"}[id]
			imprint(text_id,Vector3(0,high-.035,radius+.001),.013,black.albedo_color if small else ivory.albedo_color)
			tube(self,accent,high-.05,.004,radius+.0005)
			if id=="thermos":
				duration=2.86
				tube(lids,black,.027,.018,neck+.002)
			if id=="water_filter":
				kind="filter"
				for i in 6:tube(self,black,.008*i,.003,radius+.001)
				tube(lids,black,.027,.026,.009)
			if id in ["painkiller","altitude_med"]:
				kind="pills"
				H.bar(portion,ivory,Vector3.ZERO,Vector3(.014,0,0),.004)
				H.bar(portion,accent,Vector3(.008,0,0),Vector3(.016,0,0),.0041)
			if id=="baiyao_spray":
				kind="spray"
				H.bar(lids,ivory,Vector3(0,.017,0),Vector3(-.036,.017,0),.005)
				droplets=H.pivot(lids,"Mist",Vector3(-.037,.017,0))
				for j in 16:
					H.ball(droplets,ivory,Vector3(-.015-.008*j,sin(j*8.)*.002*j,cos(j*7.)*.001*j),Vector3(.0022,.0016,.0016))
		"hotpot","instant_noodles","freeze_dried_rice":
			kind="meal";duration=3.44;grip=3
			position=Vector3(-.105,.028,-.083)
			var base:=H.mat(Color("953a20" if id=="hotpot" else "ae7235" if id=="instant_noodles" else "567665"))
			tube(self,base,-.076,.084,.058,.077)
			tube(self,ivory,.008,.006,.079)
			tube(self,base,-.065,.005,.062)
			for y in [-.069,-.063,-.057]:
				tube(self,ivory,y,.002,.060+.226*(y+.069))
			tube(self,black,-.004,.006,.076)
			tube(self,accent,-.012,.003,.074)
			imprint("MTN   /   RATIONS",Vector3(0,-.044,.067),.006)
			imprint("HOT POT" if id=="hotpot" else "NOODLES" if id=="instant_noodles" else "RICE",Vector3(0,-.026,.071),.018)
			var soup:=H.mat(Color("9c4a22" if id=="hotpot" else "c49a5f"))
			tube(self,soup,.014,.001,.072)
			var herbs:=H.mat(Color("667534"))
			var glaze:=H.mat(Color("843820"))
			var rng:=RandomNumberGenerator.new()
			rng.seed=331
			for n in 30:
				var a:=rng.randf()*TAU
				var v:=Vector3(cos(a),0,sin(a))*rng.randf_range(.012,.063)+Vector3.UP*rng.randf_range(.015,.017)
				if n%3==0:
					H.box(self,[herbs,glaze,ivory][n%7%3],v,Vector3(.011,.005,.006),Vector3(.1,a,.4))
				else:
					H.ball(self,[ivory,soup,accent,herbs][n%4],v,Vector3(.015,.007,.009))
			if id=="instant_noodles":
				for i in 4:
					var line:Array=[]
					for j in 22:line.append(Vector3(.05*sin(.29*j+.4*i),.018+.001*cos(j),.04*cos(.29*j+.4*i)+.006*sin(1.54*j+i)))
					H.webbing(self,ivory,line,.003)
			if id=="hotpot":
				steam=H.pivot(self,"Vapor",Vector3.ZERO)
				for i in 4:
					var vapor:=H.mat(Color(.92,.92,.85,.085))
					vapor.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					H.ball(steam,vapor,Vector3.ZERO,Vector3(.034,.051,.028))
			lids.position=Vector3(-.022,.02,0)
			H.bar(lids,metal,Vector3.ZERO,Vector3(-.132,.059,.013),.004)
			H.bar(lids,black,Vector3(-.08,.036,.008),Vector3(-.148,.066,.015),.007)
			H.ball(lids,metal,Vector3.ZERO,Vector3(.051,.007,.036))
			portion.reparent(lids,false)
			H.ball(portion,ivory,Vector3(0,.008,0),Vector3(.039,.016,.025))
			H.ball(portion,accent,Vector3(.007,.012,.005),Vector3(.014,.013,.013))
		"bandage_kit":
			kind="wrap";grip=2;duration=2.72
			H.bar(self,ivory,Vector3(0,0,-.035),Vector3(0,0,.029),.042)
			H.bar(self,black,Vector3(0,0,.029),Vector3(0,0,.03),.017)
			lids.position=Vector3(-.044,.038,0)
			H.box(lids,ivory,Vector3(.5,0,0),Vector3(1.,.003,.06))
		"power_bank":
			kind="power";grip=3
			H.box(self,black,Vector3.ZERO,Vector3(.079,.16,.03))
			H.box(self,metal,Vector3(0,.079,0),Vector3(.078,.004,.03))
			lids.position=Vector3(0,.086,0)
			H.box(lids,accent,Vector3.ZERO,Vector3(.017,.014,.011))
			H.webbing(lids,black,[Vector3.ZERO,Vector3(-.014,.036,0),Vector3(-.055,.04,0),Vector3(-.175,.011,.025)],.006)
			var led:=H.mat(Color("7ce9b4"))
			led.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			for i in 4:H.ball(portion,led,Vector3(.009*i-.014,.052,.017),Vector3(.005,.005,.003))
			H.box(self,black,Vector3(-.214,.020,.026),Vector3(.08,.156,.014))
			H.box(self,H.mat(Color("132e31")),Vector3(-.214,.020,.034),Vector3(.073,.142,.004))
			H.box(portion,led,Vector3(-.214,.020,.038),Vector3(.034,.016,.002))
			H.box(portion,led,Vector3(-.195,.020,.038),Vector3(.004,.008,.002))
			H.box(portion,black,Vector3(-.214,.020,.039),Vector3(.030,.012,.001))
			H.box(portion,led,Vector3(-.221,.020,.040),Vector3(.014,.010,.001))
			H.box(lids,metal,Vector3(-.175,.011,.025),Vector3(.012,.006,.006))
		"sunglasses":
			kind="glasses";grip=2
			position.x=-.125
			for sign_x in [-1,1]:
				H.box(self,black,Vector3(sign_x*.04,0,0),Vector3(.076,.044,.007))
				H.box(self,metal,Vector3(sign_x*.08,.018,.065),Vector3(.004,.005,.13))
			H.box(self,metal,Vector3(0,.021,0),Vector3(.17,.005,.006))
			lids.position.x=-.079
		_:
			if WEAR.has(id):
				kind="wear";grip=3
				position.x=-.099
				var cloth:=H.fabric(Color(WEAR[id]),.36)
				H.garment(self,cloth,[Vector4(-.062,.061,.029,0),Vector4(-.01,.076,.038,0),Vector4(.008,.069,.036,0),Vector4(.052,.076,.032,0)])
				tube(self,black,.049,.004,.073)
				H.box(self,black,Vector3(0,0,.036),Vector3(.009,.11,.005))
				lids.position=Vector3(0,-.04,.039)
				H.box(lids,metal,Vector3.ZERO,Vector3(.013,.019,.006))
				H.box(lids,accent,Vector3(0,-.015,.003),Vector3(.008,.025,.005))
			else:
				kind="snack";grip=2;duration=1.95
				var pack:Array=PACKS.get(id,["TRAIL","92704a"])
				var paper:=H.mat(Color(pack[1]),.54)
				var w:=.032 if id in ["energy_gel","electrolyte","snickers"] else .052
				H.garment(self,paper,[Vector4(-.069,w,.004,0),Vector4(-.058,w,.012,0),Vector4(-.021,w*1.12,.016,.002),Vector4(.039,w*1.05,.016,0),Vector4(.062,w,.008,0),Vector4(.067,w,.004,0)])
				H.box(self,black,Vector3(0,-.024,.018),Vector3(w*1.37,.021,.001))
				imprint("TRAIL",Vector3(0,-.024,.019),.011)
				for j in 7:
					H.box(self,ivory,Vector3((j-3)*w*.17,-.047,.015),Vector3(.002,.006,.001))
				for y in [-.067,.062]:H.box(self,ivory,Vector3(0,y,0),Vector3(w*2.04,.004,.0295))
				imprint(pack[0],Vector3(0,.035,.017),.016)
				lids.position=Vector3(-w,.069,0)
				H.box(lids,paper,Vector3(w,0,0),Vector3(w*2,.011,.026))
				portion.position.y=.076
				if id in ["trail_mix","cherry_tomatoes"]:
					for n in 4:H.ball(portion,accent if id=="cherry_tomatoes" else ivory,Vector3(-.028+.017*n,.004*sin(n*4.),0),Vector3(.019,.024,.018))
				elif id=="naan":
					H.ball(portion,H.mat(Color("d2a66b")),Vector3.ZERO,Vector3(.089,.074,.018))
				elif id in ["energy_gel","electrolyte"]:
					tube(portion,ivory,-.014,.023,.011)
				else:H.box(portion,H.mat(Color("673d23")),Vector3.ZERO,Vector3(w*1.48,.041,.017))
	origin=lids.position
	for part in find_children("*","MeshInstance3D",true,false):part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func animate(h:Node3D,t:float)->void:
	var up:=smoothstep(0.,.19,t)*(1.-smoothstep(.81,1.,t))
	var reach:=smoothstep(.11,.28,t)*(1.-smoothstep(.74,.91,t))
	var open:=smoothstep(.29,.44,t)*(1.-smoothstep(.67,.77,t))
	var take:=smoothstep(.43,.59,t)*(1.-smoothstep(.65,.8,t))
	var press:=sin(clampf((t-.35)/.37,0.,1.)*PI)
	var r:Node3D=h.right
	var l:Node3D=h.left
	r.position=Vector3(.155,-.108,-.461)+Vector3(.084,-.46,.07)*(1.-up)
	r.rotation=Vector3(.16,.17,-.065)
	h.set_grip(h.hand,grip,.91)
	lids.position=origin
	var touch:=Vector3.ZERO
	var action_grip:=2
	match kind:
		"can":
			r.rotation.x=-.27+1.52*take
			r.position+=Vector3(-.083,.015,.218)*take
			lids.rotation.x=smoothstep(.28,.395,t)*.85
			touch=Vector3(0,0,-.019)
			reach*=1.-smoothstep(.38,.5,t)
		"bottle","pills":
			var sip:=take if kind=="bottle" else 0.
			r.rotation.x=.036+1.12*sip
			r.position+=Vector3(-.088,.017,.174)*sip
			lids.rotation.y=open*3.
			var hold:=r.transform*transform*origin
			lids.position=(r.transform*transform).affine_inverse()*hold.lerp(Vector3(-.119,-.087,-.425),open)
			action_grip=1
			if kind=="pills":
				lids.visible=t<.44
				lids.position=origin+Vector3(-.085,.046,.05)*open+Vector3(.015,.031,.189)*take
				portion.visible=t>.42 and t<.64
				portion.position=lids.position
		"filter":
			r.position.y+=.045*take
			lids.position.y-=.019*press
			scale.x=1.-.19*press
			action_grip=1
		"spray":
			r.position.x+=.04*open
			r.rotation.z=.2*open
			lids.position.y-=.01*press
			droplets.visible=press>.2
			droplets.scale.x=.85+.14*sin(74.*t)
			touch=Vector3(-.18,.012,0)
			action_grip=0
		"meal":
			r.position=Vector3(.164,-.135,-.485)+Vector3(.063,-.46,.073)*(1.-up)
			r.rotation=Vector3(.235,.09,-.025)
			lids.position+=Vector3(-.027,.024,.025)*open+Vector3(-.009,.105,.196)*take
			touch=Vector3(-.108,.051,.012)
			if steam:
				for i in 4:
					var u:=fposmod(t*2.6+.25*i,1.)
					var puff:MeshInstance3D=steam.get_child(i)
					puff.position=Vector3(.032*sin(4.*u+3.5*i),.04+.115*u,.025*cos(2.5*i))
					puff.material_override.albedo_color.a=.105*sin(u*PI)
			action_grip=1
			portion.visible=t>.34 and t<.645
		"wrap":
			var width:=.043+.134*smoothstep(.29,.58,t)
			lids.scale.x=width
			lids.position.x=-width
			r.rotation.z=-.29*open
			r.position.y-=.066*take
		"power":
			lids.position.y+=.051*(1.-smoothstep(.32,.61,t))
			portion.visible=t>=.61
			action_grip=3
			touch=Vector3(-.241,-.022,.026)-lids.position
			reach=up
		"glasses":
			r.position+=Vector3(-.023,.123,.225)*take
		"wear":
			var low:=id in ["wool_socks","foot_warmer","blister_plaster","gaiters"]
			lids.position.y+=.081*smoothstep(.3,.63,t)
			r.position+=Vector3(-.03,-.113 if low else .055,.122)*take
			r.rotation.z=.19*open
		"snack":
			var tear:=smoothstep(.28,.43,t)
			lids.position+=Vector3(-.108,.049,.016)*tear
			lids.rotation.z=.55*tear
			lids.visible=t<.46
			portion.visible=t>.32
			portion.scale.y=1.-.56*smoothstep(.6,.68,t)
			r.position+=Vector3(-.077,.055,.206)*take
			r.rotation.x+=.4*take
			reach*=1.-smoothstep(.36,.5,t)
	l.visible=reach>.002
	if l.visible:
		h.set_grip(h.helper,action_grip,1. if kind=="meal" else .86)
		l.basis=Basis.from_euler(Vector3(.24,-.38,.09-.17*press)).scaled_local(Vector3(-1,1,1))
		if kind=="meal":l.basis=Basis.from_euler(Vector3(.56,-.25,-.32)).scaled_local(Vector3(-1,1,1))
		var target:Vector3=r.transform*transform*lids.transform*touch
		l.position=target-l.basis*Vector3(-.051,.02,-.088)+Vector3(-.245,-.34,.07)*(1.-reach)
