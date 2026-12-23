extends RefCounted

const Hikers=preload("res://survival/Hikers.gd")

const RECAP_PRIORITY:=[
	["paradoxical_undress","因重度失温产生燥热幻觉脱掉了保暖层"],
	["resisted_delirium","在重度失温致幻时强忍燥热错觉保住了外衣"],
	["fake_shell_soaked","99元伪鸟冲锋衣在雨雪中彻底透水"],
	["poncho_torn","一次性薄雨衣被山脊狂风撕成碎片"],
	["umbrella_flipped","折叠晴雨伞被山风直接吹翻报废"],
	["watermelon_smashed","一跤把背上山的冰西瓜摔得稀碎"],
	["tomato_crushed","摔倒时压烂了盒装圣女果"],
	["takin_ate_biscuit","扔在路边的压缩干粮被林缘羚牛淡定炫掉"],
	["biscuit_regret","断粮时反复想起之前嫌重扔掉的压缩干粮"],
	["ate_mushroom","嘴馋尝了红伞伞野蘑菇，一路看着小人跳舞"],
	["raw_water_sick","偷喝未过滤的山涧生水导致胃肠翻涌"],
	["use:toothpaste","在断粮绝境里硬生生靠薄荷牙膏吊着一口气"],
	["wild_track_trap","轻信网友'有腿就行'捷径一头扎进险坡"],
	["phone_frozen","低温触发保护导致手机瞬间冻关机"],
	["signal_lock","在山脊风中举高手机抓到了救命信号"],
	["slide:injury","在陡坡发生失足滑坠并摔伤"],
	["cold","湿冷累积后开始受凉感冒"],
	["fever","受寒加重出现发热症状"],
	["camp_pitch","在背风处扎下帐篷缓过一口气"]
]

static func _mmss(t:float)->String:
	var total:=maxi(0,roundi(t))
	return "%02d:%02d"%[floori(total/60.),total%60]

static func _has_ev(events:Array,id:String)->bool:
	for item in events:
		if item is Dictionary and str(item.get("id",""))==id:return true
	return false

static func _has_prefix(events:Array,prefix:String)->bool:
	for item in events:
		if item is Dictionary and str(item.get("id","")).begins_with(prefix):return true
	return false

static func _first_at(events:Array,id:String)->float:
	for item in events:
		if item is Dictionary and str(item.get("id",""))==id:return float(item.get("at",0.))
	return -1.

static func _first_prefix_item(events:Array,prefix:String)->Dictionary:
	for item in events:
		if item is Dictionary and str(item.get("id","")).begins_with(prefix):return item
	return {}

