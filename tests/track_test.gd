extends SceneTree
const CIRCUIT = preload("res://circuit.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var all_valid: bool = true
	for track_id in [0,1]:
		set_meta("track_id",track_id)
		set_meta("drift_mode",track_id==1)
		var course := Node3D.new()
		course.set_script(CIRCUIT)
		root.add_child(course)
		await physics_frame
		var points: Array = course.get("path_points")
		var width: float = course.get("road_half")
		var length: float = course.get("track_length")
		var expected: float = 6.0 if track_id==0 else 6.5
		var valid: bool = points.size()>80 and is_equal_approx(width,expected) and length>300.0 and length<1000.0
		print("Track ",track_id,": points=",points.size()," width=",width*2.0," length=",length)
		if not valid:
			push_error("Track dimensions invalid")
			all_valid = false
		course.queue_free()
		await process_frame
	quit(0 if all_valid else 1)
