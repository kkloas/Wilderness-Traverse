"""Art04 original model sheets. Run with Blender 5 in background mode."""
import bpy as b, math as m, os
from mathutils import Vector
from math import sin,cos,pi
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene
s.render.engine='CYCLES'
s.cycles.samples=12
s.cycles.use_denoising=True
s.render.film_transparent=True
s.render.resolution_x=s.render.resolution_y=384
s.render.resolution_percentage=100
s.world=b.data.worlds.new('Sky')
s.world.color=(.4,.46,.55)
s.view_settings.look="AgX - Medium High Contrast"
s.view_settings.exposure=.4
out=os.path.join(os.path.dirname(__file__),'../art')
D='181e22'; G='495852'; S='919c99'; O='e96c25'; T='c7a772'; W='faf4d9'; B='384d5b'; R='ba3521'; Y='fdb937'
mats={}
def mat(code):
    if code not in mats:
        a=b.data.materials.new(code)
        a.use_nodes=True
        p=a.node_tree.nodes.get('Principled BSDF')
        p.inputs['Base Color'].default_value=[(v/255.)**2.2 for v in bytes.fromhex(code)]+[1.]
        p.inputs['Roughness'].default_value=.57
        if code==S:
            p.inputs['Metallic'].default_value=.65
            p.inputs['Roughness'].default_value=.29
        n=a.node_tree.nodes.new('ShaderNodeTexNoise')
        n.inputs['Scale'].default_value=65
        bump=a.node_tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.18
        bump.inputs['Distance'].default_value=.012
        a.node_tree.links.new(n.outputs[0],bump.inputs['Height'])
        a.node_tree.links.new(bump.outputs[0],p.inputs['Normal'])
        mats[code]=a
    return mats[code]
def finish(c,r=0):
    o=b.context.object
    o.data.materials.append(mat(c))
    if r:
        a=o.modifiers.new('hem','BEVEL'); a.width=r; a.segments=4
        o.modifiers.new('normals','WEIGHTED_NORMAL')
    return o
def box(c,p,size,r=.02,a=0):
    b.ops.mesh.primitive_cube_add(size=1,location=p)
    o=b.context.object;o.dimensions=size
    b.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.y=a
    return finish(c,r)
def rod(c,p,q,r,rr=None):
    v=Vector(q)-Vector(p)
    b.ops.mesh.primitive_cone_add(vertices=40,radius1=r,radius2=r if rr==None else rr,depth=v.length,location=Vector(p)+v*.5)
    o=finish(c,r*.055)
    o.rotation_euler=v.to_track_quat('Z','Y').to_euler()
    return o
def cord(c,ps,r):
    cv=b.data.curves.new('cord','CURVE');cv.dimensions='3D';cv.bevel_depth=r;cv.bevel_resolution=3
    sp=cv.splines.new('POLY');sp.points.add(len(ps)-1)
    for p,xyz in zip(sp.points,ps):p.co=(*xyz,1)
    ob=b.data.objects.new('piping',cv);s.collection.objects.link(ob);cv.materials.append(mat(c))
def word(c,p,txt,size):
    b.ops.object.text_add(location=p,rotation=(pi/2,0,0))
    o=finish(c);o.data.body=txt;o.data.size=size;o.data.align_x='CENTER';o.data.align_y='CENTER';o.data.extrude=.003
def light(p,power,size,col):
    b.ops.object.light_add(type='AREA',location=p)
    o=b.context.object;o.data.energy=power;o.data.size=size;o.data.color=col;o.rotation_euler=(-Vector(p)).to_track_quat('-Z','Y').to_euler()
light((-3,-4,6),640,4,(1,.9,.79))
light((2,3,3),540,3,(.82,.9,1))
b.ops.object.camera_add()
cam=s.camera=b.context.object;cam.data.type='ORTHO'
def render(name,x=.38,z=.42):
    cam.location=(x*10,-10,z*10)
    cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
    b.context.view_layer.update()
    obs=[o for o in s.objects if o.type in ('MESH','CURVE','FONT')]
    pts=[cam.matrix_world.inverted() @ o.matrix_world @ Vector(p) for o in obs for p in o.bound_box]
    lo=Vector([min(p[i] for p in pts) for i in range(3)])
    hi=Vector([max(p[i] for p in pts) for i in range(3)])
    cam.data.ortho_scale=max((hi-lo).xy)*1.045
    cam.location+=cam.rotation_euler.to_matrix() @ Vector(((hi.x+lo.x)/2,(hi.y+lo.y)/2,0))
    s.render.filepath=os.path.join(out,name+'.png')
    b.ops.render.render(write_still=True)
    for o in obs:b.data.objects.remove(o,do_unlink=True)
