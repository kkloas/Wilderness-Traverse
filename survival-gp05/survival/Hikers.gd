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
	"balanced":["云驴大学生","刷两期神秘园强得可怕, 单衣书包敢闯鳌太, 各项均衡."],
	"heavy":["猛蛇老炮","8264重装派, 背锅扛车上脊省力, 碎石下坡得放慢."],
	"light":["锯牙刷狂魔","牙刷锯半截图轻便, 轻装慢跑最省力, 重装冲刺就破防."],
	"nimble":["出片野山羊","嘴上找烤肠顺手出片, 乱石下坡稳如山羊, 重装扛车吃力."]
}

static func comfort(stats:Array)->float:
	return float(stats[0])*.1+float(stats[1])*1.5

static func is_female(id:String)->bool:
	return id=="nimble"
