extends Node3D
const H=preload("res://characters/Hiker.gd")
const PROP=preload("res://characters/Prop.gd")
const GLOVE=preload("res://characters/rig/Grip.glb")
const LENGTH={"water":2.54,"first_aid":2.18,"bar":1.66,"biscuit":1.74}
const Outfit=preload("res://characters/Outfit.gd")
var phone:Node3D
var glass:StandardMaterial3D
var reception:Label3D
var right:Node3D
var left:Node3D
var hand:MeshInstance3D
var helper:MeshInstance3D
var stick:Node3D
var stick_r:Node3D
var stick_l:Node3D
var items:={}
var cap:Node3D
var cloth:ShaderMaterial
var rubber:StandardMaterial3D
var eva:StandardMaterial3D
var web:StandardMaterial3D
var carbon:StandardMaterial3D
var alloy:StandardMaterial3D
var lock_m:StandardMaterial3D
var carbide:StandardMaterial3D
var cork:ShaderMaterial
var thread:StandardMaterial3D
var amber:StandardMaterial3D
var action:=""
var clock:=0.
var time:=0.
var gait:=0.
var terrain:Node
var poles:=0
var holding:=[false,false]
var blend:=[0.,0.]
var forward:=1.
var heading:=Vector3.FORWARD
var stride_length:=1.6
var lift:=0.
var moving:=0.
var run_pose:=0.
var field_item:Variant
var snack:Node3D
const SUPPLY=preload("res://characters/Supply.gd")

func _cork_material()->ShaderMaterial:
	var sh:=Shader.new()
	sh.code="""
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 vpos;
void vertex(){
	vpos=VERTEX;
}
void fragment(){
	vec3 p=vpos*vec3(190.0,120.0,190.0);
	float cell=fract(sin(dot(floor(p),vec3(12.9898,78.233,37.719)))*43758.5453);
	float fine=fract(sin(dot(floor(vpos*620.0),vec3(41.1,19.7,93.3)))*21753.19);
	float pore=smoothstep(0.68,0.96,cell)*0.45+smoothstep(0.74,0.98,fine)*0.25;
	float wear=exp(-pow((vpos.y+0.015)/0.042,2.0));
	vec3 c=mix(vec3(0.25,0.135,0.06),vec3(0.11,0.052,0.022),pore);
	c=mix(c,c*vec3(0.78,0.72,0.68),wear*0.38);
	ALBEDO=c*mix(0.72,1.0,COLOR.r);
	ROUGHNESS=0.92;
	SPECULAR=0.12;
}
"""
	var m:=ShaderMaterial.new()
	m.shader=sh
	return m

func _metal(color:Color,metal_v:float,rough_v:float)->StandardMaterial3D:
	var m:=H.mat(color,rough_v)
	m.metallic=metal_v
	return m

func build_pole(parent:Node3D)->Node3D:
	var pole:=H.pivot(parent,"Shaft",Vector3(-.044,-.010,-.095))
	# Ergonomic contoured cork grip + top rubber pommel + metallic collar.
	H.garment(pole,cork,[
		Vector4(-.095,.0155,.017,0.),
		Vector4(-.070,.0170,.0185,.001),
		Vector4(-.035,.0178,.0192,.001),
		Vector4(.000,.0155,.017,.001),
		Vector4(.032,.017,.0185,0.),
		Vector4(.055,.0205,.0215,-.001)
	])
	H.bar(pole,rubber,Vector3(0,.055,0),Vector3(0,.074,0),.022,.017)
	H.bar(pole,lock_m,Vector3(0,.052,0),Vector3(0,.057,0),.0218)
	# Extended ribbed dark EVA foam grip below cork.
	H.bar(pole,eva,Vector3(0,-.175,0),Vector3(0,-.095,0),.0135,.0162)
	for i in 4:
		H.bar(pole,rubber,Vector3(0,-.108-.018*i,0),Vector3(0,-.104-.018*i,0),.0158-.0005*i)
	# Snug cinched wrist strap exiting pommel back tightly along gloved wrist.
	H.webbing(pole,web,[
		Vector3(0.,.062,.015),
		Vector3(.011,.042,.024),
		Vector3(.013,.008,.025),
		Vector3(.005,-.026,.019),
		Vector3(0.,.050,.014)
	],.011)
	# Upper carbon shaft + muted anodized bronze accent + flick-lock clamp.
	H.bar(pole,carbon,Vector3(0,-.58,0),Vector3(0,-.175,0),.0085,.0095)
	H.bar(pole,alloy,Vector3(0,-.30,0),Vector3(0,-.21,0),.0096)
	H.bar(pole,lock_m,Vector3(0,-.595,0),Vector3(0,-.565,0),.0125)
	H.box(pole,lock_m,Vector3(.014,-.58,0),Vector3(.006,.024,.009))
	# Lower alloy shaft + second flick-lock + mud basket + tungsten carbide tip.
	H.bar(pole,alloy,Vector3(0,-1.12,0),Vector3(0,-.58,0),.0062,.0080)
	H.bar(pole,lock_m,Vector3(0,-.895,0),Vector3(0,-.865,0),.0105)
	H.bar(pole,rubber,Vector3(0,-1.054,0),Vector3(0,-1.046,0),.026,.024)
	H.bar(pole,carbide,Vector3(0,-1.16,0),Vector3(0,-1.10,0),.0018,.0050)
	return pole

