extends Control

const Hikers=preload("res://survival/Hikers.gd")

# Coordinates in 1600x900 reference pixels. Hit testing follows the same transform.
const IV=Color("f3efe2")
const PARCH=Color("e7e1cc")
const INK=Color("111b1e")
const AMBER=Color("ff8a3d")
const OCHRE=Color("d8a657")
const VERM=Color("d95c38")
const SOFT=Color("a8b8b8")
const MUTED=Color("6b7c7e")
const MINT=Color("9cd4b7")
const PINE_SOFT=Color("7fb399")
const TACT_BG=Color("0f191df2")
const TACT_CARD=Color("152328ee")
const TACT_SLOT=Color("121f24")
const TACT_SLOT_EMPTY=Color("0c1518a8")
const TACT_BORDER=Color("354950")
const TACT_HILITE=Color("8fb0b833")
const GAIN=Color("5ec48e")
const DANGER=Color("eb6148")
const COLD_BLUE=Color("7ec8f2")

const CATEGORIES=["全部","穿着","宿营","器材","餐食","饮品","药品"]
const GROUPS=[[],["shell","fake_shell","hiking_poncho","disposable_poncho","fleece","down","beanie","gloves","gaiters","buff_gaiter","sunglasses"],["tent","sleeping_bag","pad","sit_pad","blanket"],["poles","knee_brace","crampons","headlamp","paper_map","wild_track","power_bank","cheap_power_bank","stove_kit","water_filter","pack_cover","lnt_bag","whistle","cut_toothbrush","pocket_camera","folding_umbrella","camp_chair","bike"],["hotpot","instant_noodles","freeze_dried_rice","seaweed_soup","bar","snickers","biscuit","naan","jerky","egg_sausage","zhacai","trail_mix","cherry_tomatoes","watermelon","latiao","white_rabbit","laoganma","energy_gel","toothpaste"],["water","maidong","pocari","cola","redbull","thermos","instant_coffee"],["first_aid","splint","baiyao_spray","bandage_kit","oxygen_can","altitude_med","cold_med","fever_patch","huoxiang","painkiller","glucose","electrolyte","fengyoujing","warmer","foot_warmer","wool_socks","blister_plaster"]]
const WEAR_SLOTS_UI=[
	["head","头部",24,120,308,118],
	["outer","外层",24,232,256,222],
	["mid","中层",24,344,272,276],
	["insulation","保暖",24,456,280,326],
	["eyes","眼部",500,120,318,152],
	["face","面部",500,232,318,178],
	["hands","手部",500,344,358,288],
	["leg","腿部",500,456,346,425]
]
const NOTES={
	"bike":"连按 W 爬坡, 连按 S 稳车, A / D 纠偏. 碎石和湿坡提前减速. B 上下车, V 推车或扛车, E 停放. 离开章节后无法取回.",
	"shell":"三层压胶硬壳冲锋衣，面料挺括带细微摩擦声，山脊大风大雨里拉紧防风帽就踏实不少。",
	"hiking_poncho":"加厚涂硅格子布大号雨披，能连人带包一块罩住，就是迎着横风走时衣摆容易鼓起来。",
	"disposable_poncho":"景区门口几块钱买的薄塑料雨衣，折起来巴掌大，遇上小阵雨救急还行，大风天呼啦作响。",
	"fleece":"华夫格抓绒套头衫，贴身穿软糯透气，爬坡出汗也不会闷得慌，早晚温差大时最顺手。",
	"down":"轻量化横格排骨羽绒服，摸着薄但蓬松度不错，停下来歇脚套上，背脊很快就能暖和起来。",
	"gaiters":"耐磨防泼水高帮雪套，脚底带扣环牢牢勒住鞋帮，走碎石坡和湿泥路不用老停下来倒鞋里的沙。",
	"buff_gaiter":"无缝弹力速干魔术头巾，拉上去能遮住半张脸和耳朵，冷风直往脖子里灌的时候格外管用。",
	"sunglasses":"偏光防风户外太阳镜，镜片偏暖茶色，高海拔大太阳照在白石和雪面上时看路不再刺眼。",
	"tent":"单人外挂铝杆高山小帐，橙色涂硅外帐在雾里很显眼，收进包里沉甸甸的，但扎起来就是个小家。",
	"sleeping_bag":"木乃伊式羽绒睡袋，抽紧防风领口能把整个人裹严实，夜里山风再响也能安稳眯上一觉。",
	"pad":"经典蛋巢折叠泡沫垫，看着简陋却完全不怕石子扎破，往冰凉草坡上一铺就能坐着喘口气。",
	"blanket":"薄如锡纸的双面铝膜急救毯，折起来像包纸巾，展开哗啦作响，寒风里裹上能把体热反射回来。",
	"poles":"一对碳素伸缩登山杖，软木手柄握久了不磨手，上下陡坡点在石头上哒哒作响，心里稳当很多。",
	"knee_brace":"弹性针织加压护膝，两侧嵌着柔性支撑条，连走几个小时台阶和碎石下坡时膝盖没那么发酸。",
	"crampons":"十齿硅胶套式简易冰爪，橙色弹力框直接往鞋底一卡就行，踩在湿滑青苔岩和硬雪上抓地干脆。",
	"headlamp":"铝合金外壳户外强光头灯，弹力织带箍在额头上不晃荡，天擦黑进林子时照出的一束光最让人安心。",
	"water_filter":"掌心大小的便携挤压滤水器，拧在矿泉水瓶口就能直接把山涧溪水和融雪水滤成清亮饮用水。",
	"lnt_bag":"防水卷口尼龙垃圾袋，吃剩的泡面盒和零食皮全塞进去拧紧卡扣，不漏油不串味，干干净净带下山。",
	"hotpot":"川味牛油自热小火锅，撕开发热包倒点冷水就咕嘟冒白气，麻辣鲜香飘满营地，冷天吃一口浑身舒坦。",
	"instant_noodles":"山脚小卖部随处可见的经典红桶红烧牛肉面，熟悉的老牌五香红油汤底，天冷泡开喝口热汤最解乏。",
	"freeze_dried_rice":"户外轻量化冻干焖饭，铝箔自封袋里是干松的米粒和卤肉菜干，倒点热水焖几分钟就能吃出家常饭香。",
	"bar":"满满当当压实的坚果谷物能量棒，杏仁南瓜子裹着微甜麦芽糖，嚼起来嘎嘣香，走山路揣兜里最省事。",
	"snickers":"小卖部常买的经典花生焦糖巧克力棒，浓厚可可裹着整颗烤花生，天冷时会冻得梆硬，得先揣怀里捂捂。",
	"biscuit":"军绿色铝箔真空包装的90压缩干粮，咬下去扎实酥脆带淡淡麦香，越嚼越顶饱，就是吃多了得配口水。",
	"naan":"刚出炉带焦香的白芝麻新疆烤馕，压得实诚不怕挤碎，越嚼越有面甜味，就是干巴巴的特别费水。",
	"jerky":"内蒙风味手撕风干牛肉干，牛皮纸袋里一条条纹理分明，咸香微辣特别耐嚼，爬坡嘴里没味时来一根正好。",
	"egg_sausage":"小卖部经典搭档：真空五香卤蛋配一根淀粉火腿肠，撕开包装直接啃，平价顶饿又带点烟火气。",
	"zhacai":"红黄小袋装的经典乌江脆口榨菜，又咸又鲜带着微微辣意，出了一身大汗后抿两口瞬间觉得嘴里有味了。",
	"trail_mix":"自封袋装的每日混合坚果果干，腰果核桃仁配酸甜蔓越莓，抓一把塞嘴里满口油香，天再冷也不冻牙。",
	"cherry_tomatoes":"透明塑料盒装着的新鲜红圣女果，颗颗带绿蒂挂着水珠，一口咬下去酸甜爆汁，就是怕摔怕压。",
	"energy_gel":"越野跑常用的撕口马拉松能量胶，浓稠果味糖浆一吸到底，甜得有点齁嗓子，但疲惫时来一口见效极快。",
	"water":"超市最普通的500毫升山泉矿泉水，拧开瓶盖清冽甘甜，背着虽沉，却是山里最实在的底气。",
	"thermos":"磨砂不锈钢宽口保温杯，出发前灌了满满一壶滚烫红糖姜茶，拧开盖子热气腾腾，姜香暖胃又驱寒。",
	"pocari":"蓝白瓶身的经典宝矿力水特，清淡微甜带一点西柚咸香，大汗淋漓时灌下几大口比白水顺口得多。",
	"cola":"经典红色易拉罐肥宅快乐水，拉环咔哒一声气泡直冲鼻腔，冰凉杀口的那一瞬间烦恼少了一半。",
	"redbull":"金蓝细罐装的牛磺酸功能饮料，酸甜浓郁带点熟悉药香，爬大陡坡双腿发沉时抿两口特别提神。",
	"glucose":"药店几块钱一盒的棕色玻璃支葡萄糖口服液，拧开蓝盖直接喝，清甜不腻，头晕乏力时顶得很快。",
	"first_aid":"红色防水尼龙拉链急救包，里面规整塞着碘伏棉片、无菌纱布、三角巾和剪刀，进山图个有备无患。",
	"baiyao_spray":"居家运动常备的经典红白瓶跌打气雾剂，喷出来凉丝丝的带一股浓重草药香，脚踝磕碰扭到时先应个急。",
	"bandage_kit":"肉色自粘弹性绷带配几片防水创可贴，手一扯就能绕紧固定，走山路蹭破皮或护住脚踝都很趁手。",
	"painkiller":"游戏内暂时减轻疼痛. 中度扭伤可短时慢跑或骑车, 强行发力仍会损失生命并加重伤势. 重伤无法靠止痛恢复承重.",
	"altitude_med":"绿盒高原安胶囊. 在游戏中服用后配合休整, 高反会逐渐缓解. 继续冲坡仍可能加重.",
	"warmer":"撕开背胶就能贴在内衣上的自发热暖宝宝，几分钟后稳稳散出48°C暖意，大风天贴后腰和手机背面都合适。",
	"foot_warmer":"鞋垫形状的足底专用暖脚贴，薄薄一片塞进徒步鞋里不硌脚，踩雪走湿路时脚趾头不至于冻木。",
	"wool_socks":"厚实罗纹美利奴羊毛中筒徒步袜，毛圈蓬松柔软，脚被雨水泡得冰凉时换上一双干袜子简直像重生。",
	"blister_plaster":"小青盒里装着的透明水胶体防磨贴，柔韧贴合脚后跟，走长距离碎石路时能把磨红的地方温柔护住。",
	"power_bank":"黑橙三防胶壳户外大容量充电宝，自带短款编织快充线，天冷掉电快的时候它是手机最后的续命稻草。",
	"wild_track":"网友上传的前三章捷径, 手机地图上显示紫色虚线. 未经核实, 请对照橙标.",
	"paper_map":"防泼水泰维克材质折页等高线地图，配一块透明底板指北针，就算手机彻底冻关机也能靠山脊线辨明方向。",
	"cold_med":"家常小药盒里的999感冒灵颗粒，冲一包喝下去浑身发暖，淋雨受凉初感发冷时能尽快压住风寒。",
	"fever_patch":"清凉凝胶退热贴，额头高热发烧时贴上一片稳住体表不适，还能减少高烧带来的额外掉水与疲惫。",
	"oxygen_can":"轻便高压便携氧气瓶，配半罩呼吸阀，高反喘气头痛或头晕发黑时深吸几口能迅速压下眩晕。",
	"fengyoujing":"几块钱一小瓶的经典绿色风油精，抹在太阳穴和人中上清凉醒脑，疲劳犯困或轻度头晕时立竿见影。",
	"splint":"可任意弯折的铝芯泡棉医用夹板，遇上重度扭伤或骨折能稳稳固定肢体，休整时明显加快恢复。",
	"huoxiang":"药店常备的琥珀小支藿香正气液，山路闷潮或受寒胃肠翻涌时灌下一支，缓解不适顺便祛点寒气。",
	"beanie":"细密罗纹美利奴羊毛混纺保暖帽，包住额头与双耳后，山脊迎面狂风再冷也能护住大半体热。",
	"gloves":"防风抓绒软壳徒步手套，掌心压印防滑硅胶格纹，冷天握登山杖或推自行车稳当得多也不易冻僵。",
	"stove_kit":"折叠钛合金防风高山炉头配小号高山气罐，在背风岩或营地开火烧水，就能把干泡面和冻干饭变热食。",
	"sit_pad":"仅重40克的巴掌大折叠蛋巢小坐垫，路边随便找块石头歇脚都能隔开潮湿寒气，轻装徒步极顺手。",
	"whistle":"无滚珠高频铝合金求生哨，湿冷大风也能吹出刺耳双音哨声，意外呼救时能帮搜救队更快锁定方位。",
	"pack_cover":"亮橙高反光防泼水背包防雨罩，暴雨大雾罩住大包防进水保手机，顺带缓冲垫护住包里的易碎食物。",
	"maidong":"便利店顺手带一瓶的青柠味脉动维生素饮料，比矿泉水顺口微甜，爬坡喘气时喝几口解渴又提神。",
	"instant_coffee":"三条装冻干速溶黑咖啡，几乎没有重量，没睡醒或陡坡发沉时冲一杯迅速回神，就是别猛灌太频繁。",
	"seaweed_soup":"铝箔包装冻干紫菜蛋花汤块，背风处配热水冲开立刻变出一碗热咸汤，既补水又能瞬间暖身解压。",
	"latiao":"红油香辣魔芋爽辣条，重装几日胃口寡淡或大雾心情压抑时来一包，几乎没负重却极其解压开胃。",
	"white_rabbit":"经典蓝白蜡纸奶糖，揣兜里不占地方也不怕低温冻成铁块，走累了含两颗温和补糖顺便哄哄自己。",
	"laoganma":"便携挤压管风味豆豉辣酱，随包带着拌面、抹烤馕或配冻干焖饭都能自动加一份热辣香气与满足感。",
	"fake_shell":"标称暴雨级压胶、防风抗寒的网红同款冲锋衣，鲜亮拼色相当出片，99元还要啥自行车。",
	"cut_toothbrush":"用锯条截断一半手柄，怒省 3.5 克，轻量化圈内人尽皆知的 UL 精神图腾。",
	"toothpaste":"超市最普通的薄荷味牙膏，没人知道为什么要背着它爬山，平时也用不上。",
	"cheap_power_bank":"拼单买来的标称 20000mAh 虚标大砖头，份量扎实胜在便宜，就是不太抗冻。",
	"pocket_camera":"小红书山系出片神器，复古金属机身挂脖子上很有范儿，重是重了点但出片无敌。",
	"folding_umbrella":"日常随身折叠晴雨伞，晴天遮阳小雨挡雨，解放雨衣闷热，主打一个优雅徒步。",
	"watermelon":"社交平台爆款登顶仪式感：扛半个冰西瓜上山切着炫，就是死沉且千万别摔跤。",
	"camp_chair":"山系露营灵魂单品月亮椅，往草坡上一架坐下就不想走，缺点是死沉且不能当防潮垫。"
}

