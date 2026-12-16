extends "res://airliner.gd"
# Original fictional aircraft for the arcade sandbox. No weapons or combat systems.
var variant: int = 0
var prop_nodes: Array[Node3D] = []

func _ready() -> void:
	super._ready()
	aircraft_name = ["TWIN PROP","REGIONAL","JUMBO","FALCON-X","DELTA-X"][variant]
	var sizes: Array[float] = [1.0,1.35,2.15,0.83,1.30]
	var size_factor: float = sizes[variant]
	ground_height = 2.0*size_factor
	chase_distance = 27.0*size_factor
	chase_height = 6.5*size_factor
	game_mass = [6500.0,12500.0,38000.0,5500.0,11000.0][variant]
	game_wing = [27.0,37.0,95.0,28.0,46.0][variant]
	game_thrust = [23000.0,60000.0,165000.0,85000.0,165000.0][variant]
	game_speed_scale = [140.0,200.0,220.0,480.0,560.0][variant]
	game_control_speed = [38.0,48.0,65.0,50.0,55.0][variant]
	game_roll = [0.90,0.75,0.42,1.95,1.20][variant]
	game_pitch = [0.55,0.45,0.25,0.85,0.60][variant]
	game_drag_scale = [1.0,0.9,1.0,0.20,0.18][variant]
	ground_roll = game_mass*0.08
	ground_braking = game_mass*3.2
	reset(false)

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var sizes: Array[float] = [1.0,1.35,2.15,0.83,1.30]
	var size_factor: float = sizes[variant]
	exterior.scale = Vector3.ONE*size_factor
	var jet_style: bool = variant>=3
	var delta_style: bool = variant==4
	var paint := material(Color("#515c68") if jet_style else Color("#e8e7df"))
	var accent := material(Color("#343a45") if jet_style else Color(["#9b393b","#285d8d","#285c67"][mini(variant,2)]))
	var metal := material(Color("#9da5ad"))
	var glass := material(Color("#273c4b"))
	var rubber := material(Color("#27292b"))
	# Original stylized fuselage and silhouette, shared low-poly construction.
	var radius: float = 0.70 if jet_style else 1.0
	loft(exterior,[[-8.5,0.06,0.08,0.0],[-7.7,0.42*radius,0.48*radius,0.05],[-6.2,0.85*radius,0.85*radius,0.08],[-4.5,radius,radius,0.0],[4.1,radius,radius,0.0],[6.3,0.68*radius,0.72*radius,0.15],[8.0,0.22,0.22,0.3]],paint)
	var wing_y: float = 0.65 if variant==0 else -0.38
	var span: float = 8.8 if delta_style else (6.8 if jet_style else 8.0)
	for s in [-1.0,1.0]:
		if not jet_style:
			for i in range(12 if variant==2 else 9):
				box(exterior,Vector3(s*0.982,0.28,-3.8+float(i)*0.66),Vector3(0.06,0.29,0.28),glass)
			box(exterior,Vector3(s*0.98,-0.31,0.0),Vector3(0.04,0.13,8.5),accent)
		var wind := box(exterior,Vector3(s*0.44,0.43,-6.5),Vector3(0.53,0.38,0.11),glass)
		wind.rotation.y = -s*0.55
		if delta_style:
			wing(exterior,s,0.15,span,-6.9,4.2,13.4,1.65,wing_y,0.23,paint)
		elif jet_style:
			wing(exterior,s,0.45,span,-3.0,1.5,7.8,1.15,wing_y,0.22,paint)
		else:
			wing(exterior,s,0.60,3.8,-2.4,-1.4,4.0,2.8,wing_y,0.25,paint)
			wing(exterior,s,3.8,span,-1.4,1.1,2.8,0.95,wing_y,0.17,paint)
		if not delta_style:
			wing(exterior,s,0.15,2.8,5.4,6.3,2.0,0.7,0.36,0.12,paint)
		var a := Node3D.new()
		a.position = Vector3(s*span*0.72,wing_y+0.05,4.1 if delta_style else 2.0)
		exterior.add_child(a)
		box(a,Vector3(0,0,0.21),Vector3(span*0.30,0.08,0.40),accent)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		var flap := Node3D.new()
		flap.position = Vector3(s*2.1,wing_y,4.2 if delta_style else 1.25)
		exterior.add_child(flap)
		box(flap,Vector3(0,0,0.25),Vector3(2.5,0.08,0.50),paint)
		flaps.append(flap)
		var spoiler := Node3D.new()
		spoiler.position = Vector3(s*2.3,wing_y+0.20,0.4)
		exterior.add_child(spoiler)
		box(spoiler,Vector3(0,0,0.20),Vector3(1.4,0.07,0.42),accent)
		spoiler_nodes.append(spoiler)
		if not jet_style:
			var engines: int = 2 if variant==2 else 1
			for e in range(engines):
				var nx: float = s*(2.6+float(e)*2.8)
				var nz: float = -1.7+float(e)*0.8
				var ny: float = wing_y-0.55
				var pod := Node3D.new()
				pod.position = Vector3(nx,ny,nz)
				exterior.add_child(pod)
				loft(pod,[[-1.45,0.40,0.40,0.0],[-1.2,0.53,0.52,0.0],[0.8,0.49,0.49,0.0],[1.25,0.28,0.28,0.0]],paint)
				cylinder_at(pod,Vector3(0,0,-1.48),0.38,0.08,rubber)
				var fan := Node3D.new()
				fan.position.z = -1.55
				pod.add_child(fan)
				fans.append(fan)
				if variant==0:
					box(fan,Vector3.ZERO,Vector3(0.11,2.5,0.06),accent)
					box(fan,Vector3.ZERO,Vector3(2.5,0.11,0.06),accent)
					prop_nodes.append(fan)
				else:
					for k in range(8):
						var angle: float = TAU*float(k)/8.0
						var blade := box(fan,Vector3(sin(angle)*0.17,cos(angle)*0.17,0),Vector3(0.07,0.32,0.03),metal)
						blade.rotation.z = -angle
		else:
			# Purely visual exhaust accents on fictional aircraft.
			cylinder_at(exterior,Vector3(s*0.36,0.0,7.7),0.28,0.3,rubber)
		gear_leg(Vector3(s*1.65,-0.22,0.8),false,rubber,metal)
		gear_nodes[gear_nodes.size()-1].scale = Vector3.ONE*0.78
		box(exterior,Vector3(s*span,wing_y+0.12,2.0 if delta_style else 1.5),Vector3(0.13,0.12,0.20),material(Color("#c64840") if s<0.0 else Color("#49ae72")))
	rudder = Node3D.new()
	rudder.position = Vector3(0,0.8,6.7)
	exterior.add_child(rudder)
	if not delta_style:
		shape(rudder,PackedVector3Array([Vector3(-0.08,0,-1.8),Vector3(-0.08,2.2,0.1),Vector3(-0.08,2.2,0.8),Vector3(-0.08,0,1.1),Vector3(0.08,0,-1.8),Vector3(0.08,2.2,0.1),Vector3(0.08,2.2,0.8),Vector3(0.08,0,1.1)]),[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[3,2,6,7]],accent)
	elevator = Node3D.new()
	elevator.position = Vector3(0,wing_y if delta_style else 0.39,5.6 if delta_style else 7.1)
	exterior.add_child(elevator)
	box(elevator,Vector3(0,0,0.2),Vector3(5.0,0.08,0.40),accent)
	gear_leg(Vector3(0,-0.23,-5.7),true,rubber,metal)
	gear_nodes[gear_nodes.size()-1].scale = Vector3.ONE*0.83