func _ready()->void:
	cloth=ShaderMaterial.new()
	cloth.shader=preload("res://characters/rig/CloseFabric.gdshader")
	cloth.set_shader_parameter("sleeve",true)
	Outfit.dress(cloth,{})
	rubber=H.mat(Color("161a1c"),.82)
	eva=H.mat(Color("222628"),.92)
	web=H.fabric(Color("252a2b"),.46)
	carbon=_metal(Color("1e2326"),.35,.44)
	alloy=_metal(Color("8c4a27"),.55,.38)
	lock_m=_metal(Color("2b3033"),.65,.35)
	carbide=_metal(Color("9ea3a1"),.82,.26)
	cork=_cork_material()
	thread=H.mat(Color("797b72"))
	amber=H.mat(Color("d66729"))
	right=H.pivot(self,"Right",Vector3.ZERO)
	left=H.pivot(self,"Left",Vector3.ZERO)
	hand=make_hand(right)
	helper=make_hand(left)
	left.scale.x=-1.
	stick_r=build_pole(right)
	stick_l=build_pole(left)
	stick=stick_r
	for key:String in LENGTH:
		var prop:=PROP.new()
		right.add_child(prop)
		prop.setup(key)
		prop.hide()
		items[key]=prop
		if key=="water":
			prop.position=Vector3(-.064,-.085,-.085)
			cap=prop.parts.get_node("Cap")
		elif key=="first_aid":
			prop.position=Vector3(-.095,-.026,-.084)
			prop.rotation.x=1.12
			prop.scale=Vector3(.73,.7,.71)
		else:
			prop.position=Vector3(-.064,.009,-.079)
			prop.rotation=Vector3(1.57,.04,1.02)
			prop.scale=Vector3(1.07,.91,.83)
	for part in find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	right.hide()
	left.hide()

func make_hand(node:Node3D)->MeshInstance3D:
	var obj:=GLOVE.instantiate()
	node.add_child(obj)
	var skin:MeshInstance3D=obj.get_node("Glove")
	var m:=ShaderMaterial.new()
	m.shader=preload("res://characters/rig/Glove.gdshader")
	skin.material_override=m
	# Wrist guard, strap and weatherproof sleeve. Geometry extends beyond the frustum.
	var cuff:=H.pivot(node,"Cuff",Vector3(0,0,.006))
	cuff.rotation=Vector3(PI*.5+.24,.27,0.)
	H.garment(cuff,cloth,[Vector4(.027,.045,.046,.0),Vector4(.05,.057,.056,.0),Vector4(.06,.061,.059,-.002),Vector4(.076,.056,.057,0),Vector4(.096,.065,.063,.004),Vector4(.12,.061,.064,.008),Vector4(.145,.07,.065,.013),Vector4(.16,.065,.066,.016),Vector4(.246,.08,.077,.039),Vector4(.54,.109,.104,.107),Vector4(.77,.107,.106,.155)])
	H.garment(cuff,web,[Vector4(-.02,.034,.038,0),Vector4(-.012,.046,.041,0),Vector4(.021,.048,.045,0),Vector4(.042,.053,.053,0)])
	H.bar(cuff,rubber,Vector3(0,.001,0),Vector3(0,.027,0),.05,.052)
	H.bar(cuff,thread,Vector3(0,.005,0),Vector3(0,.006,0),.0509)
	H.box(cuff,web,Vector3(-.015,.014,-.049),Vector3(.047,.021,.006),Vector3(0,.3,0))
	H.box(cuff,amber,Vector3(-.031,.014,-.047),Vector3(.005,.017,.004),Vector3(0,.3,0))
	return skin

