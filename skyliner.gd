extends "res://airliner.gd"
func model_scene_path() -> String:
	return "res://AircraftModels/SkyLiner.tscn"
func _ready() -> void:
	super._ready()
	aircraft_name = "SKYLINER"
	chase_distance = 60.0
	chase_height = 13.0
	reset(false)
func build_model() -> void:
	super.build_model()
	exterior.scale = Vector3(1.15,1.12,1.36)
	var green := material(Color("#247b75"))
	for node in exterior.get_children():
		if node is MeshInstance3D and node.name.begins_with("SkinDetail"):
			var old: Material = node.material_override
			if old is StandardMaterial3D and old.albedo_color.is_equal_approx(Color("#244c77")):
				node.material_override = green
