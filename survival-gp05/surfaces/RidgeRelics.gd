extends "res://surfaces/DryStone.gd"

# Artist coordinates face the path. No terrain edits or invisible entrance planes.
var site:=StaticBody3D.new()
var stage:Node3D

func place(level:Node3D,label:String,p:Vector2,yaw:float)->void:
	stage=level
	site.name=label
	site.transform=Transform3D(Basis(Vector3.UP,yaw),level.at(p))
	level.add_child(site)

func bed(x:float,z:float)->float:
	var q:=site.transform*Vector3(x,0.,z)
	return stage.ground_y(Vector2(q.x,q.z))-site.position.y

func solid(center:Vector3,dim:Vector3,angle:=0.,scramble:=false)->void:
	var node:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=dim
	node.shape=shape
	if scramble:node.set_meta("scramble",true)
	node.transform=Transform3D(Basis(Vector3.UP,angle),center)
	site.add_child(node)

func apron(center:Vector2,spread:Vector2,count:int,limit:float)->void:
	for i in count:
		var p:=center+Vector2.from_angle(rng.randf()*TAU)*spread*sqrt(rng.randf())
		var size:=.072+limit*pow(rng.randf(),2.1)
		stone(Vector3(p.x,bed(p.x,p.y),p.y),Vector3(size,size*rng.randf_range(.32,.87),size*.77),
			rng.randf()*PI,rng.randf_range(.84,1.73),rng.randf_range(-.5,.5),rng.randf_range(-.5,.5))

# One irregular course of hand-laid spalls. Vary the bond at every lift.
func row(a:Vector3,b:Vector3,rise:float,thick:float,count:int,tone:=1.,cover:=1.)->void:
	var dir:=a.direction_to(b)
	var yaw:=-atan2(dir.z,dir.x)
	var front:=Vector3(-dir.z,0.,dir.x)
	var last:=0.
	for i in count:
		var end:=(i+1.+rng.randf_range(-.21,.21))/count if i<count-1 else 1.
		var length:=(end-last)*a.distance_to(b)
		var center:=a.lerp(b,(last+end)*.5)+front*rng.randf_range(-.088,.088)
		var span:=Vector3(length*1.052,rise*rng.randf_range(.94,1.36),thick*rng.randf_range(.74,1.21))
		var roll:=atan2(b.y-a.y,a.distance_to(b))+rng.randf_range(-.31,.31)
		stone(center,span,yaw+rng.randf_range(-.27,.27),tone*rng.randf_range(.69,1.37),roll,rng.randf_range(-.13,.13),cover,.30)
		if i>0 and rng.randf()<.49:
			var shim:=a.lerp(b,last)+front*thick*.43-Vector3.UP*rise*.41
			stone(shim,Vector3(length*.52,rise*.54,thick*.36),yaw,tone*.78,roll*.52,.02,cover)
		last=end

