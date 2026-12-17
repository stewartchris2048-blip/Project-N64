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
var rear_slip_state: float = 0.0
var rear_grip_scale: float = 1.0
var visual_lean: float = 0.0
var arcade_slide: float = 0.0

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
	rear_slip_state = 0.0
	rear_grip_scale = 1.0
	arcade_slide = 0.0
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
			target = -signf(axis)*pow(clampf((absf(axis)-0.12)/0.88,0.0,1.0),1.8 if drift_mode else 1.35)
		throttle = maxf(throttle,maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)))
		brake = maxf(brake,maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT)))
		handbrake = handbrake or Input.is_joy_button_pressed(id,JOY_BUTTON_A)
	if not test_controls.is_empty():
		target = float(test_controls.get("steer",0.0))
		throttle = float(test_controls.get("throttle",0.0))
		brake = float(test_controls.get("brake",0.0))
		handbrake = bool(test_controls.get("handbrake",false))
	var steering_rate: float = 5.5 if drift_mode else 3.0
	if drift_mode and absf(target)>absf(steer) and target*steer>=0.0:
		steering_rate = lerpf(4.8,2.6,smoothstep(5.0,30.0,speed_mps()))
	steer = move_toward(steer,target,delta*steering_rate)
	smooth_throttle = move_toward(smooth_throttle,throttle,delta*(5.5 if throttle>smooth_throttle else 7.0))
	smooth_brake = move_toward(smooth_brake,brake,delta*7.0)

func update_steering(speed: float, _forward_speed: float) -> void:
	# Permanent angle kit: full lock available at every speed and slip angle.
	var physical_lock: float = deg_to_rad(65.0) if drift_mode else 0.55
	var road_lock: float = physical_lock if drift_mode else minf(physical_lock,maxf(0.075,atan(2.665*13.0/maxf(speed*speed,1.0))))
	var central: float = steer*road_lock
	for i in range(2):
		var radius: float = 2.665/maxf(tan(absf(central)),0.0001)
		var inner: bool = (central>0.0 and i==0) or (central<0.0 and i==1)
		var wheel_angle: float = atan(2.665/maxf(radius+(-0.765 if inner else 0.765),0.5))
		if drift_mode:
			wheel_angle = absf(central)
		steering_angles[i] = signf(central)*minf(wheel_angle,physical_lock)

