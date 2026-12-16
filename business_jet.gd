extends "res://airliner.gd"
# Original compact civilian business jet model and fictional game tuning.
func model_scene_path() -> String:
	return "res://AircraftModels/BusinessJet.tscn"

func _ready() -> void:
	super._ready()
	aircraft_name = "BIZJET"
	ground_height = 1.75
	chase_distance = 23.0
	chase_height = 5.5
	game_mass = 6800.0
	game_wing = 23.0
	game_thrust = 34000.0
	game_speed_scale = 190.0
	game_control_speed = 48.0
	game_roll = 0.92
	game_pitch = 0.48
	ground_roll = 450.0
	ground_braking = 24000.0
	reset(false)

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var ivory := material(Color("#e9e8e2"))
	var charcoal := material(Color("#333c47"))
	var gold := material(Color("#b58a4d"))
	var metal := material(Color("#a6aeb4"))
	var glass := material(Color("#263e50"))
	var rubber := material(Color("#25292c"))
	var fuselage_sections: Array = [[-7.8,0.10,0.11,-0.03],[-7.25,0.40,0.45,0.04],[-6.4,0.77,0.82,0.08],[-5.3,0.91,0.96,0.0],[-3.6,0.94,0.99,0.0],[3.8,0.94,0.99,0.0],[5.2,0.74,0.77,0.13],[6.9,0.37,0.40,0.28],[8.0,0.10,0.15,0.45]]
	loft(exterior,fuselage_sections,ivory)
	for s in [-1.0,1.0]:
		for i in range(9):
			skin_panel(exterior,fuselage_sections,s,0.26,-3.65+float(i)*0.77,0.30,0.34,glass,true)
		skin_panel(exterior,fuselage_sections,s,-0.27,0.0,0.12,9.1,charcoal)
		skin_panel(exterior,fuselage_sections,s,-0.37,0.0,0.055,9.1,gold)
		skin_panel(exterior,fuselage_sections,s,0.48,-6.1,0.38,0.75,glass,true)
		wing(exterior,s,0.65,3.8,-2.25,-0.9,3.7,2.5,-0.43,0.23,ivory)
		wing(exterior,s,3.8,7.55,-0.9,1.3,2.5,0.95,-0.38,0.17,ivory)
		var tip := box(exterior,Vector3(s*7.53,0.05,1.66),Vector3(0.10,0.75,0.65),charcoal)
		tip.rotation.z = -s*0.15
		box(exterior,Vector3(s*7.57,0.36,1.52),Vector3(0.13,0.12,0.22),material(Color("#c83f39") if s<0.0 else Color("#42a96e")))
		wing(exterior,s,0.10,2.8,5.15,6.6,1.9,0.65,3.02,0.11,ivory)
		var a := Node3D.new()
		a.position = Vector3(s*5.6,-0.33,1.75)
		exterior.add_child(a)
		box(a,Vector3(0,0,0.25),Vector3(2.45,0.075,0.48),metal)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		var flap := Node3D.new()
		flap.position = Vector3(s*2.25,-0.40,0.97)
		exterior.add_child(flap)
		box(flap,Vector3(0,0,0.34),Vector3(2.6,0.09,0.66),ivory)
		flaps.append(flap)
		var spoiler := Node3D.new()
		spoiler.position = Vector3(s*2.9,-0.18,0.17)
		exterior.add_child(spoiler)
		box(spoiler,Vector3(0,0,0.22),Vector3(1.75,0.06,0.45),metal)
		spoiler_nodes.append(spoiler)
		box(exterior,Vector3(s*1.04,0.05,3.4),Vector3(0.58,0.24,1.3),metal)
		var nacelle := Node3D.new()
		nacelle.position = Vector3(s*1.48,0.17,3.6)
		exterior.add_child(nacelle)
		loft(nacelle,[[-1.52,0.44,0.44,0.0],[-1.25,0.55,0.55,0.0],[0.70,0.51,0.51,0.0],[1.55,0.30,0.30,0.0]],ivory)
		cylinder_at(nacelle,Vector3(0,0,-1.55),0.40,0.06,rubber)
		cylinder_at(nacelle,Vector3(0,0,1.58),0.27,0.10,rubber)
		var fan := Node3D.new()
		fan.position = Vector3(0,0,-1.48)
		nacelle.add_child(fan)
		fans.append(fan)
		for i in range(8):
			var angle: float = TAU*float(i)/8.0
			var blade := box(fan,Vector3(sin(angle)*0.19,cos(angle)*0.19,0),Vector3(0.055,0.34,0.02),metal)
			blade.rotation.z = -angle
		cylinder_at(fan,Vector3(0,0,-0.035),0.12,0.09,metal)
		# Compact folding gear assembly using the shared animated gear system.
		gear_leg(Vector3(s*1.75,-0.32,0.65),false,rubber,metal)
		gear_nodes[gear_nodes.size()-1].scale = Vector3(0.70,0.70,0.70)
	shape(exterior,PackedVector3Array([Vector3(-0.07,0.45,4.2),Vector3(-0.07,3.14,6.1),Vector3(-0.07,3.14,7.05),Vector3(-0.07,0.45,7.8),Vector3(0.07,0.45,4.2),Vector3(0.07,3.14,6.1),Vector3(0.07,3.14,7.05),Vector3(0.07,0.45,7.8)]),[[0,1,2,3],[4,7,6,5],[1,5,6,2],[0,4,5,1],[3,2,6,7]],charcoal)
	rudder = Node3D.new()
	rudder.position = Vector3(0,1.78,7.04)
	exterior.add_child(rudder)
	box(rudder,Vector3(0,0,0.23),Vector3(0.09,2.35,0.46),gold)
	elevator = Node3D.new()
	elevator.position = Vector3(0,3.06,7.02)
	exterior.add_child(elevator)
	box(elevator,Vector3(0,0,0.19),Vector3(4.9,0.07,0.38),metal)
	gear_leg(Vector3(0,-0.33,-5.1),true,rubber,metal)
	gear_nodes[gear_nodes.size()-1].scale = Vector3(0.74,0.74,0.74)
