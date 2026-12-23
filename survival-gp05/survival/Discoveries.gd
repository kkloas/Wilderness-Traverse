extends RefCounted

const Stonework=preload("res://surfaces/DryStone.gd")

const H=preload("res://characters/Hiker.gd")
const Prop=preload("res://characters/Prop.gd")
const SpotArt=preload("res://survival/SpotArt.gd")
const LETTERS={
	"log":["别信论坛那条'有腿就行'的野路.","我刚从上面滑下来, 鞋里全是土.","老老实实走橙标."],
	"fir":["我负责临时起意, 他负责经验不足.","走到这腿已经不是自己的了, 决定原路下撤吃火锅.","半包榨菜留给有缘人."],
	"wind":["风口下面乱石坡没路标! 别直着往下冲.","蹲着横切慢慢蹭. 上面云压下来了, 真冷."],
	"grove":["刚才歇脚扔了块干粮在草边, 回头一看,","林子边那头大羚牛正盯着我...","离它们远点, 别敲登山杖."],
	"pale":["雾散的那十秒钟看清了两条来路.","天脊上手机掉电极快, 暖宝宝别全贴腰上,","留一片救手机."],
	"camp":["水洼子风小点. 半山腰连根烤肠都没有,","谁爱当强驴谁当, 前面岔口我就下撤了.","祝后面的人平安出山."],
	"lee":["帐杆被昨夜横风压弯, 气罐见底.","已轻装趁天亮向下撤岔口转移.","剩的物资留给路过的人."]
}
var sim:Variant
var sites:Array[Dictionary]=[]
var piles:Array[Dictionary]=[]
var spots:Array[Dictionary]=[]
var card:=""
var found:=""
var opened_at:=Vector3.ZERO
var tent:Node3D
var flutter:=0.

func _init(owner_node:Node)->void:
	sim=owner_node

func enter()->void:
	sites.clear()
	piles.clear()
	spots.clear()
	card=""
	tent=null
	var w:Variant=sim.scene
	match sim.chapter_id:
		1:
			note("log",w.FORK_A+Vector2(2.4,.25))
			note("fir",w.CAMP+Vector2(-2.5,1.6))
			# Practice on a fallen trunk beside the fork, outside both routes.
			var p:Vector2=w.FORK_A+Vector2(5.,-.8)
			var log_root:=Node3D.new()
			w.add_child(log_root)
			log_root.position=w.at(p,.27)
			var bark:=preload("res://Crossing.gd").wood(true,.47)
			var wood:=H.mat(Color("b59b6b"))
			H.bar(log_root,bark,Vector3.LEFT*1.58,Vector3.RIGHT*1.58,.346,.31)
			for side in [-1.,1.]:
				H.bar(log_root,wood,Vector3.RIGHT*1.58*side,Vector3.RIGHT*1.59*side,.28)
				H.bar(log_root,bark,Vector3(side,0.,0.),Vector3(side*1.21,.45,-.26),.066,.031)
			w.hit_box(log_root.position,Vector3(3.14,.62,.62))
			w.support.get_child(-1).set_meta("scramble",true)
			lnt_trash("ch01_entry",Vector2(2.4,34.))
			spring("ch01_creek",Vector2(23.3,-82.))
			berry("ch01_berry_low",Vector2(87.6,-129.))
			mushroom("ch01_shroom_1",Vector2(106.5,-96.))
			stash("ch01_stash_mid",Vector2(94.8,-45.),["hotpot","instant_noodles","watermelon","cola","redbull","warmer"])
			berry("ch01_berry_high",Vector2(125.4,30.5))
			lnt_trash("ch01_ridge",Vector2(159.,57.5))
			spring("ch01_upper",Vector2(194.5,25.8))
			mushroom("ch01_shroom_2",Vector2(218.8,-10.8))
			stash("ch01_stash_late",Vector2(241.5,-48.5),["poles","sit_pad","blanket","biscuit","baiyao_spray","camp_chair"])
		2:
			note("wind",w.LOOK+Vector2(2.,1.6))
			note("grove",w.JUNCTION+Vector2(-2.,1.6))
			cairn("white",w.WHITE_CAIRN)
			litter("grove",w.JUNCTION+Vector2(-.35,-9.5))
			mushroom("ch02_shroom",Vector2(296.,-129.))
			berry("ch02_berry",Vector2(300.,-150.))
			spring("ch02_spring",Vector2(308.,-175.))
			lnt_trash("ch02_trash",Vector2(338.,-221.))
			stash("ch02_stash",Vector2(342.,-226.),["freeze_dried_rice","warmer","oxygen_can","energy_gel","stove_kit"])
		3:
			note("pale",w.shift(408,-7.5))
			note("camp",w.shift(610,-5.1))
			register("cairn","saddle",w.saddle_cairn)
			# Bench overlooking the lower branch. The open end faces the trail.
			tent=Prop.new()
			w.add_child(tent)
			tent.setup("collapsed_tent",true)
			tent.position=w.at(Vector2(414.35,-788.45),-.162)
			tent.rotation.y=-.52
			register("relic_tent","lee",tent)
			litter("lee",Vector2(420.85,-794.75))
		4,5:
			# Both approaches share one scene, including on the return trip.
			litter("saddle",w.routes.nodes.saddle+Vector2(-14.,-1.25))
			litter("station",w.routes.nodes.station+Vector2(-14.,-.65))