static func describe_event(id:String,catalog:Dictionary,season:int=0)->Dictionary:
	var tag:=""
	var color:=Color("#d7e0dc")
	var highlight:=true
	var text:=""
	if id.begins_with("note:"):
		tag="奇遇";color=Color("#d8a657");text="在路边石头下翻到前人留下的防水字条"
	elif id.begins_with("cairn:"):
		tag="奇遇";color=Color("#d8a657");text="在山脊玛尼堆添上一块山石"
	elif id.begins_with("relic_tent:"):
		tag="奇遇";color=Color("#d8a657");text="在偏僻支路撞见一顶被风压弯的半塌空帐篷"
	elif id.begins_with("recovered:"):
		tag="自救";color=Color("#9cd4b7");highlight=false;text="外伤逐步缓解"
	elif id.begins_with("wound:"):
		var part:=id.get_slice(":",1)
		var lvl:=int(id.get_slice(":",2))
		var part_cn:=str({"head":"头部","chest":"胸腹","arm_l":"左臂","arm_r":"右臂","leg_l":"左腿","leg_r":"右腿","ankle_l":"左踝","ankle_r":"右踝"}.get(part,part))
		var lvl_cn:String=["无伤","擦伤","扭伤","重度扭伤","骨折"][clampi(lvl,0,4)]
		tag="险情";color=Color("#eb6148")
		highlight=lvl>=2
		text="跌倒" if season==2 else "%s%s"%[part_cn,lvl_cn]
	elif id.begins_with("photo:"):
		tag="打卡";color=Color("#9cd4b7");text="在观景点举起微单咔嚓出片（%s）"%id.trim_prefix("photo:")
	elif id.begins_with("lnt_clean:"):
		tag="无痕";color=Color("#9cd4b7");text="顺手清理打包了沿途废弃垃圾（+0.12 kg）"
	elif id.begins_with("spring_drink:"):
		tag="补给";color=Color("#7ec8f2");text="在山涧活水处直接捧饮解渴"
	elif id.begins_with("stash:"):
		tag="奇遇";color=Color("#d8a657");text="捡走前人半途减负留下的补给包裹"
	elif id.begins_with("camp:"):
		tag="奇遇";color=Color("#9cd4b7");text="翻遍水窝子旧营地寻找遗留物资" if id=="camp:relic_camp" else "搜寻旧营地"
	elif id.begins_with("use:"):
		var key:=id.trim_prefix("use:")
		if key=="toothpaste":
			tag="自救";color=Color("#9cd4b7");text="断粮绝境中挤了口薄荷牙膏吊住一口气"
		elif key=="lnt_bag":
			tag="自救";color=Color("#7ec8f2");text="把无痕垃圾袋套在身上应急挡风防雨"
		else:
			tag="补给";color=Color("#a8b8b8");highlight=false
			var custom:={
				"water":"饮水补给",
				"thermos":"喝下热姜茶驱寒",
				"bar":"啃了一根能量棒",
				"jerky":"撕着吃下牛肉干",
				"energy_gel":"吸食马拉松能量胶",
				"biscuit":"干嚼 90 压缩干粮",
				"electrolyte":"冲服宝矿力电解质",
				"painkiller":"吞下布洛芬顶住疼痛",
				"warmer":"贴上自发热暖宝宝",
				"hotpot":"在风雪里干了一顿自热小火锅",
				"laoganma":"挤上老干妈加餐回血"
			}
			text=str(custom.get(key,"使用"+str(catalog.get(key,{}).get("name","补给"))))
	else:
		match id:
			"chapter:2":tag="章节";color=Color("#9cd4b7");text="离开冷杉旧棚, 踏入高海拔林线"
			"chapter:3":tag="章节";color=Color("#9cd4b7");text="穿过双裂岩门, 站上鳌山大梁"
			"chapter:4":tag="章节";color=Color("#9cd4b7");text="越过导向架, 进入迷脊路段"
			"chapter:5":tag="章节";color=Color("#9cd4b7");text="进入冰斗, 远望拔云台"
			"chapter:6":tag="章节";color=Color("#9cd4b7");text="离开拔云台, 沿北坡下山"
			"lookback:pale_cleft":tag="奇遇";color=Color("#d8a657");text="在白裂石回望台看清两条来路汇合"
			"lookback:forest":tag="奇遇";color=Color("#d8a657");text="在林窗回望谷底倒木岔口"
			"climb:up":tag="行进";color=Color("#a8b8b8");highlight=false;text="攀上岩台"
			"climb:down":tag="行进";color=Color("#a8b8b8");highlight=false;text="扶岩下行"
			"unstable_footing":tag="行进";color=Color("#a8b8b8");highlight=false;text="脚步不稳, 失足风险上升"
			"slide:start":tag="险情";color=Color("#ff8a3d");text="在陡坡踩空开始失控滑坠"
			"slide:land":tag="自救";color=Color("#9cd4b7");highlight=false;text="急按刹车勉强在坡面稳住"
			"slide:injury":tag="险情";color=Color("#eb6148");text="滑坠撞石摔伤"
			"fatal_fall":tag="险情";color=Color("#eb6148");text="遭遇致命坠落或高速撞击"
			"sprain":tag="险情";color=Color("#eb6148");text="跌倒" if season==2 else "脚下一滑摔倒扭伤"
			"slip":tag="险情";color=Color("#ff8a3d");text="脚下打滑摔了一跤"
			"fake_shell_soaked":tag="翻车";color=Color("#ff8a3d");text="99元“鸟牌”冲锋衣涂层击穿, 外面大雨里面小雨"
			"poncho_torn":tag="翻车";color=Color("#ff8a3d");text="山脊大风 3 秒撕碎一次性薄雨衣"
			"umbrella_flipped":tag="翻车";color=Color("#ff8a3d");text="山风把折叠晴雨伞直接吹翻报废"
			"watermelon_smashed":tag="翻车";color=Color("#ff8a3d");text="人摔倒了, 背上山的冰西瓜也摔得稀碎"
			"tomato_crushed":tag="翻车";color=Color("#ff8a3d");text="滑倒一屁股把背包里的圣女果压成番茄酱"
			"takin_ate_biscuit":tag="奇遇";color=Color("#d8a657");text="扔在路边的压缩干粮被林缘羚牛淡定吃掉"
			"biscuit_regret":tag="翻车";color=Color("#ff8a3d");text="饿到发慌, 想起之前嫌重扔掉的压缩干粮"
			"forage:berry":tag="奇遇";color=Color("#9cd4b7");text="顺手摘了一把路边野生树莓解渴舒压"
			"ate_mushroom":tag="整活";color=Color("#e066ff");text="作死尝了口红伞伞野蘑菇, 眼前飘起彩光"
			"raw_water_sick":tag="翻车";color=Color("#ff8a3d");text="偷喝未过滤的山涧生水导致胃肠翻涌"
			"wild_track_trap":tag="翻车";color=Color("#eb6148");text="轻信网友“有腿就行”野路, 一头扎进险坡"
			"cheap_bank_frozen":tag="翻车";color=Color("#ff8a3d");text="拼单杂牌充电宝在低温里直接冻罢工"
			"backup_power_cheap":tag="自救";color=Color("#7ec8f2");text="勉强从杂牌充电宝挤出一格救命电"
			"backup_power":tag="自救";color=Color("#7ec8f2");text="接上户外充电宝给手机续命"
			"ul_irony":tag="翻车";color=Color("#d8a657");text="牙刷锯了 3.5 克, 背包沉得像扛煤气罐"
			"phone_frozen":tag="险情";color=Color("#7ec8f2");text="低温触发电池保护, 手机瞬间冻关机"
			"phone_thawed":tag="自救";color=Color("#9cd4b7");text="靠体温与暖贴把手机捂热重新开机"
			"signal_lock":tag="自救";color=Color("#7ec8f2");text="在风中把手机举过头顶抓到微弱信号"
			"paradoxical_undress":tag="险情";color=Color("#eb6148");text="重度失温产生燥热幻觉, 居然主动脱掉保暖层"
			"resisted_delirium":tag="自救";color=Color("#9cd4b7");text="识破失温反常燥热错觉, 硬扛保住核心体温"
			"camp_pitch":tag="自救";color=Color("#9cd4b7");text="在背风处扎好帐篷躲避风雪"
			"rescue":tag="自救";color=Color("#7ec8f2");text="正式向山外发出求救信号"
			"rescue_whistle":tag="自救";color=Color("#9cd4b7");text="吹响高频救生哨协助搜救队定位"
			"shout":tag="自救";color=Color("#7ec8f2");highlight=false;text="向山谷大声喊话求救"
			"located":tag="自救";color=Color("#9cd4b7");text="听到搜救员呼喊并回应确认方位"
			"reached":tag="自救";color=Color("#9cd4b7");text="搜救队员抵达现场接应"
			"battery_low":tag="险情";color=Color("#ff8a3d");text="手机电量跌破 15% 告急"
			"battery_depleted":tag="险情";color=Color("#eb6148");text="手机电量彻底耗尽黑屏"
			"cold":tag="险情";color=Color("#ff8a3d");text="持续湿冷累积触发感冒症状"
			"fever":tag="险情";color=Color("#eb6148");text="受凉恶化为发热, 体力恢复受阻"
			"recovered":tag="自救";color=Color("#9cd4b7");text="寒热症状消退, 身体缓过来了"
	return {"text":text,"tag":tag,"color":color,"highlight":highlight}