def badge(x,y,z):
    box(D,(x,y,z),(.29,.025,.15))
    cord(W,[(x-.11,y-.018,z-.035),(x-.025,y-.018,z+.043),(x+.017,y-.018,z-.01),(x+.053,y-.018,z+.025),(x+.11,y-.018,z-.035)],.011)
for name,c,c2 in [('shell','cb5621','76321e'),('fleece','61715f','283734'),('down','3d6682','244155')]:
    puff=name=='down'
    box(c2,(0,0,0),(1.46,.61,1.94),.24)
    if puff:
        for i in range(7):box(c,(0,0,-.82+i*.28),(1.54,.72,.41),.193)
    else:box(c,(0,-.03,-.06),(1.48,.65,1.84),.21)
    box(c2,(0,0,-.94),(1.4,.65,.125),.047)
    if name!='fleece':
        box(c,(0,.14,1.04),(1.06,.75,.87),.36)
        box(D,(0,-.07,1.03),(.79,.52,.68),.26)
    box(c2,(0,-.05,.91),(.86,.63,.42),.15)
    for i in [-1,1]:
        box(c,(i*.89,0,.065),(.47,.56,1.96),.2,-.28*i)
        if puff:
            for j in range(6):box(c,(i*(1.086-j*.078),0,-.64+j*.27),(.51,.58,.41),.195,-.28*i)
        box(c2,(i*.718,0,.76),(.54,.59,.52),.2,-.28*i)
        box(D,(i*1.14,0,-.81),(.42,.5,.15),.06,-.28*i)
        rod(D,(i*.37,-.368,-.63),(i*.57,-.366,-.18),.024)
        box(Y,(i*.52,-.394,-.25),(.03,.025,.14))
    box(D,(0,-.38,0),(.059,.04,2.13))
    box(S,(0,-.404,.45),(.036,.036,1.17))
    box(Y,(.04,-.44,.93),(.047,.03,.26),.012,-.3)
    badge(.345,-.37,.52)
    render(name,.28,.21)
box(R,(0,0,0),(2.22,1,1.55),.24)
box(D,(0,0,0),(2.25,.123,1.59),.052)
box('da3926',(0,-.38,0),(2.12,.42,1.37),.195)
for i in [-1,1]:
    box('632c24',(i*.81,-.54,0),(.14,.16,1.29),.05)
    box(D,(i*.81,-.6,.024),(.19,.1,.32))
cord(D,[(-.49,0,.77),(-.41,0,.99),(.41,0,.99),(.49,0,.77)],.06)
for a in [0,pi/2]:box(W,(0,-.593,.1),(.24,.032,.77),.02,a)
word(W,(0,-.6,-.419),'FIRST AID',.137)
render('first_aid')
for z,r,t,h,c in [(-1,.51,.51,.13,S),(-.9,.507,.51,1.36,'3a8492'),(.46,.51,.36,.23,'3a8492'),(.69,.36,.36,.09,S),(.78,.41,.41,.23,D),(.82,.42,.42,.04,O)]:
    rod(c,(0,0,z),(0,0,z+h),r,t)
for i in range(5):box(W,(-.28,-.419,-.65+i*.19),(.106,.018,.02))
word(W,(.05,-.52,-.017),'H2O',.195)
cord(D,[(.22,0,.91),(.58,0,1.13),(.72,0,.91),(.49,0,.71),(.35,0,.71)],.05)
render('water',.27,.31)
for name,c,r in [('pad','748065',.356),('sleeping_bag','a34623',.59)]:
    rod(c,(-1,0,0),(1,0,0),r)
    if name=='pad':
        cord(D,[(1.01,t*.023*sin(t),t*.023*cos(t)) for t in [j*.1 for j in range(150)]],.012)
    else:
        for i in [-1,1]:
            rod(c,(i*.95,0,0),(i*1.079,0,0),r,r*.73)
            rod(D,(i*1.08,0,0),(i*1.09,0,0),.13)
        badge(0,-r,0)
    for i in [-1,1]:
        rod(D,(i*.59,0,0),(i*.72,0,0),r+.02)
        box(G,(i*.65,-r,0),(.186,.108,.28))
        box(D,(i*.65,-r-.063,0),(.104,.03,.176))
    render(name,.7,.38)
for name,c,txt in [('bar','e48521','ENERGY'),('biscuit',T,'RATIONS')]:
    h=.7 if name=='bar' else 1.38
    box(c,(0,0,0),(2.1,.45,h),.125)
    for i in [-1,1]:
        box(D,(i*1.07,0,0),(.24,.12,h))
        for j in range(4):box(G,(i*(.99+j*.055),-.062,0),(.02,.018,h))
    box(D,(0,-.224,.08),(1.41,.02,.366))
    word(W,(0,-.24,.08),txt,.259)
    word(D,(0,-.24,-.193),'TRAIL   /   03',.089)
    render(name,.4,.61)
