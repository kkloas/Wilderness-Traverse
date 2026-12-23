extends Node3D

# The rounded face uses the whole texture. The screen and casing only live
# for the duration of the opening call. Dimensions below are display pixels.
const SIZE:=Vector2i(320,692)
const SLIDE_STEPS:=7
const UNIT:=.000218
const WHITE:=Color("fafafa")
const FAINT:=Color("d9dddd")
const RED:=Color("ff4846")
const GREEN:=Color("09ce62")

var view:=SubViewport.new()
var face:=Control.new()
var normal:Font
var bold:Font
var contact:=""
var relation:=""
var mode:=&""
var second:=-1
var minute:=-1
var charge:=-1
var bars:=-1
var step:=-1

func _init(field:Control,profile:Dictionary)->void:
	normal=field.normal
	bold=field.bold
	contact=profile.short
	relation=str(profile.caller).get_slice(" · ",1)
	view.size=SIZE
	view.disable_3d=true
	view.gui_disable_input=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(view)
	face.size=Vector2(SIZE)
	face.draw.connect(_paint)
	view.add_child(face)
	_build_phone()

func _outline(inset:float)->PackedVector2Array:
	var points:=PackedVector2Array()
	var corner:=Vector2(115.,301.)
	for i in 4:
		var c:=corner*Vector2(1. if i==0 or i==3 else -1.,1. if i<2 else -1.)
		for k in 11:
			points.append(c+Vector2.from_angle((i+k*.1)*PI*.5)*(45.+inset))
	return points

func _build_phone()->void:
	# Dark case, polished bevel and black glass border, with a dedicated
	# front surface so the map's landscape UVs and search label stay intact.
	var shell:=SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile:=[[11.,-22.,"232628"],[15.,-18.,"696d6d"],[15.,12.,"353a3e"],
		[14.,17.,"959b9d"],[12.,19.,"45494b"],[10.,20.,"0b0d0e"],[-.4,20.,"050609"]]
	for j in profile.size():
		var ring:=_outline(profile[j][0])
		var n:=ring.size()
		for i in n:
			var p:=ring[i]
			var tint:=Color(profile[j][2])
			shell.set_color(tint*(.82+.18*cos(p.y*.027+p.x*.006)))
			shell.add_vertex(Vector3(p.x,p.y,profile[j][1])*UNIT)
			if j>0:
				var a:=(j-1)*n+i
				var b:=(j-1)*n+(i+1)%n
				for v:int in [a,b,a+n,b,b+n,a+n]:shell.add_index(v)
	shell.generate_normals()
	var rim:=StandardMaterial3D.new()
	rim.vertex_color_use_as_albedo=true
	rim.vertex_color_is_srgb=true
	rim.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.cull_mode=BaseMaterial3D.CULL_DISABLED
	shell.set_material(rim)
	var shape:=shell.commit()
	var glass:=StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture=view.get_texture()
	glass.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	glass.texture_repeat=false
	var display:=SurfaceTool.new()
	display.begin(Mesh.PRIMITIVE_TRIANGLES)
	display.set_material(glass)
	var edge:=_outline(0.)
	for i in edge.size():
		var p:=edge[i]
		display.set_uv(Vector2(p.x,-p.y)/Vector2(SIZE)+Vector2(.5,.5))
		display.add_vertex(Vector3(p.x,p.y,20.1)*UNIT)
		if i>1:
			for v:int in [0,i,i-1]:display.add_index(v)
	display.commit(shape)
	var handset:=MeshInstance3D.new()
	handset.mesh=shape
	handset.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(handset)
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("838789")
	metal.metallic=.67
	metal.roughness=.32
	for info:Vector3 in [Vector3(176,76,88),Vector3(-176,214,30),Vector3(-176,140,54),Vector3(-176,68,54)]:
		var key:=BoxMesh.new()
		key.size=Vector3(4,info.z,18)*UNIT
		var button:=MeshInstance3D.new()
		button.mesh=key
		button.material_override=metal
		button.position=Vector3(info.x,info.y,0.)*UNIT
		button.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(button)

func sync(stage:StringName,seconds:int,minutes:int,power:int,signal_count:int,slide:int)->void:
	if stage==mode and seconds==second and minutes==minute and charge==power and bars==signal_count and slide==step:return
	mode=stage
	second=seconds
	minute=minutes
	charge=power
	bars=signal_count
	step=slide
	face.queue_redraw()
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _text(x:float,y:float,txt:String,pt:int,c:Color=WHITE,heavy:=false)->void:
	var font:=bold if heavy else normal
	var baseline:=roundf(y+(font.get_ascent(pt)-font.get_descent(pt))*.5)
	var width:=font.get_string_size(txt,0,-1,pt).x
	face.draw_string(font,Vector2(roundf(x-width*.5),baseline),txt,HORIZONTAL_ALIGNMENT_LEFT,-1.,pt,c)

func _disc(p:Vector2,r:float,c:Color)->void:
	face.draw_circle(p,r,c,true,-1.,true)

func _stroke(a:Vector2,b:Vector2,c:Color,w:float)->void:
	face.draw_line(a,b,c,w,true)

func _arc(p:Vector2,r:float,start:float,end:float,c:Color,w:float)->void:
	face.draw_arc(p,r,start,end,32,c,w,true)

