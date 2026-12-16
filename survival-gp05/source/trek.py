"""Run in Blender with --background --factory-startup --disable-autoexec.
Input: CC0 Grab3D Hiker rigged GLB in ../../.work/grab05.glb.
Only the skin, a compact walk cycle and two maps are needed by the game.
"""
import bpy as b, bmesh, numpy as np, math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'characters'/'rig'
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(ROOT.parent/'.work'/'grab05.glb'))
arm=b.data.objects['Armature']
ob=b.data.objects['char1']
arm.animation_data.action=b.data.actions['walk']
arm.data.pose_position='REST'
b.context.view_layer.objects.active=ob
b.ops.object.select_all(action='DESELECT')
ob.select_set(True)
bm=bmesh.new()
bm.from_mesh(ob.data)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00015)
bm.to_mesh(ob.data)
bm.free()
dec=ob.modifiers.new('Mobile silhouette','DECIMATE')
dec.ratio=46000./len(ob.data.polygons)
b.ops.object.modifier_move_to_index(modifier=dec.name,index=0)
b.ops.object.modifier_apply(modifier=dec.name)
mesh=ob.data
def ease(t):
    x=max(0,min(1,t))
    return x*x*(3-2*x)
# Vertex channels select garment, gloves and pack for the runtime fabric shader.
attr=mesh.color_attributes.new(name='Zones',type='BYTE_COLOR',domain='POINT')
for v in mesh.vertices:
    x,y,z=(ob.matrix_world@v.co)[:]
    hand=ease((abs(x)-.43)/.04)*ease((.995-z)/.052)
    cloth=ease((z-.86)/.046)*(1-ease((z-1.46)/.045) if y<-.175 and abs(x)<.101 else 1-ease((z-1.567)/.025))
    pack=ease((y-.018)/.052)*ease((z-.966)/.05)
    attr.data[v.index].color=(cloth,hand,pack,1)
    if z>1.685 and abs(x)<.14 and y<.08:
        t=ease((z-1.685)/.038)
        v.co.x*=1-.13*t
        v.co.z-=max(0,z-1.694)*34.
        v.co.y+=(-.078-y)*t*19.
    if z>1.54 and z<1.635 and abs(x)<.112:
        v.co.y+=max(0,-y-.124)*ease((1.635-z)/.014)*32
    if hand>0:
        # Soft insulated mitt underneath the wrist. Bring the four fingers into a relaxed arc.
        curl=ease((.91-z)/.15)
        v.co.x-=math.copysign(4.1*curl,x)
        v.co.z+=curl*2.1
        v.co.y+=curl*.57
for p in mesh.polygons:p.use_smooth=True
mesh.update()
old=ob.data.materials[0]
mat=b.data.materials.new("Softshell")
mat.use_nodes=True
tree=mat.node_tree
p=tree.nodes.get("Principled BSDF")
p.inputs['Roughness'].default_value=.87
for name,side in [('rig_basecolor',1536),('rig_normal',1024)]:
    img=b.data.images[name]
    img.scale(side,side)
    img.pack()
    n=tree.nodes.new('ShaderNodeTexImage')
    n.image=img
    if name=='rig_normal':
        m=tree.nodes.new('ShaderNodeNormalMap')
        tree.links.new(n.outputs['Color'],m.inputs['Color'])
        tree.links.new(m.outputs['Normal'],p.inputs['Normal'])
    else:tree.links.new(n.outputs['Color'],p.inputs['Base Color'])
ob.data.materials[0]=mat
b.data.actions.remove(b.data.actions['run'])
b.context.scene.frame_start=0
b.context.scene.frame_end=24
arm.data.pose_position='POSE'
arm.select_set(True)
b.ops.export_scene.gltf(filepath=str(OUT/'Trek.glb'),use_selection=True,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=91,export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_animation_mode='ACTIVE_ACTIONS',export_frame_range=True,export_rest_position_armature=True,export_yup=True,export_tangents=True,export_optimize_animation_size=True)
print("DATA",len(mesh.polygons),len(mesh.vertices))