func register(kind:String,id:String,node:Node3D)->void:
	if kind=="cairn":node.get_node("Capstone").visible=sim.trail_cues.has("cairn:"+id)
	sites.append({"kind":kind,"id":id,"node":node,"key":kind+":"+id})

func _slope_node(label:String,p:Vector2)->Node3D:
	var w:Variant=sim.scene
	var root:=H.pivot(w,label,w.at(p))
	var dx:=Vector2(.35,0.)
	var dz:=Vector2(0.,.35)
	var normal:=Vector3(w.ground_y(p-dx)-w.ground_y(p+dx),.7,w.ground_y(p-dz)-w.ground_y(p+dz)).normalized()
	root.quaternion=Quaternion(Vector3.UP,normal)
	return root

func spring(id:String,p:Vector2)->void:
	var root:=_slope_node("Spring_"+id,p)
	SpotArt.new(root,sim.trail.season).spring()
	spots.append({"kind":"spring","id":id,"node":root,"key":"spring:"+id,"cd_until":0.})

func berry(id:String,p:Vector2)->void:
	var root:=_slope_node("Berry_"+id,p)
	var used:bool=sim.trail_cues.has("berry:"+id)
	SpotArt.new(root,sim.trail.season).berry(used)
	spots.append({"kind":"berry","id":id,"node":root,"key":"berry:"+id})

func mushroom(id:String,p:Vector2)->void:
	var root:=_slope_node("Mushroom_"+id,p)
	root.visible=not sim.trail_cues.has("mushroom:"+id)
	SpotArt.new(root,sim.trail.season).mushroom()
	spots.append({"kind":"mushroom","id":id,"node":root,"key":"mushroom:"+id})

func lnt_trash(id:String,p:Vector2)->void:
	var root:=_slope_node("LntTrash_"+id,p)
	root.visible=not sim.trail_cues.has("lnt_trash:"+id)
	SpotArt.new(root,sim.trail.season).lnt_trash()
	spots.append({"kind":"lnt_trash","id":id,"node":root,"key":"lnt_trash:"+id})