var ui:CanvasLayer
var handheld:Variant
var data:Dictionary
var picked:="shell"
var group:=0
var page:=0
var pending:=""
var hits:Array=[]
var hover:=""
var bold:=SystemFont.new()
var normal:=SystemFont.new()
var serif:=SystemFont.new()
var mono:=SystemFont.new()
var mono_bold:=SystemFont.new()
var images:Dictionary={}
var ui_assets:Dictionary={}
var start_drag:=false
var focus_key:=""
var paper:=Color("e7e1cc")
var letters:=Color("243034")
var bg:=Color("101b20")
var journal:=preload("res://ui/Journal.gd").new()
var section:=""
var field_size:=Vector2(1600,900)
var pad:=Vector2.ZERO
var timed_note:=""
var note_until:=0
var stage:SubViewport
var camera:Camera3D
var zoom:=false
var anim_t:=0.
var hr_phase:=0.
var hud_refresh_acc:=0.

func _ready()->void:
	handheld=get_node_or_null("/root/Scenario/Handheld")
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for f in [normal,bold]:
		f.font_names=["Noto Sans SC","MiSans","DengXian","Microsoft YaHei UI","Arial"]
		f.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	bold.font_weight=700
	serif.font_names=["Noto Serif SC","STZhongsong","STSong","SimSun"]
	serif.font_weight=600
	serif.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	for mf in [mono,mono_bold]:
		mf.font_names=["Bahnschrift","Consolas","Noto Sans SC","Microsoft YaHei UI","Arial"]
		mf.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	mono.font_weight=600
	mono_bold.font_weight=700
	size=field_size
	load_display()
	get_viewport().size_changed.connect(layout)
	layout()

func _process(delta:float)->void:
	if section!="hud":return
	anim_t+=delta
	var st:Dictionary=data.get("state",{}) if data is Dictionary else {}
	var hr_bpm:=clampf(float(st.get("hr",72.)),50.,190.)
	hr_phase=fposmod(hr_phase+delta*hr_bpm/60.,600.)
	hud_refresh_acc+=delta
	if hud_refresh_acc>=.033:
		hud_refresh_acc=0.
		queue_redraw()

# Desktop preferences live separately from the expedition and audio controls.
const DISPLAY_PATH:="user://display.cfg"
const TEXT_MODES:=["自动","标准","大","特大"]
var desktop:=false
var text_mode:=0
var text_gain:=0.
var target_height:=0
var other_height:=0
var fullscreen:=false
var windowed_size:=Vector2i.ZERO

func load_display()->void:
	desktop=OS.get_name()=="Windows" and handheld==null and DisplayServer.get_name()!="headless"
	if not desktop:return
	var cfg:=ConfigFile.new()
	var win:=get_window()
	if windowed_size==Vector2i.ZERO:windowed_size=win.size
	if cfg.load(DISPLAY_PATH)==OK:
		text_mode=clampi(int(cfg.get_value("pc","text",0)),0,TEXT_MODES.size()-1)
		target_height=maxi(0,int(cfg.get_value("pc","height",0)))
		other_height=maxi(0,int(cfg.get_value("pc","other_height",0)))
		fullscreen=bool(cfg.get_value("pc","fullscreen",false))
		apply_display()
	elif not Rect2i(Vector2i.ZERO,DisplayServer.screen_get_usable_rect(win.current_screen).size).encloses(Rect2i(Vector2i.ZERO,win.size+Vector2i(24,48))):
		apply_display()
	if not win.dpi_changed.is_connected(layout):win.dpi_changed.connect(layout)

func display_sizes()->Array[int]:
	var sizes:Array[int]=[0]
	var screen_id:=get_window().current_screen
	var limit:=DisplayServer.screen_get_size(screen_id)
	if not fullscreen:limit=DisplayServer.screen_get_usable_rect(screen_id).size-Vector2i(24,48)
	for height:int in [540,600,720,768,900,1080,1200,1440,1600,1800,2160]:
		if height<=limit.y and (fullscreen or roundi(height*16./9.)<=limit.x):sizes.append(height)
	return sizes

func apply_display()->void:
	var win:=get_window()
	var screen_id:=win.current_screen
	var area:=DisplayServer.screen_get_usable_rect(screen_id)
	var limit:=DisplayServer.screen_get_size(screen_id)
	if not target_height in display_sizes():target_height=0
	if fullscreen:
		win.mode=Window.MODE_FULLSCREEN
		win.scaling_3d_scale=1. if target_height==0 else clampf(float(target_height)/limit.y,.25,1.)
	else:
		win.mode=Window.MODE_WINDOWED
		win.scaling_3d_scale=1.
		var available:=area.size-Vector2i(24,48)
		var target:=windowed_size if target_height==0 else Vector2i(roundi(target_height*16./9.),target_height)
		win.size=Vector2i(Vector2(target)*minf(1.,minf(float(available.x)/target.x,float(available.y)/target.y)))
		win.position=area.position+(area.size-win.size)/2
	layout()

func change_display(op:String)->void:
	if not desktop:return
	if op=="font":
		text_mode=(text_mode+1)%TEXT_MODES.size()
		layout()
	else:
		if op=="fullscreen":
			fullscreen=not fullscreen
			var previous:=target_height
			target_height=other_height
			other_height=previous
		else:
			var sizes:=display_sizes()
			target_height=sizes[(sizes.find(target_height)+1)%sizes.size()]
		apply_display()
	var cfg:=ConfigFile.new()
	cfg.set_value("pc","fullscreen",fullscreen)
	cfg.set_value("pc","height",target_height)
	cfg.set_value("pc","other_height",other_height)
	cfg.set_value("pc","text",text_mode)
	if cfg.save(DISPLAY_PATH)!=OK:push_warning("无法保存显示设置")

func text_size(pt:int)->int:
	if pt>=24 or text_gain<=0.:return pt
	return pt+roundi(text_gain*minf(5.,(24.-pt)*.55))

func layout()->void:
	var extent:=get_viewport_rect().size
	var k:=minf(extent.x/1600.,extent.y/900.)
	if k<=0.:return
	if desktop:
		var dpi:=DisplayServer.screen_get_dpi(get_window().current_screen)
		var automatic:=clampf(maxf((1.22-k)*2.,(dpi-96.)/66.),.32,1.)
		text_gain=[automatic,0.,.65,1.][text_mode]
	scale=Vector2.ONE*k
	position=(extent-size*k)*.5
	pad=position/k
	queue_redraw()

func update_state(model:Dictionary)->void:
	data=model
	if ui.phase=="prep" or ui.overlay=="bag":
		var ids:=listing()
		if not picked in ids:
			picked="" if ids.is_empty() else ids[0]
			pending=""
	queue_redraw()

func listing()->Array:
	var result:Array=[]
	if ui.phase=="play" and group in [0,3] and data.inventory.has("phone"):result.append("phone")
	for i in range(1,GROUPS.size()):
		if group!=0 and i!=group:continue
		for id:String in GROUPS[i]:
			if data.catalog.has(id) and (ui.phase=="prep" or data.inventory.has(id)):result.append(id)
	if ui.phase=="prep" and group==4:result.append("instant_sausage_out")
	return result

func set_screen(mode:String)->void:
	section=mode
	pending=""; hover=""; focus_key=""; hits.clear(); group=0; page=0; timed_note=""
	picked="water" if mode=="bag" else "shell"
	if (mode=="prep" or (mode=="bag" and ui.view.inventory.has("bike"))) and not images.has("bike"):
		images.bike=preload("res://characters/MountainBike.gd").thumbnail(self)
	if mode=="prep":
		stage=ui.studio(self)
		camera=stage.get_camera_3d()
		compose()
	elif mode=="profile":
		stage=ui.studio(self)
		stage.size=Vector2i(608,680)
		stage.render_target_update_mode=SubViewport.UPDATE_ONCE
		var h:Variant=ui.hiker
		h.rotation.y=-.07
		h.set_loadout(ui.view.character,ui.view.equipped,ui.view.inventory)
		h.set_process(false)
		camera=stage.get_camera_3d()
		camera.position=Vector3(0,.97,-3.75)
		camera.look_at(Vector3(0,.945,0))
		camera.fov=30.8
		journal.selected=1
	elif is_instance_valid(stage):
		stage.queue_free()
		stage=null
		ui.hiker=null
	update_state(ui.view)

func compose()->void:
	camera.position=Vector3(0,1.50,-1.88) if zoom else Vector3(0,1.15,-3.68)
	camera.look_at(Vector3(0,1.367 if zoom else .93,0))
	camera.fov=35.4 if zoom else 33.8

func rect(x:float,y:float,w:float,h:float,col:Color,r:float=0,outline:float=0)->void:
	var b:=Rect2(x,y,w,h)
	if r<=0.:
		draw_rect(b,col,outline<=0.,outline if outline>0. else -1.)
		return
	var st:=StyleBoxFlat.new()
	st.set_corner_radius_all(roundi(r))
	st.bg_color=col if outline==0 else Color.TRANSPARENT
	if outline>0:
		st.set_border_width_all(roundi(outline));st.border_color=col
	draw_style_box(st,b)

func line(x:float,y:float,u:float,v:float,col:Color,w:float=1.)->void:
	draw_line(Vector2(x,y),Vector2(u,v),col,w,true)

func brackets(x:float,y:float,w:float,h:float,col:Color,blen:float=9.,thick:float=1.5)->void:
	var rx:=x+w
	var by:=y+h
	line(x,y,x+blen,y,col,thick);line(x,y,x,y+blen,col,thick)
	line(rx,y,rx-blen,y,col,thick);line(rx,y,rx,y+blen,col,thick)
	line(x,by,x+blen,by,col,thick);line(x,by,x,by-blen,col,thick)
	line(rx,by,rx-blen,by,col,thick);line(rx,by,rx,by-blen,col,thick)

func topo_lines(area:Rect2,col:Color)->void:
	for k in 5:
		var pts:=PackedVector2Array()
		var base_y:=area.position.y+area.size.y*(.14+.18*float(k))
		for s in 17:
			var t:=float(s)/16.
			var px:=area.position.x+area.size.x*t
			var py:=clampf(base_y+sin(t*4.2+float(k)*1.3)*26.+cos(t*7.5-float(k)*.7)*11.,area.position.y+4.,area.end.y-4.)
			pts.append(Vector2(px,py))
		draw_polyline(pts,col,1.,true)

func label(x:float,y:float,txt:String,pt:int=18,col:Color=IV,align:int=0,strong:bool=false,shadow:bool=false,max_width:=0.)->void:
	if handheld!=null:txt=handheld.label(txt)
	pt=text_size(pt)
	var f:=bold if strong else normal
	if max_width>0.:
		while pt>11 and f.get_string_size(txt,0,-1,pt).x>max_width:pt-=1
	var offset:=f.get_string_size(txt,0,-1,pt).x*align*.5
	var p:=Vector2(roundf(x-offset),roundf(y+(f.get_ascent(pt)-f.get_descent(pt))*.5))
	if shadow:draw_string_outline(f,p,txt,0,-1,pt,4,Color("09161999"))
	draw_string(f,p,txt,0,-1,pt,col)

func mlabel(x:float,y:float,txt:String,pt:int=18,col:Color=IV,align:int=0,strong:bool=false,shadow:bool=false)->void:
	if handheld!=null:txt=handheld.label(txt)
	pt=text_size(pt)
	var f:=mono_bold if strong else mono
	var offset:=f.get_string_size(txt,0,-1,pt).x*align*.5
	var p:=Vector2(roundf(x-offset),roundf(y+(f.get_ascent(pt)-f.get_descent(pt))*.5))
	if shadow:draw_string_outline(f,p,txt,0,-1,pt,4,Color("060d10b0"))
	draw_string(f,p,txt,0,-1,pt,col)

func slabel(x:float,y:float,txt:String,pt:int=24,col:Color=IV,align:int=0,shadow:bool=true)->void:
	pt=text_size(pt)
	var face:Font=handheld.panel.heading if handheld!=null else serif
	var offset:=face.get_string_size(txt,0,-1,pt).x*align*.5
	var p:=Vector2(roundf(x-offset),roundf(y+(face.get_ascent(pt)-face.get_descent(pt))*.5))
	if shadow:draw_string_outline(face,p,txt,0,-1,pt,5,Color("060d10b4"))
	draw_string(face,p,txt,0,-1,pt,col)

func ui_tex(id:String)->Texture2D:
	if not ui_assets.has(id):ui_assets[id]=load("res://ui/assets/"+id+".png")
	return ui_assets[id]

func brush_action(x:float,y:float,w:float,h:float,txt:String,key:String,primary:bool=false,disabled:bool=false)->void:
	var hot:=false if disabled else zone(x,y,w,h,key)
	if primary:
		var tint:=Color(1.14,1.06,1.,0.98) if hot else Color(1.,1.,1.,0.35 if disabled else 0.90)
		draw_texture_rect(ui_tex("brush_focus_amber"),Rect2(x-12.,y-6.,w+32.,h+12.),false,tint)
		slabel(x+w*.5,y+h*.5,txt,19,MUTED if disabled else IV,1,true)
	else:
		if hot:
			draw_texture_rect(ui_tex("brush_focus_light"),Rect2(x-8.,y-4.,w+26.,h+8.),false,Color(1.,1.,1.,.86))
			slabel(x+w*.5,y+h*.5,txt,18,INK,1,false)
		else:
			line(x+14.,y+h-6.,x+w-14.,y+h-6.,Color(PARCH,.26),1.)
			slabel(x+w*.5,y+h*.5,txt,18,MUTED if disabled else Color(IV,.90),1,true)

func wrap_label(x:float,y:float,max_w:float,txt:String,pt:int=14,col:Color=SOFT,line_h:float=20.)->void:
	var cur:=""
	var row:=0
	line_h=maxf(line_h,text_size(pt)+2.)
	for idx in txt.length():
		var ch:=txt.substr(idx,1)
		var is_punct:=ch in ["，","。","、","；","：","！","？",".",",","!","?",")","）"]
		if ch=="\n" or (not cur.is_empty() and not is_punct and normal.get_string_size(cur+ch,0,-1,text_size(pt)).x>max_w):
			label(x,y+float(row)*line_h,cur,pt,col)
			row+=1
			cur="" if ch=="\n" else ch
		else:
			cur+=ch
	if not cur.is_empty():label(x,y+float(row)*line_h,cur,pt,col)

func pill(x:float,y:float,txt:String,bg_col:Color,fg_col:Color,pt:int=13)->float:
	var tw:=normal.get_string_size(txt,0,-1,text_size(pt)).x
	var pw:=tw+18.
	rect(x,y-13.,pw,26.,bg_col,4)
	rect(x,y-13.,pw,26.,Color(fg_col,.35),4,1)
	label(x+pw*.5,y,txt,pt,fg_col,1,true)
	return pw

func keycap(x:float,y:float,txt:String,pt:int=12)->float:
	var tw:=mono_bold.get_string_size(txt,0,-1,text_size(pt)).x
	var kw:=maxf(26.,tw+15.)
	rect(x,y-12.,kw,24.,Color("0a141778"),3)
	rect(x,y-12.,kw,24.,Color("f3efe244"),3,1)
	mlabel(x+kw*.5,y,txt,pt,IV,1,true)
	return kw