func _pill(x:float,y:float,w:float,h:float,c:Color)->void:
	var st:=StyleBoxFlat.new()
	st.set_corner_radius_all(roundi(h*.5))
	st.bg_color=c
	face.draw_style_box(st,Rect2(x,y,w,h))

func _wallpaper()->void:
	# Soft, dark frosted backdrop. No camera feed, blur pass or image file.
	var light:=Color("494d4e")
	var low:=Color("2c2f2e")
	if mode==&"lost":light=Color("624c49")
	for i in 12:
		var y:=i*58.
		var a:=light.lerp(low,smoothstep(0.,540.,y))
		var b:=light.lerp(low,smoothstep(0.,540.,y+58.))
		face.draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(320,y),Vector2(320,y+58.),Vector2(0,y+58.)]),PackedColorArray([a,a,b,b]))
	_pill(112.,9.,96.,28.,Color("050506"))
	_disc(Vector2(194,23),5.,Color("111419"))
	_disc(Vector2(194,23),3.,Color("182836"))
	_disc(Vector2(195,22),1.2,Color("38566c"))
	_pill(103.,681.,114.,4.,WHITE)

func _status()->void:
	_text(40,22,"%02d:%02d"%[(minute/60)%24,minute%60],15,WHITE,true)
	_disc(Vector2(67,20),3.3,WHITE)
	_disc(Vector2(72,20),3.3,WHITE)
	face.draw_colored_polygon(PackedVector2Array([Vector2(64,21),Vector2(75,21),Vector2(69.5,27)]),WHITE)
	for i in 3:
		var h:=5.+i*3.
		face.draw_rect(Rect2(247+i*5,28.-h,3.4,h),WHITE if i<bars else Color("ffffff66"))
	if mode==&"lost":_stroke(Vector2(244,15),Vector2(263,29),RED,2.)
	var battery:=Color("ff8c7c") if charge<=15 else WHITE
	_pill(267.,15.,28.,14.,battery)
	_stroke(Vector2(296.5,19),Vector2(296.5,25),battery,1.6)
	_text(281.,22.,str(charge),11,Color("303534"),true)
	_arc(Vector2(296,56),9.,0,TAU,FAINT,1.5)
	_text(296,56,"i",13,FAINT,true)
	for i in 5:
		var h:float=[3.,6.,9.,4.,7.][i]
		_stroke(Vector2(18+i*3,56.-h),Vector2(18+i*3,56.+h),Color("ffffff65"),1.5)


func _handset(p:Vector2,answer:bool)->void:
	var ink:=GREEN if answer else WHITE
	face.draw_set_transform(p,-PI*.75 if answer else 0.)
	_arc(Vector2(0,17),23.,-2.4,-.74,ink,6.)
	for side in [-1,1]:
		var tip:=Vector2(side*15.,1.)
		_stroke(tip,tip+Vector2(-side*3.,2.),ink,8.)
		_disc(tip,4.,ink)
		_disc(tip+Vector2(-side*3.,2.),4.,ink)
	face.draw_set_transform(Vector2.ZERO)

func _incoming()->void:
	var bubble:=Vector2(64,493)
	var clock:=Vector2(256,493)
	_disc(bubble,19.,Color("ffffff3d"))
	_disc(clock,19.,Color("ffffff3d"))
	_disc(bubble,7.6,WHITE)
	face.draw_colored_polygon(PackedVector2Array([bubble+Vector2(-4,3),bubble+Vector2(-6,9),bubble+Vector2(3,5)]),WHITE)
	_disc(clock,7.,WHITE)
	for side in [-1,1]:
		_arc(clock+Vector2(5.5*side,-5),3.,PI if side<0 else PI*1.5,PI*1.5 if side<0 else TAU,WHITE,2.)
		_stroke(clock+Vector2(4*side,5),clock+Vector2(6*side,8),WHITE,1.8)
	_stroke(clock,clock+Vector2(0,-5),Color("535758"),1.6)
	_stroke(clock,clock+Vector2(-3,2),Color("535758"),1.6)
	_text(64,525,"信息",15)
	_text(256,525,"提醒我",15)
	var k:=smoothstep(0.,SLIDE_STEPS,step)
	_pill(27.,564.,266.,74.,Color("ffffff45"))
	_text(188,601,"滑动来接听",20,Color(.035,.04,.04,maxf(0.,1.-k*2.)),true)
	var knob:=Vector2(64.+192.*k,601)
	_disc(knob,32.,WHITE)
	_handset(knob,true)

func _connected()->void:
	if mode==&"speaking":
		var speaker:=Vector2(160,477)
		_disc(speaker,26.,WHITE)
		var ink:=Color("303534")
		face.draw_colored_polygon(PackedVector2Array([Vector2(148,473),Vector2(153,473),Vector2(159,467),Vector2(159,487),Vector2(153,481),Vector2(148,481)]),ink)
		for r in [6.,11.]:_arc(speaker,r,-.9,.9,ink,2.4)
		_text(160,520,"免提",16)
		_disc(Vector2(160,601),32.,RED)
		_handset(Vector2(160,601),false)
	else:
		_text(160,583,"信号中断" if mode==&"lost" else "通话结束",24,Color("ffbdb6"),true)

func _paint()->void:
	_wallpaper()
	_status()
	_text(160,96,contact,36,WHITE,true)
	if mode==&"incoming":
		_text(160,134,relation,18,FAINT)
		_incoming()
	else:
		_text(160,134,"%02d:%02d"%[second/60,second%60],21,FAINT)
		_connected()
