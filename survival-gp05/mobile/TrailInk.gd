extends Control

# Touch controls use the same ink, paper and dry brushes as the field journal.
const GOLD:=Color("edb462")
const ORANGE:=Color("ff903f")
const LIGHT:=Color("f3efe2")
const MINT:=Color("9cd4b7")
const FADE:=Color("bdc6bf")
const RULE:=Color("e7e1cc42")
const INK:=Color("071013")
var host:Variant
var hits:Dictionary={}
var field:Variant
var heading:FontFile

func load_heading()->void:
	if host.toy:
		heading=FontFile.new()
		heading.data=FileAccess.get_file_as_bytes("res://mobile/TrailSerif.ttf")
	else:heading=load("res://mobile/TrailSerif.ttf")

func word(at:Vector2,txt:String,pt:int=23,color:=LIGHT,align:int=1,face:String="bold")->void:
	var font:Font=heading if face=="serif" else field.get(face)
	var width:=font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var p:=(at+Vector2(-width*.5*align,(font.get_ascent(pt)-font.get_descent(pt))*.5)).round()
	draw_string_outline(font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,4,Color(INK,.65))
	draw_string(font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func wash(rect:Rect2,a:Color,b:Color,horizontal:=true)->void:
	var p:=rect.position
	var q:=rect.end
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),PackedColorArray([a,b if horizontal else a,b,a if horizontal else b]))

func shade(x:float,y:float,w:float,h:float,alpha:float,feather:float)->void:
	# Fade both ends of the ink wash so a bright sky never shows a hard seam.
	var clear:=Color(INK,0.)
	var dark:=Color(INK,alpha)
	wash(Rect2(x,y,w,h),clear,dark)
	for side in [-1.,1.]:
		var a:=Vector2(x,y if side<0. else y+h)
		var b:=a+Vector2(w,0)
		var fall:=Vector2(0,side*feather)
		draw_polygon(PackedVector2Array([a,b,b+fall,a+fall]),PackedColorArray([clear,dark,clear,clear]))

func ink(name_id:String,area:Rect2,tint:=Color.WHITE)->void:
	draw_texture_rect(field.ui_tex(name_id),area,false,tint)

func rule(x:float,y:float,w:float)->void:
	draw_line(Vector2(x,y),Vector2(x+w,y),RULE,1.3,true)

func stroke(op:String,txt:String,x:float,y:float,w:float)->void:
	hits[op]=Rect2(x,y-40.,w,80.)
	ink("brush_focus_amber",Rect2(x-14.,y-39.,w+32.,78.))
	ink("diamond_marker",Rect2(x+22.,y-13.,26.,26.))
	word(Vector2(x+w*.5,y),txt,29,LIGHT,1,"serif")

func path(points:Array,col:Color,weight:=2.6)->void:
	var line:=PackedVector2Array()
	for i in range(0,points.size(),2):line.append(Vector2(points[i],points[i+1]))
	draw_polyline(line,col,weight,true)

func ring(p:Vector2,r:float,col:Color,weight:=2.5)->void:
	draw_circle(p,r,col,false,weight,true)

# Each sign is authored around its optical centre, on a 40 x 40 grid.
func glyph(id:String,at:Vector2,col:=LIGHT,k:=1.)->void:
	draw_set_transform(at,0.,Vector2.ONE*k)
	match id:
		"pause":
			ring(Vector2.ZERO,16.,col)
			for x in [-4.,4.]:path([x,-7,x,7],col,4.)
		"map":
			path([-16,15,-16,-11,-5,-16,5,-11,16,-16,16,10,5,15,-5,10,-16,15],col)
			path([-5,-15,-5,10],col,2.)
			path([5,-11,5,14],col,2.)
		"bag":
			path([-12,16,-12,-7,-7,-12,7,-12,12,-7,12,16,-12,16],col)
			path([-5,-12,-5,-17,5,-17,5,-12],col)
			path([-12,-5,0,-1,12,-5],col)
			path([0,-4,0,3],col,4.)
			path([-7,15,-7,7,7,7,7,15],col,2.)
			for x in [-17,17]:path([x,0,x,12],col)
		"profile":
			path([-16,-2,-16,-9,-11,-14,-5,-14,0,-9,5,-14,11,-14,16,-9,16,-2],col)
			path([-11,5,0,16,11,5],col)
			path([-19,1,-8,1,-4,-5,2,6,6,1,19,1],col)
		"lamp":
			ring(Vector2.ZERO,8.,col)
			for i in 8:
				var d:=Vector2.UP.rotated(i*PI/4.)
				draw_line(d*12.,d*18.,col,2.6,true)
		"more":
			for x in [-12,0,12]:draw_circle(Vector2(x,0),3.,col,true,-1.,true)
		"close":
			path([-11,-11,11,11],col)
			path([11,-11,-11,11],col)
		"use":
			path([-7,16,-17,1,-16,-2,-13,-2,-8,3,-8,-12,-6,-14,-3,-13,-3,-3,-3,-16,0,-18,3,-16,3,-3,3,-13,6,-15,9,-13,9,-1,9,-8,12,-10,15,-8,15,5,10,16,-8,16],col,2.2)
		"climb":
			path([-18,14,-11,2,-7,6,2,-8,17,14,-18,14],col)
			path([-15,-5,-6,-15,2,-15],col)
			path([-6,-15,-6,-7],col)
			path([-2,1,2,4,6,1],col,2.)
		"jump":
			path([-14,0,0,-14,14,0],col,3.)
			path([0,-13,0,8],col,3.)
			path([-17,15,17,15],col)
		"speed","auto":
			for y in [-4,8]:path([-14,y+5,0,y-5,14,y+5],col,3.5)
		"crouch":
			ring(Vector2(8,-12),4.,col,3.)
			path([-10,4,-5,-6,0,-6,7,1,16,1],col,3.5)
			path([-1,-6,-5,4,8,7,3,16],col,4.)
			path([-6,4,-9,13,-17,13],col,3.)
		"mount","carry":
			for x in [-11,11]:ring(Vector2(x,7),7.,col,2.2)
			path([-11,7,-4,-5,7,-5,0,7,-11,7],col,2.)
			path([11,7,6,-12,12,-12],col)
			path([0,7,-5,-9,-9,-9,-2,-9],col,2.)
		"brake":
			ring(Vector2.ZERO,12.,col)
			for angle in [0.,PI]:draw_arc(Vector2.ZERO,18.,angle-.78,angle+.78,20,col,2.5,true)
			path([0,-8,0,2],col,3.5)
			draw_circle(Vector2(0,6),1.8,col)
		"call","radio":
			for i in 3:path([-12+12*i,12,-12+12*i,4-i*9],col,5.)
		"options":
			for i in 3:
				var y:=i*11.-11.
				var x:=6. if i==1 else -6.
				path([-16,y,x-4,y],col)
				path([x+4,y,16,y],col)
				ring(Vector2(x,y),4.,col,2.)
		"next":
			path([-9,-10,6,0,-9,10,-9,-10],col)
			path([10,-11,10,11],col)
		"play":
			path([-7,-12,12,0,-7,12,-7,-12],col)
		"arrow":
			path([-5,-9,5,0,-5,9],col)
	draw_set_transform(Vector2.ZERO)