static func _grade_info(outcome:String,score:float,tour:bool,events:Array,distance:float)->Dictionary:
	if tour:return {"grade":"游","title":"山野骑行客","color":Color("#9cd4b7")}
	if outcome=="failed" and (score<26. or _has_ev(events,"paradoxical_undress") or distance<400.):
		return {"grade":"素材","title":"神秘园头条","color":Color("#eb6148")}
	if score>=90.:return {"grade":"S","title":"强得可怕","color":Color("#ffae42")}
	if score>=75.:return {"grade":"A","title":"真·老强驴","color":Color("#9cd4b7")}
	if score>=60.:return {"grade":"B","title":"稳健山友","color":Color("#7ec8f2")}
	if score>=45.:return {"grade":"C","title":"山放过了你","color":Color("#e2b659")}
	if score>=25.:return {"grade":"D","title":"救援队VIP","color":Color("#ff8a3d")}
	return {"grade":"素材","title":"神秘园头条","color":Color("#eb6148")}

static func _verdict_text(outcome:String,tour:bool,reason:String,fatal_reason:String,low_t:float,dist:float,falls:int,has_bike:bool,season:int,photo_count:int,pseudo_ul:bool,events:Array,energy:float,hydration:float)->String:
	if tour:
		if outcome=="success":return "一路蹬上秦岭山脊, 风景看够了, 还没花一分冤枉钱."
		return "畅游中途收车返程, 风景在手机里, 腿还是自己的."
	match outcome:
		"success":
			if has_bike:return "恭喜成功! 真把山地车扛上了天脊, 猛蛇看了都得给你点个关注. 下山记得连人带车去护林站交 5000 块领普法合照!"
			if _has_ev(events,"use:toothpaste"):return "恭喜硬核出山! 断粮全靠薄荷牙膏吊命, 耐饿王直呼内行——下山赶紧去护林站交 5000 块领合照, 顺便吃顿好的!"
			if low_t<35.0 or _has_ev(events,"resisted_delirium") or falls>=3:return "恭喜捡回一条命! 鬼门关擦肩而过, 不是你征服了山, 是山放过了你. 这 5000 块罚款交得太值了, 下山领完合照直接去吃火锅!"
			if pseudo_ul:return "恭喜顺利出山! 牙刷锯了 3.5 克, 一身离谱家当居然真被你背到了终点. 山下护林站已经备好 5000 块罚款单和普法合照了!"
			if photo_count>=2:return "恭喜出片归来! 九宫格照片凑齐了, 人也全须全尾出来了——最后一张大片留给护林站手举牌交 5000 块合照吧!"
			if season==2 or (falls==0 and low_t>=36.0):return "恭喜出山! 刷了三百期神秘园, 原来你是真强得可怕! 护林站茶已经泡好, 下山自觉交 5000 块、签悔过书领大合照吧."
			return "恭喜成功穿越! 完美逃离下期神秘园素材库——至于下山交 5000 块罚款和护林站普法大合照, 自己去排队领吧!"
		"evacuated":
			if dist<900.:return "发现半山腰连根烤肠都没有, 当机立断下撤, 堪称全网最清醒驴友!"
			if low_t<35.8 or falls>=2:return "能忍住不冲顶果断回头的人, 比硬扛上热搜的强一百倍, 省下五千块去吃火锅!"
			return "见好就收, 安全下撤——既没交五千罚款也没上神秘园, 赢麻了."
		"rescued":
			if _has_ev(events,"signal_lock") or _has_ev(events,"rescue_whistle"):return "风里举高找信号加吹哨回应, 自救流程相当标准! 命保住了, 下山记得请救援队吃顿好的."
			if _has_ev(events,"phone_frozen"):return "手机冻关机还能靠喊话等来救援队, 属实是命大——下次给暖宝宝留一片贴手机背面."
			return "虽然狼狈了点, 但活着比啥都强. 山放过了你, 记得给搜救员送面锦旗."
		_:
			if "坠落" in fatal_reason or "翻滚" in fatal_reason or "撞击" in fatal_reason or "坠落" in reason or _has_ev(events,"fatal_fall"):
				if has_bike and fatal_reason=="高速撞击":return "人车合一冲下碎石坡, 这波硬核到阎王爷都得起身给你递根烟."
				if _has_ev(events,"wild_track_trap"):return "网友说'有腿就行', 没告诉你腿能不能带下山——喜提下期神秘园经典反面教材."
				if dist>=1500. and low_t>=36.2:return "体温稳得像在被窝里, 结果一路走到 2 公里外临门一脚踩空, 喜提下期神秘园头条!"
				if dist<500.:return "刚进山没几步就表演自由落体, 后期剪成神秘园视频都凑不够三分钟."
				return "山脊碎石不讲武德, 一脚踩空直接从穿越模式切进了片尾黑屏."
			if low_t<35.0 or "失温" in reason:
				if _has_ev(events,"paradoxical_undress"):return "明知山脊零下, 还是中了失温燥热幻觉脱掉外套——教科书级反面案例."
				if _has_ev(events,"fake_shell_soaked") or _has_ev(events,"poncho_torn"):return "省了冲锋衣的钱, 结果大风冷雨一吹, 成了 99 元包邮和薄雨衣的忠实受害者."
				return "山风抽走了最后一丝体温, 没等到云开日出, 先等来了神秘园旁白."
			if energy<=1. or hydration<=1. or "补给" in reason:
				if _has_ev(events,"takin_ate_biscuit"):return "破案了, 不是你不想活, 是压缩饼干真被林子边那头羚牛炫光了."
				if _has_ev(events,"biscuit_regret"):return "倒下前脑子里反复回放二十分钟前嫌重扔在坡上的那块 90 压缩干粮."
				return "腿还能挪, 胃先罢工. 包里塞了一堆花活, 唯独水粮没留够."
			return "大自然专治各种不服——少看两期云攻略, 多带两件真装备再进山吧."

