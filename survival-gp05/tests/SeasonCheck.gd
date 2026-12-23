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

func regional_checks()->void:
	var events:=[]
	for j in 3:
		var c:Variant=make(j)
		c.touring=true
		var count:=0
		for t in 1500:
			c.tick(1.,{},{"mode":"idle"})
			if c.weather().id in ["rain","fog","wind","snow"]:count+=1
		events.append(count)
	print("STORMS ",events)
	check(events[2]>events[1] and events[1]>events[0],"season fronts")

	# Six consecutive stretches, including a descent well past the old last front.
	var harsh:=[]
	for season in 3:
		var storms:=0
		var dry:=0
		var repeated:=0
		var sequences:={}
		for outing in 32:
			var sim:Variant=make(season)
			sim.choose_season(season,"",2000+outing)
			sim.touring=true
			var first:Dictionary=sim.forecast()
			var saw_precipitation:=false
			for height in [1700.,2600.,3250.,3550.,3410.,2050.]:
				sim.state.altitude=height
				var size:int=sim.plan.size()
				for interval in 36:
					sim.tick(20.,{"wind_multiplier":1.25 if height>3000. else .32},{})
					if sim.weather().rain>.01:saw_precipitation=true
				check(sim.plan.size()>size and sim.plan.back()[0]>sim.state.elapsed,"rolling forecast")
			check(sim.plan[1]==[first.front_at,first.front],"briefing forecast honored")
			var wet:=0
			var types:=[]
			for i in range(1,sim.plan.size()):
				var previous:String=sim.plan[i-1][1]
				var current:String=sim.plan[i][1]
				check(current!=previous and sim.plan[i][0]-sim.plan[i-1][0]>70.,"distinct, spaced fronts")
				check(current!=("rain" if season==2 else "snow"),"seasonal precipitation")
				if previous in ["rain","snow"]:
					wet+=1
					check(current!="clear" and sim.plan[i-2][1]!="clear","cloud before and after precipitation")
				if previous not in ["clear","overcast"]:storms+=1
				types.append(previous)
			if wet==0 and not saw_precipitation:dry+=1
			if wet>=2:repeated+=1
			sequences[str(types)]=true
		print("REGIONAL season=",season," sequences=",sequences.size()," dry=",dry," multiple=",repeated," storms=",storms)
		check(sequences.size()==32 and repeated>0,"outings vary and precipitation can return")
		if season==0:check(dry>0,"summer can stay dry")
		harsh.append(storms)
	check(harsh[2]>harsh[1] and harsh[1]>harsh[0],"season differences over long trips")

func continuity_checks()->void:
	var a:Variant=make(1)
	var b:Variant=make(1)
	a.touring=true
	b.touring=true
	var env:={"wind_multiplier":1.3}
	var previous:Dictionary=a.weather()
	for j in 2400:
		a.tick(.5,env,{})
		var w:Dictionary=a.weather()
		check(w==a.weather() and (w.warning=="" or a.next_weather()==w.warning),"stable readings and warning")
		for k in ["rain","sky_density","low_clouds","fog"]:
			check(absf(w[k]-previous[k])<.021,"smooth half-second "+k)
		previous=w
	for minute in 20:b.tick(60.,env,{})
	check(a.plan==b.plan and a.weather()==b.weather(),"same seed and terrain independent of read and tick frequency")
	b.state.altitude=3500.
	b.tick(20.,{"wind_multiplier":.3,"route_lee":true},{})
	check(b.state.weather_exposure<a.state.weather_exposure and b.weather().temperature<a.weather().temperature,"sheltered high ground")
	# Compare the same seeds and height. Individual runs can share several fronts.
	var winds:=[0,0]
	var fogs:=[0,0]
	for terrain in 2:
		var ground:Dictionary=env if terrain==0 else {"wind_multiplier":.3,"gully":true}
		for outing in 16:
			var run:Variant=make(1)
			run.choose_season(1,"",3000+outing)
			run.touring=true
			run.state.altitude=3500.
			for minute in 60:run.tick(60.,ground,{})
			for row in run.plan:
				if row[1]=="wind":winds[terrain]+=1
				if row[1]=="fog":fogs[terrain]+=1
	print("RIDGE / GULLY wind=",winds," fog=",fogs)
	check(winds[0]>winds[1] and fogs[0]<fogs[1],"more ridge wind and more gully fog")

func resume_checks()->void:
	var source:Variant=make(2)
	source.touring=true
	source.state.altitude=3550.
	for i in 24:source.tick(60.,{}, {})
	# Match the checkpoint's saved state, forecast history and local event stream.
	var restored:Variant=make(2)
	restored.touring=true
	restored.state=source.state.duplicate(true)
	restored.plan=source.plan.duplicate(true)
	for key in ["next_roll","kind","age","duration"]:
		restored.mountain.set(key,source.mountain.get(key))
	restored.mountain.rng.state=source.mountain.rng.state
	for i in 30:
		source.tick(60.,{},{})
		restored.tick(60.,{},{})
		check(restored.plan==source.plan and restored.weather()==source.weather(),"resume continues regional and local weather")
	restored.plan=[[0.,"snow"],[100.,"overcast"]]
	restored.state.elapsed=120.
	restored.state.altitude=2100.
	check(restored.weather().snowing and restored.weather().rain>0.,"snow fades as snow")
	for key in ["weather_seed","weather_exposure","weather_moisture"]:restored.state.erase(key)
	restored.tick(60.,{},{})
	check(restored.plan.size()>2 and restored.plan.back()[0]>restored.state.elapsed,"legacy checkpoint keeps evolving")

func _initialize()->void:
	mountain_checks()
	regional_checks()
	continuity_checks()
	resume_checks()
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