func stash(id:String,p:Vector2,pool:Array)->void:
	var root:=_slope_node("Stash_"+id,p)
	root.visible=not sim.trail_cues.has("stash:"+id)
	SpotArt.new(root,sim.trail.season).stash()
	var chosen:String="biscuit"
	if sim.core!=null:
		var rng:RandomNumberGenerator=sim.core.loot_rng("stash:"+id)
		chosen=str(pool[rng.randi_range(0,pool.size()-1)])
	spots.append({"kind":"stash","id":id,"node":root,"key":"stash:"+id,"pool":pool,"item_id":chosen})

func _stash_item(site:Dictionary)->String:
	var c:Variant=sim.core
	var iid:=str(site.get("item_id","biscuit"))
	if c.inventory.has(iid) and not bool(c.catalog.get(iid,{}).get("stackable",true)):
		for cand:Variant in site.get("pool",[]):
			var cid:=str(cand)
			if not c.inventory.has(cid) or bool(c.catalog.get(cid,{}).get("stackable",true)):
				return cid
		return "biscuit"
	return iid

func litter(id:String,p:Vector2)->void:
	# Loose packaging follows the local slope, with no collider on the trail.
	var w:Variant=sim.scene
	var pile:=H.pivot(w,"Litter_"+id,w.at(p))
	var dx:=Vector2(.35,0.)
	var dz:=Vector2(0.,.35)
	var normal:=Vector3(w.ground_y(p-dx)-w.ground_y(p+dx),.7,w.ground_y(p-dz)-w.ground_y(p+dz)).normalized()
	pile.quaternion=Quaternion(Vector3.UP,normal)
	var variant_index:int={"grove":0,"lee":1,"saddle":2,"station":3}[id]
	var phase:=variant_index*2.4
	var plastic:=H.mat(Color("28353a").lightened(.035*sin(phase)),.48)
	plastic.vertex_color_use_as_albedo=true
	plastic.cull_mode=BaseMaterial3D.CULL_DISABLED
	var foil:=H.mat(Color("b7b8ae"),.33)
	var orange:=H.mat(Color("d66931"),.48)
	var blue:=H.mat(Color("326d89"),.4)
	# One continuous sheet. The loose belly gathers into folds under the tie
	# and fans out again above it, leaving a thin, uneven open edge.
	var sack:=H.pivot(pile,"Sack",Vector3(-.073,0.,-.01))
	sack.rotation.y=.38*sin(phase)
	sack.scale.y=.96+.06*cos(phase)
	var neck:=Vector3(-.043+.062*sin(phase),.365,-.036)
	var profile:=[Vector3(-.015,.11,.08),Vector3(.015,.214,.158),Vector3(.054,.244,.184),
		Vector3(.102,.263,.197),Vector3(.144,.252,.187),Vector3(.187,.244,.192),
		Vector3(.223,.227,.17),Vector3(.262,.201,.148),Vector3(.29,.159,.112),
		Vector3(.322,.109,.079),Vector3(.345,.059,.044),Vector3(.359,.033,.024),
		Vector3(.373,.031,.023),Vector3(.396,.066,.026),Vector3(.436,.108,.043)]
	const N:=48
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size():
		var ring:Vector3=profile[j]
		var y:=ring.x
		var gather:=smoothstep(.12,.35,y)
		var top:=smoothstep(.374,.436,y)
		for i in N:
			var a:=TAU*i/N
			var fold:=sin(9.*a+phase+sin(3.*a+5.*y))+sin(15.*a-5.*y)*.48
			var bulge:=.085*sin(3.*a+y*9.+phase)+.052*cos(5.*a-y*13.)
			var r:=1.+bulge+(.032+.135*gather)*fold
			var wobble:=(sin(4.*a+phase+y*15.)+.44*cos(9.*a-y*9.))*.014*(1.-gather)
			wobble+=top*(.017*sin(3.*a+phase)+.041*absf(cos(a)))
			var pt:=Vector3(ring.y*cos(a)*r,y+wobble,ring.z*sin(a)*r+top*.021*fold)
			pt+=Vector3(neck.x,0.,neck.z)*gather
			var shade:=clampf(.86+fold*(.14+.13*gather)+bulge,.42,1.07)
			st.set_color(Color(shade,shade,shade))
			st.add_vertex(pt)
			if j>0:
				var k:=j*N+i
				var next:=j*N+(i+1)%N
				for v in [k-N,next-N,k,next-N,next,k]:st.add_index(v)
	st.generate_normals()
	H.mesh(sack,st.commit(),plastic,Vector3.ZERO)
	H.bar(sack,orange,neck-Vector3.UP*.008,neck+Vector3.UP*.008,.039)
	H.webbing(sack,orange,[neck+Vector3(0.,0.,.036),neck+Vector3(.043,-.006,.052),neck+Vector3(.078,-.035,.066)],.013,Vector3.UP)
	var can:=H.pivot(pile,"Can",Vector3(-.314,.063,.174+.04*sin(phase)))
	can.rotation=Vector3(.13,.96+.34*sin(phase),1.22)
	var ink:=H.mat(Color("17202a"))
	H.bar(can,orange if variant_index%2==0 else blue,Vector3.DOWN*.06,Vector3.UP*.055,.042,.04)
	H.bar(can,foil,Vector3.DOWN*.065,Vector3.DOWN*.059,.038,.042)
	H.bar(can,foil,Vector3.UP*.055,Vector3.UP*.065,.04,.035)
	H.bar(can,H.mat(Color("747976")),Vector3.UP*.065,Vector3.UP*.066,.032)
	H.ball(can,ink,Vector3(0.,.066,.016),Vector3(.023,.003,.021))
	H.ball(can,foil,Vector3(0.,.068,-.006),Vector3(.015,.005,.026))
	H.ball(can,ink,Vector3(0.,.07,-.01),Vector3(.007,.002,.01))
	# The right edge of the grove pile abuts an existing boulder.
	if id!="grove":
		var bottle:=H.pivot(pile,"Bottle",Vector3(.212,.074,.083+.044*cos(phase)))
		bottle.rotation=Vector3(.06,-.95+.38*cos(phase),-1.32)
		H.bar(bottle,foil,Vector3.DOWN*.117,Vector3.UP*.079,.051,.044)
		H.bar(bottle,blue,Vector3.DOWN*.063,Vector3.UP*.01,.052)
		H.bar(bottle,foil,Vector3.UP*.079,Vector3.UP*.12,.044,.018)
		H.bar(bottle,blue,Vector3.UP*.117,Vector3.UP*.122,.021)
		H.bar(bottle,blue,Vector3.UP*.126,Vector3.UP*.146,.022)
		H.bar(bottle,foil,Vector3.UP*.146,Vector3.UP*.147,.013)
	for i in range(1 if id=="grove" else 0,3):
		var wrap:=H.box(pile,orange if i!=1 else blue,Vector3(.19-i*.16,.024,.254+.045*sin(phase+i)),Vector3(.142,.023,.084),Vector3(-.11,.77-i*.65+.46*cos(phase+i),.08))
		H.box(wrap,foil,Vector3(.066,.009,0),Vector3(.026,.005,.084),Vector3(0,0,-.33))
		H.box(wrap,foil,Vector3(-.02,.012,0),Vector3(.058,.002,.03))
	piles.append({"kind":"litter","id":id,"node":pile,"key":"litter:"+id})