func alpine_profile(area:Rect2,elevs:Array,col:Color)->void:
	if elevs.size()<2:return
	var lo:=INF
	var hi:=-INF
	for e in elevs:
		lo=minf(lo,float(e))
		hi=maxf(hi,float(e))
	var span:=maxf(100.,hi-lo)
	var line_pts:=PackedVector2Array()
	for i in elevs.size():
		var t:=float(i)/float(elevs.size()-1)
		var norm:=(float(elevs[i])-lo)/span
		line_pts.append(Vector2(area.position.x+t*area.size.x,area.end.y-norm*(area.size.y-18.)-8.))
	for i in line_pts.size()-1:
		var a:=line_pts[i]
		var b:=line_pts[i+1]
		var quad:=PackedVector2Array([a,b,Vector2(b.x,area.end.y),Vector2(a.x,area.end.y)])
		draw_polygon(quad,PackedColorArray([Color(col,.22),Color(col,.22),Color(col,.02),Color(col,.02)]))
	draw_polyline(line_pts,col,2.2,true)

func gradient(b:Rect2,a:Color,z:Color,horizontal:bool=false)->void:
	var p:=b.position
	var q:=b.end
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),PackedColorArray([a,z if horizontal else a,z,a if horizontal else z]))

func icon(id:String,x:float,y:float,side:float,alpha:float=1.)->void:
	if id=="phone":
		var k:=side/100.
		var s:Dictionary=data.state
		rect(x-24*k,y-46*k,53*k,97*k,Color("00000085"),8*k)
		rect(x-26*k,y-49*k,52*k,97*k,Color("536067"),8*k)
		rect(x-25*k,y-48*k,50*k,95*k,Color("090e13"),8*k)
		rect(x-22*k,y-44*k,44*k,86*k,Color("193840") if s.battery>0. else Color("10171c"),5*k)
		if s.battery>0.:
			for i in 4:
				var a:=Vector2(x-22*k,y+(26.-i*12.)*k)
				line(a.x,a.y,a.x+44*k,a.y-15*k,Color("426462"),k)
			mount(x-17*k,y-10*k,.67*k,OCHRE)
			rect(x-15*k,y+23*k,30*k,4*k,TACT_BORDER,k)
			rect(x-15*k,y+23*k,s.battery*.30*k,4*k,MINT if s.battery>15. else VERM,k)
		elif s.phone_frozen:
			for i in 6:
				var ray:=Vector2.UP.rotated(i*TAU/6.)
				var center:=Vector2(x,y)
				draw_line(center,center+ray*14.*k,COLD_BLUE,1.6*k,true)
				for sign_dir in [-1.,1.]:
					draw_line(center+ray*8.*k,center+ray*11.5*k+ray.orthogonal()*sign_dir*3.5*k,COLD_BLUE,1.6*k,true)
		else:
			rect(x-11*k,y-5*k,20*k,10*k,VERM,1.5*k,1.5*k)
			rect(x+10*k,y-2*k,2*k,4*k,VERM,k)
		rect(x-7*k,y-45*k,14*k,4*k,Color("080d12"),2*k)
		rect(x-6*k,y+43*k,12*k,1.5*k,SOFT,k)
		return
	if id=="wild_track":
		icon("paper_map",x,y,side,alpha)
		var purple:=Color(.68,.38,1.,alpha)
		var a:=Vector2(x-side*.25,y+side*.24)
		var b:=Vector2(x+side*.23,y-side*.21)
		draw_dashed_line(a,b,purple,side*.06,side*.105,true,true)
		draw_circle(b,side*.075,purple)
		return
	if not images.has(id):images[id]=preload("res://ui/ItemIcons.gd").texture(id)
	var b:=Rect2(x-side*.5,y-side*.5,side,side)
	draw_texture_rect(images[id],Rect2(b.position+Vector2(2,4),b.size),false,Color(0,0,0,.42*alpha))
	draw_texture_rect(images[id],b,false,Color(1,1,1,alpha))

func mount(x:float,y:float,k:float,col:Color)->void:
	for arr in [[[0,25],[16,2],[32,25]],[[25,14],[33,6],[47,25]],[[9,20],[16,15],[20,19]]]:
		var pts:=PackedVector2Array()
		for p in arr:pts.append(Vector2(x+p[0]*k,y+p[1]*k))
		draw_polyline(pts,col,3.4*k,true)

func zone(x:float,y:float,w:float,h:float,key:String)->bool:
	hits.append([Rect2(x,y,w,h),key])
	return hover==key

func action(x:float,y:float,w:float,h:float,txt:String,key:String,active:=false,disabled:=false,light:=false)->void:
	var hot:=false if disabled else zone(x,y,w,h,key)
	var c:=Color("24353a") if light else Color("1d2e33")
	var edge:=TACT_BORDER
	if active:
		c=Color("d96b2b")
		edge=Color("ffae6b")
	if disabled:
		c=Color("151f2288")
		edge=Color("29363a88")
	var draw_c:=c.lightened(.14) if hot else c
	rect(x,y,w,h,draw_c,4)
	rect(x,y,w,h,AMBER if (hot and not active) else edge,4,1)
	if active and not disabled:brackets(x+2,y+2,w-4,h-4,Color("ffe2c488"),6.,1.)
	label(x+w*.5,y+h*.5,txt,18,MUTED if disabled else (INK if active else IV),1,true)

func tab_row(x:float,y:float,w:float)->void:
	for j in CATEGORIES.size():
		var u:=x+j*w
		var hot:=zone(u,y-18,w-6,36,"group/"+str(j))
		var cur:=j==group
		if cur:rect(u+2,y-14,w-10,28,Color("ff8a3d24"),3)
		elif hot:rect(u+2,y-14,w-10,28,Color("ffffff12"),3)
		label(u+(w-6)*.5,y,CATEGORIES[j],16,AMBER if cur else (IV if hot else SOFT),1,true)
		if cur:rect(u+6,y+15,w-18,2.5,AMBER)

func item_name(id:String)->String:
	return "地图与指南针" if id=="paper_map" else str(data.catalog[id].name)

func status_badges(id:String,in_shop:bool)->Array:
	var out:Array=[]
	var item:Dictionary=data.catalog.get(id,{})
	var e:Dictionary=item.get("effects",{})
	var w:Dictionary=data.get("weather",{})
	var s:Dictionary=data.get("state",{})
	var buffs:Dictionary=s.get("buffs",{})
	var air:=float(w.get("air_temperature",4.))
	if id=="phone":
		out.append(["低温保护" if s.phone_frozen else ("无电" if s.battery<=0. else "电量 %d%%"%ceili(s.battery)),COLD_BLUE if s.phone_frozen else (AMBER if s.battery<=15. else MINT)])
	if e.has("freeze_temp"):
		if not in_shop and air<float(e.freeze_temp) and float(buffs.get("warmer",0.))<=0.:
			out.append(["已冻硬",COLD_BLUE])
		else:
			out.append(["低温易冻",COLD_BLUE])
	if (e.has("noodle_hot") or e.has("rice_hot")) and data.inventory.has("thermos"):
		out.append(["可热泡",AMBER])
	elif e.has("noodle_hot") or e.has("rice_hot"):
		out.append(["可配保温杯",OCHRE])
	if e.has("fragile_crush"):
		out.append(["易压烂",DANGER])
	if e.has("fragile_wind"):
		out.append(["强风易破",DANGER])
	if e.has("lnt_pack"):
		out.append(["LNT 加分",MINT])
		if not in_shop and (float(s.get("wetness",0.))>0.45 or not data.equipped.has("outer")):
			out.append(["可应急套身",AMBER])
	if id=="fake_shell" and not in_shop and bool(s.get("fake_shell_soaked",false)):
		out.append(["涂层已透水",DANGER])
	if id=="cheap_power_bank":
		out.append(["低温易罢工",COLD_BLUE])
	if e.has("fragile_melon"):
		out.append(["摔跤必碎",DANGER])
	if e.has("umbrella_rain"):
		out.append(["大风易吹翻",DANGER])
	return out

func grid(shop:bool)->void:
	var ids:=listing()
	var total_pages:=maxi(1,ceili(float(ids.size())/15.))
	page=clampi(page,0,total_pages-1)
	var start:=page*15
	var base_x:=668. if shop else 292.
	var base_y:=192. if shop else 128.
	var step_x:=178. if shop else 155.
	var step_y:=143. if shop else 198.
	var cw:=168. if shop else 145.
	var ch:=134. if shop else 186.
	for i in 15:
		var idx:=start+i
		var x:=base_x+float(i%5)*step_x
		var y:=base_y+float(floori(i/5.))*step_y
		var cx:=x+cw*.5
		if idx>=ids.size():
			rect(x,y,cw,ch,TACT_SLOT_EMPTY,6)
			rect(x,y,cw,ch,Color("26363b88"),6,1)
			line(cx-6,y+ch*.5,cx+6,y+ch*.5,Color("3c4f5588"))
			line(cx,y+ch*.5-6,cx,y+ch*.5+6,Color("3c4f5588"))
			continue
		var id:String=ids[idx]
		if id=="instant_sausage_out":
			var out_hot:=zone(x,y,cw,ch,"sausage_out")
			rect(x+1,y+2,cw,ch,Color("00000040"),6)
			rect(x,y,cw,ch,Color("162024") if out_hot else Color("121a1d"),6)
			rect(x,y,cw,ch,AMBER if out_hot else Color("2b383d"),6,1)
			mlabel(x+10,y+14,"缺货",12,MUTED,0,true)
			mlabel(x+cw-10,y+14,"—",12,MUTED,2)
			icon("instant_sausage_out",cx,y+58.,72.,0.36)
			label(cx,y+106.,"半山腰烤肠",14,MUTED,1,true)
			label(cx,y+122.,"半山腰没有卖烤肠的山",11,MUTED,1)
			continue
		var item:Dictionary=data.catalog[id]
		var count:=int(data.inventory.get(id,0))
		var worn:bool=data.equipped.values().has(id)
		var hot:=zone(x,y,cw,ch,"pick/"+id)
		var sel:=id==picked
		var fill:=Color("17272c") if shop else Color("17282b")
		if shop and count==0:fill=TACT_SLOT
		if sel:fill=Color("232c2f")
		rect(x+1,y+2,cw,ch,Color("00000050"),6)
		rect(x,y,cw,ch,fill.lightened(.08) if hot else fill,6)
		gradient(Rect2(x+2,y+2,cw-4,ch-4),Color("ffffff08"),Color("060e1035"))
		rect(x,y,cw,ch,AMBER if sel else (Color("67838a") if hot else TACT_BORDER),6,2 if sel else 1)
		if sel:brackets(x+3,y+3,cw-6,ch-6,AMBER,8.,1.5)
		if shop:
			mlabel(x+10,y+14,"¥%d"%int(item.price),13,AMBER if sel else IV,0,true)
			mlabel(x+cw-10,y+14,"%.2fkg"%float(item.weight_kg),12,SOFT,2)
		else:
			mlabel(x+cw-10,y+15,"随身" if id=="phone" else "%.2fkg"%float(item.weight_kg),12,SOFT,2)
		icon(id,cx,y+(62. if shop else 80.),78. if shop else 94.)
		if count>0:
			if worn:
				rect(x+8,y+(26. if shop else 8.),38,20,Color("163d34"),3)
				rect(x+8,y+(26. if shop else 8.),38,20,MINT,3,1)
				label(x+27,y+(36. if shop else 18.),"穿着",12,MINT,1,true)
			else:
				var qx:=x+cw-10 if shop else x+10
				var qy:=y+36. if shop else y+16.
				mlabel(qx,qy,"x%d"%count,14,MINT,2 if shop else 0,true,true)
		var badges:=status_badges(id,shop)
		if not badges.is_empty():
			var bcol:Color=badges[0][1]
			rect(x+8,y+(86. if shop else 132.),6,6,bcol,3)
		label(cx,y+(114. if shop else 150.),item_name(id),15,IV,1,true,false,cw-10.)
		if not shop and not badges.is_empty():
			label(cx,y+171.,str(badges[0][0]),12,badges[0][1],1,true)
	if total_pages>1:
		var px:=1422. if shop else 930.
		var py:=629. if shop else 736.
		var h_prev:=zone(px,py,34,28,"page/prev")
		var h_next:=zone(px+94,py,34,28,"page/next")
		rect(px,py,34,28,Color("1b2c31").lightened(.16 if h_prev else 0.),4)
		rect(px,py,34,28,TACT_BORDER,4,1)
		rect(px+94,py,34,28,Color("1b2c31").lightened(.16 if h_next else 0.),4)
		rect(px+94,py,34,28,TACT_BORDER,4,1)
		mlabel(px+17,py+14,"<",15,AMBER if h_prev else IV,1,true)
		mlabel(px+64,py+14,"%d / %d"%[page+1,total_pages],14,SOFT,1,true)
		mlabel(px+111,py+14,">",15,AMBER if h_next else IV,1,true)
	if ids.is_empty():label(680. if not shop else 1110.,420.,"此分类暂无装备",20,SOFT,1,true,true)

func load_bar(x:float,y:float,w:float,current_kg:float,delta_kg:float)->void:
	var comfort:=Hikers.comfort(Hikers.STATS[data.character])
	var max_kg:=comfort*1.8
	var seg_vals:=[0.,comfort*.5,comfort,comfort*1.4,max_kg]
	var seg_cols:=[MINT,IV,AMBER,DANGER]
	var seg_names:=["轻装","适中","吃力","过重"]
	label(x,y,"当前负重",14,SOFT,0,true)
	label(x+w,y,"舒适负重 %.1f kg"%comfort,15,SOFT,2,true)
	var ratio:=clampf(current_kg/max_kg,0.,1.)
	var mx:=x+w*ratio
	var status_col:=MINT if current_kg<seg_vals[1] else (IV if current_kg<=comfort else (AMBER if current_kg<seg_vals[3] else DANGER))
	mlabel(x+148,y,"%.2f kg"%current_kg,17,status_col,0,true)
	if absf(delta_kg)>.001:
		var dcol:=GAIN if delta_kg<0. else (DANGER if current_kg+delta_kg>=seg_vals[3] else AMBER)
		mlabel(x+232,y,"%+.2f kg"%delta_kg,14,dcol,0,true)
	var by:=y+16.
	for s in 4:
		var sx:float=x+w*(float(seg_vals[s])/max_kg)
		var sw:float=w*((float(seg_vals[s+1])-float(seg_vals[s]))/max_kg)-3.
		rect(sx,by,sw,8.,Color("18262b"),2)
		var filled:=clampf((current_kg-seg_vals[s])/(seg_vals[s+1]-seg_vals[s]),0.,1.)
		if filled>0.:rect(sx,by,sw*filled,8.,Color(seg_cols[s],.75),2)
		label(sx+sw*.5,by+20.,seg_names[s],12,SOFT,1)
	if absf(delta_kg)>.001:
		var next_r:=clampf((current_kg+delta_kg)/max_kg,0.,1.)
		var lo:=minf(ratio,next_r)*w
		var hi:=maxf(ratio,next_r)*w
		rect(x+lo,by,maxf(3.,hi-lo),8.,GAIN if delta_kg<0. else Color("ff9a52bb"),2)
	rect(mx-2.,by-4.,4.,16.,AMBER,1)

