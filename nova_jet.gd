extends "res://stratos_x3.gd"
func model_scene_path() -> String:
	return "res://AircraftModels/NovaJet.tscn"
func _ready() -> void:
	super._ready()
	aircraft_name = "NOVA-X"
	arcade_cap = 3400.0
	chase_distance = 47.0
	reset(false)
func build_model() -> void:
	super.build_model()
	exterior.scale = Vector3(1.26,0.92,1.14)
	var blue := material(Color("#284a73"))
	blue.metallic = 0.38
	for node in exterior.get_children():
		if node is MeshInstance3D and node.name.begins_with("SkinDetail"):
			node.material_override = blue