func cairn(id:String,p:Vector2)->void:
	var root:=Node3D.new()
	root.name="Cairn_"+id
	sim.scene.add_child(root)
	root.position=sim.scene.at(p)
	var mat:ShaderMaterial=sim.scene.highland.masonry if id=="white" else sim.scene.skyline.masonry
	var pile:=Stonework.new(mat,id.hash())
	var low:=id=="leeward"
	var top:=pile.pile(Vector3.ZERO,.55 if low else .74,.46 if low else .64,5 if low else 6,0 if low else 2)
	pile.finish(root,"Stack")
	Stonework.new(mat,1067).capstone(root,top)
	register("cairn",id,root)

func note(id:String,p:Vector2)->void:
	var root:=Node3D.new()
	sim.scene.add_child(root)
	root.position=sim.scene.at(p)
	var slate:=H.mat(Color("777468"))
	var paper:=H.mat(Color("e3ce93"))
	H.ball(root,slate,Vector3(0,.09,0),Vector3(.49,.27,.45))
	var sheet:=H.box(root,paper,Vector3(0,.235,0),Vector3(.247,.009,.174),Vector3(-.16,.38,0.))
	H.box(sheet,paper,Vector3(0,.008,-.1),Vector3(.247,.009,.034),Vector3(.45,0.,0.))
	for i in 4:H.box(sheet,slate,Vector3(.018,.006,.034-.019*i),Vector3(.14-.009*i,.002,.003))
	H.ball(sheet,slate,Vector3(-.09,.024,.041),Vector3(.085,.052,.069))
	register("note",id,root)