static func _recap_text(outcome:String,tour:bool,char_id:String,season:int,init_w:float,dist:float,elapsed:float,ascent:float,low_t:float,has_bike:bool,pseudo_ul:bool,had_chair:bool,photo_count:int,events:Array,chapter_name:String,ride_distance:float)->String:
	var cname:=str(Hikers.NAMES.get(char_id,"周衡"))
	var ctitle:=str(Hikers.TRAITS.get(char_id,["云驴"])[0])
	var season_name:String=["夏","秋","冬"][clampi(season,0,2)]
	var opener:="【%s · %s】在%s季背着 %.1f kg 行装进山"%[cname,ctitle,season_name,init_w]
	if tour:opener+="，轻装骑车沿着山道慢游"
	elif has_bike:opener+="，还硬生生推上了一台山地自行车"
	elif pseudo_ul:opener+="，为了省 3.5 克把牙刷锯了一半，大包却沉得离谱"
	elif had_chair:opener+="，包里甚至塞了一把露营折叠椅"
	elif init_w<4.5:opener+="，主打一个极简轻装上阵"
	opener+="。"
	var beats:=PackedStringArray()
	for pair in RECAP_PRIORITY:
		var ev_id:String=pair[0]
		var at:=_first_at(events,ev_id)
		if at>=0.:
			beats.append("%s，%s"%[_mmss(at),pair[1]])
			if beats.size()>=2:break
	if beats.size()<2:
		var tent_ev:=_first_prefix_item(events,"relic_tent:")
		if not tent_ev.is_empty():beats.append("%s，在偏僻支路撞见一顶半塌空帐篷"%_mmss(float(tent_ev.get("at",0.))))
	if beats.size()<2 and photo_count>0:
		var p_ev:=_first_prefix_item(events,"photo:")
		if not p_ev.is_empty():beats.append("%s，停下来举起微单咔嚓打卡"%_mmss(float(p_ev.get("at",0.))))
	var mid:="；".join(beats)+"。" if not beats.is_empty() else "沿途累计行进 %.0f m、爬升 %.0f m，全程最低体温 %.1f°C。"%[dist,ascent,low_t]
	var tail:=""
	var ch_txt:="" if chapter_name.is_empty() else "（%s）"%chapter_name
	match outcome:
		"success":
			if tour:tail="历时 %s, 其中骑行 %.0f m, 顺利完赛%s."%[_mmss(elapsed),ride_distance,ch_txt]
			else:tail="最终历时 %s 走完 %.0f m 顺利出山%s, 避开神秘园素材库, 记得下山自觉登记领合照."%[_mmss(elapsed),dist,ch_txt]
		"evacuated":
			tail="行进至 %.0f m 处审时度势选择安全下撤，耗时 %s 平安回到山下。"%[dist,_mmss(elapsed)]
		"rescued":
			tail="行进 %.0f m 后遇险求救，于 %s 等到搜救队员接应脱险。"%[dist,_mmss(elapsed)]
		_:
			tail="最终在行进 %.0f m、耗时 %s 后倒在山中%s，留下本段完整轨迹。"%[dist,_mmss(elapsed),ch_txt]
	return opener+mid+tail