func engine_torque(delta: float, speed: float, forward_speed: float) -> float:
	if throttle>0.05:
		reverse_engaged = false
	elif brake>0.1 and speed<0.65:
		reverse_engaged = true
	var driven_speed: float = absf(forward_speed)/RADIUS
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
	var torque: float = (680.0 if drift_mode else 440.0)*curve*ratio*FINAL_DRIVE*0.88*pedal*limiter
	if drift_mode and not reverse_engaged:
		# Progressive clutch engagement at launch; full engine torque at road speed.
		torque = minf(torque,lerpf(3300.0,7900.0,smoothstep(3.0,17.0,speed)))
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
	# Pass 2: force-based arcade tires. Wheel rotation is a visual/drivetrain state,
	# not a stiff feedback loop that can starve lateral grip of available force.
	var body_forward: float = linear_velocity.dot(forward)
	var body_side: float = linear_velocity.dot(global_basis.x)
	var body_slip: float = atan2(absf(body_side),maxf(absf(body_forward),1.0))
	var severe_slide: float = smoothstep(0.86,1.40,body_slip) if drift_mode else smoothstep(0.55,1.35,body_slip)
	var power_scale: float = lerpf(1.0,0.12,severe_slide)
	# Drift mode has a progressive, persistent rear breakaway state.
	if drift_mode:
		var moving: float = smoothstep(3.0,9.0,speed)
		var cornering: float = maxf(smoothstep(0.10,0.38,absf(steer)),smoothstep(0.08,0.35,body_slip))
		var target_slip: float = moving*cornering*smoothstep(0.35,0.85,smooth_throttle)
		if handbrake:
			target_slip = 1.0
		elif rear_slip_state>0.35:
			target_slip = maxf(target_slip,moving*smoothstep(0.12,0.45,body_slip)*smoothstep(0.10,0.55,smooth_throttle))
		rear_slip_state = move_toward(rear_slip_state,target_slip,delta*(8.0 if target_slip>rear_slip_state else (1.7 if smooth_throttle>0.2 else 3.0)))
		rear_grip_scale = lerpf(1.0,0.39,rear_slip_state)
	for i in range(4):
		var share: float = (0.0 if i<2 else 0.5) if drift_mode else (0.22 if i<2 else 0.28)
		var hit: Dictionary = contacts[i]
		if hit.is_empty() or wheel_loads[i]<=0.01:
			omega[i] = 0.0 if handbrake and i>=2 else move_toward(omega[i],0.0,delta*5.0)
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
			var rear: bool = i>=2
			var locked: bool = handbrake and rear
			var mu: float = (1.10 if rear else 1.30) if drift_mode else (1.49 if rear else 1.45)
			var collider: Object = hit["collider"]
			var offroad: bool = collider!=null and collider.has_meta("grass") and get_parent().has_method("on_asphalt") and not get_parent().call("on_asphalt",point)
			if offroad:
				mu = 0.72
			var cap: float = TIRE.capacity(wheel_loads[i],mu)
			var drive_force: float = axle_torque/RADIUS*share*power_scale
			var braking: float = (1900.0 if not rear else 1250.0)/RADIUS*smooth_brake if not reverse_engaged else 0.0
			if braking>0.0:
				drive_force = 0.0
			var longitudinal: float = drive_force-clampf(vx*1800.0,-braking,braking)-vx*12.0
			var lateral_scale: float = rear_grip_scale if drift_mode and rear else 1.0
			if locked:
				# Hydraulic handbrake disconnects drive on the rear axle only.
				# A locked tire has much less directional grip than a rolling tire.
				drive_force = 0.0
				longitudinal = 0.0
			var force: Vector2 = TIRE.arcade_force(vx,vy,longitudinal,cap,lateral_scale,locked,drift_mode)
			# At extreme body slip, powered wheels cannot replenish sideways kinetic energy.
			if drive_force>0.0 and severe_slide>0.0 and absf(vx)<absf(vy):
				force.x = minf(force.x,maxf(0.0,drive_force)*power_scale)
			apply_force(tangent*force.x+right*force.y,arm)
			var wheelspin: float = 0.0
			if share>0.0:
				wheelspin = maxf(0.0,absf(drive_force)-absf(force.x))/maxf(cap,1.0)*minf(8.0,speed+2.0)
			var desired_omega: float = 0.0 if locked else (vx+signf(drive_force)*wheelspin)/RADIUS
			omega[i] = 0.0 if locked else lerpf(omega[i],desired_omega,1.0-exp(-delta*20.0))
		wheel_angles[i] = fposmod(wheel_angles[i]-omega[i]*delta,TAU)
		wheel_spins[i].rotation.x = wheel_angles[i]
	# Explicit, bounded arcade stability assistance. No teleporting or velocity replacement.
	# Lateral damping always removes kinetic energy, and yaw damping opposes rotation.
	if grounded>=2:
		var support: float = float(grounded)/4.0
		var recovery: float = 1.0-smooth_throttle
		var drift_active: float = maxf(rear_slip_state,1.0 if handbrake else 0.0)
		var side_gain: float = (lerpf(0.34+recovery*1.4,0.025,drift_active)+severe_slide*2.7) if drift_mode else (1.7+severe_slide*2.4)
		var side_axis: Vector3 = Vector3(global_basis.x.x,0.0,global_basis.x.z).normalized()
		var lateral_speed: float = linear_velocity.dot(side_axis)
		var damping: float = clampf(-lateral_speed*mass*side_gain,-mass*6.0,mass*6.0)
		apply_central_force(side_axis*damping*support)
		var yaw_rate: float = angular_velocity.dot(Vector3.UP)
		var yaw_gain: float = (lerpf(0.85+recovery*1.4,0.10,drift_active)+severe_slide*1.8) if drift_mode else 2.8
		apply_torque(Vector3.UP*clampf(-yaw_rate*inertia.y*yaw_gain,-6500.0,6500.0)*support)
	# Stylized game-only directional lag, controlled by the arcade animation.
	if drift_mode and grounded>=2 and absf(arcade_slide)>0.04:
		var game_motion := Vector3(linear_velocity.x,0.0,linear_velocity.z)
		var game_forward := Vector3(forward.x,0.0,forward.z).normalized()
		if game_motion.dot(game_forward)>0.0:
			var game_direction := game_forward.rotated(Vector3.UP,-arcade_slide*0.45)
			var game_offset := game_direction*game_motion.length()-game_motion
			apply_central_force(game_offset.limit_length(3.0)*mass*0.65)
	# Aerodynamic drag and rolling resistance do not act as sideways speed governors.
	var air: Vector3 = Vector3(linear_velocity.x,0,linear_velocity.z)
	if air.length()>0.01:
		apply_central_force(-air.normalized()*0.42*air.length_squared())
	if grounded>0:
		var forward_flat: Vector3 = Vector3(forward.x,0,forward.z).normalized()
		var rolling: float = air.dot(forward_flat)
		apply_central_force(-forward_flat*clampf(rolling*120.0,-mass*9.81*0.013,mass*9.81*0.013))
		apply_central_force(Vector3.DOWN*minf(speed*speed*(0.16 if drift_mode else 0.45),2200.0))
	# Exaggerated cosmetic lean for arcade feedback, independent of tire forces.
	# Fictional arcade slide presentation: a deliberate game animation, not a tire model.
	var slide_target: float = 0.0
	if drift_mode and grounded>=2 and not reverse_engaged:
		slide_target = steer*smoothstep(0.25,0.70,absf(steer))*smoothstep(0.08,0.55,smooth_throttle)*smoothstep(0.5,4.0,speed)
	arcade_slide = lerpf(arcade_slide,slide_target,1.0-exp(-delta*5.0))
	visual_lean = lerpf(visual_lean,-steer*0.035,1.0-exp(-delta*5.0))
	model.rotation.y = arcade_slide*0.55
	for pivot in wheel_pivots:
		var index: int = wheel_pivots.find(pivot)
		var rest: Vector3 = OFFSETS[index]-Vector3.UP*(ride-compression[index])
		pivot.position = rest.rotated(Vector3.UP,arcade_slide*0.55)
		pivot.rotation.y = steering_angles[index]+arcade_slide*0.55
	model.rotation.z = visual_lean
	if global_position.y < -8.0:
		reset_car()