func prot_bar(x:float,y:float,w:float,title_txt:String,val:float,next_val:float,is_pct:bool,has_hover:bool)->void:
	label(x,y,title_txt,14,SOFT,0,true)
	var disp:=( "%.0f%%"%(val*100.) ) if is_pct else ("%.2f"%val)
	mlabel(x+w,y,disp,15,IV,2,true)
	if has_hover and absf(next_val-val)>.005:
		var diff:=next_val-val
		var dtxt:=("%+.0f%%"%(diff*100.)) if is_pct else ("%+.2f"%diff)
		mlabel(x+w-56.,y,dtxt,13,GAIN if diff>0. else DANGER,2,true)
	var norm:=clampf(val if is_pct else val/3.5,0.,1.)
	var next_norm:=clampf(next_val if is_pct else next_val/3.5,0.,1.)
	var by:=y+16.
	for k in 10:
		var sx:=x+float(k)*(w/10.)
		var sw:=(w/10.)-3.
		var thr:=(float(k)+.5)/10.
		var col:=Color("1b2c31")
		if norm>=thr:col=AMBER if title_txt=="保暖" else (MINT if title_txt=="防风" else COLD_BLUE)
		elif has_hover and next_norm>=thr:col=GAIN
		if has_hover and norm>=thr and next_norm<thr:col=DANGER
		rect(sx,by,sw,6.,col,1)

func paper_doll_slot(x:float,y:float,w:float,h:float,slot_key:String,slot_label:String,tx:float,ty:float)->void:
	var id:=str(data.equipped.get(slot_key,""))
	var has_item:bool=not id.is_empty() and data.catalog.has(id)
	var key:String=("pick/"+id) if has_item else "group/1"
	var hot:=zone(x,y,w,h,key)
	var sel:bool=has_item and id==picked
	var col_border:=AMBER if sel else (Color("67858d") if hot else TACT_BORDER)
	rect(x,y,w,h,TACT_CARD if has_item else Color("0d171bb8"),5)
	rect(x,y,w,h,col_border,5,2 if sel else 1)
	if has_item:rect(x+2,y+2,w-4,3,AMBER if sel else MINT,1)
	brackets(x+2,y+2,w-4,h-4,Color(col_border,.65),6.,1.)
	# Hairline callout from slot edge toward 3D hiker
	var start_x:=x+w if x<300. else x
	var mid_x:=start_x+(22. if x<300. else -22.)
	line(start_x,y+h*.5,mid_x,y+h*.5,Color(col_border,.6),1.)
	line(mid_x,y+h*.5,tx,ty,Color(col_border,.45),1.)
	draw_circle(Vector2(tx,ty),3.,AMBER if has_item else Color(SOFT,.5))
	label(x+8,y+15,slot_label,12,AMBER if has_item else MUTED,0,true)
	if has_item:
		icon(id,x+w*.5,y+h*.5+2.,52.)
		var slot_title:=item_name(id)
		label(x+w*.5,y+h-13.,slot_title,11 if slot_title.length()>5 else 12,IV,1)
	else:
		label(x+w*.5,y+h*.5+6.,"未装备",12,MUTED,1)

const CROSSING_PROFILE=[1480,2333,2733,3231,3105,3697,3600,3430,3370,3550,3740,3150,2600,1700]

func approach()->void:
	var sim:Variant=get_node("/root/Scenario")
	var distance_range:="全程 %.2f-%.2f km"%[(3870.+sim.DESCENT)/1000.,(4180.+sim.DESCENT+sim.DETOUR)/1000.]
	if section=="title":
		# Direction A+B: Zero boxes — atmospheric dawn vignette letting live Qinling forest breathe
		gradient(Rect2(-pad.x,-pad.y,860+pad.x,900+pad.y*2.),Color("060d10ee"),Color("060d1000"),true)
		gradient(Rect2(-pad.x,610,1600+pad.x*2.,290+pad.y),Color("060d1000"),Color("060d10e4"))
		draw_texture_rect(ui_tex("qinling_crest"),Rect2(64,42,46,46),false)
		slabel(122,65,"秦岭",20,IV,0,true)
		mlabel(1532,65,"单人穿越   /   "+distance_range,13,Color(PARCH,.74),2,false,true)

		# Carved serif title wordmark + vermilion seal + hairline rule
		draw_texture_rect(ui_tex("title_wordmark"),Rect2(58,184,486,112),false)
		draw_texture_rect(ui_tex("seal_qinling"),Rect2(552,198,38,38),false,Color(1.,1.,1.,.88))
		draw_texture_rect(ui_tex("brush_divider"),Rect2(68,312,420,9),false,Color(OCHRE,.88))
		mlabel(70,338,"W I L D E R N E S S   T R A V E R S E",14,Color(PARCH,.88),0,true,true)
		label(70,382,"从棠口林道出发, 越过拔云台, 下到棠峪林口",19,Color(IV,.90),0,false,true)

		# Borderless floating menu with dry-ink brush focus sweep (Ghost of Tsushima x TLOU2)
		var modes:=["five","tour","exit"]
		var titles:=["生存模式","骑行畅游","退出游戏"]
		var descriptions:=["自选装备 / 野外求生","直接骑行 / 无需补给",""]
		for i in modes.size():
			var y:=456.+72.*i
			var hot:=zone(68,y,410,56,modes[i])
			var primary:bool=i==0 and not hover in modes
			var tone:=IV if primary else (INK if hot else Color(IV,.88))
			if primary or hot:
				draw_texture_rect(ui_tex("brush_focus_amber" if primary else "brush_focus_light"),Rect2(50,y-4.,454,64),false,Color(1.,1.,1.,.92))
				draw_texture_rect(ui_tex("diamond_marker"),Rect2(68,y+15.,24,24),false)
			slabel(106,y+28,titles[i],24,tone,0,not hot)
			mlabel(450,y+29,descriptions[i],14,Color(tone,.9),2,false,not hot)

		# Bottom-Right borderless Season Switch & Floating Alpine Elevation Silhouette
		var wx_names:=["夏季 · 青林","秋季 · 层岚","冬季 · 风雪"]
		var wx_icons:=["wx_summer","wx_autumn","wx_winter"]
		var wx_notes:=["7–14°C  ·  晴暖间雨，沿途路标指引充分","2–8°C   ·  雨雾多变，关键岔口提供提示","-3–2°C  ·  寒潮强风，自主辨路与控温"]
		for i in 3:
			var sx:=1024.+float(i)*172.
			var sel:bool=i==data.season
			var hot:=zone(sx,688,166,46,"season/"+str(i))
			var col_w:Color=AMBER if sel else (IV if hot else Color(IV,.58))
			draw_texture_rect(ui_tex(wx_icons[i]),Rect2(sx+8.,700.,22.,22.),false,col_w)
			label(sx+38.,711.,wx_names[i],15,col_w,0,sel,true)
			if sel or hot:line(sx+8.,731.,sx+154.,731.,AMBER if sel else Color(IV,.45),2. if sel else 1.)

		alpine_profile(Rect2(1038,748,484,58),CROSSING_PROFILE,OCHRE)
		for i in 6:
			mlabel(1060.+float(i)*88.,816,sim.CHAPTER_NAMES[i+1],14,Color(PARCH,.87),1,true,true)
		label(1528,852,wx_notes[int(data.season)],14,Color(IV,.78),2,false,true)
		label(70,852,"秦岭虚构徒步路线  ·  仅供游戏体验",13,Color(PARCH,.60),0,false,true)
		return

	if section=="loading":
		gradient(Rect2(-pad.x,-pad.y,1600+pad.x*2.,900+pad.y*2.),Color("060d10f4"),Color("0b1518ec"))
		draw_texture_rect(ui_tex("qinling_crest"),Rect2(768,368,64,64),false)
		slabel(800,468,"正在前往天脊山梁...",28,IV,1,true)
		draw_texture_rect(ui_tex("brush_divider"),Rect2(580,502,440,8),false,Color(OCHRE,.75))
		return

	# Shared atmospheric dark-mist scrim for Brief & Check (Zero enclosing cards)
	gradient(Rect2(-pad.x,-pad.y,1600+pad.x*2.,900+pad.y*2.),Color("071013dc"),Color("081215e6"))
	gradient(Rect2(-pad.x,-pad.y,1600+pad.x*2.,140),Color("050b0de0"),Color("050b0d00"))
	draw_texture_rect(ui_tex("qinling_crest"),Rect2(64,36,40,40),false)
	slabel(116,56,"秦岭穿越",19,IV,0,true)
	var full:bool=data.full_route
	var wx_txt:String=str(ui._weather(data.forecast))
	var season_txt:String=["夏季","秋季","冬季"][int(data.season)]
	var route_txt:="生存模式 / "+distance_range if data.five else ("2.42 km" if full else "0.92 km")
	mlabel(1532,56,"%s   ·   %s   ·   %s"%[season_txt,route_txt,wx_txt],15,OCHRE,2,true,true)
	draw_texture_rect(ui_tex("brush_divider"),Rect2(64,88,1472,8),false,Color(PARCH,.24))

	var brief:=section=="brief"
	if brief:
		# Open Editorial Spread: Left Expedition Route Book, Right Translucent Keycap Controls
		line(916,126,916,742,Color(PARCH,.15),1.)
		slabel(68,144,"行前路书",36,IV,0,true)
		draw_texture_rect(ui_tex("seal_qinling"),Rect2(226,128,32,32),false,Color(1.,1.,1.,.86))
		mlabel(884,148,"EXPEDITION BRIEFING",12,Color(PARCH,.45),2,true)
		draw_texture_rect(ui_tex("brush_divider"),Rect2(68,178,816,7),false,Color(OCHRE,.65))

		var elevs:Array=CROSSING_PROFILE
		var rows:=[
			["01","入山","从棠口林道循橙标上行, 在冷杉旧棚搜索补给."],
			["02","林线","经过风口和盆景原, 从白石坡前往双裂岩门."],
			["03","天脊","在鞍部选择迎风脊或背风沟, 穿过导向架继续向东."],
			["04","迷脊","飞航梁分高低两线, 双齿岩与九叠石海之间可换线."],
			["05","冰斗","经回望台登上拔云台, 从石屋右侧下山. 闻公旧站可提前撤离."],
			["06","归谷","在杉界走板石坡或绕冷杉弯, 经下板坪和丹桦坪抵达棠峪林口."]
		]
		if not data.five:
			elevs=[1480,1650,1980,2240,2420,2760,3150,3480] if full else [2960,3110,3040,3260,3410,3690]
			rows=rows.slice(0,3) if full else rows.slice(2,3)
			rows[-1]=["03","天脊","穿过敖山大梁, 在导向架后方完成穿越."]
		alpine_profile(Rect2(76,196,800,104),elevs,AMBER)
		mlabel(76,320,"棠口林道  1,480 m" if full else "双裂岩门",14,Color(IV,.88),0,true,true)
		mlabel(876,320,"棠峪林口  1,700 m" if data.five else "导向架",14,AMBER,2,true,true)
		for i in rows.size():
			var sy:=356.+(64. if data.five else 73.)*i
			if i>0:line(68,sy-5.,884,sy-5.,Color(PARCH,.12),1.)
			rect(68,sy+8.,3.,45.,AMBER if i==rows.size()-1 else MINT)
			mlabel(90,sy+30,rows[i][0],18,AMBER,0,true)
			slabel(132,sy+30,rows[i][1],23,IV,0,true)
			label(229,sy+30,rows[i][2],17,Color(IV,.86))

		# Right Column: Borderless Keycap Map
		slabel(954,144,"行进操作",36,IV,0,true)
		mlabel(1532,148,"CONTROLS",12,Color(PARCH,.45),2,true)
		draw_texture_rect(ui_tex("brush_divider"),Rect2(954,178,578,7),false,Color(OCHRE,.65))

		var sections:=[
			["移动与平衡",[[["W","A","S","D"],"移动 / 左右纠偏"],[["Shift"],"轻按慢跑 / 长按加速"],[["Ctrl"],"稳步蹲行"],[["W","空格"],"按住攀爬 / 岩沿按空格下行"]]],
			["随行与查图",[[["Tab"],"随行背包"],[["I"],"身体档案与伤情"],[["M","U"],"查看地图 / 举高手机搜信号"],[["1","2","3"],"快捷饮水 / 进食 / 换装"]]],
			["营地与随身工具",[[["E"],"搜寻与互动"],[["C"],"原地坐休"],[["T"],"扎帐铺床"],[["G"],"切持登山杖"],[["F"],"强光头灯"],[["P","N","Esc"],"随身听与暂停"]]]
		]
		if handheld!=null:sections=handheld.brief()
		var cy_k:=206.
		for si in sections.size():
			var sec:Array=sections[si]
			label(954,cy_k,str(sec[0]),14,OCHRE,0,true)
			cy_k+=25.
			for row_item in sec[1]:
				var kx:=954.
				for ktxt in row_item[0]:
					kx+=keycap(kx,cy_k,str(ktxt),12)+6.
				label(maxf(kx+12.,1144.),cy_k,str(row_item[1]),15,IV)
				cy_k+=28.
			if si<sections.size()-1:
				cy_k+=6.
				line(954,cy_k-2.,1532,cy_k-2.,Color(PARCH,.14))
				cy_k+=10.
		rect(954,704,3.,34.,MINT)
		label(970,721,"山地车  B 上下车 / S 刹车 / V 推车与扛车 / E 停放",13,MINT)
	else:
		# Departure Checklist (section == "check") — Borderless Editorial Spread
		var samples:=["water","bar","first_aid"]
		var drinks:=0
		var meals:=0
		var med:=0
		var clad_ids:Array=[]
		for id:String in data.inventory:
			var count:=int(data.inventory[id])
			if id in GROUPS[5]:
				if drinks==0:samples[0]=id
				drinks+=count
			if id in GROUPS[4]:
				if meals==0:samples[1]=id
				meals+=count
			if id in GROUPS[6]:
				if med==0:samples[2]=id
				med+=count
		for id:String in data.equipped.values():clad_ids.append(id)

		line(666,126,666,742,Color(PARCH,.15),1.)
		slabel(68,144,"出发核对",36,IV,0,true)
		draw_texture_rect(ui_tex("seal_qinling"),Rect2(226,128,32,32),false,Color(1.,1.,1.,.86))
		mlabel(632,148,"DEPARTURE CHECK",12,Color(PARCH,.45),2,true)
		draw_texture_rect(ui_tex("brush_divider"),Rect2(68,178,564,7),false,Color(OCHRE,.65))

		label(68,214,"出发点",14,Color(PARCH,.72))
		slabel(68,256,"棠口林道" if full else "双裂岩门",38,IV,0,true)
		line(68,298,632,298,Color(PARCH,.14),1.)
		label(68,322,"徒步者",13,Color(PARCH,.65))
		slabel(68,348,Hikers.NAMES[data.character]+" / "+Hikers.TRAITS[data.character][0],21,IV,0,true)
		line(340,308,340,366,Color(PARCH,.14),1.)
		label(368,322,"剩余预算",13,Color(PARCH,.65))
		mlabel(368,348,"¥ %d"%int(data.budget),22,AMBER,0,true)
		line(68,378,632,378,Color(PARCH,.14),1.)

		load_bar(68,400,564,float(data.weight),0.)
		line(68,486,632,486,Color(PARCH,.14),1.)
		var prot:Vector3=ui._protection(data.equipped)
		label(68,512,"着装防护评估",15,OCHRE,0,true)
		prot_bar(68,550,168,"保暖",prot.x,prot.x,false,false)
		prot_bar(266,550,168,"防风",prot.y,prot.y,true,false)
		prot_bar(464,550,168,"防雨",prot.z,prot.z,true,false)
		label(68,622,"山脊昼夜温差大，建议至少备好外层防风护具。",13,Color(PARCH,.68))
		mlabel(68,708,"出发时间 08:00   ·   预计路程 %.0f m"%float(data.route_length),15,SOFT)

		# Right Editorial Spread: Open Supply Spotlight, Worn Strip & Risk Readiness
		slabel(704,144,"行装清单",30,IV,0,true)
		mlabel(1532,148,"LOADOUT OVERVIEW",12,Color(PARCH,.45),2,true)
		draw_texture_rect(ui_tex("brush_divider"),Rect2(704,178,828,7),false,Color(OCHRE,.65))

		for i in 3:
			var sx:=704.+float(i)*282.
			var cnt:int=[drinks,meals,med][i]
			var ok_cnt:=cnt>=(2 if (i<2 and full) else 1)
			line(sx,208,sx+260.,208,MINT if ok_cnt else AMBER,2.)
			label(sx,230,["随行饮品","路餐主食","医疗护理"][i],15,Color(PARCH,.75),0,true)
			mlabel(sx+260.,230,"x %d"%cnt,19,MINT if ok_cnt else AMBER,2,true)
			draw_circle(Vector2(sx+130.,326.),68.,Color("ffffff0b"))
			draw_arc(Vector2(sx+130.,326.),68.,0,TAU,40,Color(MINT if ok_cnt else AMBER,.32),1.,true)
			icon(samples[i],sx+130.,326.,118.,1. if cnt>0 else .22)
			slabel(sx+130.,416,item_name(samples[i]) if cnt>0 else "未携带",16,IV if cnt>0 else MUTED,1,true)

		line(704,458,1532,458,Color(PARCH,.14),1.)
		label(704,484,"已穿戴装备",15,OCHRE,0,true)
		if clad_ids.is_empty():
			label(704,540,"仅穿着基础轻便衣物（无额外三防层）",16,MUTED)
		else:
			for ci in mini(clad_ids.size(),6):
				var wid:String=str(clad_ids[ci])
				var wx:=704.+float(ci)*134.
				draw_circle(Vector2(wx+48.,542.),30.,Color("ffffff0a"))
				icon(wid,wx+48.,542.,52.)
				label(wx+48.,584,item_name(wid).left(6),12,IV,1)

		var alerts:=PackedStringArray()
		if drinks<(2 if full else 1):alerts.append("饮水偏少")
		if meals<(2 if full else 1):alerts.append("路餐偏少")
		if not data.equipped.has("outer"):alerts.append("缺少防风外层")
		if data.inventory.has("cut_toothbrush") and (data.inventory.has("bike") or float(data.weight)>14.0 or data.inventory.has("camp_chair") or data.inventory.has("watermelon")):
			alerts.append("牙刷锯了 3.5 克，包和车却沉得要命")
		var spent:int=(sim.CROSSING_BUDGET if data.five else 1000)-int(data.budget)
		var risky_budget:bool=spent<=220 and (not data.equipped.has("outer") or str(data.equipped.get("outer",""))=="disposable_poncho") and not data.inventory.has("shell") and not data.inventory.has("fleece") and not data.inventory.has("down") and not data.inventory.has("tent")
		var has_alert:=not alerts.is_empty()
		line(704,634,1532,634,Color(PARCH,.14),1.)
		rect(704,654,4.,62.,DANGER if risky_budget else (AMBER if has_alert else MINT))
		if risky_budget:
			label(724,668,"高危配置警告",17,DANGER,0,true)
			label(724,700,"此配置进山风险极高（评论区锐评：包死的）",16,Color("ffb4a2"))
		else:
			label(724,668,"出发前建议" if has_alert else "行装齐备",17,AMBER if has_alert else MINT,0,true)
			label(724,700," · ".join(alerts)+"，可返回补给站添置后再出发。" if has_alert else "随行物资与防护层已确认，途中可随时按 Tab 打开背包。",16,IV)

	# Bottom Atmospheric Navigation Strip (brushstroke primary CTA)
	line(64,768,1532,768,Color(PARCH,.14),1.)
	brush_action(68,788,210,56,"返回主菜单" if brief else "返回补给站","title" if brief else "prep",false)
	if brief:
		var hot:=zone(916,788,230,54,"prep")
		label(1031,815,"跳过简报  Enter",16,AMBER if hot else SOFT,1,true)
	else:label(1148,815,"按住 R 确认出发可演练救援",16,SOFT,2,true)
	brush_action(1188,788,344,56,"前往补给站     >" if brief else "确认出发     >","prep" if brief else "start",true)

