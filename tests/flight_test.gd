extends SceneTree
const AIRCRAFT = preload("res://aircraft.gd")
const AIRLINER = preload("res://airliner.gd")
var failures: int = 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, name: String) -> void:
	if not ok:
		push_error(name)
		failures += 1
func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
func run() -> void:
	var plane := Node3D.new()
	plane.set_script(AIRCRAFT)
	root.add_child(plane)
	plane.set("test_controls",{"throttle":1.0})
	await frames(600)
	var speed: float = plane.call("speed_mps")
	check(speed>12.0,"Runway acceleration")
	for i in range(600):
		var command: float = clampf((0.19-float(plane.get("pitch")))*12.0,-1.0,1.0)
		plane.set("test_controls",{"throttle":1.0,"pitch":command})
		await physics_frame
	check(plane.position.y>2.0,"Aircraft can leave ground")
	plane.call("reset",true)
	plane.set("test_controls",{"throttle":0.65,"roll":0.5})
	await frames(60)
	check(absf(float(plane.get("bank")))>0.15,"Roll control")
	check(plane.position.is_finite(),"Finite flight state")
	check(plane.position.y>100.0,"Airborne state")
	plane.call("reset",true)
	plane.position.y = 600.0
	plane.set("test_controls",{"throttle":0.65,"roll":1.0})
	await frames(450)
	check(absf(float(plane.get("total_roll")))>TAU,"Unlimited roll completes full rotation")
	check(plane.position.is_finite(),"Finite state during full roll")
	plane.call("reset",false)
	check(bool(plane.get("on_ground")),"Runway reset")
	plane.queue_free()
	await process_frame
	var jet := Node3D.new()
	jet.set_script(AIRLINER)
	root.add_child(jet)
	check(bool(jet.get("is_jet")),"Jet selection profile")
	check(jet.get("gear_nodes").size()==3,"Three animated gear assemblies")
	jet.set("test_controls",{"throttle":0.8})
	await frames(180)
	check(float(jet.call("speed_mps"))>3.0,"Jet moves under power")
	jet.call("reset",true)
	jet.set("test_controls",{"throttle":0.65})
	jet.call("toggle_gear")
	await frames(180)
	check(float(jet.get("gear_extension"))>0.95,"Jet gear extension")
	jet.call("toggle_gear")
	jet.call("toggle_spoilers")
	await frames(180)
	check(float(jet.get("gear_extension"))<0.05,"Jet gear retraction")
	check(bool(jet.get("spoilers")),"Jet spoilers")
	check(jet.position.is_finite(),"Jet flight state finite")
	print("Flight regression failures: ",failures)
	quit(0 if failures==0 else 1)
