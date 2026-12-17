extends SceneTree
const AIRCRAFT = preload("res://aircraft.gd")
const AIRLINER = preload("res://airliner.gd")
const BUSINESS_JET = preload("res://business_jet.gd")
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
	# Orientation-only checks avoid assuming any particular flight trajectory.
	plane.set_physics_process(false)
	for direction in [-1.0,1.0]:
		plane.call("reset",true)
		for frame in range(900):
			plane.call("rotate_flight",Vector3(direction,0,0),1.0,1.0/60.0)
		check(absf(float(plane.get("total_pitch")))>TAU,"Full local pitch rotation")
		check(plane.basis.is_finite(),"Finite orientation through vertical")
		check(absf(plane.basis.determinant()-1.0)<0.001,"Rotation basis remains orthonormal")
	plane.call("reset",true)
	var before: Vector3 = plane.get("velocity")
	for frame in range(60):
		plane.call("rotate_flight",Vector3(0,0,1),1.0,1.0/60.0)
	check((plane.get("velocity") as Vector3).is_equal_approx(before),"Yaw does not directly rotate velocity")
	check(absf(float(plane.get("heading")))<0.20,"Bounded game rudder response")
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
	jet.queue_free()
	await process_frame
	var business := BUSINESS_JET.new()
	root.add_child(business)
	check(business.aircraft_name=="BIZJET","Third aircraft profile")
	check(business.gear_nodes.size()==3 and business.fans.size()==2,"Business jet gear and twin engines")
	check(business.position.is_finite(),"Business jet model spawned")
	business.set("test_controls",{"throttle":0.5})
	await frames(180)
	check(float(business.call("speed_mps"))>1.0,"Business jet movement")
	business.queue_free()
	await process_frame
	var world := preload("res://flight.tscn").instantiate()
	root.add_child(world)
	for index in range(9):
		world.call("choose_aircraft",index)
		var selected: Node3D = world.get("plane")
		check(is_instance_valid(selected) and selected.get("contact_meshes").size()>0,"Aircraft selection model "+str(index))
		check(float(selected.call("clearance"))>=-0.001,"Aircraft selection floor "+str(index))
		check(not str(selected.get("loaded_model_path")).is_empty(),"Loads editable scene "+str(index))
		check(not str(selected.get("exterior").scene_file_path).is_empty(),"Packed scene instance "+str(index))
		check(selected.get("aileron_l").has_meta("fitted_panel") and selected.get("aileron_r").has_meta("fitted_panel"),"Fitted aileron artwork "+str(index))
		for flap in selected.get("flaps"):
			check(flap.has_meta("fitted_panel"),"Fitted flap artwork "+str(index))
		check(selected.get("rear_wheels").size()>=2,"Rear wheel geometry identified "+str(index))
		selected.call("reset",false)
		selected.set("pitch",0.20)
		selected.call("update_basis")
		selected.call("fit_ground_pose")
		check(float(selected.call("clearance"))>=-0.001,"Supported pose does not penetrate "+str(index))
		check(float(selected.call("rear_wheel_surface"))-float(selected.call("lowest_surface"))<=0.08,"Supported visual wheels "+str(index))
	world.call("choose_aircraft",2)
	check(int(world.get("selected_aircraft"))==2,"Third aircraft selection")
	world.call("orbit_by",TAU+0.7,0.4)
	check(bool(world.get("orbit_mode")),"Orbit mode active")
	check(absf(float(world.get("orbit_azimuth")))<=PI,"Orbit wraps without angular limit")
	world.call("start_flight")
	check(not bool(world.get("orbit_mode")),"Launch restores chase view")
	world.queue_free()
	await process_frame
	print("Flight regression failures: ",failures)
	quit(0 if failures==0 else 1)