func close()->void:
	card=""
	found=""

func tick(dt:float)->void:
	if is_instance_valid(tent):
		flutter+=dt
		var wx:Dictionary=sim.weather_read()
		tent.parts.rotation.z=.002*minf(12.,wx.get("local_wind",wx.wind))*sin(6.*flutter)
		tent.parts.get_node("Frost").visible=sim.trail.season==2 or wx.id=="snow"
	if card!="" and (opened_at.distance_to(sim.scene.player.position)>1.6 or sim.core.state.down or sim.rescue.stage!="" or sim.trail.slide):close()

func nearby(include_searched:=false)->Dictionary:
	if sim.bike.attached() or sim.rest_until>0. or sim.busy():return {}
	var marker:Dictionary=sim.here()
	if marker.get("role","") in ["water","evac"]:return {}
	if marker.get("role","")=="camp" and not sim.core.camps.has(marker.id):return {}
	var p:Vector3=sim.scene.player.position
	var facing:Vector3=-sim.scene.player.basis.z
	for i in sites.size()+piles.size()+spots.size():
		var site:Dictionary=sites[i] if i<sites.size() else (piles[i-sites.size()] if i<sites.size()+piles.size() else spots[i-sites.size()-piles.size()])
		var supplies:bool=site.kind in ["litter","relic_tent"]
		if (sim.core.state.down or sim.rescue.stage!="") and not supplies:continue
		var delta:Vector3=site.node.position-p
		var used:bool=sim.trail_cues.has(site.key)
		if used and site.kind not in ["note","spring"] and not (include_searched and supplies):continue
		if used and sim.core.inventory.has("pocket_camera"):
			var spot:Array=sim._photo_spot()
			if spot[0]!="" and not sim.core.state.photos.has(spot[0]):continue
		if absf(delta.y)>1.55 or delta.length()>(3.8 if site.kind=="relic_tent" else 3.5):continue
		if delta.length()>.85 and facing.dot(delta.normalized())<(.72 if used else .15):continue
		var cam:Vector3=sim.scene.camera.global_position
		var hit:Dictionary=sim.trail.climb.ray(cam,site.node.position+Vector3.UP*.38)
		if not hit.is_empty() and hit.collider!=site.node:continue
		return site
	return {}