func shop_page()->void:
	var p:Vector3=ui._protection(data.equipped)
	var fc:Dictionary=data.forecast
	# Left 38% Studio & 6 Floating Paper-Doll Slots (Direction A)
	rect(-pad.x,-pad.y,640+pad.x,900+2*pad.y,Color("0b1418"))
	gradient(Rect2(-pad.x,-pad.y,640+pad.x,900+2*pad.y),Color("102026cc"),Color("081013ee"))
	# Subtle studio floor grid
	for g in 6:
		var gy:=570.+float(g)*14.
		line(115.-float(g)*12.,gy,515.+float(g)*12.,gy,Color("2e444a40"),1.)
	draw_texture_rect(ui_tex("qinling_crest"),Rect2(24,20,38,38),false)
	mlabel(72,39,"秦岭 // 0%d  %s"%[int(data.chapter),data.chapter_name],17,IV,0,true)
	label(28,74,"气象预报   "+ui._weather(fc),14,SOFT,0,true)
	if stage:
		draw_texture_rect(stage.get_texture(),Rect2(60,78,510,556),false)
		zone(138,78,352,556,"rotate")
	for slot in WEAR_SLOTS_UI:
		paper_doll_slot(float(slot[2]),float(slot[3]),106.,96.,str(slot[0]),str(slot[1]),float(slot[4]),float(slot[5]))
	for i in 2:
		var x:=156.+float(i)*316.
		var hot:=zone(x-20,335,40,46,["left","right"][i])
		draw_circle(Vector2(x,358),17,Color("101b20cc"))
		draw_arc(Vector2(x,358),17,0,TAU,24,AMBER if hot else TACT_BORDER,1.2,true)
		var k:=1 if i==0 else -1
		draw_polyline(PackedVector2Array([Vector2(x+4*k,351),Vector2(x-4*k,358),Vector2(x+4*k,365)]),AMBER if hot else IV,2,true)
	action(222,642,90,34,"站立" if ui.hiker.target_speed>0. else "试走","gait",ui.hiker.target_speed>0.)
	action(320,642,96,34,"全身" if zoom else "看细节","zoom")
	label(28,650,"拖动旋转 / 滚轮缩放",13,MUTED)
	label(24,706,"角色",15,SOFT,0,true)
	var choices:=Hikers.NAMES.keys()
	for j in choices.size():
		var key:String=choices[j]
		action(78+j*110,687,102,38,Hikers.NAMES[key],"character/"+key,data.character==key)
	label(608,706,"保留已购",13,SOFT,2)

	# Hover protection preview calculation
	var hover_prot:=p
	var has_prot_hover:=false
	var delta_kg:=0.
	if picked!="":
		var sel_item:Dictionary=data.catalog[picked]
		var sel_cnt:=int(data.inventory.get(picked,0))
		var can_buy_sel:bool=(sel_cnt==0 or (sel_item.stackable and sel_cnt<8)) and data.budget>=sel_item.price
		if picked=="bike":delta_kg=0.
		elif hover=="buy" and can_buy_sel:delta_kg=float(sel_item.weight_kg)
		elif hover=="sell" and sel_cnt>0:delta_kg=-float(sel_item.weight_kg)
		elif can_buy_sel and hover=="":delta_kg=0.
		if hover in ["buy","sell","equip"] and picked in GROUPS[1]:
			has_prot_hover=true
			var next:Dictionary=data.equipped.duplicate()
			if hover=="sell" or (hover=="equip" and next.values().has(picked)):next.erase(sel_item.category)
			else:next[sel_item.category]=picked
			hover_prot=ui._protection(next)

	var trait_info:Array=Hikers.TRAITS[data.character]
	var stats:Array=Hikers.STATS[data.character]
	rect(24,736,584,136,TACT_CARD,6)
	rect(24,736,584,136,TACT_BORDER,6,1)
	brackets(27,739,578,130,Color(TACT_BORDER,.8),8.,1.)
	label(44,760,trait_info[0],18,AMBER,0,true)
	label(160,760,trait_info[1],16,IV,0,false,false,436.)
	for i in 4:
		var x:=44.+i*142.
		label(x,792,["体重","力量","耐力","敏捷"][i],15,SOFT,0,true)
		mlabel(x+52,792,("%d kg" if i==0 else "%d / 5")%stats[i],16,IV,0,true)
	line(44,812,588,812,TACT_BORDER)
	prot_bar(44,831,162,"保暖",p.x,hover_prot.x,false,has_prot_hover)
	prot_bar(234,831,162,"防风",p.y,hover_prot.y,true,has_prot_hover)
	prot_bar(424,831,162,"防雨",p.z,hover_prot.z,true,has_prot_hover)

	# Right 62% Tactical Outfitter Console (Direction A)
	rect(640,-pad.y,960+pad.x,900+2*pad.y,TACT_BG)
	topo_lines(Rect2(644,0,956,900),Color("86a8b00a"))
	line(640,0,640,900,TACT_BORDER,2.)
	slabel(668,42,"山野补给站",30,IV,0,true)
	mlabel(836,46,"QINLING ALPINE OUTFITTER",12,MUTED,0,true)
	rect(1366,22,190,46,TACT_CARD,5)
	rect(1366,22,190,46,TACT_BORDER,5,1)
	brackets(1369,25,184,40,Color(AMBER,.55),6.,1.)
	label(1382,45,"余款",14,SOFT,0,true)
	mlabel(1542,45,"¥ %d"%int(data.budget),24,AMBER,2,true)
	draw_texture_rect(ui_tex("brush_divider"),Rect2(668,75,888,6),false,Color(PARCH,.30))

	# Segmented Load-Weight Gauge Bar
	load_bar(668,94,888,float(data.weight),delta_kg)

	# Category tabs + Presets
	tab_row(666,164,68)
	for j in 3:
		var pname:String=["light","heavy","empty"][j]
		var px:=1246+j*104
		var hot:=zone(px,146,96,34,"preset/"+pname)
		rect(px,146,96,34,Color("1c2d32") if hot else Color("132025"),4)
		rect(px,146,96,34,AMBER if hot else TACT_BORDER,4,1)
		label(px+48,163,["轻装套组","露营套组","清空"][j],14,AMBER if hot else SOFT,1,true)

	grid(true)

	# Compact Gag Presets Strip (fits cleanly below grid at y=624..652, left of pagination x=1422)
	label(668,639,"整活套组",13,OCHRE,0,true)
	for j in 4:
		var gname:String=["shenmiyuan","shanxi","budget200","mengshe"][j]
		var gx:=754+j*140
		var ghot:=zone(gx,625,132,28,"preset/"+gname)
		rect(gx,625,132,28,Color("1c2d32") if ghot else Color("132025"),4)
		rect(gx,625,132,28,AMBER if ghot else TACT_BORDER,4,1)
		label(gx+66,639,["神秘园300期","山系出片党","预算两百硬闯","猛蛇扛车局"][j],12,AMBER if ghot else SOFT,1,true)

	# Detail & Action Dock
	rect(668,660,888,150,TACT_CARD,6)
	rect(668,660,888,150,TACT_BORDER,6,1)
	brackets(671,663,882,144,Color(TACT_BORDER,.8),8.,1.)
	if picked!="":
		var item:Dictionary=data.catalog[picked]
		var count:=int(data.inventory.get(picked,0))
		var owned:=count>0
		var can_buy:bool=(count==0 or (item.stackable and count<8)) and data.budget>=item.price
		var price:=int(item.price)
		label(686,681,item_name(picked),23,IV,0,true)
		mlabel(1538,681,"单件 %.2f kg   |   已有 %d"%[item.weight_kg,count],14,SOFT,2)
		# Structured attribute pills + synergy badges
		var px_cursor:=686.
		var py_pills:=714.
		var benefit_str:String=str(ui._benefit(item))
		var parts:PackedStringArray=benefit_str.split("   ",false)
		for part in parts:
			if px_cursor>1290.:break
			px_cursor+=pill(px_cursor,py_pills,part,Color("1a2d31"),MINT,13)+8.
		for badge in status_badges(picked,true):
			if px_cursor>1440.:break
			var bcol:Color=badge[1]
			px_cursor+=pill(px_cursor,py_pills,str(badge[0]),Color(bcol,.15),bcol,13)+8.
		wrap_label(686,743,848,NOTES.get(picked,""),14,SOFT,18.)
		var note:="购后 %.2f kg"%(data.weight+item.weight_kg) if can_buy else ("退后 %.2f kg"%(data.weight-item.weight_kg) if owned else "")
		if hover=="sell" and owned:note="退后 %.2f kg"%(data.weight-item.weight_kg)
		if picked=="bike":
			var style:String={"balanced":"坡路勤踩点刹","heavy":"平路稳, 重装早刹","light":"轻装耐骑, 忌重载","nimble":"纠偏快, 忌重载"}[data.character]
			note=style+" / 舒适 %.1f kg / 车重另计"%Hikers.comfort(stats)
		if hover=="equip":note="负重不变"
		mlabel(1320,785,note,14,SOFT,2)
		if owned:action(686,767,154,35,"退回  +¥%d"%price,"sell")
		if owned and picked in GROUPS[1]:action(852,767,108,35,"脱下" if data.equipped.values().has(picked) else "穿上","equip")
		action(1334,765,204,37,"购入  ¥%d"%price if can_buy else ("已达上限" if count>=8 or (owned and not item.stackable) else "余额不足"),"buy",true,not can_buy)

	# Footer bar
	action(668,826,120,46,"上一步","brief")
	if Time.get_ticks_msec()<note_until and not timed_note.is_empty():
		label(804,849,timed_note,14,AMBER,0,true)
	mlabel(1204,849,"预计路程  %.0f m"%float(data.route_length),15,SOFT,2)
	action(1224,822,332,52,"核对行装     >","check",true)

