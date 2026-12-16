extends RefCounted

# Body mass in kg, strength, endurance, agility. Stable IDs keep existing selections.
const STATS := {
	"light":[58.,2.,5.,4.],
	"balanced":[70.,3.,4.,4.],
	"heavy":[82.,5.,3.,3.],
	"nimble":[52.,1.,4.,5.]
}
const NAMES := {"balanced":"周衡","heavy":"高岩","light":"林川","nimble":"许宁"}
const TRAITS := {
	"balanced":["周末新手","各项均衡, 适合第一次进山试装备."],
	"heavy":["重装老手","背重包和扛车省力, 碎石下坡要放慢."],
	"light":["长跑爱好者","轻装慢跑快又省力, 重装或冲刺时优势消退."],
	"nimble":["山径熟手","乱石下坡脚步最稳, 重装吃力, 宜提前停放单车."]
}

static func comfort(stats:Array)->float:
	return float(stats[0])*.1+float(stats[1])*1.5

static func is_female(id:String)->bool:
	return id=="nimble"
