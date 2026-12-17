extends Node3D
# Presentation only. The Skyline's heading always matches the game body.
var model: Node3D
var wheel_pivots: Array[Node3D] = []
var wheel_spins: Array[Node3D] = []
var wheel_angles: Array[float] = [0.0,0.0,0.0,0.0]
var offsets: Array[Vector3] = []
var wheel_radius: float = 0.329
var ride: float = 0.36
var drift_mode: bool = true
var lean: float = 0.0
var pitch: float = 0.0

func setup(points: Array[Vector3], radius: float, rest: float) -> void:
	offsets = points.duplicate()
	wheel_radius = radius
	ride = rest
	model = preload("res://car.tscn").instantiate()
	model.set("build_static_wheels",false)
	model.set("drift_mode",true)
	model.position.y = -0.54
	add_child(model)
	for offset in offsets:
		make_wheel(offset)

func update_visuals(dt: float, travels: Array[float], steer: float, blend: float, direction: float, speed: float, throttle: float, brake: float, handbrake: bool) -> void:
	lean = lerpf(lean,-steer*0.045,1.0-exp(-5.0*dt))
	pitch = lerpf(pitch,(throttle-brake)*0.022,1.0-exp(-5.0*dt))
	model.rotation = Vector3(pitch,0.0,lean)
	for i in range(4):
		wheel_pivots[i].position = offsets[i]-Vector3.UP*travels[i]
		wheel_pivots[i].rotation.y = lerpf(steer*0.48,-direction*0.52,blend) if i<2 else 0.0
		var spin_speed: float = 0.0 if handbrake and i>=2 else speed/wheel_radius
		wheel_angles[i] = fposmod(wheel_angles[i]-spin_speed*dt,TAU)
		wheel_spins[i].rotation.x = wheel_angles[i]

func wheel_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m

func wheel_disc(parent: Node3D, x: float, rad: float, depth: float, color: Color) -> void:
	var m := CylinderMesh.new()
	m.top_radius = rad
	m.bottom_radius = rad
	m.height = depth
	m.radial_segments = 32
	m.rings = 0
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = wheel_material(color)
	n.rotation.z = PI/2
	n.position.x = x
	parent.add_child(n)

func make_wheel(offset: Vector3) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = offset-Vector3.UP*ride
	var spin := Node3D.new()
	pivot.add_child(spin)
	var side: float = signf(offset.x)
	wheel_disc(spin,0,wheel_radius,(0.30 if drift_mode else 0.248),Color("#181a1e"))
	wheel_disc(spin,side*0.127,0.249,0.020,Color("#a2aab0"))
	wheel_disc(spin,side*0.140,0.224,0.012,Color("#272c32"))
	for j in range(6):
		var a: float = TAU*float(j)/6.0
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.019,0.18,0.045)
		var spoke := MeshInstance3D.new()
		spoke.mesh = mesh
		spoke.material_override = wheel_material(Color("#d9b56a") if drift_mode else Color("#afb5bb"))
		spoke.position = Vector3(side*0.151,cos(a)*0.136,sin(a)*0.136)
		spoke.rotation.x = a
		spin.add_child(spoke)
	wheel_disc(spin,side*0.162,0.067,0.021,Color("#a2aab0"))
	wheel_pivots.append(pivot)
	wheel_spins.append(spin)