func ruin(level:Node3D,p:Vector2)->void:
	place(level,"BrokenEnclosure",p,-.67)
	var axis:=site.basis.x
	level.highland.terrain.set_shader_parameter("enclosure",Vector4(p.x,p.y,axis.x,axis.z))
	# The back follows the natural rise of the shoulder. The east return
	# has fallen out into the grass, leaving a wide breach at the front.
	var foot:=bed(0.,-1.03)
	for i in 7:
		var y:=foot-.12+i*.203
		# The middle of the back wall has sunk. One end still bears on the
		# timber, leaving oblique beds and a pocket of wedged fragments.
		var dip:=Vector3(.21+.14*sin(i*2.3),y-.053-i*.024,-1.03+.043*sin(i*3.1))
		row(Vector3(-1.62,y-.075,-1.07),dip,.212,.54,4 if i%2 else 3,1.24)
		if i<6:row(dip,Vector3(1.54,y+.035+.074*sin(i*1.2),-1.17+.027*i),.212,.54,3 if i%2 else 4,1.18)
	stone(Vector3(.68,foot+1.047,-1.11),Vector3(.67,.23,.46),.29,1.41,-.36)
	stone(Vector3(1.11,foot+1.142,-1.13),Vector3(.51,.29,.52),.14,1.07,.1)
	solid(Vector3(0.,foot+.45,-1.1),Vector3(3.29,1.51,.48))
	for side in [-1.,1.]:
		var x:float=side*1.48
		var front:=bed(x,.96)
		for i in (7 if side<0 else 6):
			var end:=1.12-.31*maxi(0,i-2) if side>0 else 1.1-.115*i
			var height:=i*.201-.12+.034*sin(side*2.8+i*1.8)
			row(Vector3(x,foot+height,-.96),Vector3(x+.08*sin(i),lerpf(foot,front,(end+.96)/2.)+height,end),
				.201,.55,ceili((end+.96)/.51),1.31)
		solid(Vector3(x,(foot+front)*.5+.43,-.21),Vector3(.48,1.38,1.61))
	# A buttress of weathered blocks leans back against the left return.
	var buttress:=bed(-1.39,1.23)
	var y:=buttress-.1
	for i in 9:
		var w:=.95-.078*i+.072*cos(i*2.4)
		var h:=.248-.014*i+rng.randf_range(-.034,.04)
		stone(Vector3(-1.31-.022*i+.068*sin(1.88*i),y+h*.49,1.18-.036*i),Vector3(w,h*1.14,w*.78),.28*sin(i),1.48+.48*sin(3.8*i),.33*sin(i*2.),.084)
		y+=h
	solid(Vector3(-1.4,buttress+.58,1.08),Vector3(.57,1.49,.54))
	cloth(Vector3(-1.47,buttress+.59,1.49),.188,.432,.23)
	cloth(Vector3(-1.29,y-.387,1.05),.048,.135,.89)
	for i in 5:
		var px:=1.52+.034*i
		stone(Vector3(px,bed(px,1.05)+.02+i*.155,.99-.05*i),Vector3(.71-.055*i,.19,.54),-.29*i,1.36,.09*i)
	solid(Vector3(1.58,bed(1.56,.89)+.26,.91),Vector3(.49,.77,.57))
	var line:=PackedVector3Array()
	for j in 31:
		var t:=PI*j/30.
		line.append(Vector3(.11-1.39*cos(t)-.071*sin(2.*t),.69+1.66*sin(t)+.042*sin(3.*t)-.095*sin(2.*t),.21-.34*sin(t)+.19*cos(t)))
	tube(line,.008,Color(.045,.03,.023))
	tube(PackedVector3Array([Vector3(1.12,.26,-.79),Vector3(1.42,1.46,-.82),Vector3(1.55,1.81,-.84)]),.086,Color(.128,.084,.052),true)
	tube(PackedVector3Array([Vector3(1.39,.51,-.77),Vector3(1.48,1.69,-.73)]),.041,Color(.15,.103,.064),true)
	# A leaning end stone, rubble packing and a slab knocked off the crown.
	stone(Vector3(-1.92,bed(-1.92,.97)+.265,1.1),Vector3(.87,.21,.61),.03,1.51,1.19)
	stone(Vector3(.96,bed(.96,-.76)+.59,-.7),Vector3(1.03,.21,.58),.19,1.19,1.16)
	stone(Vector3(1.28,bed(1.28,.62)+.68,.62),Vector3(.92,.22,.6),-.18,1.72,-.7)
	# A short slab inside the breach and fallen stones, not a paved floor.
	var table:=bed(-.29,-.45)
	stone(Vector3(-.32,table+.11,-.44),Vector3(.89,.47,.51),.39,.9,-.1)
	stone(Vector3(-.34,table+.408,-.39),Vector3(1.28,.16,.69),-.34,1.58,.048)
	# A small offering on the slab, weathered cap and a faded band.
	var token:=Vector3(-.28,table+.473,-.29)
	tube(PackedVector3Array([token,token+Vector3.UP*.139]),.039,Color(.17,.113,.046))
	tube(PackedVector3Array([token+Vector3.UP*.131,token+Vector3.UP*.204]),.018,Color(.295,.242,.16))
	tube(PackedVector3Array([token+Vector3.UP*.044,token+Vector3.UP*.105]),.041,Color(.56,.021,.013))
	tube(PackedVector3Array([token+Vector3.UP*.201,token+Vector3.UP*.224]),.023,Color(.56,.49,.38))
	for i in 3:
		var x:=1.29+.034*i
		tube(PackedVector3Array([Vector3(x,bed(x,1.6)-.015,1.6),Vector3(x+.021*i,bed(x,1.6)+.2+.044*i,1.6)]),.008,Color(.48,.063,.029))
	apron(Vector2(-1.4,.45),Vector2(1.42,1.65),37,.64)
	apron(Vector2(1.85,.08),Vector2(1.17,1.72),47,.62)
	apron(Vector2(.63,.64),Vector2(.83,1.46),21,.29)
	apron(Vector2(-.42,-.35),Vector2(.89,.61),25,.32)
	stone(Vector3(-.83,table+.19,-.11),Vector3(.75,.22,.33),-.57,1.38,-.62)
	stone(Vector3(-.07,table+.094,-.04),Vector3(.48,.22,.42),.48,1.53,.27)
	# Tilted spalls bridge gaps in the sunk courses. Broken capstones sit
	# behind the front edge so the gap remains walkable from either side.
	stone(Vector3(-.43,foot+.76,-.806),Vector3(.68,.157,.29),.24,.98,-.81)
	stone(Vector3(.18,foot+.56,-.77),Vector3(.55,.11,.22),.12,1.42,.48)
	stone(Vector3(.31,foot+.99,-1.03),Vector3(.53,.24,.43),.17,1.64,-.46)
	stone(Vector3(1.36,bed(1.36,.06)+1.0,.13),Vector3(.91,.174,.52),-.29,1.56,-.22)
	stone(Vector3(1.37,bed(1.37,.06)+1.155,.15),Vector3(.65,.164,.52),-.36,1.31,-.13)
	# A pale bottle and a small ochre cup in the grass at the open end.
	var flask:=Vector3(-.31,bed(-.31,1.12)-.012,1.12)
	tube(PackedVector3Array([flask,flask+Vector3.UP*.169]),.04,Color(.19,.181,.163))
	tube(PackedVector3Array([flask+Vector3.UP*.16,flask+Vector3.UP*.187]),.032,Color(.28,.261,.225))
	tube(PackedVector3Array([flask+Vector3.UP*.18,flask+Vector3.UP*.227]),.019,Color(.155,.151,.144))
	tube(PackedVector3Array([flask+Vector3.UP*.048,flask+Vector3.UP*.125]),.041,Color(.48,.46,.42))
	tube(PackedVector3Array([flask+Vector3.UP*.222,flask+Vector3.UP*.244]),.023,Color(.34,.32,.29))
	var cup:=Vector3(.39,bed(.39,.72)-.015,.72)
	tube(PackedVector3Array([cup,cup+Vector3.UP*.074]),.048,Color(.304,.186,.035))
	tube(PackedVector3Array([cup+Vector3.UP*.063,cup+Vector3.UP*.076]),.052,Color(.51,.34,.076))
	tube(PackedVector3Array([cup+Vector3.UP*.075,cup+Vector3.UP*.077]),.044,Color(.057,.029,.019))
	finish(site,"DryWalls").set_instance_shader_parameter("relic",1.)