func configure(equipped:Dictionary,inventory:Dictionary,count:int=0)->void:
	poles=count if inventory.has("poles") else 0
	Outfit.dress(cloth,equipped)

func phone_visible()->bool:
	return is_instance_valid(phone) and phone.visible

func phone_pose(progress:float,battery:float,chart:Texture2D=null)->void:
	if progress<=0. or not action.is_empty():
		if is_instance_valid(phone):phone.hide()
		return
	if not is_instance_valid(phone):
		phone=H.pivot(self,"Navigator",Vector3.ZERO)
		H.box(phone,rubber,Vector3.ZERO,Vector3(.177,.091,.014))
		H.box(phone,alloy,Vector3(0,0,.006),Vector3(.172,.087,.004))
		glass=H.mat(Color.WHITE,.23)
		glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		H.box(phone,glass,Vector3(0,0,.008),Vector3(.162,.080,.003))
		H.box(phone,amber,Vector3(.042,.046,0),Vector3(.024,.003,.006))
		H.ball(phone,lock_m,Vector3(-.076,0,.010),Vector3(.005,.005,.002))
		for part in phone.find_children("*","MeshInstance3D",true,false):
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	phone.show()
	if is_instance_valid(reception):reception.hide()
	stick_l.hide();stick_r.hide()
	var lift_ratio:=smoothstep(0.,.86,progress)
	var touch:=smoothstep(.4,.87,progress)
	phone.position=Vector3(-.052,-.40,-.42).lerp(Vector3(-.018,-.014,-.239),lift_ratio)
	phone.rotation=Vector3(-.62,.35,-1.12).lerp(Vector3(-.08,.04,-.03),lift_ratio)
	glass.albedo_texture=chart
	glass.albedo_color=Color("10181a").lerp(Color("a6b8b0") if battery<=15. else Color.WHITE,touch)
	left.show();right.show()
	left.basis=Basis.from_euler(Vector3(.18,-.21,.12)).scaled_local(Vector3(-1,1,1))
	left.position=phone.position+Vector3(-.116,-.034,.069)
	right.rotation=Vector3(.03,.27,-.35)
	right.position=phone.position+Vector3(.19,-.22,.085).lerp(Vector3(.102,-.043,.105),touch)
	set_grip(helper,3,.91)
	set_grip(hand,2,.68)

func _ensure_reception()->void:
	if is_instance_valid(reception):return
	reception=Label3D.new()
	var cjk_font:=SystemFont.new()
	cjk_font.font_names=["Noto Sans SC","MiSans","DengXian","Microsoft YaHei UI","Arial"]
	cjk_font.font_weight=700
	reception.font=cjk_font
	reception.font_size=32
	reception.pixel_size=.00048
	reception.position.z=.011
	reception.outline_size=0
	phone.add_child(reception)

func search_pose(lift:float,bars:int,battery:float,temperature:float)->void:
	phone_pose(lift,battery)
	if not phone_visible():return
	_ensure_reception()
	reception.modulate=Color("bef4c8")
	reception.show()
	reception.text=("SIGNAL  "+"| ".repeat(bars) if bars else "SEARCH...")+"\n%d%%"%ceili(battery)
	glass.albedo_color=Color("102326")
	var shake:=.0015+clampf(36.-temperature,0.,3.)*.0016
	phone.position=Vector3(.11,-.33,-.42).lerp(Vector3(.137,.084,-.385),smoothstep(0.,1.,lift))
	phone.position+=Vector3(sin(time*14.),cos(time*18.),0.)*shake
	phone.rotation=Vector3(.14,-.21,.08)
	left.hide()
	right.position=phone.position+Vector3(.094,-.044,.077)
	right.rotation=Vector3(.27,.07,-.43)
	set_grip(hand,3,.95)

