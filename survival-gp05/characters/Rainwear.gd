extends RefCounted

# The cape follows the pack and the hood follows the head. Each profile
# lists height, half-width, front and back depth in the hiker's bind pose.
const CAPE:=[
	Vector4(.525,.428,.352,-.355),Vector4(.544,.425,.352,-.355),
	Vector4(.74,.407,.34,-.362),Vector4(.98,.399,.33,-.371),
	Vector4(1.22,.387,.307,-.364),Vector4(1.36,.357,.28,-.331),
	Vector4(1.445,.32,.249,-.319),Vector4(1.492,.242,.231,-.268),
	Vector4(1.537,.14,.215,-.072),Vector4(1.545,.113,.195,-.043)]
const FILM:=[
	Vector4(.688,.292,.348,-.18),Vector4(.7,.292,.347,-.18),
	Vector4(.92,.261,.318,-.117),Vector4(1.18,.245,.28,-.081),
	Vector4(1.337,.302,.247,-.066),Vector4(1.393,.294,.226,-.064),
	Vector4(1.431,.273,.217,-.064),Vector4(1.461,.234,.206,-.067),Vector4(1.502,.156,.202,-.06),
	Vector4(1.543,.118,.197,-.045)]
# Hood rings carry the aperture half-angle in the final component.
const HOOD:=[
	Vector4(1.446,.167,.174,0.),Vector4(1.518,.154,.176,0.),
	Vector4(1.554,.147,.174,.52),Vector4(1.63,.14,.174,.79),
	Vector4(1.717,.134,.164,.83),Vector4(1.755,.124,.171,.57),
	Vector4(1.776,.119,.162,0.),Vector4(1.808,.103,.131,0.),
	Vector4(1.84,.066,.08,0.),Vector4(1.851,.001,.001,0.)]
const SIDES:=80
static var meshes:={}

static func panel(p:Vector4,a:float,thin:bool,tent:bool)->Vector3:
	var side:=sin(a)
	var facing:=cos(a)
	var y:=p.x
	var hem:=1.-smoothstep(.54,1.39,y)
	var folds:=.014*sin(a*13.+y*2.7)+.007*sin(22.*a-y*4.1)+.004*sin(33.*a+y*7.)
	var depth:=p.z-.028 if facing>=0. else .028-p.w
	var z:=.028+signf(facing)*depth*pow(absf(facing),.54)
	var x:=p.y*side
	if not thin:
		# The corners drape over the arms. The back rises over a loaded top roll.
		y+=hem*(.395*pow(absf(side),3.)+.079*facing)
		var roll:=smoothstep(1.18,1.45,p.x)*(1.-smoothstep(1.496,1.56,p.x))
		y+=roll*smoothstep(.0,.43,-facing)*(.282 if tent else .175)
		# Lift the flap away from the pouch, but keep the two top corners stitched.
		z+=.016*smoothstep(.21,.26,z)*(1.-smoothstep(.11,.15,absf(x)))*smoothstep(1.145,1.165,y)*(1.-smoothstep(1.17,1.22,y))
	else:
		y+=hem*(.027*side+.015*cos(6.*a))
	return Vector3(x,y,z)+Vector3(side,.4,facing)*folds*(.38+hem)

static func hood(p:Vector4,a:float,thin:bool)->Vector3:
	var brim:=smoothstep(1.68,1.775,p.x)*(1.-smoothstep(1.777,1.824,p.x))
	var radius:=1.+.023*sin(9.*a+p.x*21.)-(.045 if thin else 0.)
	return Vector3(p.y*sin(a)*radius,p.x,.069+p.z*cos(a)*radius+.046*brim*pow(maxf(0.,cos(a)),4.))

static func shape(thin:bool,head:bool,tent:bool)->ArrayMesh:
	var key:=int(thin)+2*int(head)+4*int(tent and not thin and not head)
	if meshes.has(key):return meshes[key]
	var rows:Array=HOOD if head else (FILM if thin else CAPE)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring:=0
	for i in rows.size()-1:
		var start:Vector4=rows[i]
		var end:Vector4=rows[i+1]
		var n:=maxi(1,ceili((end.x-start.x)/.026))
		for j in range(0 if i==0 else 1,n+1):
			var p:=start.lerp(end,float(j)/n)
			for k in SIDES+1:
				var u:=float(k)/SIDES
				var a:=lerpf(p.w,TAU-p.w,u) if head else TAU*(u-.5)
				st.set_uv(Vector2(u,(p.x-rows[0].x)/(rows[-1].x-rows[0].x)))
				st.add_vertex(hood(p,a,thin) if head else panel(p,a,thin,tent))
				if k>0 and ring>0:
					var b:=ring*(SIDES+1)+k
					for idx in [b-SIDES-2,b-1,b-SIDES-1,b-SIDES-1,b-1,b]:st.add_index(idx)
			ring+=1
	st.generate_normals()
	var result:=st.commit()
	meshes[key]=result
	return result

static func fit(piece:MeshInstance3D,thin:bool,head:bool,tent:bool,padding:float)->void:
	piece.mesh=shape(thin,head,tent)
	if not piece.material_override:
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://characters/rig/Rain.gdshader")
		mat.set_shader_parameter("hood",head)
		piece.material_override=mat
	piece.material_override.set_shader_parameter("thin",thin)
	if not head:piece.scale=Vector3(1.+padding*2.1,1.,1.+padding*3.7)
