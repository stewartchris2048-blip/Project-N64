extends "res://airliner.gd"
# Original civilian double-deck airliner. Fictional arcade handling.
func model_scene_path() -> String:
	return "res://AircraftModels/SuperJumbo.tscn"

func _ready() -> void:
	super._ready()
	aircraft_name = "SUPERJUMBO"
	ground_height = 4.4
	chase_distance = 102.0
	chase_height = 23.0
	game_mass = 62000.0
	game_wing = 155.0
	game_thrust = 260000.0
	game_speed_scale = 235.0
	game_control_speed = 66.0
	game_roll = 0.32
	game_pitch = 0.23
	ground_roll = 4100.0
	ground_braking = 190000.0
	reset(false)

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var white := material(Color("#eeeee8"))
	var blue := material(Color("#214f72"))
	var silver := material(Color("#aeb9bd"))
	var glass := material(Color("#233c4a"))
	var rubber := material(Color("#24292c"))
	silver.metallic = 0.52
	silver.roughness = 0.30
	glass.roughness = 0.20
	var sections: Array = [[-35.0,0.12,0.16,-0.20],[-34.4,0.75,0.85,-0.10],[-32.8,1.95,2.05,0.12],[-30.8,2.85,3.25,0.18],[-27.6,3.45,3.95,0.10],[-23.5,3.68,4.12,0.0],[20.0,3.68,4.12,0.0],[25.0,3.10,3.45,0.25],[29.5,2.10,2.35,0.65],[33.3,0.85,1.04,1.12],[35.0,0.18,0.22,1.30]]
	loft(exterior,sections,white)
	for s in [-1.0,1.0]:
		for i in range(49):
			var z: float = -24.0+float(i)*0.91
			skin_panel(exterior,sections,s,0.05,z,0.43,0.34,glass,true)
			skin_panel(exterior,sections,s,2.10,z,0.40,0.34,glass,true)
		for z in [-25.5,-12.3,3.0,18.8]:
			skin_panel(exterior,sections,s,0.02,z,1.72,0.82,silver,true)
			skin_panel(exterior,sections,s,2.10,z,1.45,0.72,silver,true)
		skin_panel(exterior,sections,s,-1.72,0.0,0.32,42.0,blue)
		skin_panel(exterior,sections,s,1.18,-30.9,0.65,1.50,glass,true)
		wing(exterior,s,2.1,15.0,-10.0,-5.2,17.0,10.4,-1.75,0.92,silver,[[4.2,14.6,0.64]])
		wing(exterior,s,15.0,39.0,-5.2,12.2,10.4,3.4,-1.70,0.62,silver,[[20.0,37.6,0.65]])
		var a := attached_panel(s,20.0,37.6,-1.575,11.185,8.942,3.808,-1.69,-1.65,0.20,0.70,1.015,silver)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		var flap := attached_panel(s,4.2,14.6,-9.22,-5.35,15.93,10.60,-1.74,-1.70,0.29,0.69,1.015,white)
		flaps.append(flap)
		spoiler_nodes.append(attached_panel(s,5.0,13.0,-8.92,-5.94,15.52,11.42,-1.20,-1.16,0.16,0.30,0.53,silver))
		var tip := box(exterior,Vector3(s*38.85,-0.95,13.5),Vector3(0.35,1.7,1.65),blue)
		tip.rotation.z = -s*0.18
		box(exterior,Vector3(s*38.7,-0.08,13.5),Vector3(0.28,0.22,0.40),material(Color("#d44b49") if s<0.0 else Color("#4cb27a")))
		wing(exterior,s,0.4,12.5,22.0,28.0,8.5,3.0,0.85,0.40,silver)
		for e in range(2):
			var x: float = s*(10.0+float(e)*13.0)
			var z: float = -6.6+float(e)*8.3
			var y: float = -3.35
			var pod := Node3D.new()
			pod.name = "Engine"
			pod.position = Vector3(x,y,z)
			exterior.add_child(pod,true)
			loft(pod,[[-3.4,1.38,1.38,0.0],[-3.1,1.68,1.68,0.0],[-0.6,1.76,1.76,0.0],[1.8,1.50,1.50,0.0],[3.0,1.08,1.08,0.0]],white)
			cylinder_at(pod,Vector3(0,0,-3.35),1.28,0.14,rubber)
			cylinder_at(pod,Vector3(0,0,2.98),1.02,0.18,silver)
			box(exterior,Vector3(x,-1.85,z+0.55),Vector3(1.12,2.5,3.5),silver)
			var fan := Node3D.new()
			pod.add_child(fan)
			fan.position.z = -3.40
			fans.append(fan)
			for i in range(16):
				var angle: float = TAU*float(i)/16.0
				var blade := box(fan,Vector3(sin(angle)*0.64,cos(angle)*0.64,0),Vector3(0.14,1.10,0.055),silver)
				blade.rotation.z = -angle
			cylinder_at(fan,Vector3(0,0,-0.08),0.33,0.25,silver)
		gear_leg(Vector3(s*3.1,-2.6,3.0),false,rubber,silver)
		gear_nodes.back().scale = Vector3(1.45,1.45,1.45)
		gear_leg(Vector3(s*1.75,-3.0,7.2),false,rubber,silver)
		gear_nodes.back().scale = Vector3(1.26,1.26,1.26)
	shape(exterior,PackedVector3Array([Vector3(-0.3,1.4,19.5),Vector3(-0.3,13.6,28.0),Vector3(-0.3,13.6,31.0),Vector3(-0.3,1.4,34.0),Vector3(0.3,1.4,19.5),Vector3(0.3,13.6,28.0),Vector3(0.3,13.6,31.0),Vector3(0.3,1.4,34.0)]),[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[3,2,6,7]],blue)
	rudder = Node3D.new()
	rudder.position = Vector3(0,7.0,30.6)
	exterior.add_child(rudder)
	box(rudder,Vector3(0,0,0.52),Vector3(0.40,10.0,1.12),blue)
	elevator = Node3D.new()
	elevator.position = Vector3(0,0.87,29.0)
	exterior.add_child(elevator)
	for s in [-1.0,1.0]:
		var panel := attached_panel(s,1.1,11.7,22.35,27.6,8.18,3.36,0.86,0.90,0.18,0.72,1.01,silver)
		panel.reparent(elevator,true)
	gear_leg(Vector3(0,-3.18,-24.0),true,rubber,silver)
	gear_nodes.back().scale = Vector3(1.25,1.25,1.25)
