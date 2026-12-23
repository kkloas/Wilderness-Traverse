extends RefCounted

# A single indexed surface per deployed item. Sample the ground only on placement.
const COLS:=20
const ROWS:=48
static var foil_normal:ImageTexture

# Keep the small foil crinkles stable at a distance with filtered normals.
static func foil_detail()->ImageTexture:
	if not foil_normal:
		var noise:=FastNoiseLite.new()
		noise.seed=1921
		noise.frequency=.058
		noise.fractal_type=FastNoiseLite.FRACTAL_RIDGED
		noise.fractal_octaves=4
		var height:=noise.get_image(256,640)
		height.bump_map_to_normal_map(1.8)
		height.generate_mipmaps(true)
		foil_normal=ImageTexture.create_from_image(height)
	return foil_normal

static func lay(root:Node3D,world:Node,active:Dictionary,in_tent:bool)->void:
	var padded:=active.has("pad")
	var bag:=active.has("sleeping_bag")
	var surface:=SurfaceTool.new()
	for id:String in ["pad","sleeping_bag","blanket"]:
		if not active.has(id):continue
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=.86
		var base:=Color("43766a")
		var width:=.38
		var length:=1.92
		var offset:=0.
		var lift:=.012
		var cols:=COLS
		var rows:=ROWS
		if id!="pad" and padded:lift+=.037
		if id=="sleeping_bag":
			base=Color("c76230")
			width=.35
			length=1.84
		elif id=="blanket":
			base=Color("d9dcd8")
			mat.metallic=.72
			mat.roughness=.27
			mat.normal_enabled=true
			mat.normal_scale=1.75
			mat.normal_texture=foil_detail()
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			cols=56
			rows=144
			width=.33
			length=1.72
			if bag:
				# Fold the foil across the lower panels, leaving the hood open.
				length=.67
				width=.245
				cols=40
				rows=56
				offset=-.32
				lift+=.12
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in rows+1:
			var t:=float(row)/rows
			var z:=offset+length*(t-.5)
			var radius:=width
			if id=="sleeping_bag":
				radius*=.66+.34*smoothstep(0.,.68,t)-.20*smoothstep(.84,1.,t)
				radius*=.84+.16*smoothstep(0.,.07,minf(t,1.-t))
			var floor_l:=0.
			var floor_r:=0.
			if not in_tent:
				var l:=root.to_global(Vector3(-.38,0,z))
				var r:=root.to_global(Vector3(.38,0,z))
				floor_l=world.ground_y(Vector2(l.x,l.z))-root.global_position.y
				floor_r=world.ground_y(Vector2(r.x,r.z))-root.global_position.y
			for col in cols+1:
				var u:=float(col)/cols
				var x:=u*2.-1.
				var rim:=minf(1.-absf(x),minf(t,1.-t)*4.)
				var rise:=0.
				var cloth:=base
				if id=="pad":
					var ridge:=.5+.5*cos(t*TAU*16.)
					rise=.022+.008*ridge
					cloth=base.lightened(.13*ridge)
				elif id=="sleeping_bag":
					var quilt:=sin(PI*12.*t)
					var opening:=Vector2(x*1.42,(t-.875)*9.7).length()
					rise=.064+.031*quilt*quilt+.019*(1.-x*x)
					cloth=base.darkened(.18*(1.-quilt*quilt))
					if opening<1.2:
						rise=.061+.052*smoothstep(.6,1.1,opening)
						cloth=Color("393d3c") if opening<1. else Color("693926")
					elif col==2:cloth=Color("41332a")
				else:
					# Keep the spacing of the original packing folds when laid over a bag.
					var uv:=Vector2(u*width/.33,t*length/1.72)
					var fold_x:=sin(uv.x*PI*4.+.14*sin(37.*uv.y))
					var fold_z:=sin(uv.y*PI*8.+.17*sin(14.*uv.x))
					var crease:=minf(absf(fold_x),absf(fold_z))
					rise=.012+.005*crease+.003*fold_x*fold_z
					cloth=base.darkened(.065*(1.-smoothstep(0.,.28,crease)))
					surface.set_uv(uv)
				if rim<.025:cloth=base.darkened(.52)
				var y:=lerpf(floor_l,floor_r,.5+x*radius/.76)+lift+rise*smoothstep(-.02,.17,rim)
				surface.set_color(cloth)
				surface.add_vertex(Vector3(x*radius,y,z))
				if row and col:
					var k:=row*(cols+1)+col
					for idx in [k-cols-2,k-cols-1,k-1,k-cols-1,k,k-1]:surface.add_index(idx)
		surface.generate_normals()
		if id=="blanket":surface.generate_tangents()
		var part:=MeshInstance3D.new()
		part.name=id
		part.mesh=surface.commit()
		part.material_override=mat
		root.add_child(part)
