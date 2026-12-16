extends RigidBody3D
# SI units. Four load-bearing suspension contacts, driven wheel inertia, brush tires.
const TIRE = preload("res://tire_model.gd")
const RADIUS: float = 0.329
const MAX_DROOP: float = 0.16
const BUMP_START: float = 0.15
const MAX_BUMP: float = 0.205
const OFFSETS: Array[Vector3] = [
	Vector3(-0.765,0.12,-1.49),Vector3(0.765,0.12,-1.49),
	Vector3(-0.765,0.12,1.175),Vector3(0.765,0.12,1.175)]
const GEARS: Array[float] = [3.827,2.360,1.685,1.312,1.0,0.793]
const FINAL_DRIVE: float = 3.545
const WHEEL_INERTIA: float = 2.1
var drift_mode: bool = false
var ride: float = 0.43
var steer: float = 0.0
var throttle: float = 0.0
var smooth_throttle: float = 0.0
var brake: float = 0.0
var smooth_brake: float = 0.0
var handbrake: bool = false
var wheel_pivots: Array[Node3D] = []
var wheel_spins: Array[Node3D] = []
var compression: Array[float] = [0.0,0.0,0.0,0.0]
var wheel_angles: Array[float] = [0.0,0.0,0.0,0.0]
var omega: Array[float] = [0.0,0.0,0.0,0.0]
var wheel_loads: Array[float] = [0.0,0.0,0.0,0.0]
var steering_angles: Array[float] = [0.0,0.0,0.0,0.0]
var model: Node3D
var spawn: Transform3D
var grounded: int = 0
var gear: int = 0
var engine_rpm: float = 1000.0
var shift_timer: float = 0.0
var reverse_engaged: bool = false
var test_controls: Dictionary = {}

func _ready() -> void:
	drift_mode = bool(get_tree().get_meta("drift_mode",false))
	ride = 0.36 if drift_mode else 0.43
	mass = 1450.0 if drift_mode else 1560.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0,0.0,-0.17 if drift_mode else -0.25)
	inertia = Vector3(1800,2350,620) if drift_mode else Vector3(1950,2550,680)
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.06
	can_sleep = false
	continuous_cd = true
	collision_mask = 3
	var pm := PhysicsMaterial.new()
	pm.friction = 0.04
	pm.rough = true
	pm.bounce = 0.0
	physics_material_override = pm
	add_chassis_shape(Vector3(1.48,0.50,3.76),Vector3(0,0.10,-0.15))
	# Smooth convex underfloor, inside the visible sills; no low protruding corners.
	add_chassis_shape(Vector3(1.38,0.13,3.28),Vector3(0,-0.265,-0.12))
	model = preload("res://car.tscn").instantiate()
	model.set("build_static_wheels",false)
	model.set("drift_mode",drift_mode)
	model.position.y = -0.54
	add_child(model)
	for offset in OFFSETS:
		make_wheel(offset)
	spawn = global_transform

func add_chassis_shape(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	add_child(col)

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
	pivot.position = offset-Vector3.UP*ride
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
	return Vector2(linear_velocity.x,linear_velocity.z).length()

func reset_car() -> void:
	global_transform = spawn
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steer = 0.0
	smooth_throttle = 0.0
	smooth_brake = 0.0
	omega = [0.0,0.0,0.0,0.0]
	compression = [0.0,0.0,0.0,0.0]
	gear = 0
	shift_timer = 0.0
	reverse_engaged = false

func read_controls(delta: float) -> void:
	var target: float = float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
	throttle = float(Input.is_physical_key_pressed(KEY_W))
	brake = float(Input.is_physical_key_pressed(KEY_S))
	handbrake = Input.is_physical_key_pressed(KEY_SPACE)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		var axis: float = Input.get_joy_axis(id,JOY_AXIS_LEFT_X)
		if absf(axis)>0.12:
			target = -signf(axis)*pow((absf(axis)-0.12)/0.88,1.35)
		throttle = maxf(throttle,maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)))
		brake = maxf(brake,maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT)))
		handbrake = handbrake or Input.is_joy_button_pressed(id,JOY_BUTTON_A)
	if not test_controls.is_empty():
		target = float(test_controls.get("steer",0.0))
		throttle = float(test_controls.get("throttle",0.0))
		brake = float(test_controls.get("brake",0.0))
		handbrake = bool(test_controls.get("handbrake",false))
	steer = move_toward(steer,target,delta*(6.0 if drift_mode else 3.0))
	smooth_throttle = move_toward(smooth_throttle,throttle,delta*(3.5 if throttle>smooth_throttle else 7.0))
	smooth_brake = move_toward(smooth_brake,brake,delta*7.0)

