extends SceneTree
const Core=preload("res://survival/Core.gd")
var errors:=0

func check(ok:bool,what:String)->void:
	if not ok:errors+=1;push_error(what)

func make(s:int=0)->RefCounted:
	var c:=Core.new()
	c.begin(4817)
	c.set_route(true,"")
	c.choose_season(s)
	for item in ["shell","fleece","bar","bar","water","water","paper_map","headlamp","blanket","first_aid"]:c.buy(item)
	return c

func mountain_events(index:int,altitude:float)->int:
	var front:=preload("res://survival/MountainFront.gd").new()
	var seconds:=0
	var warned:=false
	var types:={}
	for seed_id in 128:
		front.configure(4817+seed_id,index)
		var gap:=1000
		for t in 720:
			front.advance(1.,altitude)
			gap+=1
			if front.kind=="":continue
			if front.age<0.:
				warned=true
				continue
			if front.age==0.:
				check(gap>55 and warned,"advance warning and quiet interval")
				warned=false
				types[front.kind]=true
			seconds+=1;gap=0
	print("ALPINE season=",index," altitude=",altitude," active=",seconds," of 92160 seconds ",types.keys())
	if index<2:check(not types.has("snow"),"no summer or autumn snow squalls")
	elif altitude>3400.:check(types.has("snow"),"winter squalls include snow")
	return seconds

func mountain_checks()->void:
	check(mountain_events(2,2800.)==0,"lowland weather unchanged")
	var middle:=mountain_events(1,3070.)
	var summer:=mountain_events(0,3520.)
	var autumn:=mountain_events(1,3520.)
	var winter:=mountain_events(2,3520.)
	check(middle>0 and middle<autumn and summer>0 and summer<autumn and autumn<winter and winter<34000,"height, season and respite")
	var c:Variant=make(2)
	c.state.altitude=3550.
	var warned:=false
	var stronger:=false
	var calm:=false
	for i in 12:
		c.mountain.configure(4817+i,2)
		for j in 200:
			c.tick(.5,{},{"mode":"idle"})
			var wx:Dictionary=c.weather()
			check(wx==c.weather(),"weather queries do not reroll")
			if wx.has("alpine_warning"):
				check(c.next_weather()==wx.warning,"phone forecast matches warning")
				warned=true
			if wx.has("alpine") and wx.wind>=19. and wx.visibility<51.:
				check(warned,"lead time before squall")
				stronger=true
			elif stronger and not wx.has("alpine"):
				calm=true
				break
		if calm:break
	check(warned and stronger and calm,"high weather develops and passes on the survival clock")
	c.begin(4817,"balanced","clear")
	c.set_route(true,"clear")
	c.choose_season(2,"clear")
	c.state.altitude=3620.
	for i in 10:
		c.tick(60.,{},{"mode":"idle"})
		check(c.mountain.kind=="" and c.weather().id=="clear","forced weather preserved")

func _initialize()->void:
	mountain_checks()
	var events:=[]
	for j in 3:
		var c:Variant=make(j)
		var count:=0
		for t in 1500:
			c.state.elapsed=t
			if c.weather().id in ["rain","fog","wind","snow"]:count+=1
		events.append(count)
	print("STORMS ",events)
	check(events[2]>events[1] and events[1]>events[0],"season fronts")
	var c:Variant=make()
	var level:float=c.speed("fast")
	var up:float=c.speed("fast",{"slope":.45})
	var down:float=c.speed("fast",{"downhill":.2})
	print("SPEED up/level/down ",up," ",level," ",down)
	check(up<level and down>level,"grade")
	var pace:=[]
	for mode in ["walk","fast"]:
		var runner:Variant=make()
		var first:=0.
		var max_hr:=0.
		for i in 180:
			var ground:={"slope":.25,"loose":.32,"wind_multiplier":.32}
			runner.tick(.5,ground,{"mode":mode,"distance":runner.speed(mode,ground)*.5})
			if runner.tilt!=0 and first==0.:first=runner.state.elapsed
			max_hr=maxf(max_hr,runner.state.hr)
		var s:Dictionary=runner.state
		print("PACE ",mode," distance=",s.distance," hr=",max_hr," stamina=",s.stamina," energy=",s.energy," risk_at=",first," falls=",runner.falls)
		var old:float=s.stamina
		runner.tick(6.,{},{"mode":"idle"})
		check(s.stamina>old,"standing recovery")
		if mode=="walk":check(first==0. and runner.falls==0,"walk")
		else:check(first>0. and runner.falls>0,"sprinting on loose ground")
		pace.append(s.energy)
	check(pace[0]>pace[1],"food cost")
	for mode in ["idle","walk","careful","fast"]:
		var v:Variant=make()
		v.state.risk=80.
		v.tilt=-1
		for j in 8:v.tick(.5,{"downhill":.48,"counter":1 if mode=="fast" else 0},{"mode":mode})
		print("RECOVER ",mode," ",v.state.risk," ",v.saves)
		check(v.falls==0 and v.saves==1,"save "+mode)
	var dry:Variant=make()
	var wet:Variant=make()
	wet.plan=[[0,"rain"]]
	for c2 in [dry,wet]:c2.tick(4.,{"downhill":.30},{"mode":"fast"})
	print("RAIN dry/wet ",dry.state.risk," ",wet.state.risk)
	check(wet.state.risk>dry.state.risk,"wet slope")
	var winter:Variant=make(2)
	winter.state.temperature=34.5
	winter.tick(.5,{},{"mode":"idle"})
	check(winter.frost>.8,"cold")
	print("SEASON failures=",errors)
	quit(errors)