func call_pose(progress:float,display:Node3D,ringing:bool,lowered:float,touch_layout:bool)->void:
	if phone_visible():phone.hide()
	left.hide();stick_l.hide();stick_r.hide()
	right.show()
	var low:=smoothstep(0.,1.,lowered)
	var at:=Vector3(.145,.006,-.337).lerp(Vector3(.267,-.059,-.508),low)
	var extent:=get_viewport().get_visible_rect().size
	var aspect:=extent.x/maxf(extent.y,1.)
	if touch_layout:
		# Keep the display below the tool strip and left of the action buttons.
		at=Vector3(.122,-.009,-.39).lerp(Vector3(.213,-.032,-.549),low)
		at.x=minf(at.x,(-at.z)*aspect*.22)
	else:
		at.x=minf(at.x,(-at.z)*.43*aspect-.067)
	var buzz:=.0014 if (ringing and fposmod(time,1.5)<.62) else 0.
	var sway:=Vector3(sin(time*38.)*buzz,sin(time*2.2)*.0016+cos(time*44.)*buzz*.6,0.)
	display.position=Vector3(.20,-.41,-.45).lerp(at,smoothstep(0.,1.,progress))+sway
	display.rotation=Vector3(.025,-.28,-.05).lerp(Vector3(-.10,-.38,-.076),low)
	right.position=display.position+Vector3(.058,-.073,.072)
	right.rotation=Vector3(.27,.07,-.43)
	set_grip(hand,3,.95)

func climb_pose(t:float,down:bool,both:bool,slope:bool,slip:bool,grips:Dictionary={})->void:
	stick_l.hide()
	stick_r.hide()
	for i in 2:
		var arm:=right if i==0 else left
		var side:=1. if i==0 else -1.
		arm.visible=i==0 or both
		if not grips.is_empty():
			arm.visible=grips.has(i)
			if arm.visible:_plant(arm,hand if i==0 else helper,grips[i],side,t,down,slip)
			continue
		var u:=fposmod(t+i*.5,1.) if slope else clampf(t-i*.065,0.,1.)
		var reach:=smoothstep(0.,.19,u)*(1.-smoothstep(.74,.94,u))
		var push:=smoothstep(.22,.74,u)
		if down:push=1.-push
		var shake:=.034*exp(-pow((t-.48)/.044,2.)) if slip and i==0 else 0.
		var contact:=Vector3(side*(.159+.04*push),-.055-.14*push-shake,-.51+.102*push)
		arm.position=Vector3(side*.22,-.39,-.28).lerp(contact,reach)
		arm.basis=Basis.from_euler(Vector3(.28-.12*push,side*.18,side*1.4)).scaled_local(Vector3(side,1.,1.))
		set_grip(hand if i==0 else helper,3,.26+.49*reach)

func _plant(arm:Node3D,glove:MeshInstance3D,grip:Transform3D,side:float,t:float,down:bool,slip:bool)->void:
	# The palm faces -X in Grip.glb, with the middle finger along -Z.
	# Rotate the palm down, then aim the cuff back towards the elbows.
	var lag:=.054 if side<0. else 0.
	var lock:=smoothstep(.26+lag,.43+lag,t)*(1.-smoothstep(.78-lag,.94-lag,t)) if down else smoothstep(.0+lag,.205+lag,t)*(1.-smoothstep(.56-lag,.79-lag,t))
	var release:=.048*exp(-pow((t-.48)/.048,2.)) if slip and side>0. else 0.
	var world:=grip.basis*Basis(Vector3.UP,side*.15)*Basis(Vector3.RIGHT,-.28)*Basis(Vector3.BACK,side*PI*.5)
	var palm:=grip.origin+grip.basis.y*(.042+release)
	var local:=global_basis.inverse()*world
	var rest:=Basis.from_euler(Vector3(-.46,.20*side,1.18*side))
	var wrist:=to_local(palm)-local*Vector3(0.,0.,-.099)
	arm.basis=rest.slerp(local,lock).scaled_local(Vector3(side,1.,1.))
	arm.position=Vector3(side*.29,-.48,-.17).lerp(wrist,lock)
	set_grip(glove,3,.15+.12*(1.-lock))

# Keep one packet and its labels alive between successive servings. The
# hand rig owns it, so a scene change also releases the cached packet.
func put_away()->void:
	if not is_instance_valid(field_item):return
	field_item.hide()
	if field_item!=snack:field_item.queue_free()
	field_item=null

func use_item(id:String)->void:
	put_away()
	if not items.has(id):
		if SUPPLY.PACKS.has(id) and is_instance_valid(snack) and snack.id==id:
			field_item=snack
			field_item.show()
		else:
			field_item=SUPPLY.new()
			field_item.build(id)
			right.add_child(field_item)
			if SUPPLY.PACKS.has(id):
				if is_instance_valid(snack):snack.queue_free()
				snack=field_item
	for key in items:items[key].visible=key==id
	action=id
	clock=0.
	cap.transform=Transform3D(Basis.IDENTITY,Vector3(0,.198,0))
	lift=0.
	blend=[0.,0.]
	left.hide()
	stick_r.hide()
	stick_l.hide()