func update_steering(speed: float, forward_speed: float) -> void:
	var side_speed: float = linear_velocity.dot(global_basis.x)
	var body_slip: float = atan2(side_speed,maxf(absf(forward_speed),2.0))
	var physical_lock: float = deg_to_rad(65.0) if drift_mode else 0.55
	var road_lock: float = minf(physical_lock,maxf(0.055,atan(2.665*(11.0 if drift_mode else 13.0)/maxf(speed*speed,1.0))))
	if drift_mode:
		# Positive steer points left, positive lateral velocity points right.
		# Restore countersteer authority progressively as body slip develops.
		var recovery: float = smoothstep(0.10,0.42,absf(body_slip))
		if steer*body_slip<0.0:
			road_lock = lerpf(road_lock,physical_lock,recovery)
	var central: float = steer*road_lock
	for i in range(2):
		var radius: float = 2.665/maxf(tan(absf(central)),0.0001)
		var inner: bool = (central>0.0 and i==0) or (central<0.0 and i==1)
		var wheel_angle: float = atan(2.665/maxf(radius+(-0.765 if inner else 0.765),0.5))
		# Drift knuckles use reduced Ackermann for more parallel steering at lock.
		if drift_mode:
			wheel_angle = lerpf(absf(central),wheel_angle,0.18)
		steering_angles[i] = signf(central)*minf(wheel_angle,physical_lock)

func engine_torque(delta: float, speed: float, forward_speed: float) -> float:
	if throttle>0.05:
		reverse_engaged = false
	elif brake>0.1 and speed<0.65:
		reverse_engaged = true
	var driven_speed: float = (absf(omega[2])+absf(omega[3]))*0.5
	if not drift_mode:
		driven_speed = (absf(omega[0])+absf(omega[1])+absf(omega[2])+absf(omega[3]))*0.25
	var road_rpm: float = absf(forward_speed)/RADIUS*GEARS[gear]*FINAL_DRIVE*60.0/TAU
	shift_timer = maxf(0.0,shift_timer-delta)
	if not reverse_engaged and shift_timer<=0.0:
		if road_rpm>7300.0 and gear<5:
			gear += 1
			shift_timer = 0.20
		elif road_rpm<3300.0 and gear>0:
			gear -= 1
			shift_timer = 0.16
	var ratio: float = 3.4 if reverse_engaged else GEARS[gear]
	engine_rpm = maxf(1000.0,driven_speed*ratio*FINAL_DRIVE*60.0/TAU)
	var rpm_for_torque: float = maxf(engine_rpm,2200.0*smooth_throttle)
	var curve: float = lerpf(0.62,1.0,smoothstep(1000.0,4500.0,rpm_for_torque))
	curve *= lerpf(1.0,0.72,smoothstep(5500.0,8200.0,rpm_for_torque))
	var limiter: float = 1.0-smoothstep(7900.0,8500.0,engine_rpm)
	var pedal: float = smooth_brake*0.50 if reverse_engaged else smooth_throttle
	var torque: float = (520.0 if drift_mode else 440.0)*curve*ratio*FINAL_DRIVE*0.88*pedal*limiter
	if drift_mode and not reverse_engaged:
		# Progressive clutch engagement at launch; full engine torque at road speed.
		torque = minf(torque,lerpf(2450.0,6500.0,smoothstep(4.0,19.0,speed)))
	if reverse_engaged:
		torque = minf(torque,1200.0)
	if shift_timer>0.0:
		torque *= 0.25
	return -torque if reverse_engaged else torque