static func _timeline(events:Array,catalog:Dictionary,season:int,saves:int,falls:int)->Dictionary:
	var highlights:Array[Dictionary]=[]
	var all_events:Array[Dictionary]=[]
	var supply_count:=0
	var explore_count:=0
	for item in events:
		if not (item is Dictionary and item.has("at")):continue
		var ev_id:=str(item.get("id",""))
		var at:=float(item.get("at",0.))
		if ev_id.begins_with("use:") and ev_id not in ["use:toothpaste","use:lnt_bag"]:supply_count+=1
		if ev_id.begins_with("note:") or ev_id.begins_with("cairn:") or ev_id.begins_with("relic_tent:") or ev_id.begins_with("camp:") or ev_id.begins_with("photo:") or ev_id.begins_with("lookback:"):explore_count+=1
		var info:=describe_event(ev_id,catalog,season)
		var txt:=str(info.get("text",""))
		if txt.is_empty():continue
		var row:={"id":ev_id,"at":at,"time":_mmss(at),"tag":str(info.tag),"color":info.color,"text":txt,"count":1}
		if not all_events.is_empty() and str(all_events[-1].id)==ev_id and at-float(all_events[-1].at)<=15.:
			all_events[-1].count=int(all_events[-1].count)+1
		else:
			all_events.append(row.duplicate())
		if bool(info.get("highlight",false)):
			if not highlights.is_empty() and str(highlights[-1].id)==ev_id and at-float(highlights[-1].at)<=15.:
				highlights[-1].count=int(highlights[-1].count)+1
			else:
				highlights.append(row)
	var parts:=PackedStringArray()
	if saves>0:parts.append("稳住失衡 ×%d"%saves)
	if falls>0:parts.append("跌倒滑坠 ×%d"%falls)
	if supply_count>0:parts.append("常规补给 ×%d"%supply_count)
	if explore_count>0:parts.append("探索打卡 ×%d"%explore_count)
	var summary:="  ·  ".join(parts) if not parts.is_empty() else "全程步态平稳，未触发多余插曲"
	return {"highlights":highlights,"all":all_events,"summary":summary}