func set_grip(mesh:MeshInstance3D,index:int,amount:float)->void:
	for k in 4:mesh.set_blend_shape_value(k,amount if k==index else 0.)

# Arms use the player's frame. Looking down reveals the swing without rotating the tips into the chest.
func swing_arm(i:int,u:float,pitch:float,dt:float)->void:
	var side:=1. if i==0 else -1.
	var arm:=right if i==0 else left
	var shaft:=stick_r if i==0 else stick_l
	var grip:=hand if i==0 else helper
	var desired:=poles>i
	blend[i]=move_toward(blend[i],float(holding[i]==desired),dt*6.)
	if blend[i]<=.001:holding[i]=desired
	var armed:bool=holding[i]
	var drop:float=(1.-smoothstep(0.,1.,blend[i]))*.64
	var reach:=cos(TAU*(u+.018))*moving*forward
	var back:=sin(u*TAU)*moving
	var raise_hand:=.5+.5*reach
	var walk:=Vector3(side*(.354-.021*reach),-.705+.087*reach+.032*absf(back),-.182-.195*reach)
	var jog:=Vector3(side*(.324-.062*reach),-.403+.147*reach-.03*back,-.314-.154*reach)
	var yaw:=.22+.13*reach
	var tilt:=-.58+.40*reach
	if armed:
		walk=Vector3(side*(.358-.012*reach),-.536+.062*reach+.041*maxf(0.,-back),-.36-.159*reach)
		jog=Vector3(side*(.371-.028*reach),-.431+.117*reach,-.337-.146*reach)
		tilt=.06+.12*reach
		yaw=.16
	var pos:=walk.lerp(jog,run_pose)
	pos.y+=.009*sin(time*1.9)+.016*moving*cos(u*TAU*2.)
	# Compress the vertical reach only along the forward gaze, fading to an anatomical pose below.
	var aim:=1.-smoothstep(.0,.94,absf(pitch))
	pos.y+=aim*(lerpf(.186 if armed else .063,.093,run_pose)*raise_hand)
	var look:=smoothstep(.38,1.48,-pitch)
	pos.z+=look*(lerpf(.236 if armed else .256,.268,run_pose)+.045*reach)
	pos.y-=look*(.072+.174*run_pose+.047*reach)
	if not armed:
		pos.z+=.11*(1.-moving)
		pos.y-=.046*(1.-moving)
	var inverse_head:Basis=get_parent().basis.inverse()
	arm.position=inverse_head*pos+Vector3(side*.31,-.64,.59)*drop
	var angles:=Vector3(lerpf(lerpf(tilt,.22+.17*reach,run_pose),-.91+.18*reach,look),side*yaw,side*(-.13-.14*run_pose))
	arm.basis=inverse_head*Basis.from_euler(angles).scaled_local(Vector3(side,1.,1.))
	arm.visible=blend[i]>.001 and (armed or moving>.015 or pitch<-.32)
	shaft.visible=armed
	set_grip(grip,1,.97 if armed else .72+.25*run_pose+.035*back)
	if not armed:return
	var t:=fposmod(u-.06,1.)
	var in_air:=maxf(0.,(t-.52)/.48)
	var along:=.32-stride_length*t+stride_length*smoothstep(0.,1.,in_air)
	var tip:=Vector3(side*.405,0.,-.322)+heading*along*moving
	tip.x=side*maxf(.326,tip.x*side)
	var camera:=get_parent() as Camera3D
	var foot:Node3D=camera.get_parent()
	var at:=foot.to_global(tip)
	var floor_h:=float(terrain.ground_y(Vector2(at.x,at.z)))-foot.global_position.y
	tip.y=clampf(floor_h,-.32,.32)+.157*sin(PI*in_air)*moving
	var local_grip:=camera.transform*arm.transform*shaft.position
	var axis:Vector3=(tip-local_grip).lerp(Vector3(.13*side,-.622,.92+.16*reach),run_pose)
	var local_axis:Vector3=(camera.basis*arm.basis).inverse()*axis
	shaft.basis=Basis(Quaternion(Vector3.DOWN,local_axis.normalized())).scaled_local(Vector3(1,clampf(axis.length()/1.16,.73,1.22),1))

