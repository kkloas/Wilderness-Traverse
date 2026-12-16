from pathlib import Path
exec(Path(__file__).with_name("outfit.py").read_text(encoding="utf-8").split("for name,c,c2 in")[0])
s.render.resolution_x=1560
s.render.resolution_y=1200
s.cycles.samples=20
for l in s.objects:
    if l.type=='LIGHT':l.data.energy*=1.5
import random
random.seed(17)
def rounded(w,h,r,y):
    pts=[]
    for i,(x,z) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for j in range(24):
            a=(i+j/23)*pi/2
            pts.append(Vector(((w/2-r)*x+r*cos(a),y,(h/2-r)*z+r*sin(a))))
    return pts+[pts[0]]
def stitch(p,r=.011,c='9e9b7a',gap=.074):
    for a,d in zip(p,p[1:]):
        n=max(1,round((d-a).length/gap))
        for i in range(n):cord(c,[a.lerp(d,i/n),a.lerp(d,(i+.57)/n)],r)
def strap(x,z,w,h,c='444e40',y=-.69):
    box(c,(x,y,z),(w,.118,h),.048)
    for i in [-1,1]:stitch([Vector((x+i*(w/2-.042),y-.065,z+u*(h/2-.041))) for u in [-1,1]],.006)
    for j in range(int(h*28)):box('2b312a',(x,y-.059,z-h*.5+j/28),(.93*w,.006,.008),.002)
def clip(x,z,y=-.81):
    box(D,(x,y,z),(.51,.174,.656),.056)
    box('39413a',(x,y-.07,z),(.461,.124,.329),.045)
    for k in [-1,1]:
        box('0f1616',(x+k*.20,y-.144,z),(.081,.05,.166))
        box(G,(x,y-.08,z+k*.24),(.29,.065,.12))
    box('191e1b',(x,y-.127,z),(.19,.031,.23))
for i in [-1,1]:
    for k in [-1,1]:
        box('363d32',(4.19*i,0,1.365*k),(1.2,.92,2.45),.43)
        for u in [-1,1]:box(D,(i*4.53,-.36,k*1.53+u*.58),(1.06,.255,.312),.061)
        strap(i*4.51,k*1.426,.331,2.1,y=-.47)
        clip(i*4.51,k*1.57,-.57)
cord(D,[(-1.35,0,2.8),(-.88,0,3.57),(.88,0,3.57),(1.35,0,2.8)],.136)
box('393d31',(0,0,0),(8.99,1.225,6.69),.61)
cord('626348',rounded(8.57,6.29,.71,-.387),.268)
cord('293129',rounded(8.41,6.11,.65,-.595),.083)
stitch(rounded(8.51,6.23,.69,-.666))
cord(D,rounded(8.18,5.91,.51,-.64),.142)
stitch(rounded(8.18,5.91,.51,-.783),.031,'858378',.09)
cord('686b51',rounded(7.89,5.66,.413,-.638),.083)
cord('141c1b',rounded(7.77,5.52,.377,-.64),.061)
box('202725',(0,-.526,0),(7.826,.265,5.52),.131)
for i in [-1,1]:
    for x in [1.771,2.306,2.841]:
        strap(i*x,3.082,.349,.738,y=-.72)
    strap(i*2.7,-3.047,.353,.908,y=-.72)
    clip(i*2.7,-3.069,-.82)
    box('828678',(i*4.09,-.82,i*1.65),(.205,.123,.355))
    cord('c65727',[(i*4.09,-.89,i*1.65),(i*4.19,-.953,i*1.38),(i*4.164,-.913,i*.912),(i*4.306,-.933,i*.777)],.037)
box('424e41',(0,-.728,3.102),(2.89,.15,.496),.072)
for i in [-1,1]:stitch([Vector((x,-.806,3.102+i*.169)) for x in [-1.35,1.35]])
word('dcdbba',(0,-.811,3.09),'Q I N L I N G    /    0 3',.193)
box('282e28',(0,-.736,-3.095),(2.998,.153,.448),.031)
for i in range(7):box('545946',(-1.29+i*.43,-.837,-3.095),(.287,.12,.47))
for name,a in mats.items():
    for n in a.node_tree.nodes:
        if n.type=='BUMP':
            n.inputs['Strength'].default_value=.49
            n.inputs['Distance'].default_value=.035
cam.location=(0,-20,0);cam.rotation_euler=(pi/2,0,0);cam.data.ortho_scale=10.4
s.render.filepath=os.path.join(out,'ruck.png')
b.ops.render.render(write_still=True)