func alcove(level:Node3D,p:Vector2,facing:Vector2)->void:
	place(level,"GraniteAlcove",p,atan2(facing.x,facing.y))
	# The fracture dips toward the recess on the left and runs out under
	# the projecting right cap. The small masonry is recessed behind the lip.
	# x, y, z, width, height, depth, yaw, bed angle, value
	for block in [
		[-4.8,.28,.37,3.1,2.23,3.62,.18,.17,1.23],
		[-4.15,1.51,.29,2.67,1.36,3.06,-.23,.16,1.52],
		[-3.54,2.38,.23,2.4,.66,2.72,-.063,.15,1.47],
		[-2.14,.53,.06,3.65,2.54,3.21,.07,.18,1.31],
		[-1.98,1.92,.15,3.16,1.43,2.66,-.08,.28,1.67],
		[-2.09,2.83,.29,3.33,.88,2.46,.11,.17,1.55],
		[-1.65,3.44,.19,3.06,.63,2.66,-.09,.11,1.46],
		[-1.78,4.09,-.17,3.17,.99,3.16,-.027,.09,1.7],
		[-1.64,4.76,-.12,3.18,.71,3.09,.12,-.12,1.76],
		[-2.55,5.15,.04,1.95,.185,2.82,.12,-.21,1.54],
		[-1.08,3.49,1.48,1.02,.65,.66,.19,-.29,1.96],
		[1.85,.34,.01,3.73,2.06,3.17,.037,-.17,1.48],
		[2.25,1.96,.21,2.82,2.17,3.31,-.027,.03,1.68],
		[1.66,3.23,.15,3.87,.74,3.79,.05,.058,1.47],
		[1.81,3.87,.14,4.03,.71,3.56,-.087,.046,1.58],
		[1.52,4.44,-.27,3.56,.71,3.68,.05,.021,1.85],
		[2.06,3.86,1.66,1.49,.74,.68,.12,-.21,1.46],
		[3.96,.21,.35,1.73,1.41,2.76,.24,-.29,1.2],
		[4.4,.95,-.23,2.41,.69,2.74,.29,.21,1.53],
		[-1.82,.247,2.04,3.56,2.09,1.84,-.18,-.045,1.61],
		[-4.01,-.04,2.38,2.76,1.97,1.8,-.32,-.24,1.37]]:
		stone(Vector3(block[0],block[1],block[2]),Vector3(block[3],block[4],block[5]),block[6],block[8]*1.19,block[7],.037,1.,.64 if block[4]>1.45 else .51)
	stone(Vector3(.11,.31,1.82),Vector3(1.26,1.35,.86),-.1,1.19,-.05)
	solid(Vector3(-2.1,1.97,.0),Vector3(2.76,5.48,2.59))
	solid(Vector3(-4.,.74,.56),Vector3(2.7,2.82,2.25))
	solid(Vector3(-3.44,.34,2.22),Vector3(3.12,1.03,1.37),-.27,true)
	solid(Vector3(-1.51,.42,2.16),Vector3(2.5,1.53,1.42),-.17,true)
	solid(Vector3(2.13,1.75,.0),Vector3(2.88,4.89,2.98))
	solid(Vector3(3.95,.34,.1),Vector3(1.56,1.67,2.08))
	# Returns behind the jambs, a deeply shaded back and an actual soffit.
	stone(Vector3(.14,2.,-.94),Vector3(2.19,3.8,1.46),0.,.19,0.,0.,0.,.27)
	stone(Vector3(.16,1.65,.045),Vector3(1.32,1.7,.37),0.,.095,0.,0.,0.,.24)
	stone(Vector3(.16,2.68,.22),Vector3(1.97,.85,2.32),0.,.4,.03,0.,0.)
	solid(Vector3(.15,2.,-.08),Vector3(1.51,4.6,.8))
	# Retaining wall under the lip. Face stones bed on the large lower tor.
	for i in 6:
		var x:=.05+.1*sin(i)
		row(Vector3(x,-.04+i*.187,1.99),Vector3(1.91,.03+i*.183,1.9),.187,.56,5+i%3,1.14,.38)
	stone(Vector3(.51,1.125,1.6),Vector3(2.12,.286,1.59),.03,1.51,-.03)
	solid(Vector3(.74,.46,1.39),Vector3(1.86,1.44,1.56))
	for side in [-1.,1.]:
		var x:float=.12+side*.534
		for i in 6:
			var stone_x:float=x+.018*sin(i*3.6)-.006*i*side
			stone(Vector3(stone_x,1.32+i*.147,1.24),Vector3(.275,.169,1.18),.022*sin(1.43*i),1.27+.33*cos(4.*i+side),.039*sin(i),.012,.08,.24)
		solid(Vector3(x,1.72,1.14),Vector3(.228,1.03,1.15))
	stone(Vector3(.12,2.178,1.19),Vector3(1.55,.195,1.49),.03,1.31,-.054,-.018,.07,.28)
	stone(Vector3(.11,2.312,1.29),Vector3(1.68,.144,1.56),-.06,1.49,-.036,.027,.32,.36)
	for j in 3:
		row(Vector3(-.64,2.396+.074*j,1.72-.23*j),Vector3(.79,2.38+.074*j,1.72-.23*j),.082,.54,4+j,1.18,.42)
	solid(Vector3(.13,2.46,.81),Vector3(1.48,.78,1.88))
	apron(Vector2(3.5,1.84),Vector2(2.36,1.45),59,.96)
	apron(Vector2(-3.29,2.61),Vector2(2.24,1.09),70,.97)
	apron(Vector2(.54,2.35),Vector2(1.44,.65),38,.47)
	# Recessed threshold and flakes caught along the darker inner return.
	stone(Vector3(.09,1.16,.58),Vector3(1.23,.22,.94),.07,.28,.02,0.,0.)
	stone(Vector3(.02,1.286,.74),Vector3(.42,.12,.33),.09,.22,-.09,0.,0.)
	stone(Vector3(.46,1.376,.48),Vector3(.35,.29,.39),.43,.16,-.31,0.,0.)
	stone(Vector3(-.27,1.49,.59),Vector3(.27,.55,.59),.25,.24,.12,0.,0.)
	# Mineral sheets part along the natural dip. The shelter is built into
	# the joint, so only the stones at its mouth are dressed.
	stone(Vector3(-1.92,1.58,1.485),Vector3(2.94,.49,.97),.11,1.73,.31,.06)
	stone(Vector3(-1.99,2.325,1.46),Vector3(2.82,.96,1.05),.13,2.01,.29,-.04)
	stone(Vector3(-1.36,3.53,1.64),Vector3(1.64,.54,.96),-.09,1.92,-.24,-.16,1.,.74)
	stone(Vector3(1.11,3.12,1.84),Vector3(1.97,.47,.81),.23,1.68,.042)
	stone(Vector3(2.74,3.11,1.57),Vector3(1.43,.42,1.11),-.09,1.82,.18)
	stone(Vector3(1.19,.19,2.09),Vector3(.96,.265,.65),-.37,1.46,-.32)
	stone(Vector3(1.37,.26,2.38),Vector3(1.13,.19,.61),.17,1.78,-.54)
	# Thin exfoliating lips in front of the two cap rocks, with smaller
	# chocks wedged into the open joints and a darker recess underneath.
	stone(Vector3(-2.37,4.94,1.04),Vector3(1.84,.139,1.19),.15,1.86,-.17,.05)
	stone(Vector3(-1.87,3.015,1.56),Vector3(2.17,.31,.95),.12,1.86,.084,-.05)
	stone(Vector3(-2.09,3.31,1.54),Vector3(.93,.36,.96),.21,1.43,-.11)
	stone(Vector3(-.64,3.042,1.4),Vector3(.85,.27,.75),-.17,1.28,.24)
	stone(Vector3(1.59,4.42,1.34),Vector3(3.11,.5,1.18),-.04,1.93,-.035,.012)
	stone(Vector3(2.91,4.147,1.54),Vector3(.76,.175,.68),-.31,1.54,.15)
	stone(Vector3(1.3,2.84,1.3),Vector3(1.53,.23,.88),.06,.57,.12)
	stone(Vector3(.94,2.62,1.57),Vector3(.48,.37,.44),-.07,.96,.18)
	# Courses of the low lintel recede towards the joint. Broken roofing
	# flakes catch light above the dark, human-scale opening.
	for i in 5:
		var x:=-.486+.295*i
		stone(Vector3(x,2.484-.046*x+.01*sin(i),1.88),Vector3(.39,.066,.544),
			.043*sin(i),1.87-.33*cos(1.6*i),-.105,.19,.36,.31)
	# Fallen chips at ground level pin the front slabs into the grass.
	apron(Vector2(-2.06,3.04),Vector2(1.5,.46),34,.31)
	apron(Vector2(2.42,2.01),Vector2(.91,.47),27,.29)
	finish(site,"SplitGranite").set_instance_shader_parameter("relic",2.)
