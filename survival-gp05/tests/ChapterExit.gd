extends "res://tests/Traverse.gd"

# Run both with and without --during-load. Use an external timeout because
# a deadlock during shutdown cannot be detected by a SceneTree timer.
func run()->void:
	sim=root.get_node("Scenario")
	campaign=root.get_node("Campaign")
	while sim.phase!="title":await process_frame
	sim.ui.screen.select("tour")
	await wait_for(1)
	var w:Variant=sim.scene
	paused=true
	var args:=OS.get_cmdline_user_args()
	if "--direct" in args:
		# Isolate raw SceneTree teardown from the game's normal audio drain.
		for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
			for player in root.find_children("*",kind,true,false):player.stop()
		for i in 12:
			OS.delay_msec(10)
			await process_frame
	w.player.position=w.at(campaign.Cross.SEAM,.05)
	campaign.prepare_nearby()
	check(campaign.loading!="" and campaign.neighbour==2,"request second chapter")
	if "--during-load" not in args:
		while campaign.loading!="":await process_frame
		check(campaign.worker.is_alive(),"terrain still building")
	print("QUIT TEST loading=",campaign.loading!=""," building=",campaign.worker.is_alive()," failures=",failures)
	if "--direct" in args:
		quit(int(failures>0))
		return
	if failures>0:campaign.request_exit(1)
	elif "--menu" in args:sim.command("exit",{})
	else:root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(campaign.closing,"exit accepted while paused")
	if failures>0:quit(1)
