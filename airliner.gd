extends "res://aircraft.gd"
# 737-inspired civilian game aircraft with original geometry and fictional livery.
var gear_nodes: Array[Node3D] = []
var spoiler_nodes: Array[Node3D] = []
var fans: Array[Node3D] = []

func model_scene_path() -> String:
	return "res://AircraftModels/Airliner737.tscn"

func mark_extra_roles() -> void:
	for i in range(gear_nodes.size()):
		tag_model_part(gear_nodes[i],"Gear_%02d" % (i+1))
	for i in range(spoiler_nodes.size()):
		tag_model_part(spoiler_nodes[i],"Spoiler_%02d" % (i+1))
	for i in range(fans.size()):
		tag_model_part(fans[i],"Fan_%02d" % (i+1))

func bind_extra_role(node: Node3D, role: String) -> void:
	if role.begins_with("Gear_"):
		gear_nodes.append(node)
	elif role.begins_with("Spoiler_"):
		spoiler_nodes.append(node)
	elif role.begins_with("Fan_"):
		fans.append(node)

func _ready() -> void:
	is_jet = true
	aircraft_name = "737-800"
	ground_height = 2.65
	chase_distance = 49.0
	chase_height = 11.0
	game_mass = 19500.0
	game_wing = 48.0
	game_thrust = 92000.0
	game_speed_scale = 220.0
	game_control_speed = 64.0
	game_roll = 0.58
	game_pitch = 0.32
	ground_roll = 1200.0
	ground_braking = 70000.0
	super._ready()