static func _badges(outcome:String,tour:bool,low_t:float,dist:float,has_bike:bool,pseudo_ul:bool,photo_count:int,lnt_count:int,resisted_delirium:bool,events:Array,camps:int)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var add:=func(txt:String,col:Color)->void:
		if out.size()<6:out.append({"text":txt,"color":col})
	if outcome=="success" and not tour:add.call("护林站 ¥5000 熟客",Color("#ffae42"))
	if has_bike and outcome=="success" and not tour:add.call("猛蛇传人",Color("#ff8a3d"))
	if _has_ev(events,"use:toothpaste"):add.call("牙膏战神",Color("#9cd4b7"))
	if _has_ev(events,"takin_ate_biscuit"):add.call("饼干被牛吃了",Color("#d8a657"))
	if _has_ev(events,"watermelon_smashed"):add.call("冰西瓜受害者",Color("#eb6148"))
	if _has_ev(events,"tomato_crushed"):add.call("圣女果压榨机",Color("#eb6148"))
	if _has_ev(events,"umbrella_flipped"):add.call("折叠伞受害者",Color("#ff8a3d"))
	if _has_ev(events,"fake_shell_soaked"):add.call("99元伪鸟亲历者",Color("#ff8a3d"))
	if _has_ev(events,"poncho_torn"):add.call("大风碎雨衣",Color("#ff8a3d"))
	if _has_ev(events,"wild_track_trap"):add.call("有腿就行受害者",Color("#eb6148"))
	if _has_ev(events,"paradoxical_undress"):add.call("反常脱衣案例",Color("#eb6148"))
	if resisted_delirium:add.call("识破失温幻觉",Color("#7ec8f2"))
	if _has_ev(events,"phone_frozen"):add.call("苹果式冻关机",Color("#7ec8f2"))
	if _has_ev(events,"signal_lock"):add.call("风口找信号大师",Color("#7ec8f2"))
	if pseudo_ul:add.call("伪轻量化大师",Color("#d8a657"))
	if photo_count>0:add.call("山系摄影大师" if photo_count>=3 else "山系打卡达人",Color("#9cd4b7"))
	if lnt_count>0:add.call("无痕山林 · %d件"%lnt_count,Color("#9cd4b7"))
	if not tour and low_t>=36.0 and outcome in ["success","arrived","completed"]:add.call("全程稳健控温",Color("#9cd4b7"))
	if outcome=="evacuated" and dist<900.:add.call("没烤肠绝不硬爬",Color("#9cd4b7"))
	if outcome=="failed":add.call("神秘园下期素材",Color("#eb6148"))
	if camps>0 and out.size()<6:add.call("营地探索 %d处"%camps,Color("#a8b8b8"))
	return out