func update(dt:float,speed:float,pitch:float,move_mode:String="walk",gait_cycle:float=-1.)->void:
	time+=dt
	var fast_active:=move_mode in ["jog","fast"] and speed>1.1
	var run_target:=clampf(.54+(speed-2.4)*.36,.46,.91) if move_mode=="jog" else 1.
	run_pose=move_toward(run_pose,run_target if fast_active else 0.,dt*3.6)
	moving=move_toward(moving,minf(speed/1.35,1.),dt*5.)
	if gait_cycle>=0.:
		gait=gait_cycle
	else:
		gait=fposmod(gait+dt*speed*TAU/(2.14 if run_pose>.3 else 1.76),TAU)
	if action!="":
		clock+=dt
		if clock<length_seconds():
			right.show()
			pose(clock/length_seconds())
			return
		if is_instance_valid(field_item):
			put_away()
		else:items[action].hide()
		action=""
		left.hide()
	var u:=fposmod(gait/TAU,1.)
	swing_arm(0,u,pitch,dt)
	swing_arm(1,fposmod(u+.5,1.),pitch,dt)

func length_seconds()->float:
	return field_item.duration if is_instance_valid(field_item) else float(LENGTH.get(action,0.))

func pose(t:float)->void:
	if is_instance_valid(field_item):
		field_item.animate(self,t)
		return
	var show_amount:=smoothstep(0.,.16,t)*(1.-smoothstep(.83,1.,t))
	var raise:=smoothstep(.39,.54,t)*(1.-smoothstep(.62,.76,t))
	var grab:=smoothstep(.11,.24,t)*(1.-smoothstep(.78,.9,t))
	var twist:=smoothstep(.24,.34,t)*(1.-smoothstep(.74,.81,t))
	var pull:=smoothstep(.34,.43,t)*(1.-smoothstep(.65,.74,t))
	var offset:=Vector3(.045,-.48,.07)*(1.-show_amount)
	var shake:=Vector3(.003*sin(8.*t),.003*cos(11.*t),.002*sin(20.*t))
	right.position=Vector3(.155,-.113,-.473)+offset+shake
	right.rotation=Vector3(.25,.42,-.08)
	left.visible=grab>.002
	left.scale=Vector3(-1.,1.,1.)
	var target:Vector3
	if action=="water":
		set_grip(hand,0,.79+.19*show_amount)
		right.position+=Vector3(-.061,.001,.143)*raise
		right.rotation=Vector3(.08+.94*raise,.29-.21*raise+.04*twist,.09+.12*raise)
		# Keep the cap with the second hand while the bottle tilts.
		var open:=Transform3D(Basis.from_euler(Vector3(.12,-.1,.22)),Vector3(-.153,-.078,-.458))
		var close:Transform3D=right.transform*items.water.transform*Transform3D(Basis(Vector3.UP,twist*2.25),Vector3(0,.198+.012*twist+.042*sin(pull*PI),0))
		var cap_pose:=close.interpolate_with(open,pull)
		cap.transform=(right.transform*items.water.transform).affine_inverse()*cap_pose
		target=cap_pose.origin+Vector3(0,-.003,0)
		set_grip(helper,1,.57+.4*grab)
	elif action=="first_aid":
		right.position+=Vector3(-.026,.035,.01)*raise
		right.rotation.x+=.19*raise
		var kit:Node3D=items[action]
		var slider:Node3D=kit.parts.get_node("Zip")
		slider.position.x=-.067+.129*twist
		target=right.transform*kit.transform*(slider.position+Vector3(.034,.024,0))
		set_grip(hand,3,.92)
		set_grip(helper,2,.24+.72*grab)
	else:
		right.position+=Vector3(-.053,.047,.098)*raise
		right.rotation.z+=.12*raise
		var pack:Node3D=items[action]
		var strip:Node3D=pack.parts.get_node("Seal")
		strip.visible=t<.425
		pack.parts.get_node("Food").visible=t>.28
		strip.position=Vector3(.076,.014,0)+Vector3(.076,.015,.063)*twist
		target=right.transform*pack.transform*strip.position
		grab*=1.-smoothstep(.34,.45,t)
		left.visible=grab>.002
		set_grip(hand,2,.81+.16*show_amount)
		set_grip(helper,2,.35+.61*grab)
	if left.visible:
		var turn:=Basis.from_euler(Vector3(.16+.05*twist,-.55-.12*twist,.07-.21*twist))
		left.basis=turn.scaled_local(Vector3(-1,1,1))
		left.position=target-left.basis*Vector3(-.054,.018,-.092)+Vector3(-.29,-.36,.103)*(1.-grab)