func phone_card(s:Dictionary)->void:
	var sim:Variant=get_node("/root/Scenario")
	var live:bool=s.battery>0. and not s.phone_frozen
	var bars:int=sim.radio.network()
	var power:="低温关机" if s.phone_frozen else ("电量耗尽" if not live else "电量 %d%%"%ceili(s.battery))
	var cold:="回温 %d%%"%floori(s.thaw*100.) if s.phone_frozen and s.thaw>0. else ("低温保护" if s.phone_frozen else ("低温" if s.phone_cold_load>=40. else "正常"))
	var network:String="已关机" if not live else ["无服务","微弱","良好","强"][bars]
	var bank:=""
	if data.inventory.has("power_bank") and not sim.core.battery_backup_used:bank="power_bank"
	elif data.inventory.has("cheap_power_bank") and not sim.core.cheap_backup_used:bank="cheap_power_bank"
	slabel(1110,428,"智能手机",28,IV,0,true)
	mlabel(1520,428,power,18,MINT if s.battery>15. else AMBER,2,true)
	label(1110,466,"固定随身装备   /   已计入基础负重",15,SOFT)
	line(1110,489,1520,489,TACT_BORDER)
	label(1110,517,"设备  "+cold,16,COLD_BLUE if s.phone_frozen or s.phone_cold_load>=40. else IV)
	mlabel(1520,517,"信号  "+network,16,MINT if bars>=2 else AMBER,2,true)
	label(1110,551,"持续导航  "+("开启" if data.navigation else "关闭"),16,IV)
	mlabel(1520,551,"天气  "+("不可用" if not live else ("上次记录" if data.phone_weather.get("offline",false) else "实时")),16,SOFT,2)
	var desc:="地图和定位可离线使用. 持续导航加快耗电, 低温可能触发保护关机. 按住 U 搜信号, 长按 R 联系救援."
	if s.phone_frozen:desc="先用暖宝宝, 或在棚屋和帐篷内休整. 背风处休整时携带炉头也能加快回温. 开机后才能充电."
	elif not live:desc="手机电量耗尽, 回温不能补电. 连接充电宝或改用纸图. 沿主路寻找驴友, 轻按 R 呼喊."
	wrap_label(1110,581,410,desc,15,SOFT,23.)
	var reason:String=sim.radio.call_error()
	label(1110,657,"可以联系救援" if reason=="" else reason,15,MINT if reason=="" else AMBER,0,true)
	action(1110,694,122,52,"查看地图","map",true,not live)
	action(1240,694,128,52,"关闭导航" if data.navigation else "开启导航","navigation",false,not live)
	action(1376,694,144,52,"无可用电源" if bank=="" else "连接充电宝","use/"+bank,false,bank=="" or s.phone_frozen or s.battery>=100.)

func pack_page()->void:
	var s:Dictionary=data.state
	# Full-screen Direction A Tactical Field Pack Bay
	rect(32,32,1536,836,TACT_BG,8)
	topo_lines(Rect2(34,34,1532,832),Color("86a8b00a"))
	rect(32,32,1536,836,TACT_BORDER,8,1.5)
	brackets(38,38,1524,824,Color(TACT_BORDER,.9),12.,1.5)

	# Header
	draw_texture_rect(ui_tex("qinling_crest"),Rect2(56,44,40,40),false)
	slabel(108,65,"随行背包",29,IV,0,true)
	mlabel(236,68,"FIELD PACK // LOADOUT",12,MUTED,0,true)
	tab_row(488,68,68)
	load_bar(1062,48,476,float(data.weight),0.)
	draw_texture_rect(ui_tex("brush_divider"),Rect2(56,105,1488,6),false,Color(PARCH,.28))

	# Left Rail (x=56..272): Equipped Wear Overview + Live Vitals Mini-Card
	rect(56,128,216,456,TACT_CARD,6)
	rect(56,128,216,456,TACT_BORDER,6,1)
	label(72,150,"身上穿戴",15,AMBER,0,true)
	for i in WEAR_SLOTS_UI.size():
		var slot:Array=WEAR_SLOTS_UI[i]
		var skey:=str(slot[0])
		var sname:=str(slot[1])
		var sy:=170.+float(i)*51.
		var id:=str(data.equipped.get(skey,""))
		var has_item:bool=not id.is_empty() and data.catalog.has(id)
		var hot:=zone(68,sy,192,45,("pick/"+id) if has_item else "group/1")
		var sel:bool=has_item and id==picked
		rect(68,sy,192,45,Color("1b2c31") if has_item else Color("101b1f"),4)
		rect(68,sy,192,45,AMBER if sel else (Color("5a757d") if hot else TACT_BORDER),4,2 if sel else 1)
		label(78,sy+13,sname,11,MINT if has_item else MUTED,0,true)
		if has_item:
			icon(id,234,sy+22.5,34.)
			label(78,sy+32,item_name(id),13,IV,0,true)
		else:
			label(78,sy+32,"— 空槽 —",12,MUTED)

	rect(56,600,216,240,TACT_CARD,6)
	rect(56,600,216,240,TACT_BORDER,6,1)
	brackets(59,603,210,234,Color(TACT_BORDER,.8),8.,1.)
	label(72,622,"体况遥测",15,MINT,0,true)
	var mini_vitals:=[
		["生命","%d"%roundi(float(s.hp)),float(s.hp)/100.,MINT if float(s.hp)>=35. else DANGER],
		["体温","%.1f°C"%float(s.temperature),clampf((float(s.temperature)-33.)/4.2,0.,1.),IV if float(s.temperature)>=35.8 else AMBER],
		["电量","低温关机" if s.phone_frozen else "%d%%"%roundi(float(s.battery)),float(s.battery)/100.,COLD_BLUE if float(s.battery)>=20. else DANGER],
		["衣物湿度",wetness_label(s.wetness),float(s.wetness),SOFT if float(s.wetness)<.5 else AMBER]
	]
	for k in 4:
		var my:=656.+float(k)*44.
		label(72,my,mini_vitals[k][0],13,SOFT)
		if data.season!=2:mlabel(254,my,mini_vitals[k][1],14,mini_vitals[k][3],2,true)
		rect(72,my+16.,182.,5.,Color("1c2c30"),2)
		rect(72,my+16.,182.*meter_fraction(float(mini_vitals[k][2])),5.,mini_vitals[k][3],2)

	# Center 5x3 Tactical Inventory Grid
	grid(false)

	# Right Tactical Dossier Card (x=1086..1544)
	rect(1086,128,458,640,TACT_CARD,6)
	topo_lines(Rect2(1088,130,454,636),Color("86a8b008"))
	rect(1086,128,458,640,TACT_BORDER,6,1)
	brackets(1090,132,450,632,Color(AMBER,.65),9.,1.5)
	label(1110,154,"装备档案    /    FIELD KIT",15,AMBER,0,true)
	draw_texture_rect(ui_tex("seal_qinling"),Rect2(1490,138,28,28),false,Color(1.,1.,1.,.82))
	line(1110,180,1520,180,TACT_BORDER)
	if picked!="":
		var item:Dictionary=data.catalog[picked]
		var qty:=int(data.inventory.get(picked,0))
		var worn:bool=data.equipped.values().has(picked)
		var toggle:bool=picked in GROUPS[1]
		# Calibration crosshair box behind item showcase
		rect(1110,196,410,206,Color("0d171bb8"),5)
		rect(1110,196,410,206,TACT_BORDER,5,1)
		line(1315,204,1315,394,Color("ffffff12"))
		line(1122,299,1508,299,Color("ffffff12"))
		draw_circle(Vector2(1315,299),72.,Color("ffffff0c"),false,1.,true)
		icon(picked,1315,299,172.)
		if picked=="phone":
			phone_card(s)
			if Time.get_ticks_msec()<note_until:label(1062,824,timed_note,17,AMBER,2,true,true)
			action(1086,784,220,56,"个人档案    I","profile")
			action(1324,784,220,56,"返回穿越    Tab","close",true)
			return
		slabel(1110,428,item_name(picked),28,IV,0,true)
		mlabel(1520,428,"x %d"%qty,22,AMBER,2,true)
		var bedding:bool=item.effects.has("rest_heat")
		var spread:bool=s.bedding.has(picked)
		var state_txt:String=["已收起","右手持杖","双手持杖"][int(data.pole_count)] if picked=="poles" else ("穿着中" if worn else "已携带")
		if spread:state_txt="已铺开"
		mlabel(1110,466,"%s     |     单件 %.2f kg"%[state_txt,float(item.weight_kg)],15,SOFT)
		draw_dashed_line(Vector2(1110,492),Vector2(1520,492),TACT_BORDER,1,6)
		# Attribute & Status Pills
		var px_c:=1110.
		var py_p:=522.
		for part in ui._benefit(item).split("   ",false):
			var pw:=normal.get_string_size(part,0,-1,text_size(13)).x+18.
			if px_c+pw>1520.:
				px_c=1110.
				py_p+=32.
			px_c+=pill(px_c,py_p,part,Color("1a3034"),MINT,13)+8.
		for badge in status_badges(picked,false):
			var bcol:Color=badge[1]
			var bw:=normal.get_string_size(str(badge[0]),0,-1,text_size(13)).x+18.
			if px_c+bw>1520.:
				px_c=1110.
				py_p+=32.
			px_c+=pill(px_c,py_p,str(badge[0]),Color(bcol,.18),bcol,13)+8.
		wrap_label(1110,598,410,NOTES.get(picked,""),14,SOFT,22.)
		var use:bool=bedding or picked in GROUPS[4] or picked in GROUPS[5] or picked in GROUPS[6] or picked in ["power_bank","cheap_power_bank","water_filter","pocket_camera","lnt_bag"]
		if picked=="bike":
			label(1110,708,"B 下车或召回骑行" if data.get("touring",false) else "B 上下车 / E 停放或推车 / V 扛车",17,MINT)
		elif pending==picked:
			action(1110,694,252,52,"确认丢弃一件","drop",true)
			action(1374,694,146,52,"取消","cancel",false,false,true)
		else:
			var verb:="脱下" if worn else "穿上"
			if not toggle:
				verb="使用" if use else ("查看地图" if picked=="paper_map" else str({"wild_track":"手机地图自动显示","poles":["取出单杖","切换双杖","收起双杖"][int(data.pole_count)],"crampons":"湿岩和雪地生效","knee_brace":"自动佩戴","tent":"营地按 T 搭建","headlamp":"按 F 开关","stove_kit":"背风/营地提供热水","whistle":"呼救时加快定位","pack_cover":"暴雨护包护果护电","folding_umbrella":"微风防雨 / 怕大风","camp_chair":"坐休回体+35%","cut_toothbrush":"UL 精神图腾"}.get(picked,"休整时生效")))
				if picked=="pocket_camera":verb="咔嚓打卡"
				elif picked=="lnt_bag":verb="应急套身" if (float(s.wetness)>0.45 or not data.equipped.has("outer")) else "应急套身（未潮湿）"
				elif picked=="toothpaste":verb="挤牙膏续命" if float(s.energy)<15. else "使用"
			if bedding:verb="收起" if spread else "铺开休息"
			action(1110,694,252,52,verb,"poles" if picked=="poles" else "equip" if toggle else ("map" if picked=="paper_map" else "use"),true,not (toggle or use or picked in ["paper_map","poles"]))
			action(1374,694,146,52,"丢弃","confirm",false,false,true)
	else:label(1315,430,"暂无物品",22,SOFT,1)
	if Time.get_ticks_msec()<note_until:label(1062,824,timed_note,17,AMBER,2,true,true)
	action(1086,784,220,56,"个人档案    I","profile")
	action(1324,784,220,56,"返回穿越    Tab","close",true)

func wetness_label(wetness:float)->String:
	return "<1%" if wetness>0. and wetness<.01 else "%d%%"%roundi(wetness*100.)

func compass_bar(cx:float,cy:float,w:float,sim:Variant)->void:
	var heading_deg:=0.
	var ppos:=Vector3.ZERO
	if sim!=null and is_instance_valid(sim.scene) and sim.scene.get("player")!=null:
		heading_deg=fposmod(-rad_to_deg(float(sim.scene.player.rotation.y)),360.)
		ppos=sim.scene.player.position
	var half_fov:=70.
	var left_x:=cx-w*.5
	var right_x:=cx+w*.5
	gradient(Rect2(left_x,cy-18.,w*.5,34.),Color("0a141600"),Color("0a141666"),true)
	gradient(Rect2(cx,cy-18.,w*.5,34.),Color("0a141666"),Color("0a141600"),true)
	line(left_x,cy,right_x,cy,Color(PARCH,.38),1.)
	# Center vermilion pointer
	draw_colored_polygon(PackedVector2Array([Vector2(cx,cy-2.),Vector2(cx-5.,cy-10.),Vector2(cx+5.,cy-10.)]),VERM)
	var dirs:={0:"北",45:"东北",90:"东",135:"东南",180:"南",225:"西南",270:"西",315:"西北"}
	var start_deg:=floori((heading_deg-half_fov)/15.)*15
	for d_idx in range(start_deg,ceili(heading_deg+half_fov)+1,15):
		var deg:=posmod(d_idx,360)
		var delta:=fposmod(float(d_idx)-heading_deg+540.,360.)-180.
		if absf(delta)>half_fov:continue
		var tx:=cx+(delta/half_fov)*(w*.5)
		var edge_fade:=1.-smoothstep(half_fov*.72,half_fov,absf(delta))
		var major:=deg%45==0
		line(tx,cy,tx,cy+(7. if major else 4.),Color(PARCH,(0.85 if major else 0.45)*edge_fade),1.5 if major else 1.)
		if major:
			label(tx,cy+18.,str(dirs.get(deg,"")),14 if deg%90==0 else 12,Color(IV,.92*edge_fade),1,deg%90==0,true)
	# Nearest ahead marker when GPS / phone nav is active
	if sim!=null and data.get("navigation",false) and sim.get("markers") is Array:
		var best_m:Dictionary={}
		var best_d:=INF
		for m in sim.markers:
			if m is Dictionary and m.has("at"):
				var dist_m:float=Vector2(ppos.x-m.at.x,ppos.z-m.at.z).length()
				if dist_m>8. and dist_m<best_d:
					best_d=dist_m;best_m=m
		if not best_m.is_empty():
			var dv:Vector3=best_m.at-ppos
			var bearing:=fposmod(rad_to_deg(atan2(dv.x,-dv.z)),360.)
			var mdelta:=fposmod(bearing-heading_deg+540.,360.)-180.
			if absf(mdelta)<=half_fov*.85:
				var mx:=cx+(mdelta/half_fov)*(w*.5)
				draw_colored_polygon(PackedVector2Array([Vector2(mx,cy-13.),Vector2(mx+5.,cy-8.),Vector2(mx,cy-3.),Vector2(mx-5.,cy-8.)]),AMBER)
				label(mx,cy-22.,"%s %.0fm"%[str(best_m.get("label","")),best_d],12,AMBER,1,true,true)

func meter_fraction(value:float)->float:
	return clampf(ceilf(value*4.)*.25 if data.season==2 else value,0.,1.)