static func build(data:Dictionary,view:Dictionary)->Dictionary:
	var s:Dictionary=data.get("state",data)
	var outcome:=str(data.get("outcome",""))
	var tour:=bool(data.get("touring",view.get("touring",false)))
	var events:Array=data.get("events",s.get("events",[]))
	var catalog:Dictionary=view.get("catalog",{})
	var char_id:=str(data.get("character",view.get("character","balanced")))
	var season:=int(data.get("season",view.get("season",0)))
	var reason:=str(data.get("reason",s.get("reason","")))
	var fatal_reason:=str(data.get("fatal_reason",s.get("fatal_reason","")))
	var dist:=float(s.get("distance",0.))
	var elapsed:=float(s.get("elapsed",0.))
	var ascent:=float(s.get("ascent",0.))
	var low_t:=float(s.get("lowest_temperature",s.get("temperature",37.)))
	var init_w:=float(s.get("initial_weight",view.get("weight",0.)))
	var falls:=int(s.get("falls",0))
	var has_bike:=bool(s.get("has_bike",view.get("inventory",{}).has("bike")))
	var pseudo_ul:=bool(s.get("pseudo_ul",false))
	var had_chair:=bool(s.get("had_camp_chair",view.get("inventory",{}).has("camp_chair")))
	var photo_count:=int(s.get("photo_count",0))
	var lnt_count:=int(s.get("lnt_count",0))
	var resisted:=bool(s.get("resisted_delirium",false))
	var camps:=int(s.get("camps",0))
	var energy:=float(s.get("energy",50.))
	var hydration:=float(s.get("hydration",50.))
	var chapter_name:=str(data.get("chapter_name",view.get("chapter_name","")))
	var score:=float(data.get("score",s.get("score",0.)))

	var title:=""
	var side_kicker:=""
	var citation:=""
	match outcome:
		"success","arrived","completed":
			if tour:
				title="骑行畅游 · 顺利完赛!"
				side_kicker="骑行纪念  ·  TOURING LOG"
				citation="骑行纪念 · 秦岭山风已打包带走, 这趟不罚五千!"
			else:
				title="穿越成功 · 恭喜出山!"
				side_kicker="出山登记  ·  护林站合照预备"
				if has_bike:citation="出山凭证 · 连人带车已登记, 下山自觉去护林站交 ¥5000 领普法合照"
				elif photo_count>=2:citation="出山凭证 · 山系大片已拍齐, 最后一张留给护林站 ¥5000 普法合照"
				else:citation="出山凭证 · 恭喜活着走出秦岭! 下山记得自觉去护林站交 ¥5000 领普法合照"
		"evacuated","evacuation":
			title="安全撤离"
			side_kicker="理智下撤  ·  SAFE EXIT"
			citation="清醒撤离凭证 · 半山腰没烤肠的山坚决不硬扛, 省下五千块吃火锅"
		"rescued":
			title="救援撤离"
			side_kicker="救援归队  ·  RESCUE FILE"
			citation="救援队 VIP 凭证 · 命保住了比啥都强, 下山记得请搜救队吃顿好的"
		_:
			title="穿越失败"
			side_kicker="遇险定格  ·  CASE FILE"
			citation="素材已入库 · 恭喜预定下期神秘园头条, 建议复盘三遍再上山"

	var grade_info:=_grade_info(outcome,score,tour,events,dist)
	var verdict:=_verdict_text(outcome,tour,reason,fatal_reason,low_t,dist,falls,has_bike,season,photo_count,pseudo_ul,events,energy,hydration)
	var ride_distance:=float(s.get("ride_distance",0.))
	var recap:=_recap_text(outcome,tour,char_id,season,init_w,dist,elapsed,ascent,low_t,has_bike,pseudo_ul,had_chair,photo_count,events,chapter_name,ride_distance)
	var timeline:=_timeline(events,catalog,season,int(s.get("saves",0)),falls)
	var badges:=_badges(outcome,tour,low_t,dist,has_bike,pseudo_ul,photo_count,lnt_count,resisted,events,camps)

	var badge_texts:=PackedStringArray()
	for b in badges:badge_texts.append(str(b.text))
	var rating:=str(grade_info.title) if tour else "综合评分 %.1f (%s - %s)"%[score,str(grade_info.grade),str(grade_info.title)]
	var stats:="骑行 %.0f m"%ride_distance if tour else "最低体温 %.1f°C | 跌倒 %d 次"%[low_t,falls]
	var share_lines:=[
		"[荒野穿越 · %s] %s · %s"%[title,str(Hikers.NAMES.get(char_id,"周衡")),rating],
		"行进 %.0f m | 用时 %s | %s"%[dist,_mmss(elapsed),stats],
		"评语  "+verdict,
		"复盘  "+recap
	]
	if not badge_texts.is_empty():share_lines.append("标签  "+" / ".join(badge_texts))

	return {
		"title":title,
		"side_kicker":side_kicker,
		"citation":citation,
		"grade":str(grade_info.grade),
		"grade_title":str(grade_info.title),
		"grade_color":grade_info.color,
		"verdict":verdict,
		"recap":recap,
		"highlights":timeline.highlights,
		"all_events":timeline.all,
		"log_summary":timeline.summary,
		"badges":badges,
		"score_detail":data.get("score_detail",s.get("score_detail",{})),
		"share_text":"\n".join(share_lines)
	}
