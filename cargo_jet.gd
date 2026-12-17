extends "res://airliner.gd"
func model_scene_path() -> String:
	return "res://AircraftModels/CargoJet.tscn"
func _ready() -> void:
	super._ready()
	aircraft_name = "CARGO JET"
	chase_distance = 75.0
	chase_height = 16.0
	reset(false)
func build_model() -> void:
	super.build_model()
	exterior.scale = Vector3(1.22,1.24,1.34)
	var orange := material(Color("#c27a34"))
	for node in exterior.get_children():
		if node is MeshInstance3D and str(node.name).begins_with("SkinDetail"):
			var mat: Material = node.material_override
			if mat==null and node.mesh!=null:
				mat = node.mesh.surface_get_material(0)
			if mat is StandardMaterial3D and mat.albedo_color.is_equal_approx(Color("#263d4b")) and node.mesh.get_aabb().get_center().z>-14.5:
				node.material_override = material(Color("#e7e9e6"))
	for s in [-1.0,1.0]:
		var stripe := box(exterior,Vector3(s*1.82,-0.48,0),Vector3(0.08,0.30,19),orange)
		stripe.name = "CargoLivery"
