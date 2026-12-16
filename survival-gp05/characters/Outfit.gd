extends RefCounted

# Indices match the cuts in Fabric.gdshaderinc. Distances are in rig metres.
enum Cut { BASE, FLEECE, DOWN, SHELL, FILM, CAPE }
const IDS:=["base","fleece","down","shell","disposable_poncho","hiking_poncho"]
const DYES:=["595f64","708665","416e92","c15a24","95c0d2","506e56"]
const LOFT:=[-.024,-.006,.029,0.,.002,.005]

static func cut(worn:Dictionary)->int:
	var top:String=worn.get("outer",worn.get("insulation",worn.get("mid","base")))
	if top=="fake_shell":return Cut.SHELL
	return maxi(Cut.BASE,IDS.find(top))

static func padding(worn:Dictionary)->float:
	var top:=cut(worn)
	var fleece:=.013 if top>Cut.FLEECE and worn.get("mid")=="fleece" else 0.
	var down:=.034 if top>Cut.DOWN and worn.get("insulation")=="down" else 0.
	return fleece+down

static func dress(material:ShaderMaterial,worn:Dictionary)->void:
	var top:=cut(worn)
	var top_id:String=str(worn.get("outer",worn.get("insulation",worn.get("mid","base"))))
	material.set_shader_parameter("cut",top)
	material.set_shader_parameter("loft",LOFT[top]+padding(worn))
	material.set_shader_parameter("dye",Color("18b8a8") if top_id=="fake_shell" else Color(DYES[top]))

# Bind coordinates keep seams on the same stitches while the GPU animates
# the arms. Share one lookup per body and leave imported meshes untouched.
static var patterns:={}

static func pattern(skin:Mesh)->Texture2D:
	if not patterns.has(skin):
		var points:PackedVector3Array=skin.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var rows:=ceili(points.size()/256.)
		points.resize(256*rows)
		var image:=Image.create_from_data(256,rows,false,Image.FORMAT_RGBF,points.to_byte_array())
		patterns[skin]=ImageTexture.create_from_image(image)
	return patterns[skin]
