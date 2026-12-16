extends RigidBody3D
# Four independent raycast spring/damper contacts. SI units; front = -Z.
const RADIUS: float = 0.329
const REST: float = 0.32
const SPRING: float = 26000.0
const DAMPER: float = 3100.0
const MAX_TRAVEL: float = 0.20
const BUMP_TRAVEL: float = 0.155
const OFFSETS: Array[Vector3] = [
	Vector3(-0.765,0.12,-1.49),Vector3(0.765,0.12,-1.49),
	Vector3(-0.765,0.12,1.175),Vector3(0.765,0.12,1.175)]
var drift_mode: bool = false
var ride: float = REST
var steer: float = 0.0
var throttle: float = 0.0
var smooth_throttle: float = 0.0
var brake: float = 0.0
var handbrake: bool = false
var wheel_pivots: Array[Node3D] = []
var wheel_spins: Array[Node3D] = []
var compression: Array[float] = [0.0,0.0,0.0,0.0]
var wheel_angles: Array[float] = [0.0,0.0,0.0,0.0]
var model: Node3D
var spawn: Transform3D
var grounded: int = 0
var omega: Array[float] = [0.0,0.0,0.0,0.0]

func _ready() -> void:
	drift_mode = bool(get_tree().get_meta("drift_mode",false))
	ride = REST-0.055 if drift_mode else REST
	mass = 1500.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0,0.03,-0.10)
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.015
	angular_damp = 0.35
	can_sleep = false
	continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.02
	pm.bounce = 0.04
	physics_material_override = pm
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.32,0.22,3.40)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0,0.18,-0.12)
	add_child(col)
	# Rounded underbody prevents the visible floor passing through the ground.
	var belly := CollisionShape3D.new()
	var belly_shape := BoxShape3D.new()
	belly_shape.size = Vector3(1.25,0.12,3.15)
	belly.shape = belly_shape
	belly.position = Vector3(0,-0.38,-0.12)
	add_child(belly)
	model = preload("res://car.tscn").instantiate()
	model.set("build_static_wheels",false)
	model.set("drift_mode",drift_mode)
	model.position.y = -0.54
	add_child(model)
	for offset in OFFSETS:
		make_wheel(offset)
	spawn = global_transform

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
	m.radial_segments = 16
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
	pivot.position = offset-Vector3.UP*REST
	var spin := Node3D.new()
	pivot.add_child(spin)
	var side: float = signf(offset.x)
	wheel_disc(spin,0,RADIUS,(0.30 if drift_mode else 0.248),Color("#181a1e"))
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

func speed_mps() -> float:
	return linear_velocity.length()

func reset_car() -> void:
	global_transform = spawn
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steer = 0.0
	omega = [0.0,0.0,0.0,0.0]