box('b2bab2',(0,0,0),(1.37,.46,2.21),.145)
box(D,(0,0,1.075),(1.27,.41,.13),.047)
for i in [-1,1]:box(S,(i*.288,0,1.144),(.366,.142,.018))
for i in range(4):box('8df7c3',(-.4+i*.104,-.243,.797),(.054,.01,.034))
word(D,(0,-.244,0),'// POWER',.215)
render('power_bank')
box('b4ab98',(0,0,0),(1.76,.58,1.56),.135)
for j in range(7):box(S,(0,0,-.7+j*.234),(1.784,.6,.188),.083)
box(O,(0,0,0),(.94,.647,1.625),.059)
word(D,(0,-.336,0),'THERMAL',.167)
badge(0,-.334,.42)
render('blanket')
for i in range(3):
    x=(i-1)*.737
    box(W,(x,0,i*.031),(.742,1.75,.045),.01)
    for j in range(7):cord('998964',[(x-.34+k*.033,-.726+j*.212+.117*sin(k*.3+i+cos(j)),.03+i*.031) for k in range(22)],.006)
    cord(R,[(x-.35+k*.034,.45*sin((i*21+k)*.19),.045+i*.031) for k in range(22)],.023)
for c,r,z in [(D,.57,.22),(S,.518,.25),(D,.46,.28)]:
    rod(c,(.672,-.663,.1),(.672,-.663,z),r)
for j in range(16):
    x,y=sin(j*pi/8),cos(j*pi/8)
    rod(W,(.672+x*.34,-.663+y*.34,.29),(.672+x*.433,-.663+y*.433,.29),.011)
for i in [-1,1]:rod(R if i==1 else W,(.672,-.663,.32),(.672+.1*i,-.663+.34*i,.32),.089,0)
render('paper_map',-.25,1.74)
cord(D,[(1.04*sin(i*pi/28),.83*cos(i*pi/28),z) for z in [0] for i in range(57)],.156)
cord(O,[(1.2*sin(i*pi/28),.97*cos(i*pi/28),0) for i in range(57)],.026)
box('292f30',(0,-.86,0),(1.31,.63,.77),.166)
box(O,(0,-1.02,.35),(.39,.24,.112),.053)
for i,c,r in [(0,S,.32),(1,D,.281),(2,S,.237),(3,W,.165)]:
    rod(c,(-.19,-1.12,0),(-.19,-1.21-i*.051,0),r)
for i in range(3):box(W,(.32,-1.18,.131-i*.13),(.15,.031,.081))
render('headlamp',.49,.531)
for i in [-1,1]:
    def pt(t):return (t*.69+i*.203,i*.06,t-.14*i)
    for start,end,r,c in [(-1.3,1.1,.037,D),(-.85,-.81,.129,D),(-.43,.542,.047,O),(-.41,-.28,.063,D),(.51,1.26,.091,T),(.481,.62,.109,D),(1.21,1.29,.123,D)]:
        rod(c,pt(start),pt(end),r)
    x,y,z=pt(1.25)
    cord(D,[(x+.188*sin(j*pi/20),y+.27-.27*cos(j*pi/20),z-.4+.4*cos(j*pi/20)) for j in range(41)],.029)
render('poles',-.32,.34)
def tent(t,y,extra=0):
    return (1.23*sin(t)*(1+extra),y,1.39*cos(t)-.5+extra)
def panel(c,verts):
    a=b.data.meshes.new('fabric')
    a.from_pydata(verts,[],[[0,1,2,3]])
    o=b.data.objects.new('fly',a);o.data.materials.append(mat(c));s.collection.objects.link(o)
for i in range(36):
    t=-pi/2+i*pi/36;u=t+pi/36
    a=tent(t,-.86);q=tent(u,-.86)
    panel('ce5616' if 3<i<32 else D,[a,q,tent(u,1),tent(t,1)])
    panel('35261d' if 11<i<24 else O,[a,q,(q[0],-.86,-.5),(a[0],-.86,-.5)])
for i in [-1,1]:
    cord(D,[tent(t/36*pi-pi/2,i*(t/36*1.84-.86),.023) for t in range(37)],.032)
    cord(T,[tent(i*.78,-.86),(i*1.52,-1.54,-.5)],.012)
cord(Y,[tent(t/36*pi-pi/2,-.88,.012) for t in range(37)],.026)
box(D,(0,0,-.495),(2.49,2,.137))
render('tent',-.74,.46)