func cylinder_at(parent: Node3D, pos: Vector3, rad: float, length: float, m: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = rad
	mesh.bottom_radius = rad
	mesh.height = length
	mesh.radial_segments = 24
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	n.rotation.x = PI/2.0
	parent.add_child(n)
	return n

func gear_leg(pos: Vector3, nose: bool, dark: Material, metal: Material) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	exterior.add_child(pivot)
	gear_nodes.append(pivot)
	box(pivot,Vector3(0,-0.78,0),Vector3(0.20,1.56,0.20),metal)
	box(pivot,Vector3(0,-1.56,0),Vector3(0.85,0.14,0.16),metal)
	for side in [-1.0,1.0]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.35 if nose else 0.48
		mesh.bottom_radius = mesh.top_radius
		mesh.height = 0.22
		mesh.radial_segments = 20
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.rotation.z = PI/2.0
		n.position = Vector3(side*0.33,-1.57,0)
		n.material_override = dark
		if not nose:
			n.set_meta("rear_wheel",true)
		pivot.add_child(n)

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var cream := material(Color("#e7e9e6"))
	var blue := material(Color("#244c77"))
	var silver := material(Color("#9da6ad"))
	var glass := material(Color("#263d4b"))
	var dark := material(Color("#23292e"))
	var fuselage_sections: Array = [[-18.0,0.15,0.18,0.0],[-17.5,0.65,0.68,0.0],[-16.5,1.27,1.32,0.12],[-15.0,1.68,1.75,0.20],[-13.2,1.88,1.93,0.0],[-10.0,1.90,1.95,0.0],[10.5,1.90,1.95,0.0],[13.0,1.65,1.70,0.15],[15.5,1.02,1.08,0.45],[18.1,0.22,0.25,0.72]]
	loft(exterior,fuselage_sections,cream)
	for s in [-1.0,1.0]:
		# Window band sits outside the skin, with separate glazing and door details.
		for i in range(33):
			var z: float = -12.3+float(i)*0.72
			skin_panel(exterior,fuselage_sections,s,0.54,z,0.36,0.25,glass,true)
		for z in [-13.0,11.0]:
			skin_panel(exterior,fuselage_sections,s,0.02,z,1.45,0.78,silver,true)
		skin_panel(exterior,fuselage_sections,s,-0.64,-0.7,0.25,23.5,blue)
		skin_panel(exterior,fuselage_sections,s,0.96,-15.8,0.52,1.0,glass,true)
		wing(exterior,s,1.35,7.4,-5.4,-2.7,8.1,5.3,-0.75,0.52,silver)
		wing(exterior,s,7.4,17.2,-2.7,3.8,5.3,1.7,-0.70,0.40,silver)
		var tip := box(exterior,Vector3(s*17.2,0.36,4.15),Vector3(0.15,1.9,1.2),blue)
		tip.rotation.z = -s*0.17
		wing(exterior,s,0.4,5.8,11.2,14.4,4.7,1.6,0.50,0.23,silver)
		var a := Node3D.new()
		a.position = Vector3(s*12.0,-0.61,3.2)
		exterior.add_child(a)
		box(a,Vector3(0,0,0.50),Vector3(6.5,0.13,0.98),silver)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		var flap := Node3D.new()
		flap.position = Vector3(s*5.0,-0.72,1.60)
		exterior.add_child(flap)
		box(flap,Vector3(0,0,0.70),Vector3(5.0,0.18,1.40),silver)
		flaps.append(flap)
		var spoiler := Node3D.new()
		spoiler.position = Vector3(s*5.1,-0.24,-0.35)
		exterior.add_child(spoiler)
		box(spoiler,Vector3(0,0,0.38),Vector3(3.2,0.09,0.75),silver)
		spoiler_nodes.append(spoiler)
		box(exterior,Vector3(s*5.25,-0.65,-4.7),Vector3(0.65,1.3,2.6),silver)
		loft(exterior,[[-7.4,1.08,1.08,-1.27],[-7.1,1.25,1.18,-1.27],[-5.6,1.25,1.18,-1.27],[-4.1,0.98,0.92,-1.27]],cream)
		# Relocate engine nacelle built around origin to its wing station.
		var nacelle: Node3D = exterior.get_child(exterior.get_child_count()-1)
		nacelle.position.x = s*5.25
		cylinder_at(exterior,Vector3(s*5.25,-1.27,-7.43),1.03,0.12,dark)
		cylinder_at(exterior,Vector3(s*5.25,-1.27,-4.04),0.78,0.16,dark)
		var fan := Node3D.new()
		fan.position = Vector3(s*5.25,-1.27,-7.40)
		exterior.add_child(fan)
		fans.append(fan)
		for i in range(10):
			var angle: float = TAU*float(i)/10.0
			var blade := box(fan,Vector3(sin(angle)*0.49,cos(angle)*0.49,0),Vector3(0.13,0.82,0.045),silver)
			blade.rotation.z = -angle
		cylinder_at(fan,Vector3(0,0,-0.06),0.27,0.18,silver)
		gear_leg(Vector3(s*2.65,-0.60,1.3),false,dark,silver)
		box(exterior,Vector3(s*17.22,1.32,4.05),Vector3(0.18,0.18,0.30),material(Color("#d44542") if s<0.0 else Color("#43ad76")))
	shape(exterior,PackedVector3Array([Vector3(-0.14,0.9,9.8),Vector3(-0.14,6.7,14.0),Vector3(-0.14,6.7,16.0),Vector3(-0.14,0.9,17.1),Vector3(0.14,0.9,9.8),Vector3(0.14,6.7,14.0),Vector3(0.14,6.7,16.0),Vector3(0.14,0.9,17.1)]),[[0,1,2,3],[4,7,6,5],[1,5,6,2],[0,4,5,1],[3,2,6,7]],blue)
	rudder = Node3D.new()
	rudder.position = Vector3(0,3.7,15.9)
	exterior.add_child(rudder)
	box(rudder,Vector3(0,0,0.45),Vector3(0.15,5.0,0.90),blue)
	elevator = Node3D.new()
	elevator.position = Vector3(0,0.54,15.5)
	exterior.add_child(elevator)
	box(elevator,Vector3(0,0,0.34),Vector3(9.5,0.12,0.68),silver)
	gear_leg(Vector3(0,-0.73,-12.2),true,dark,silver)

func sync_aircraft_visuals(delta: float) -> void:
	for i in range(gear_nodes.size()):
		var node: Node3D = gear_nodes[i]
		node.rotation.x = (1.0-gear_extension)*PI*0.48
		node.visible = gear_extension>0.025
	for node in spoiler_nodes:
		node.rotation.x = move_toward(node.rotation.x,-0.65 if spoilers else 0.0,delta*1.7)
	for fan in fans:
		fan.rotation.z = fposmod(fan.rotation.z+delta*(9.0+engine_level*100.0),TAU)