func _physics_process(delta: float) -> void:
	var target: float = float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
	throttle = float(Input.is_physical_key_pressed(KEY_W))
	brake = float(Input.is_physical_key_pressed(KEY_S))
	handbrake = Input.is_physical_key_pressed(KEY_SPACE)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		var axis: float = Input.get_joy_axis(id,JOY_AXIS_LEFT_X)
		if absf(axis)>0.14:
			target = -axis
		throttle = maxf(throttle,maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)))
		brake = maxf(brake,maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT)))
		handbrake = handbrake or Input.is_joy_button_pressed(id,JOY_BUTTON_A)
	steer = move_toward(steer,target,delta*(1.65 if drift_mode else 2.4))
	smooth_throttle = move_toward(smooth_throttle,throttle,delta*2.0)
	var up: Vector3 = global_basis.y.normalized()
	var forward: Vector3 = -global_basis.z.normalized()
	var speed: float = linear_velocity.length()
	var max_steer: float = lerpf(0.80,0.13,clampf(speed/25.0,0.0,1.0)) if drift_mode else lerpf(0.48,0.095,clampf(speed/35.0,0.0,1.0))
	var drive: float = minf(7600.0 if drift_mode else 9500.0,(230000.0 if drift_mode else 210000.0)/maxf(speed,5.0))*smooth_throttle
	var space := get_world_3d().direct_space_state
	grounded = 0
	for i in range(4):
		var local: Vector3 = OFFSETS[i]
		var origin: Vector3 = to_global(local)
		var query := PhysicsRayQueryParameters3D.create(origin,origin-up*(ride+RADIUS+MAX_TRAVEL))
		query.exclude = [get_rid()]
		query.hit_back_faces = true
		var hit := space.intersect_ray(query)
		var travel: float = ride+MAX_TRAVEL
		if not hit.is_empty():
			var point: Vector3 = hit["position"]
			var normal: Vector3 = hit["normal"]
			if normal.dot(up)<0.0:
				normal = -normal
			if normal.dot(up)>0.45:
				grounded += 1
				travel = clampf(origin.distance_to(point)-RADIUS,ride-BUMP_TRAVEL,ride+MAX_TRAVEL)
				var comp: float = ride-travel
				var raw_comp: float = ride+RADIUS-origin.distance_to(point)
				var bump: float = maxf(raw_comp-BUMP_TRAVEL,0.0)
				var arm: Vector3 = point-global_position
				var contact_velocity: Vector3 = linear_velocity+angular_velocity.cross(arm-global_basis*center_of_mass)
				var spring_force: float = clampf((SPRING if drift_mode else 34000.0)*comp-(DAMPER if drift_mode else 4200.0)*contact_velocity.dot(up)+bump*180000.0+maxf(0.0,-contact_velocity.dot(up))*clampf(bump/0.04,0.0,1.0)*5000.0,0.0,42000.0)
				apply_force(normal*spring_force,origin-global_position)
				var tire_forward: Vector3 = forward.rotated(up,steer*max_steer if i<2 else 0.0)
				tire_forward = (tire_forward-normal*tire_forward.dot(normal)).normalized()
				var tire_right: Vector3 = tire_forward.cross(normal).normalized()
				var longitudinal: float = contact_velocity.dot(tire_forward)
				var lateral: float = contact_velocity.dot(tire_right)
				var grip: float = (1.18 if i<2 else 1.26) if drift_mode else (1.42 if i<2 else 1.46)
				var collider: Object = hit["collider"]
				if collider != null and collider.has_meta("grass") and not get_parent().call("on_asphalt",point):
					grip = 0.48
				# Load sensitivity and combined slip; integrate wheel inertia in substeps.
				var capacity: float = grip*spring_force*clampf(pow(maxf(spring_force,100.0)/3700.0,-0.10),0.8,1.2)
				var drive_share: float = (0.0 if i<2 else 0.5) if drift_mode else (0.24 if i<2 else 0.26)
				var torque: float = drive*drive_share*RADIUS
				# Mild traction assistance prevents abrupt power oversteer during normal driving.
				if (not drift_mode or i>=2) and not handbrake:
					var excess: float = maxf(0.0,omega[i]*RADIUS-longitudinal-1.5)
					torque *= clampf(1.0-excess/(9.0 if drift_mode else 4.0),0.40 if drift_mode else 0.20,1.0)
				if brake>0.01 and speed<0.8 and throttle<0.01:
					torque -= 450.0*brake
				var total_force := Vector2.ZERO
				var dt: float = delta/12.0
				for step in range(12):
					var locked: bool = handbrake and i>=2
					if locked:
						omega[i] = 0.0
					var slip: float = (omega[i]*RADIUS-longitudinal)/maxf(absf(longitudinal),3.0)
					var angle: float = atan2(lateral,maxf(absf(longitudinal),2.5))
					# Saturate each slip component before combining them, so wheelspin
					# cannot overwhelm lateral friction at extreme sideslip.
					var demand := Vector2(tanh(slip*8.0),-tanh(angle*(5.0 if drift_mode else 9.0)))
					var tire := demand.limit_length(1.0)*capacity
					var slide_ratio: float = smoothstep(0.20,0.85,absf(angle))
					var sliding := Vector2(0.0,-signf(lateral)*minf(absf(lateral)/2.0,1.0)*capacity*0.88)
					# At large slip angles reserve most traction for opposing lateral motion.
					tire = tire.lerp(sliding,slide_ratio*0.85)
					tire = tire.limit_length(capacity)
					if locked:
						var slide := Vector2(-longitudinal,-lateral)
						tire = slide.normalized()*capacity*0.78*minf(slide.length()/2.0,1.0)
					else:
						var next: float = omega[i]+(torque-tire.x*RADIUS)*dt/2.0
						if speed>=0.8:
							next = move_toward(next,0.0,brake*(1900.0 if i<2 else 1100.0)*dt/2.0)
						omega[i] = clampf(next,-250.0,350.0)
					total_force += tire/12.0
				apply_force(tire_forward*(total_force.x-longitudinal*8.0)+tire_right*total_force.y,arm)
				wheel_angles[i] -= omega[i]*delta
		compression[i] = ride-travel
		wheel_pivots[i].position = local-Vector3.UP*travel
		wheel_pivots[i].rotation.y = steer*max_steer if i<2 else 0.0
		wheel_spins[i].rotation.x = wheel_angles[i]
	if speed>0.1:
		apply_central_force(-linear_velocity.normalized()*(0.42*speed*speed+45.0))
	if grounded>0:
		apply_central_force(-up*minf(speed*speed*0.34,1900.0))
		# Anti-roll bars oppose left/right compression difference, without faking chassis rotation.
		for axle in [0,2]:
			var anti: float = clampf((compression[axle]-compression[axle+1])*(3500.0 if drift_mode else 5200.0),-1000.0,1000.0)
			apply_force(up*anti,global_basis*OFFSETS[axle])
			apply_force(-up*anti,global_basis*OFFSETS[axle+1])
	if global_position.y < -8.0:
		reset_car()
