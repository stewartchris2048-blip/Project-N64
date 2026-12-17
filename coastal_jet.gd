extends "res://business_jet.gd"
func model_scene_path() -> String:
	return "res://AircraftModels/CoastalJet.tscn"
func _ready() -> void:
	super._ready()
	aircraft_name = "COASTAL JET"
	chase_distance = 31.0
	chase_height = 7.0
	reset(false)
func build_model() -> void:
	super.build_model()
	exterior.scale = Vector3(1.12,1.10,1.36)
	var teal := material(Color("#167d83"))
	for s in [-1.0,1.0]:
		var strip := box(exterior,Vector3(s*0.83,-0.29,0),Vector3(0.045,0.09,5.6),teal)
		strip.name = "CoastalLivery"
