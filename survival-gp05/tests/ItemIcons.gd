extends SceneTree

const Icons=preload("res://ui/ItemIcons.gd")
# A retained detail and an unwanted background sample in original pixel space.
const PROBES:={
	"camp_chair":[Vector2i(236,202),Vector2i(281,383)],
	"cheap_power_bank":[Vector2i(118,313),Vector2i(209,378)],
	"cut_toothbrush":[Vector2i(414,118),Vector2i(143,409)],
	"fake_shell":[Vector2i(205,290),Vector2i(385,443)],
	"folding_umbrella":[Vector2i(167,307),Vector2i(221,363)],
	"instant_sausage_out":[Vector2i(408,107),Vector2i(161,428)],
	"pocket_camera":[Vector2i(362,383),Vector2i(330,375)],
	"toothpaste":[Vector2i(84,354),Vector2i(153,425)],
	"watermelon":[Vector2i(223,356),Vector2i(258,440)]
}
var failures:=0
var originals:Dictionary={}
var filtered:Dictionary={}

func _initialize()->void:call_deferred("run")

func check(ok:bool,title:String)->void:
	print("CHECK ",title," ",ok)
	if not ok:failures+=1

func run()->void:
	for id:String in PROBES:
		originals[id]=load("res://art/"+id+".png")
		var tex:=Icons.texture(id)
		filtered[id]=tex
		var img:=tex.get_image()
		check(img!=null and img.has_mipmaps(),id+" mipmaps")
		if img:
			check(img.get_pixelv(PROBES[id][0]/2).a>.5,id+" detail")
			check(img.get_pixelv(PROBES[id][1]/2).a<.1,id+" backdrop")
	for group:Array in preload("res://ui/Field.gd").GROUPS:
		for id:String in group:
			if PROBES.has(id) or id in ["bike","wild_track"]:continue
			var img:=Icons.texture(id).get_image()
			if not img or not img.has_mipmaps():check(false,id+" mipmaps")
	for arg:String in OS.get_cmdline_user_args():
		if not arg.begins_with("--icon-shot=") or DisplayServer.get_name()=="headless":continue
		var overlay:=CanvasLayer.new()
		overlay.layer=120
		root.add_child(overlay)
		var panel:=Control.new()
		panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		panel.draw.connect(draw_examples.bind(panel))
		overlay.add_child(panel)
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(arg.trim_prefix("--icon-shot="))==OK,"render")
	print("FINISH icon errors=",failures)
	quit(failures)

func draw_examples(panel:Control)->void:
	var size:=root.get_visible_rect().size
	panel.draw_rect(Rect2(Vector2.ZERO,size),Color("152328"))
	var k:=minf(size.x/1320.,size.y/648.)
	panel.draw_set_transform(Vector2.ZERO,0.,Vector2(k,k))
	var i:=0
	for id:String in PROBES:
		var p:=Vector2((i%3)*440+4,floori(i/3.)*216+10)
		panel.draw_texture_rect(originals[id],Rect2(p,Vector2(192,192)),false)
		panel.draw_texture_rect(filtered[id],Rect2(p+Vector2(191,0),Vector2(192,192)),false)
		panel.draw_texture_rect(filtered[id],Rect2(p+Vector2(384,74),Vector2(46,46)),false)
		i+=1
