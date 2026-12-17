extends "res://airliner.gd"
# Original fictional aircraft for the arcade sandbox. No weapons or combat systems.
var variant: int = 0
var prop_nodes: Array[Node3D] = []
var window_mesh: SphereMesh

func oval(parent: Node3D, pos: Vector3, scale_value: Vector3, m: Material) -> MeshInstance3D:
	if window_mesh==null:
		window_mesh = SphereMesh.new()
		window_mesh.radius = 1.0
		window_mesh.height = 2.0
		window_mesh.radial_segments = 20
		window_mesh.rings = 10
	var n := MeshInstance3D.new()
	n.mesh = window_mesh
	n.position = pos
	n.scale = scale_value
	n.material_override = m
	parent.add_child(n)
	return n

# Sample the fuselage cross section to seat decals and glazing against the skin.
func skin_x(sections: Array, z: float, y: float) -> float:
	for i in range(sections.size()-1):
		var a: Array = sections[i]
		var b: Array = sections[i+1]
		if z>=float(a[0]) and z<=float(b[0]):
			var t: float = inverse_lerp(float(a[0]),float(b[0]),z)
			var rx: float = lerpf(float(a[1]),float(b[1]),t)
			var ry: float = lerpf(float(a[2]),float(b[2]),t)
			var cy: float = lerpf(float(a[3]),float(b[3]),t)
			return rx*sqrt(maxf(0.0,1.0-pow((y-cy)/maxf(ry,0.01),2.0)))
	return 0.0

func finish_surface(m: StandardMaterial3D, metalness: float, rough: float) -> void:
	m.metallic = metalness
	m.roughness = rough
	m.metallic_specular = 0.52

