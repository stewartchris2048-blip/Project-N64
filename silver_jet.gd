extends "res://business_jet.gd"
func model_scene_path() -> String:
	return "res://AircraftModels/SilverJet.tscn"
func _ready() -> void:
	super._ready()
	aircraft_name = "SILVERSTAR"
	chase_distance = 27.0
	reset(false)
func build_model() -> void:
	super.build_model()
	exterior.scale = Vector3(1.05,0.95,0.87)
	var silver := material(Color("#aabfc5"))
	silver.metallic = 0.46
	for node in exterior.get_children():
		if node is MeshInstance3D and node.name.begins_with("SkinDetail"):
			var old: Material = node.material_override
			if old is StandardMaterial3D and old.albedo_color.r>0.4:
				node.material_override = silver