func prompt()->String:
	if card!="":return "E / Esc 收起字条"
	var site:=nearby(true)
	if site.is_empty():return ""
	match site.kind:
		"cairn":return "E 添石祈福  /  C 休息  /  T 搭帐篷" if site.id=="leeward" else "E 添石祈福"
		"relic_tent":return "旧帐篷已搜过" if sim.trail_cues.has(site.key) else "E 检查半塌空帐篷"
		"litter":return "废弃物堆已搜过" if sim.trail_cues.has(site.key) else "E 翻找废弃物堆"
		"spring":
			var c:Variant=sim.core
			if c.inventory.has("water_filter"):
				if float(c.state.filter_cd)>0.:return "滤水器冷却中 / %d s"%ceili(c.state.filter_cd)
				return "E 用滤水器接山涧活水"
			if float(c.state.elapsed)<float(site.get("cd_until",0.)):return "山涧活水 · 刚喝过"
			return "E 捧饮山涧生水（未过滤·有风险）"
		"berry":return "E 采摘野生树莓"
		"mushroom":return "E 尝一口鲜艳野蘑菇（红伞伞警告）"
		"lnt_trash":return "E 用无痕袋收走垃圾（+0.12 kg）" if sim.core.inventory.has("lnt_bag") else "E 顺手带走沿途垃圾（+0.12 kg）"
		"stash":
			var iid:=_stash_item(site)
			var info:Dictionary=sim.core.catalog.get(iid,{})
			return "E 捡走前人弃包 · %s（+%.2f kg）"%[str(info.get("name",iid)),float(info.get("weight_kg",0.))]
	return "E 查看前人字条"