func trauma_color(value:float)->Color:
	if value>=85.:return Color("dc3855")
	if value>=50.:return Color("ff5a44")
	if value>=40.:return Color("ff8745")
	return Color("ffc65a") if value>=25. else Color("f3e598")

func trend_text(part:String)->String:
	var s:Dictionary=data.state
	var trend:=int(s.trend.get(part,0))
	return " ↓" if trend<0 else (" ↑" if trend>0 else "")

func vital_ring(x:float,y:float,index:int,frac:float,txt_below:String,col:Color,pulse:bool=false)->void:
	var pos:=Vector2(x,y)
	frac=meter_fraction(frac)
	var r:=25.
	var alpha:=1. if not pulse else (.78+.22*sin(anim_t*6.))
	draw_circle(pos,r+2.,Color("0a14167a"),true,-1,true)
	draw_arc(pos,r,0,TAU,48,Color(PARCH,.25),2.2,true)
	draw_arc(pos,r,-PI*.5,TAU*clampf(frac,.005,1.)-PI*.5,48,Color(col,alpha),3.,true)
	if index==0:
		# Thermometer glyph
		line(x,y-10.,x,y+5.,IV,2.4)
		draw_circle(Vector2(x,y+7.),4.2,IV)
	elif index==1:
		# Bolt (Stamina)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(3,-11),pos+Vector2(-8,1),pos+Vector2(-1,1),pos+Vector2(-4,11),pos+Vector2(8,-2),pos+Vector2(1,-2)]),IV)
	elif index==2:
		# Grain / Energy
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-10,7),pos+Vector2(-3,-6),pos+Vector2(3,-10),pos+Vector2(9,-9),pos+Vector2(10,-3),pos+Vector2(4,5),pos+Vector2(-2,8)]),IV)
		line(x-6,y+6,x+5,y-5,INK,1.8)
	elif index==3:
		# Droplet (Hydration)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(0,-11),pos+Vector2(-7,-1),pos+Vector2(-8,4),pos+Vector2(-5,8),pos+Vector2(0,10),pos+Vector2(5,8),pos+Vector2(8,4),pos+Vector2(7,-1)]),IV)
	else:
		# Medical cross (HP) — distinct from the live heart-rate widget beside it.
		rect(x-2.8,y-9.,5.6,18.,IV,1.4)
		rect(x-9.,y-2.8,18.,5.6,IV,1.4)
	if data.season!=2:mlabel(x,y+38.,txt_below,14,col if pulse else IV,1,true,true)

func weather_sign(x:float,y:float,id:String)->void:
	if id=="clear":
		draw_circle(Vector2(x,y),9,IV,false,1.8,true)
		for j in 8:
			var v:=Vector2.from_angle(j*PI/4)
			draw_line(Vector2(x,y)+v*13,Vector2(x,y)+v*18,IV,1.8,true)
	elif id=="wind":
		for j in 3:
			var u:=x+9-6*absf(j-1)
			var h:=y+(j-1)*8
			line(x-16+j*2,h,u,h,IV,2.)
			draw_arc(Vector2(u,h-3),3.5,-PI*.5,PI*.5,16,IV,2.,true)
	elif id=="fog":
		for i in 3:line(x-18+i*3,y-8+i*8,x+17-i*3,y-8+i*8,IV,2.4)
	else:
		for p in [Vector3(-9,0,7.5),Vector3(-1,-5,10.5),Vector3(9,-1,8)]:
			draw_circle(Vector2(x+p.x,y+p.y),p.z,IV,true,-1,true)
		if id in ["rain","snow"]:
			for j in 3:line(x-8+j*8,y+11,x-11+j*8,y+17,IV,1.8)

func _ecg_sample(t:float)->float:
	return .16*exp(-pow((t-.16)/.035,2.))-.18*exp(-pow((t-.25)/.014,2.))+1.*exp(-pow((t-.29)/.015,2.))-.34*exp(-pow((t-.33)/.016,2.))+.26*exp(-pow((t-.50)/.055,2.))

func draw_hr_pulse(x:float,y:float,hr_val:int,hr_trend:int,hr_strained:bool,show_num:bool)->void:
	var hr_col:=VERM if hr_strained else (AMBER if hr_val>=135 else (MINT if (hr_trend<0 and hr_val>=110) else Color(IV,.90)))
	var intensity:=clampf((float(hr_val)-68.)/102.,0.,1.)
	var p:=fposmod(hr_phase,1.)
	var beat:=exp(-pow((p-.14)/.055,2.))+.55*exp(-pow((p-.30)/.065,2.))
	var vib:=smoothstep(.22,.85,intensity)*(2.1 if hr_strained else 1.1)*(.35+.65*beat)
	var jitter:=Vector2(sin(anim_t*52.),cos(anim_t*61.))*vib
	var hpos:=Vector2(x+9.,y)+jitter
	if p<.85:
		var ring_r:=7.5+p*(8.5+7.5*intensity)
		var ring_a:=(1.-p/.85)*(.30+.38*intensity)
		draw_arc(hpos,ring_r,0.,TAU,28,Color(hr_col,ring_a),1.4,true)
	var sc:=1.+(.13+.22*intensity)*beat
	var pts:=PackedVector2Array()
	for pt in [Vector2(-8,-3),Vector2(-5,-6),Vector2(-2,-6),Vector2(0,-3),Vector2(2,-6),Vector2(5,-6),Vector2(8,-3),Vector2(8,0),Vector2(0,8),Vector2(-8,0)]:
		pts.append(hpos+pt*sc)
	draw_colored_polygon(pts,hr_col)
	var wx:=x+26.
	var wave_w:=56. if show_num else 76.
	rect(wx-4.,y-13.,wave_w+8.,26.,Color("0a141668"),5)
	line(wx,y+2.,wx+wave_w,y+2.,Color(PARCH,.16),1.)
	var cycles:=lerpf(1.15,2.55,intensity)
	var amp:=lerpf(6.5,11.5,intensity)
	var wave:=PackedVector2Array()
	for i in 33:
		var u:=float(i)/32.
		var t:=fposmod(hr_phase-(1.-u)*cycles,1.)
		var sy:=y+2.-_ecg_sample(t)*amp
		wave.append(Vector2(wx+u*wave_w,sy))
	draw_polyline(wave,hr_col,1.7,true)
	draw_circle(wave[-1],2.1+beat*1.2,Color(hr_col,1.))
	if show_num:
		var hr_arrow:=" ↑" if hr_trend>0 else (" ↓" if hr_trend<0 else "")
		mlabel(wx+wave_w+10.,y+1.,"%d%s"%[hr_val,hr_arrow],17,hr_col,0,true,true)

func hud_page()->void:
	var s:Dictionary=data.state
	var distance:=float(data.route_progress)
	var l:=44.-pad.x
	var r:=1556.+pad.x
	var y:=46.-pad.y
	var b:=836.+pad.y
	# Subtle breathable corner vignette (Direction B)
	gradient(Rect2(-pad.x,-pad.y,1600+pad.x*2.,120),Color("07111455"),Color("07111400"))
	gradient(Rect2(-pad.x,b-90.,1600+pad.x*2.,160+pad.y),Color("07111400"),Color("07111472"))

	var sim:Variant=get_node_or_null("/root/Scenario")
	var trail:Variant=sim.trail if sim!=null else null
	var frost_val:=float(sim.core.frost) if (sim!=null and sim.core!=null) else 0.
	if data.effects and trail!=null and float(s.dizzy)>8.:
		var dizzy:=smoothstep(8.,64.,s.dizzy)
		var hypoxia:=float(s.altitude_stage)/3.
		var breath:=.5+.5*sin(trail.timer*2.7)
		var width:=1600.+pad.x*2.
		var height:=900.+pad.y*2.
		var depth:=.13+.14*dizzy+hypoxia*(.08+.09*breath)
		var tint:=Color(.035,.048,.075,.36*dizzy+hypoxia*(.28+.17*breath))
		gradient(Rect2(-pad.x,-pad.y,width*depth,height),tint,Color(tint,0.),true)
		gradient(Rect2(1600.+pad.x-width*depth,-pad.y,width*depth,height),Color(tint,0.),tint,true)
		gradient(Rect2(-pad.x,-pad.y,width,height*depth),tint,Color(tint,0.))
		gradient(Rect2(-pad.x,900.+pad.y-height*depth,width,height*depth),Color(tint,0.),tint)
		draw_rect(Rect2(-pad.x,-pad.y,width,height),Color(0.,0.,.015,trail.vision_pulse()*(.48*dizzy+.23*hypoxia)))
	var shroom_val:=float(s.get("buffs",{}).get("shroom_trip",0.))
	if data.effects and shroom_val>0.:
		var pulse:=clampf(shroom_val/10.,0.,1.)*(.72+.28*sin(anim_t*3.5))
		var mag:=Color(.82,.25,.95,.28*pulse)
		var cyan:=Color(.18,.92,.85,.22*pulse)
		var width:=1600.+pad.x*2.
		var height:=900.+pad.y*2.
		gradient(Rect2(-pad.x,-pad.y,width*.22,height),mag,Color(mag,0.),true)
		gradient(Rect2(1600.+pad.x-width*.22,-pad.y,width*.22,height),Color(cyan,0.),cyan,true)
		gradient(Rect2(-pad.x,-pad.y,width,height*.20),cyan,Color(cyan,0.))
		gradient(Rect2(-pad.x,900.+pad.y-height*.20,width,height*.20),Color(mag,0.),mag)
	var illusion:=smoothstep(.25,.92,float(s.get("delirium",0.)))
	if data.effects and (frost_val>.04 or illusion>0.):
		var frost:=Color(.62,.86,1.,.38*frost_val).lerp(Color(.92,.24,.06,.42+.08*sin(s.elapsed*2.)),illusion)
		gradient(Rect2(-pad.x,-pad.y,1600+pad.x*2.,135),frost,Color(frost,0.))
		gradient(Rect2(-pad.x,b-88,1600+pad.x*2.,150),Color(frost,0.),frost)

	if sim.radio.raised:
		rect(555.,y-16.,490.,46.,Color("071114ce"),10.)
		for i in 3:
			rect(572.+i*9.,y+18.-i*5.,6.,7.+i*5.,MINT if i<sim.radio.bars else SOFT,1.)
		label(820.,y+6.,sim.radio.status,18,IV,1,true,true)
	elif data.navigation and s.battery>0.:
		compass_bar(800.,y-4.,520.,sim)
		if sim.rescue.stage!="contact":
			var wx:Dictionary=data.phone_weather
			mlabel(800.,y+40.,"海拔 %.0f m   /   %s   气温 %.1f°C"%[s.altitude,("上次记录 " if wx.get("offline",false) else "")+str(wx.label),wx.air_temperature],16,IV,1,true,true)
			if not data.hide_progress:
				mlabel(800.,y+63.,"余程 %.0f m  /  导航中  %d%%"%[maxf(0.,data.route_length-distance),ceili(s.battery)],14,AMBER if s.battery<=15. else IV,1,true,true)

	# Top Left: Poetic Chapter & Fading Landmark Title (Direction B)
	mount(l,y-10,.78,OCHRE)
	label(l+46.,y+2.,"0%d · %s"%[int(data.chapter),str(data.chapter_name)],16,Color(IV,.88),0,true,true)
	var lm_alpha:=float(data.get("landmark_alpha",0.))
	var lm_name:=str(data.get("landmark",""))
	if lm_alpha>.02 and not lm_name.is_empty():
		label(l,y+38.,lm_name,26,Color(IV.r,IV.g,IV.b,lm_alpha*.96),0,true,true)

	# Active Route Guidance Banner (only when triggered)
	if trail!=null and trail.guide_t>0. and not trail.slide and trail.falling<=0.:
		gradient(Rect2(l,y+72.,560.,74.),Color("0c191bd4"),Color("0c191b00"),true)
		rect(l,y+72.,3.,74.,VERM)
		label(l+16.,y+93.,trail.guide,17,OCHRE,0,true,true)
		var detail:String=sim.get_node("Handheld").instruction(trail.sub) if sim.has_node("Handheld") else trail.sub
		label(l+16.,y+124.,detail,17 if sim.has_node("Handheld") else 15,IV,0,false,true)

	var pace_label:String={"jog":"慢跑","fast":"快跑","push":"推车","carry":"扛车"}.get(sim.last_move_mode,"")
	if sim.bike.mode=="ride":
		pace_label="%s  %.1f km/h"%[sim.bike.pace(),sim.bike.speed*3.6]
		var power:float=sim.bike.sprint_blend()
		if power>0.:
			rect(r-132.,y+14.,132.,3.,Color("0c191baa"))
			rect(r-132.,y+14.,132.*power,3.,OCHRE)
	if pace_label!="":mlabel(r,y,pace_label,19,IV,2,true,true)
	var symptoms:String=sim.core.condition_text()
	if symptoms!="":label(r,y+28.,symptoms,16,AMBER,2,true,true)
	var buff_specs:=[
		["warmer","暖贴",OCHRE,240.],["foot_warmer","暖脚",OCHRE,300.],
		["satiety","耐饿",PINE_SOFT,240.],["electrolyte","电解质",MINT,180.],
		["painkiller","止痛",IV,300.],["altitude","高原安" if s.altitude_med_until>s.elapsed else "吸氧",COLD_BLUE,300.],
		["fever","退热",COLD_BLUE,300.],["blister","护足",PARCH,360.],["caffeine","提神",AMBER,150.],
		["plastic_wrap","垃圾袋",SOFT,180.],["shroom_trip","见手青",Color("e066ff"),45.],
		["stomach_upset","闹肚子",AMBER,120.]
	]
	var buffs:Dictionary=s.get("buffs",{})
	var tag_x:=r
	var tag_y:=y+58.
	for bs in buff_specs:
		var rem:=float(buffs.get(bs[0],0.))
		if rem>0.:
			var btxt:=str(bs[1])
			var bw:=normal.get_string_size(btxt,0,-1,text_size(12)).x+14.
			tag_x-=bw
			rect(tag_x,tag_y-11.,bw,22.,Color("e7e1ccdb"),3)
			if data.season!=2:rect(tag_x,tag_y+9.,bw*clampf(rem/float(bs[3]),0.,1.),2.,bs[2])
			label(tag_x+bw*.5,tag_y-1.,btxt,12,INK,1,true)
			tag_x-=6.
	var state_flags:=""
	if data.shelter:state_flags+="背风处  "
	if data.resting:state_flags+="休整中  "
	if sim.core.supply_rate()>1.:state_flags+="食水消耗增加  "
	if data.light:state_flags+="头灯"
	if not state_flags.is_empty():
		label(r,tag_y+24.,state_flags.strip_edges(),13,MINT,2,true,true)

	if handheld!=null:
		handheld.panel.instruments(self)
		return
	if data.get("touring",false):
		var travel_text:="%.0f m"%data.travelled if data.travelled<1000. else "%.2f km"%(data.travelled/1000.)
		mlabel(l,b-16.,"骑行畅游  /  已行 "+travel_text,17,IV,0,true,true)
		var help:="B 召回骑行  /  W + 空格 攀爬"
		if sim.bike.mode=="ride":help="W 骑行  /  长按 Shift 加速  /  空格小跳, 长按抬轮  /  A D 转向  /  S 刹车  /  B 下车"
		elif sim.bike.attached():help="B 骑行  /  E 停放"
		label(r,b-16.,help,16,IV,2,true,true)
		label(r,b+14.,"M 地图  /  F 头灯  /  Esc 暂停",14,Color(IV,.78),2,false,true)
		if sim.rescue.stage!="contact" and data.hint!="":
			label(800,b-36.,data.hint,18,IV,1,true,true)
		return

	# Bottom Left: Organic Circular Survival Indicators + BPM (Direction B)
	var temp_v:=float(s.temperature)
	if data.effects and s.delirium>.45 and data.season!=2 and fmod(s.elapsed,2.6)<.68:
		temp_v=38.7+.4*sin(s.elapsed)
	var stam_v:=float(s.stamina)
	var ener_v:=float(s.energy)
	var hydr_v:=float(s.hydration)
	var hp_v:=float(s.hp)
	var temp_frac:=clampf((temp_v-33.)/4.2,0.,1.)
	var temp_col:=VERM if temp_v<35.8 else Color("e07b53")
	vital_ring(l+28.,b-26.,0,temp_frac,"%.1f°C"%temp_v,temp_col,temp_v<35.8)
	vital_ring(l+96.,b-26.,1,stam_v/100.,"%d"%roundi(stam_v),DANGER if stam_v<22. else OCHRE,stam_v<22.)
	vital_ring(l+164.,b-26.,2,ener_v/100.,"%d"%roundi(ener_v),DANGER if ener_v<22. else Color("e2b659"),ener_v<22.)
	vital_ring(l+232.,b-26.,3,hydr_v/100.,"%d"%roundi(hydr_v),DANGER if hydr_v<22. else PINE_SOFT,hydr_v<22.)
	var bpm_x:=l+280.
	if hp_v<99.5:
		vital_ring(l+300.,b-26.,4,hp_v/100.,"%d"%roundi(hp_v),DANGER if hp_v<35. else Color("f08a75"),hp_v<35.)
		bpm_x=l+346.
	var hr_val:=roundi(float(s.get("hr",72.)))
	var hr_trend:=int(s.get("hr_trend",0))
	var hr_strained:=bool(s.get("exertion_strained",false))
	draw_hr_pulse(bpm_x,b-27.,hr_val,hr_trend,hr_strained,data.season!=2)
	var wet_text:="衣湿 "+wetness_label(s.wetness)
	if data.season==2:wet_text="衣物湿透" if s.wetness>.7 else ("衣物潮湿" if s.wetness>.22 else ("衣物微湿" if s.wetness>0. else "衣物干爽"))
	mlabel(bpm_x,b-4.,wet_text,15,COLD_BLUE if s.wetness<.5 else AMBER,0,true,true)
	var worst:=""
	for part:String in s.damage:
		if worst=="" or float(s.damage[part])>float(s.damage[worst]):worst=part
	if worst!="" or s.dizzy>=15.:
		var info:="眩晕   " if s.dizzy>=15. else ""
		var tint:=AMBER
		if worst!="":
			tint=trauma_color(s.damage[worst])
			info+=sim.core.PARTS[worst]+trend_text(worst)
		if data.season==2:
			draw_circle(Vector2(l+24.,b-72.),10.,Color(tint,.32))
			draw_circle(Vector2(l+24.,b-72.),6.,tint)
			if worst!="":label(l+34.,b-72.,trend_text(worst),18,tint,0,true,true)
		else:label(l,b-72.,info,15,tint,0,true,true)

	# Bottom Right: Minimalist Parchment-Framed Quick-Slots (Direction B)
	var slot1:="water"
	for did:String in ["water","maidong","pocari","thermos","cola","redbull","instant_coffee"]:
		if data.inventory.has(did):slot1=did;break
	var slot2:="bar"
	for fid:String in ["bar","snickers","jerky","egg_sausage","trail_mix","white_rabbit","energy_gel","biscuit","naan","cherry_tomatoes","watermelon","zhacai","latiao","laoganma","seaweed_soup","instant_noodles","freeze_dried_rice","hotpot"]:
		if data.inventory.has(fid):slot2=fid;break
	var slot3:="shell"
	for oid:String in ["down","shell","fake_shell","hiking_poncho","disposable_poncho"]:
		if data.inventory.has(oid):slot3=oid;break
	var ids:=[slot1,slot2,slot3,"headlamp"]
	for i in 4:
		var id:String=ids[i]
		var n:=int(data.inventory.get(id,0))
		var sx:=r-276.+float(i)*71.
		var sy:=b-64.
		var active_slot:bool=data.equipped.values().has(id) or (i==3 and bool(data.light))
		rect(sx,sy,62.,62.,Color("0c16187c"),3)
		rect(sx,sy,62.,62.,Color(AMBER,.85) if active_slot else Color(PARCH,.38),3,1)
		brackets(sx+2.,sy+2.,58.,58.,Color(PARCH,.45),5.,1.)
		icon(id,sx+31.,sy+32.,46.,1. if n>0 else .26)
		mlabel(sx+8.,sy+12.,["1","2","3","F"][i],12,PARCH,0,true,true)
		if i<2:mlabel(sx+56.,sy+52.,"x%d"%n,12,IV,2,true,true)
		if active_slot:rect(sx+16.,sy+59.,30.,2.5,AMBER)
	label(r,b+18.,("G "+["取杖","双杖","收杖"][int(data.pole_count)]+" · " if data.inventory.has("poles") else "")+"Tab 背包 · I 档案 · M 地图 · Esc 暂停",13,Color(IV,.56),2,false,true)

	# Balance Arc / Crouch / Center Hints
	if float(s.risk)>27. and trail!=null and not trail.slide:
		var n:=float(data.tilt)
		var meter:=b-134.
		var tint:=AMBER if n!=0. else IV
		draw_arc(Vector2(800.,meter+110.),110.,-PI*.5-.55,-PI*.5+.55,32,Color("0c161899"),6.,true)
		draw_arc(Vector2(800.,meter+110.),110.,-PI*.5-.55,-PI*.5+.55,32,Color(PARCH,.65),1.5,true)
		var ang:=-PI*.5+clampf(n*float(s.risk)*.005,-.52,.52)
		var dot_p:=Vector2(800.,meter+110.)+Vector2(cos(ang),sin(ang))*110.
		draw_circle(dot_p,7.,tint)
		var caution:="注意脚下"
		if n!=0:caution="向左偏 / 按 D 或减速" if n<0 else "向右偏 / 按 A 或减速"
		if sim.bike.mode=="ride":
			var climb:bool=sim.data_env.get("up_grade",0.)>.18
			var help:="连按 W 爬坡" if climb else "连按 S 稳车"
			caution=("左偏  按 D" if n<0. else ("右偏  按 A" if n>0. else "车身不稳"))+"  /  "+help
		label(800.,meter-24.,caution,17,tint,1,true,true)
	elif trail!=null and trail.crouch:
		label(800.,b-108.,"蹲行",16,MINT,1,true,true)

	if sim.rescue.stage=="contact":return
	var a:=b-36.
	for key in ["hint","warning"]:
		if data[key]!="":
			label(800,a,data[key],19,AMBER if key=="warning" else IV,1,true,true)
			a-=36

