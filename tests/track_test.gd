extends SceneTree
const CIRCUIT = preload("res://circuit.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	set_meta("track_id",1)
	set_meta("drift_mode",true)
	var course := Node3D.new()
	course.set_script(CIRCUIT)
	root.add_child(course)
	await physics_frame
	var points: Array = course.get("path_points")
	var width: float = course.get("road_half")
	var length: float = course.get("track_length")
	var valid: bool = points.size()>80 and width==8.5 and length>400.0 and length<900.0
	print("Switchback Park: points=",points.size()," width=",width*2.0," length=",length)
	if not valid:
		push_error("Drift track layout invalid")
	quit(0 if valid else 1)
