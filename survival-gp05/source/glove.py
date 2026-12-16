"""Convert the CC0 para hand rig into four lightweight gloved grip morphs.
Only read the mesh, rest transforms and original skin weights. No auto-execution.
"""
from pathlib import Path
from mathutils import Vector
import bpy as b,numpy as np
BASE=Path(__file__).resolve().parents[1]
b.ops.wm.open_mainfile(filepath=str(BASE.parent/'.work'/'FPS ARMS RIG 1.blend'),load_ui=False,use_scripts=False)

h=next(o for o in b.context.scene.objects if o.type=="MESH")
a=h.find_armature()
w=np.array(a.matrix_world@a.data.bones["hand.R"].head_local)
def vec(x):return x/np.linalg.norm(x)
def joint(n):return np.array(a.matrix_world@a.data.bones[n+".R"].head_local)-w
F=vec(joint("f_middle.01"))
U=vec(joint("f_index.01")-joint("f_pinky.01"))
X=vec(np.cross(F,U))
U=np.cross(X,F)
basis=np.stack((X,U,-F))*.102

# Coordinates in metres: wrist origin, fingers forward, thumb on top.
def convert(v):return basis@(np.array(h.matrix_world@v.co)-w)
verts={v.index:convert(v) for v in h.data.vertices if (h.matrix_world@v.co).x>0}
ids=[i for i,p in verts.items() if p[2]<.052]
imap={i:j for j,i in enumerate(ids)}
faces=[[imap[i] for i in f.vertices] for f in h.data.polygons if all(i in imap for i in f.vertices)]
def xyz(p):return (p[0],-p[2],p[1])
def mkpose(kind):
    # Contact paths at the MCP, PIP, DIP and fingertip, in millimetres.
    tr={}
    for j,key in enumerate(['index','middle','ring','pinky','thumb']):
        name='thumb' if key=='thumb' else 'f_'+key
        bones=[a.data.bones[name+'.0'+str(i)+'.R'] for i in (1,2,3)]
        pts=[basis@(np.array(a.matrix_world@x.head_local)-w) for x in bones]+[basis@(np.array(a.matrix_world@bones[2].tail_local)-w)]
        if key=='thumb':
            target={
              'Bottle':[[-30,41,-28],[-66,53,-17],[-95,53,-23]],
              'Pole':[[-28,41,-49],[-58,42,-67],[-69,27,-89]],
              'Pinch':[[-30,47,-50],[-54,38,-71],[-66,23,-90]],
              'Pouch':[[-24,49,-40],[-55,57,-60],[-73,51,-76]]
            }[kind]
        else:
            y=[30,5,-19,-41][j]
            q=[0,0,4,12][j]
            target={
              'Bottle':[[-23,y,-139+q],[-49,y,-151+q],[-75,y,-149+q]],
              'Pole':[[-25,y,-126+q],[-51,y,-117+q],[-56,y,-91+q]],
              'Pinch':[[-19,y-8,-133+q],[-41,y-12,-127+q],[-62,y-14,-109+q]],
              'Pouch':[[-18,y-12,-134+q],[-43,y-16,-144+q],[-66,y-16,-143+q]]
            }[kind]
        prev=pts[0]
        for k,bo in enumerate(bones):
            d=pts[k+1]-pts[k]
            tgt=vec(np.array(target[k])*.001-prev)
            R=np.array(Vector(d).rotation_difference(Vector(tgt)).to_matrix())
            tr[bo.name]=(R,prev-R@pts[k])
            prev=prev+tgt*np.linalg.norm(d)
    pose=[]
    for i in ids:
        v=verts[i]
        p=v.copy()
        for g in h.data.vertices[i].groups:
            name=h.vertex_groups[g.group].name
            if name in tr:
                R,t=tr[name]
                p+=g.weight*(R@v+t-v)
        pose.append(xyz(p))
    return pose
poses={k:mkpose(k) for k in ['Bottle','Pole','Pinch','Pouch']}
b.ops.wm.read_factory_settings(use_empty=True)
mesh=b.data.meshes.new('Sewn glove')
mesh.from_pydata([xyz(verts[i]) for i in ids],[],faces)
mesh.update()
ob=b.data.objects.new('Glove',mesh)
b.context.collection.objects.link(ob)
ob.select_set(True)
b.context.view_layer.objects.active=ob
for p in mesh.polygons:p.use_smooth=True
ob.shape_key_add(name='Rest')
for name,positions in poses.items():
    key=ob.shape_key_add(name=name)
    for i,p in enumerate(positions):key.data[i].co=p
# A slightly padded shell, nylon back, rubber tips, seams on each phalanx.
attr=mesh.color_attributes.new(name='Glove',type='BYTE_COLOR',domain='POINT')
for j,i in enumerate(ids):
    x,y,z=verts[i]
    c=.72 if x<-.018 else 1.
    if z<-.17 or (y>.061 and z<-.092):c=.48
    if x>.006 and -.089<z<-.025:c=1.35
    if -.132<z<-.116:c*=.71
    attr.data[j].color=tuple(c*u for u in (.14,.162,.168))+(1.,)
b.ops.export_scene.gltf(filepath=str(BASE/'characters'/'rig'/'Grip.glb'),use_selection=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_morph=True,export_morph_normal=True,export_animations=False,export_yup=True)
print("DATA",len(ids),len(faces))