# Renderer choice applies to the next process only. Keep normal starts on Mobile.
func display_rows(x:float,y:float)->void:
	var extent:=get_window().size
	if fullscreen and target_height>0:
		extent=Vector2i(roundi(float(extent.x)*target_height/extent.y),target_height)
	var resolution:="%d × %d"%[extent.x,extent.y]
	if target_height==0:resolution="自动  "+resolution
	var options:=[["显示模式  F11","全屏" if fullscreen else "窗口","fullscreen"],
		["渲染分辨率" if fullscreen else "窗口分辨率",resolution,"resolution"],
		["文字大小",TEXT_MODES[text_mode],"font"]]
	for row in options:
		var hot:=zone(x,y,420,44,row[2])
		rect(x,y,420,44,Color("14272aee") if hot else Color("101c21ba"),3)
		label(x+14,y+22,row[0],16,SOFT,0,false,true)
		label(x+406,y+22,str(row[1])+"   >",17,AMBER if hot else IV,2,true,true)
		y+=46.

func _quality_row()->void:
	var high:=RenderingServer.get_current_rendering_method()=="forward_plus"
	var target:="Mobile" if high else "高画质 Forward+"
	var hot:=zone(1110,96,420,46,"quality")
	rect(1110,96,420,46,Color("101c21ac"),3)
	var tone:=AMBER if hot or pending=="quality" else IV
	var current:="高画质 Forward+" if high else "标准 Mobile"
	if pending=="quality":
		label(1518,119,"再次点击重启并切换到 "+target,17,tone,2,true,true)
	elif pending=="launch_failed":
		label(1518,119,"启动失败, 点击重试",17,tone,2,true,true)
	else:
		label(1518,119,current+"    /    切换到 "+target+"   >",17,tone,2,false,true)
	if hot:line(1122,141,1518,141,tone,1.)

func _renderer_args()->PackedStringArray:
	var high:=RenderingServer.get_current_rendering_method()=="forward_plus"
	var args:=PackedStringArray(["--rendering-method","mobile" if high else "forward_plus"])
	if OS.has_feature("editor"):
		args.append_array(["--path",ProjectSettings.globalize_path("res://")])
	return args

func _draw()->void:
	hits.clear()
	if data.is_empty():return
	match section:
		"title","brief","check","loading":approach()
		"prep":shop_page()
		"bag":pack_page()
		"hud":
			var sim:Variant=get_node("/root/Scenario")
			if sim.phase!="dying":hud_page()
			sim.rescue.draw(self)
			if sim.phase=="play":
				sim.discoveries.draw(self)
				sim.intro_call.draw(self)
		"profile","map":journal.draw(self,get_node("/root/Scenario"))
	if section=="title" and OS.get_name()=="Windows" and handheld==null:
		_quality_row()
		if desktop:display_rows(1110,144)
	if desktop and section=="pause":display_rows(124,678)
	if focus_key!="":
		for h in hits:
			if h[1]==focus_key:draw_rect(h[0].grow(2),IV,false,2.)

func locate(point:Vector2)->String:
	for j in range(hits.size()-1,-1,-1):
		if hits[j][0].has_point(point):return hits[j][1]
	return ""

func select(key:String)->void:
	var arg:=key.get_slice("/",1) if key.contains("/") else picked
	var op:=key.get_slice("/",0)
	if op=="drop" and (pending!=picked or picked.is_empty()):return
	if op=="quality" and section=="title" and OS.get_name()=="Windows":
		if pending!="quality":pending="quality"
		elif OS.create_instance(_renderer_args())>0:
			pending=""
			get_node("/root/Campaign").request_exit()
		else:pending="launch_failed"
		queue_redraw()
		return
	pending=""
	match op:
		"fullscreen","resolution","font":change_display(op)
		"pick":picked=arg
		"group":group=int(arg);page=0;update_state(data)
		"page":page=maxi(0,page+(-1 if arg=="prev" else 1))
		"sausage_out":
			timed_note="真想吃烤肠建议现在返回主菜单"
			note_until=Time.get_ticks_msec()+3500
			get_tree().create_timer(3.6).timeout.connect(queue_redraw)
		"confirm":pending=picked
		"left","right":ui.hiker.rotation.y+=PI/6.*(1. if op=="left" else -1.)
		"gait":ui.hiker.set_motion(0. if ui.hiker.target_speed>0. else 1.28,true)
		"zoom":zoom=not zoom;compose()
		"close":ui.set_overlay("bag")
		"map","profile":
			if op=="map" and section=="bag" and picked in ["paper_map","phone"]:ui.command.emit("source",{"id":"paper" if picked=="paper_map" else "phone"})
			ui.set_overlay(op)
		"source","navigation":ui.command.emit(op,{"id":arg})
		"dismiss":ui.set_overlay(section)
		"vital":journal.selected=int(arg)
		"contours":journal.contours=not journal.contours
		"rescue":ui.command.emit("rescue",{})
		"full","quick","five","tour","exit","title","brief","prep","check","buy","sell","equip","drop","preset","character","start","use","poles","season":
			ui.command.emit(op,{"id":arg})
			if section=="bag" and op in ["use","drop"]:
				timed_note=ui.view.get("hint","")
				note_until=Time.get_ticks_msec()+3000
				get_tree().create_timer(3.1).timeout.connect(queue_redraw)
			update_state(ui.view)
	queue_redraw()

func _input(e:InputEvent)->void:
	if section=="pause":
		if not desktop or not e is InputEventMouse:return
	elif section not in ["prep","bag","title","brief","check","profile","map"]:return
	if e is InputEventMouse:
		var p:Vector2=get_global_transform_with_canvas().affine_inverse()*e.position
		var key:=locate(p)
		if e is InputEventMouseMotion:
			if start_drag and section=="prep" and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
				ui.hiker.rotation.y+=e.relative.x*.011
			if hover!=key or not focus_key.is_empty():hover=key;focus_key="";queue_redraw()
		elif e is InputEventMouseButton:
			if e.button_index==MOUSE_BUTTON_LEFT:
				start_drag=e.pressed and key=="rotate"
				if e.pressed and key!="" and key!="rotate":select(key)
			elif key=="rotate" and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				zoom=e.button_index==MOUSE_BUTTON_WHEEL_UP
				compose()
			elif section in ["bag","prep"] and key!="rotate" and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and listing().size()>15:
				select("page/prev" if e.button_index==MOUSE_BUTTON_WHEEL_UP else "page/next")
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE and section not in ["bag","profile","map"]:
			select({"prep":"brief","brief":"title","check":"prep","title":"title"}[section])
			get_viewport().set_input_as_handled()
			return
		if e.keycode==KEY_ENTER and section in ["title","brief","check"] and focus_key=="":
			select({"title":"five","brief":"prep","check":"start"}[section])
			get_viewport().set_input_as_handled()
			return
		if e.keycode==KEY_TAB and section not in ["bag","profile","map"]:
			var targets:Array=[]
			for h in hits:
				if h[1]!="rotate":targets.append(h[1])
			if targets.is_empty():return
			var idx:=targets.find(focus_key)
			focus_key=targets[posmod(idx+(-1 if e.shift_pressed else 1),targets.size())]
			hover=focus_key
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and focus_key!="":
			for h in hits:
				if h[1]==focus_key:
					select(focus_key)
					get_viewport().set_input_as_handled()
					return
		var delta:int={KEY_RIGHT:1,KEY_LEFT:-1,KEY_UP:-5,KEY_DOWN:5}.get(e.keycode,0)
		if delta!=0 and section in ["prep","bag"]:
			var ids:=listing()
			if not ids.is_empty():
				focus_key="pick/"+str(ids[clampi(ids.find(picked)+delta,0,ids.size()-1)])
				hover=focus_key
				select(focus_key)
			get_viewport().set_input_as_handled()
		elif e.keycode==KEY_ESCAPE and pending!="":
			select("cancel")
			get_viewport().set_input_as_handled()
