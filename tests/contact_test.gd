extends SceneTree
const AIRCRAFT = preload("res://aircraft.gd")
const AIRLINER = preload("res://airliner.gd")
const BUSINESS = preload("res://business_jet.gd")
var failures: int = 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
func run() -> void:
	for script in [AIRCRAFT,AIRLINER,BUSINESS]:
		var plane: Node3D = script.new()
		root.add_child(plane)
		plane.set_physics_process(false)
		check(float(plane.call("clearance"))>=-0.001,"Initial floor clearance")
		# Geometry-only checks across arbitrary orientations and animated gear states.
		for gear in [0.0,0.5,1.0]:
			plane.set("gear_extension",gear)
			plane.call("sync_aircraft_visuals",0.0)
			for bank in [-PI,-1.6,-0.5,0.0,0.5,1.6,PI]:
				for pitch in [-0.8,0.0,0.8]:
					plane.set("bank",bank)
					plane.set("pitch",pitch)
					plane.call("update_basis")
					plane.position.y = -5.0
					plane.call("correct_ground_penetration")
					check(float(plane.call("clearance"))>=-0.001,"Pose clearance")
		plane.call("reset",false)
		plane.set("velocity",Vector3(0,-5,0))
		plane.position.y -= 8.0
		plane.call("solve_ground",false,1.0/60.0)
		check(float(plane.call("clearance"))>=-0.001,"Cross-frame ground projection")
		plane.set("velocity",Vector3(0,0,-40.0))
		plane.call("register_contact",1.0)
		check(bool(plane.get("disabled")),"Game damage state")
		var effect: Node3D = plane.get("wreck")
		check(is_instance_valid(effect),"Visual wreck spawned")
		check(effect.get("pieces").size()>=1,"Visual wreck pieces present")
		var core: Node3D = effect.get("core")
		check(is_instance_valid(core),"Main shell remains intact")
		var original_mesh: Mesh = plane.get("contact_meshes")[0].mesh
		var found_shell: bool = false
		for child in core.get_children():
			if child is MeshInstance3D and child.mesh==original_mesh:
				found_shell = true
		check(found_shell,"Original full shell mesh retained")
		check(effect.get("cosmetic_panels").size()>0,"Cosmetic parts available")
		check(effect.get("large_visual_panels").size()>0,"Larger cosmetic meshes available")
		check(is_equal_approx((effect.get("visual_velocity") as Vector3).length(),40.0),"Visual transition preserves planar motion")
		check(not plane.get("exterior").visible,"Intact mesh hidden")
		var initial_focus: Vector3 = effect.get("focus")
		var previous_speed: float = (effect.get("visual_velocity") as Vector3).length()
		for i in range(240):
			plane.call("damaged_motion",1.0/60.0)
			check(float(plane.call("clearance"))>=-0.001,"Damaged object clearance")
			var next_speed: float = (effect.get("visual_velocity") as Vector3).length()
			check(next_speed<=previous_speed+0.5 and next_speed>=previous_speed-0.5,"Continuous visual deceleration")
			previous_speed = next_speed
		check(int(effect.get("released_panels"))>=1,"Separate cosmetic panels appear")
		check(is_instance_valid(core),"Main model remains together")
		var final_focus: Vector3 = effect.get("focus")
		check(final_focus.z<initial_focus.z-5.0,"Arcade debris continues moving")
		plane.call("reset",false)
		check(not is_instance_valid(plane.get("wreck")),"Wreck removed on reset")
		check(plane.get("exterior").visible,"Intact model restored")
		check(not bool(plane.get("disabled")) and float(plane.get("damage"))==0.0,"Reset repairs aircraft")
		plane.queue_free()
		await process_frame
	print("Contact regression failures: ",failures)
	quit(0 if failures==0 else 1)
