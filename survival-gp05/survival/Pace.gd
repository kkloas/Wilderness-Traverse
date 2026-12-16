extends RefCounted

# One press starts a jog. Only a sustained press while moving can build speed.
const TAP:=.28
const BUILD:=2.15
var jog:=false
var held:=false
var was_jog:=false
var elapsed:=0.
var blend:=0.
var moving:=false

func reset()->void:
	jog=false
	held=false
	moving=false
	elapsed=0.
	blend=0.

func shift(down:bool)->void:
	if held==down:return
	held=down
	if down:
		was_jog=jog
		elapsed=0.
	elif moving:
		jog=not was_jog if elapsed<TAP else true
	else:
		jog=false

func advance(dt:float,has_direction:bool,can_sprint:bool)->String:
	if not has_direction:
		if moving:reset()
		return "idle"
	moving=true
	if held:elapsed+=dt
	if held and can_sprint:
		blend=smoothstep(TAP,TAP+BUILD,elapsed)
	else:
		blend=0.
	if not held and not jog:return "walk"
	return "fast" if blend>=.82 else "jog"