func _physics_process(delta: float) -> void:
	read_controls(delta)
	var up: Vector3 = global_basis.y.normalized()
	var forward: Vector3 = -global_basis.z.normalized()
	var speed: float = speed_mps()
	update_steering(speed,linear_velocity.dot(forward))
	var axle_torque: float = engine_torque(delta,speed,linear_velocity.dot(forward))
	var space := get_world_3d().direct_space_state
	var contacts: Array[Dictionary] = []
	grounded = 0
	# Pass 1: measure travel and calculate actual suspension loads.
	for i in range(4):
		var mount: Vector3 = to_global(OFFSETS[i])
		var start: Vector3 = mount+up*0.18
		var query := PhysicsRayQueryParameters3D.create(start,mount-up*(ride+RADIUS+MAX_DROOP),2,[get_rid()])
		var hit := space.intersect_ray(query)
		var travel: float = ride+MAX_DROOP
		var load: float = 0.0
		if not hit.is_empty():
			var point: Vector3 = hit["position"]
			var normal: Vector3 = hit["normal"]
			if normal.dot(up)>0.50:
				var raw_travel: float = (mount-point).dot(up)-RADIUS
				travel = clampf(raw_travel,ride-MAX_BUMP,ride+MAX_DROOP)
				var comp: float = ride-raw_travel
				var mount_velocity: Vector3 = linear_velocity+angular_velocity.cross(mount-global_position-global_basis*center_of_mass)
				var compression_speed: float = -mount_velocity.dot(normal)/maxf(up.dot(normal),0.5)
				var k: float = (40000.0 if i<2 else 37000.0) if drift_mode else (37000.0 if i<2 else 34000.0)
				var c: float = (4300.0 if compression_speed>0.0 else 5100.0)
				var bump: float = maxf(comp-BUMP_START,0.0)
				load = clampf(k*comp+c*compression_speed+220000.0*bump,0.0,24000.0)
				grounded += 1
			else:
				hit = {}
		compression[i] = ride-travel
		wheel_loads[i] = load
		contacts.append(hit)
		wheel_pivots[i].position = OFFSETS[i]-Vector3.UP*travel
		wheel_pivots[i].rotation.y = steering_angles[i]
	# Anti-roll changes the actual contact loads, never pulls the unloaded tire down.
	for axle in [0,2]:
		if not contacts[axle].is_empty() and not contacts[axle+1].is_empty():
			var rate: float = (6500.0 if axle==0 else 5000.0) if drift_mode else (10500.0 if axle==0 else 8500.0)
			var transfer: float = clampf((compression[axle]-compression[axle+1])*rate,-wheel_loads[axle],wheel_loads[axle+1])
			wheel_loads[axle] += transfer
			wheel_loads[axle+1] -= transfer
	# Pass 2: apply normal and combined-slip tangential forces at each contact patch.
	var previous_omega: Array[float] = omega.duplicate()
	for i in range(4):
		var share: float = (0.0 if i<2 else 0.5) if drift_mode else (0.22 if i<2 else 0.28)
		# Limited slip differential: internal torque transfer, no net added torque.
		var mate: int = i^1
		var lock_rate: float = 12.0 if drift_mode and i>=2 else 3.0
		var differential: float = clampf((previous_omega[mate]-previous_omega[i])*lock_rate,-350.0,350.0) if share>0.0 else 0.0
		var torque: float = axle_torque*share+differential
		var service_brake: float = (2100.0 if i<2 else 1250.0)*smooth_brake if not reverse_engaged else 0.0
		var parking_brake: float = 4200.0 if handbrake and i>=2 else 0.0
		if parking_brake>0.0:
			torque = 0.0
		if smooth_throttle<0.02 and not reverse_engaged and share>0.0:
			service_brake += 65.0
		var hit: Dictionary = contacts[i]
		if hit.is_empty() or wheel_loads[i]<=0.01:
			omega[i] = move_toward(omega[i]+torque*delta/WHEEL_INERTIA,0.0,(service_brake+parking_brake)*delta/WHEEL_INERTIA)
			omega[i] = clampf(omega[i],-300.0,400.0)
		else:
			var point: Vector3 = hit["position"]
			var normal: Vector3 = hit["normal"]
			var arm: Vector3 = point-global_position
			apply_force(normal*wheel_loads[i],arm)
			var velocity: Vector3 = linear_velocity+angular_velocity.cross(arm-global_basis*center_of_mass)
			var tangent: Vector3 = forward.rotated(up,steering_angles[i])
			tangent = (tangent-normal*tangent.dot(normal)).normalized()
			var right: Vector3 = tangent.cross(normal).normalized()
			var vx: float = velocity.dot(tangent)
			var vy: float = velocity.dot(right)
			var peak: float = (1.23 if i<2 else 1.12) if drift_mode else (1.38 if i<2 else 1.40)
			var slide: float = (0.91 if i<2 else 0.87) if drift_mode else 0.90
			var collider: Object = hit["collider"]
			if collider!=null and collider.has_meta("grass") and get_parent().has_method("on_asphalt") and not get_parent().call("on_asphalt",point):
				peak = 0.53
				slide = 0.80
			var cap: float = TIRE.capacity(wheel_loads[i],peak)
			var lateral_stiffness: float = (11.0 if i<2 else 9.5) if drift_mode else 15.0
			var total := Vector2.ZERO
			var sub_dt: float = delta/16.0
			for substep in range(16):
				var rim_speed: float = omega[i]*RADIUS
				var slip: float = (rim_speed-vx)/maxf(maxf(absf(vx),absf(rim_speed)),2.5)
				var drive: float = torque
				if not drift_mode and drive>0.0:
					drive *= 1.0-0.88*smoothstep(0.12,0.28,slip)
				var stopping: float = service_brake
				if not drift_mode and vx>4.0:
					stopping *= 1.0-0.90*smoothstep(0.12,0.30,-slip)
				var force: Vector2 = TIRE.force(vx,vy,rim_speed,cap,slide,lateral_stiffness)
				total += force/16.0
				var next_omega: float = omega[i]+(drive-force.x*RADIUS)*sub_dt/WHEEL_INERTIA
				omega[i] = move_toward(next_omega,0.0,(stopping+parking_brake)*sub_dt/WHEEL_INERTIA)
				omega[i] = clampf(omega[i],-300.0,400.0)
			apply_force(tangent*total.x+right*total.y,arm)
		wheel_angles[i] = fposmod(wheel_angles[i]-omega[i]*delta,TAU)
		wheel_spins[i].rotation.x = wheel_angles[i]
	# Aerodynamic drag and rolling resistance do not act as sideways speed governors.
	var air: Vector3 = Vector3(linear_velocity.x,0,linear_velocity.z)
	if air.length()>0.01:
		apply_central_force(-air.normalized()*0.42*air.length_squared())
	if grounded>0:
		var forward_flat: Vector3 = Vector3(forward.x,0,forward.z).normalized()
		var rolling: float = air.dot(forward_flat)
		apply_central_force(-forward_flat*clampf(rolling*120.0,-mass*9.81*0.013,mass*9.81*0.013))
		apply_central_force(Vector3.DOWN*minf(speed*speed*(0.16 if drift_mode else 0.45),2200.0))
	if global_position.y < -8.0:
		reset_car()