func use()->bool:
	if card!="":
		close()
		return true
	var site:=nearby()
	if site.is_empty():return false
	sim.msg_t=0.
	var c:Variant=sim.core
	var s:Dictionary=c.state
	var first:bool=not sim.trail_cues.has(site.key)
	if site.kind=="spring":
		if c.inventory.has("water_filter"):
			sim.use_item("water_filter")
			return true
		if float(s.elapsed)<float(site.get("cd_until",0.)):
			sim.hint("刚喝过山涧水，歇会再喝")
			return true
		site["cd_until"]=float(s.elapsed)+30.
		s.hydration=clampf(float(s.hydration)+24.,0.,100.)
		s.temperature=maxf(35.0,float(s.temperature)-0.12)
		s.stress=maxf(0.,float(s.stress)-4.)
		sim.play_sfx("drink",-12.)
		var rng:RandomNumberGenerator=c.loot_rng("raw_water:"+site.id+":"+str(int(s.elapsed/30.)))
		if rng.randf()<0.40:
			s.buffs["stomach_upset"]=120.
			s.fatigue=clampf(float(s.fatigue)+10.,0.,100.)
			s.dizzy=clampf(float(s.dizzy)+12.,0.,100.)
			c._sync_altitude()
			c._event("raw_water_sick")
			sim.hint("山涧生水太凉闹肚子了，胃里翻江倒海（藿香正气液可压住）")
		else:
			c._event("spring_drink:"+site.id)
			sim.hint("山涧活水清冽甘甜，水分 +24（暂时没闹肚子）")
		return true
	if site.kind=="berry":
		sim.trail_cues[site.key]=true
		var berries:Node3D=site.node.get_node_or_null("Berries")
		if is_instance_valid(berries):berries.visible=false
		s.hydration=clampf(float(s.hydration)+12.,0.,100.)
		s.energy=clampf(float(s.energy)+8.,0.,100.)
		s.stress=maxf(0.,float(s.stress)-12.)
		sim.play_sfx("eat",-12.)
		c._event("forage:berry")
		sim.hint("摘了一把野生树莓，酸甜爆汁（水分+12 能量+8 压力-12）")
		return true
	if site.kind=="mushroom":
		sim.trail_cues[site.key]=true
		site.node.visible=false
		s.buffs["shroom_trip"]=45.
		s.dizzy=clampf(float(s.dizzy)+26.,0.,100.)
		c._sync_altitude()
		s.stress=maxf(0.,float(s.stress)-10.)
		s.energy=clampf(float(s.energy)+4.,0.,100.)
		sim.play_sfx("eat",-12.)
		c._event("ate_mushroom")
		sim.hint("真敢吃红伞伞啊！眼前泛起彩光，仿佛看见小人在林子里跳舞")
		return true
	if site.kind=="lnt_trash":
		sim.trail_cues[site.key]=true
		site.node.visible=false
		s["trash_kg"]=float(s.get("trash_kg",0.))+0.12
		s["lnt_count"]=int(s.get("lnt_count",0))+1
		var has_bag:bool=c.inventory.has("lnt_bag")
		s.stress=maxf(0.,float(s.stress)-(6. if has_bag else 4.))
		sim.play_sfx("cloth",-14.)
		c._event("lnt_clean:"+site.id)
		sim.hint("用无痕袋打包带走沿途垃圾（+0.12 kg，压力 -6，结算加分）" if has_bag else "顺手揣走沿途垃圾（+0.12 kg，压力 -4，结算加分）")
		return true
	if site.kind=="stash":
		sim.trail_cues[site.key]=true
		site.node.visible=false
		var iid:=_stash_item(site)
		c.inventory[iid]=int(c.inventory.get(iid,0))+1
		sim.play_sfx("zip",-12.)
		c._event("stash:"+site.id)
		sim.hint("捡走前人减负留下的 %s（负重 +%.2f kg）"%[str(c.catalog[iid].name),float(c.catalog[iid].weight_kg)])
		return true
	if first:
		sim.trail_cues[site.key]=true
		if site.kind!="litter":c._event(site.key)
	if site.kind=="litter":
		var rng:RandomNumberGenerator=c.loot_rng(site.key)
		sim.play_sfx("cloth",-15.)
		if rng.randf()<.4:
			sim.hint("只剩空瓶和包装袋")
		else:
			var pool:=["water","water","bar","biscuit","snickers"]
			var id:String=pool[rng.randi_range(0,pool.size()-1)]
			c.inventory[id]=int(c.inventory.get(id,0))+1
			sim.hint("找到未开封的"+str(c.catalog[id].name))
	elif site.kind=="cairn":
		site.node.get_node("Capstone").visible=true
		s.stress=maxf(0.,s.stress-12.)
		sim.play_footstep("boulder",false)
		sim.hint("添上一块山石, 风声似乎没那么吵了")
	else:
		card=site.id
		opened_at=sim.scene.player.position
		if site.kind=="note":
			if first:s.stress=maxf(0.,s.stress-4.)
			sim.play_sfx("cloth",-18.)
		else:
			sim.play_sfx("zip",-10.)
			var pool:=["blanket","warmer","biscuit","snickers","whistle","water"]
			var names:=PackedStringArray()
			var rng:RandomNumberGenerator=c.loot_rng(site.key)
			var count:=rng.randi_range(1,2)
			while names.size()<count and not pool.is_empty():
				var id:String=pool.pop_at(rng.randi_range(0,pool.size()-1))
				if c.inventory.has(id) and not c.catalog[id].stackable:continue
				c.inventory[id]=int(c.inventory.get(id,0))+1
				names.append(c.catalog[id].name)
			found="找到  /  "+" + ".join(names)
			if s.down or sim.rescue.stage!="":
				sim.hint(found)
				close()
			s.stress=clampf(s.stress+(6. if s.night or sim.weather_read().id=="fog" else -2.),0.,100.)
	return true

func draw(f:Variant)->void:
	if card=="":return
	var ink:=Color("3c382c")
	f.rect(483,265,650,326,Color("14171177"),6.)
	f.rect(474,257,650,326,Color("e8dfc6f6"),6.)
	f.rect(474,257,10,326,Color("a2613c"),3.)
	f.slabel(520,303,"旧帐篷里的留书" if card=="lee" else "山路上的字条",27,ink,0,false)
	for i in LETTERS[card].size():
		f.line(518,388+i*43,1087,388+i*43,Color("73634a45"),1.)
		f.slabel(520,372+i*43,LETTERS[card][i],21,ink,0,false)
	f.label(520,532,found,17,Color("386459"),0,true)
	f.label(1082,532,"E / Esc 收起",16,ink,2,true)