func ring(parent: Node3D, pos: Vector3, radius: float, tube: float, m: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius-tube
	mesh.outer_radius = radius+tube
	mesh.rings = 32
	mesh.ring_segments = 12
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.rotation.x = PI/2.0
	n.position = pos
	n.material_override = m
	parent.add_child(n)

func detail_label(parent: Node3D, pos: Vector3, text_value: String, s: float, color: Color) -> void:
	var n := Label3D.new()
	n.text = text_value
	n.font_size = 48
	n.pixel_size = 0.0045
	n.modulate = color
	n.rotation.y = s*PI/2.0
	n.position = pos
	parent.add_child(n)


func model_scene_path() -> String:
	return "res://AircraftModels/"+["TwinProp","RegionalJet","JumboJet","FalconX","DeltaX","AuroraX"][variant]+".tscn"

func _ready() -> void:
	super._ready()
	aircraft_name = ["TWIN PROP","REGIONAL","JUMBO","FALCON-X","DELTA-X","AURORA-X"][variant]
	var sizes: Array[float] = [1.0,1.35,2.15,0.83,1.30,1.05]
	var size_factor: float = sizes[variant]
	ground_height = 2.0*size_factor
	chase_distance = 27.0*size_factor
	chase_height = 6.5*size_factor
	game_mass = [6500.0,12500.0,38000.0,5500.0,11000.0,5500.0][variant]
	game_wing = [27.0,37.0,95.0,28.0,46.0,28.0][variant]
	game_thrust = [23000.0,60000.0,165000.0,85000.0,165000.0,85000.0][variant]
	game_speed_scale = [140.0,200.0,220.0,480.0,560.0,480.0][variant]
	game_control_speed = [38.0,48.0,65.0,50.0,55.0,50.0][variant]
	game_roll = [0.90,0.75,0.42,1.95,1.20,1.95][variant]
	game_pitch = [0.55,0.45,0.25,0.85,0.60,0.85][variant]
	game_drag_scale = [1.0,0.9,1.0,0.20,0.18,0.20][variant]
	ground_roll = game_mass*0.08
	ground_braking = game_mass*3.2
	reset(false)

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var sizes: Array[float] = [1.0,1.35,2.15,0.83,1.30,1.05]
	var size_factor: float = sizes[variant]
	exterior.scale = Vector3.ONE*size_factor
	var jet_style: bool = variant>=3
	var delta_style: bool = variant==4
	var aurora_style: bool = variant==5
	var paint := material(Color("#8995a2") if aurora_style else (Color("#515c68") if jet_style else Color("#e8e7df")))
	var accent := material(Color("#343a45") if jet_style else Color(["#9b393b","#285d8d","#285c67"][mini(variant,2)]))
	var metal := material(Color("#9da5ad"))
	var glass := material(Color("#273c4b"))
	var rubber := material(Color("#27292b"))
	finish_surface(paint,0.12 if not jet_style else 0.25,0.32)
	finish_surface(accent,0.12,0.39)
	finish_surface(metal,0.68,0.27)
	finish_surface(glass,0.35,0.16)
	finish_surface(rubber,0.0,0.89)
	# Original stylized fuselage and silhouette, shared low-poly construction.
	var radius: float = 0.70 if jet_style else 1.0
	var sections: Array = [[-8.5,0.06,0.08,0.0],[-8.15,0.21*radius,0.25*radius,0.02],[-7.7,0.42*radius,0.48*radius,0.05],[-7.0,0.68*radius,0.72*radius,0.08],[-6.2,0.85*radius,0.85*radius,0.08],[-5.3,0.97*radius,0.97*radius,0.0],[-4.5,radius,radius,0.0],[4.1,radius,radius,0.0],[5.3,0.88*radius,0.90*radius,0.07],[6.3,0.68*radius,0.72*radius,0.15],[7.2,0.43*radius,0.48*radius,0.23],[8.0,0.22,0.22,0.3]]
	if variant==0:
		sections = [[-8.0,0.07,0.09,0.0],[-7.5,0.44,0.42,0.04],[-6.6,0.78,0.78,0.06],[-5.6,0.99,1.04,0.03],[-4.4,1.03,1.05,0.0],[4.6,1.03,1.05,0.0],[6.0,0.75,0.78,0.15],[7.3,0.38,0.39,0.28],[8.0,0.12,0.14,0.35]]
	if delta_style:
		sections = [[-8.5,0.03,0.025,0.0],[-7.0,0.40,0.20,0.02],[-5.0,1.05,0.33,0.04],[-2.0,1.80,0.50,0.0],[2.6,2.25,0.50,0.0],[5.4,1.60,0.32,0.0],[7.1,0.70,0.15,0.0]]
	loft(exterior,sections,paint)
	if aurora_style:
		# Decorative, blended fairings for an original cinematic jet silhouette.
		for side in [-1.0,1.0]:
			oval(exterior,Vector3(side*0.62,-0.13,2.6),Vector3(0.62,0.42,3.15),paint)
	if variant==2:
		# Raised upper deck is a distinct visual silhouette.
		loft(exterior,[[-7.1,0.24,0.12,0.77],[-6.3,0.64,0.48,0.85],[-5.5,0.83,0.67,0.83],[-3.1,0.82,0.65,0.82],[-1.8,0.60,0.35,0.78],[-0.7,0.22,0.10,0.74]],paint)
	if jet_style:
		oval(exterior,Vector3(0,0.60 if not delta_style else 0.43,-4.5),Vector3(0.57,0.40,1.32),glass)
		oval(exterior,Vector3(0,0.35,-3.15),Vector3(0.61,0.30,0.88),paint)
	var wing_y: float = 0.65 if variant==0 else -0.38
	var span: float = 8.8 if delta_style else (7.3 if aurora_style else (6.8 if jet_style else 8.0))
	for s in [-1.0,1.0]:
		if not jet_style:
			for i in range(16 if variant==2 else 13):
				var z: float = -4.15+float(i)*0.50
				skin_panel(exterior,sections,s,0.28,z,0.29,0.24,glass,true)
			if variant==2:
				for i in range(5):
					oval(exterior,Vector3(s*0.67,1.04,-5.1+float(i)*0.48),Vector3(0.13,0.10,0.12),glass)
			for z in [-4.65,4.35]:
				skin_panel(exterior,sections,s,-0.04,z,0.70,0.36,metal,true)
			skin_panel(exterior,sections,s,-0.31,0.0,0.10,7.0,accent)
		if not jet_style:
			skin_panel(exterior,sections,s,0.48,-6.2,0.38,0.75,glass,true)
		if delta_style:
			wing(exterior,s,0.15,span,-6.9,4.2,13.4,1.65,wing_y,0.23,paint,[[lerpf(0.15,span,0.12),lerpf(0.15,span,0.55),0.67],[lerpf(0.15,span,0.57),lerpf(0.15,span,0.94),0.65]])
		elif jet_style:
			wing(exterior,s,0.45,span,-3.0,1.5,7.8,1.15,wing_y,0.22,paint,[[lerpf(0.45,span,0.12),lerpf(0.45,span,0.55),0.67],[lerpf(0.45,span,0.57),lerpf(0.45,span,0.94),0.65]])
		else:
			wing(exterior,s,0.60,3.8,-2.4,-1.4,4.0,2.8,wing_y,0.25,paint,[[0.9,3.65,0.64]])
			wing(exterior,s,3.8,span,-1.4,1.1,2.8,0.95,wing_y,0.17,paint,[[4.1,7.65,0.64]])
		if not delta_style:
			wing(exterior,s,0.15,2.8,5.4,6.3,2.0,0.7,2.35 if variant==0 else 0.36,0.12,paint)
		if variant==1 or variant==2:
			var winglet := box(exterior,Vector3(s*(span-0.06),wing_y+0.35,1.58),Vector3(0.20,0.93,0.64),accent)
			winglet.rotation.z = -s*0.16
		if jet_style and not delta_style:
			# Decorative twin fins, no real aircraft performance geometry.
			var fin := box(exterior,Vector3(s*0.46,0.50,5.65),Vector3(0.24,1.55,1.40),accent)
			fin.rotation.z = -s*0.28
		var a: Node3D
		var flap: Node3D
		var spoiler: Node3D
		if jet_style:
			var root_x: float = 0.15 if delta_style else 0.45
			var root_z: float = -6.9 if delta_style else -3.0
			var tip_z: float = 4.2 if delta_style else 1.5
			var root_c: float = 13.4 if delta_style else 7.8
			var tip_c: float = 1.65 if delta_style else 1.15
			a = attached_panel(s,lerpf(root_x,span,0.57),lerpf(root_x,span,0.94),lerpf(root_z,tip_z,0.57),lerpf(root_z,tip_z,0.94),lerpf(root_c,tip_c,0.57),lerpf(root_c,tip_c,0.94),wing_y+0.028,wing_y+0.047,0.09,0.70,1.01,accent)
			flap = attached_panel(s,lerpf(root_x,span,0.12),lerpf(root_x,span,0.55),lerpf(root_z,tip_z,0.12),lerpf(root_z,tip_z,0.55),lerpf(root_c,tip_c,0.12),lerpf(root_c,tip_c,0.55),wing_y+0.006,wing_y+0.027,0.12,0.72,1.01,paint)
			spoiler = attached_panel(s,lerpf(root_x,span,0.19),lerpf(root_x,span,0.49),lerpf(root_z,tip_z,0.19),lerpf(root_z,tip_z,0.49),lerpf(root_c,tip_c,0.19),lerpf(root_c,tip_c,0.49),wing_y+0.13,wing_y+0.14,0.09,0.33,0.55,accent)
		else:
			a = attached_panel(s,4.1,7.65,-1.22,0.89,2.67,1.10,wing_y+0.01,wing_y+0.045,0.085,0.69,1.015,paint)
			flap = attached_panel(s,0.9,3.65,-2.31,-1.45,3.89,2.86,wing_y+0.006,wing_y+0.047,0.10,0.69,1.015,paint)
			spoiler = attached_panel(s,1.3,3.45,-2.18,-1.51,3.74,2.93,wing_y+0.16,wing_y+0.17,0.10,0.32,0.56,accent)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		flaps.append(flap)
		spoiler_nodes.append(spoiler)
		if not jet_style:
			var engines: int = 2 if variant==2 else 1
			for e in range(engines):
				var nx: float = s*(2.6+float(e)*2.8)
				var nz: float = -1.15+float(e)*1.2
				var ny: float = wing_y-0.55
				var pod := Node3D.new()
				pod.position = Vector3(nx,ny,nz)
				exterior.add_child(pod)
				loft(pod,[[-1.45,0.40,0.40,0.0],[-1.2,0.53,0.52,0.0],[0.8,0.49,0.49,0.0],[1.25,0.28,0.28,0.0]],paint)
				ring(pod,Vector3(0,0,-1.46),0.39,0.055,metal)
				cylinder_at(pod,Vector3(0,0,-1.43),0.37,0.08,rubber)
				cylinder_at(pod,Vector3(0,0,1.24),0.25,0.09,metal)
				box(exterior,Vector3(nx,ny+0.36,nz+0.15),Vector3(0.28,0.85,0.90),metal)
				var fan := Node3D.new()
				fan.position.z = -1.43
				pod.add_child(fan)
				fans.append(fan)
				if variant==0:
					cylinder_at(fan,Vector3(0,0,-0.08),0.17,0.22,metal)
					box(fan,Vector3.ZERO,Vector3(0.11,2.5,0.06),accent)
					box(fan,Vector3.ZERO,Vector3(2.5,0.11,0.06),accent)
					prop_nodes.append(fan)
				else:
					for k in range(16):
						var angle: float = TAU*float(k)/16.0
						var blade := box(fan,Vector3(sin(angle)*0.17,cos(angle)*0.17,0),Vector3(0.07,0.32,0.03),metal)
						blade.rotation.z = -angle
		else:
			# Purely visual exhaust accents on fictional aircraft.
			cylinder_at(exterior,Vector3(s*0.12,0.24,6.95 if delta_style else 7.55),0.28,0.3,rubber)
		gear_leg(Vector3(s*0.72,-0.22,0.8),false,rubber,metal)
		gear_nodes[gear_nodes.size()-1].scale = Vector3.ONE*0.78
		box(exterior,Vector3(s*span,wing_y+0.06,4.6 if delta_style else (1.85 if jet_style else 1.55)),Vector3(0.13,0.12,0.20),material(Color("#c64840") if s<0.0 else Color("#49ae72")))
	rudder = Node3D.new()
	rudder.position = Vector3(0,0.20,6.5)
	exterior.add_child(rudder)
	if not delta_style and not jet_style:
		shape(rudder,PackedVector3Array([Vector3(-0.08,0,-1.8),Vector3(-0.08,2.2,0.1),Vector3(-0.08,2.2,0.8),Vector3(-0.08,0,1.1),Vector3(0.08,0,-1.8),Vector3(0.08,2.2,0.1),Vector3(0.08,2.2,0.8),Vector3(0.08,0,1.1)]),[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[3,2,6,7]],accent)
	elevator = Node3D.new()
	elevator.position = Vector3(0,wing_y if delta_style else (2.38 if variant==0 else 0.39),5.6 if delta_style else 7.1)
	exterior.add_child(elevator)
	box(elevator,Vector3(0,0,0.05),Vector3(4.2 if not delta_style else 3.0,0.12,0.46),accent)
	gear_leg(Vector3(0,-0.23,-5.7),true,rubber,metal)
	gear_nodes[gear_nodes.size()-1].scale = Vector3.ONE*0.83
