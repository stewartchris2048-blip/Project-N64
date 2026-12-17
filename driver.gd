extends RigidBody3D
# Fictional arcade movement with existing suspension contacts.
const VISUALS = preload("res://vehicle_visuals.gd")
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
var visuals: Node3D
var drift_factor: float = 0.0
var slide_direction: float = 0.0
var game_speed: float = 0.0
var travel_heading: Vector3 = Vector3.FORWARD
var travels: Array[float] = [0.36,0.36,0.36,0.36]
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
	visuals = VISUALS.new()
	add_child(visuals)
	visuals.call("setup",OFFSETS,RADIUS,ride)
	model = visuals.get("model")
	wheel_pivots = visuals.get("wheel_pivots")
	spawn = global_transform
	travel_heading = -global_basis.z

func add_chassis_shape(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	add_child(col)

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
	drift_factor = 0.0
	slide_direction = 0.0
	game_speed = 0.0
	travel_heading = -global_basis.z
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
	if drift_mode and target*steer<0.0:
		steering_rate = 9.0
	steer = move_toward(steer,target,delta*steering_rate)
	smooth_throttle = move_toward(smooth_throttle,throttle,delta*(5.5 if throttle>smooth_throttle else 7.0))
	smooth_brake = move_toward(smooth_brake,brake,delta*7.0)

func _physics_process(delta: float) -> void:
	read_controls(delta)
	var up: Vector3 = global_basis.y.normalized()
	var forward: Vector3 = -global_basis.z.normalized()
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
		travels[i] = travel
	# Anti-roll changes the actual contact loads, never pulls the unloaded tire down.
	for axle in [0,2]:
		if not contacts[axle].is_empty() and not contacts[axle+1].is_empty():
			var rate: float = (6500.0 if axle==0 else 5000.0) if drift_mode else (10500.0 if axle==0 else 8500.0)
			var transfer: float = clampf((compression[axle]-compression[axle+1])*rate,-wheel_loads[axle],wheel_loads[axle+1])
			wheel_loads[axle] += transfer
			wheel_loads[axle+1] -= transfer

	for i in range(4):
		if not contacts[i].is_empty():
			var normal: Vector3 = contacts[i]["normal"]
			var point: Vector3 = contacts[i]["position"]
			apply_force(normal*wheel_loads[i],point-global_position)
	# Abstract game-state controller: heading and travel direction are independent
	# game variables. No friction-circle solver or visual-only yaw offsets.
	var flat_forward := Vector3(forward.x,0.0,forward.z).normalized()
	if flat_forward.length_squared()<0.01:
		flat_forward = Vector3.FORWARD
	var flat_velocity := Vector3(linear_velocity.x,0.0,linear_velocity.z)
	if grounded>=2:
		if throttle>0.05:
			reverse_engaged = false
		elif brake>0.1 and absf(game_speed)<0.5:
			reverse_engaged = true
		var target_speed: float = smooth_throttle*38.0
		if smooth_brake>0.05:
			target_speed = -9.0*smooth_brake if reverse_engaged else 0.0
		if handbrake:
			target_speed *= 0.68
		var speed_rate: float = lerpf(6.0,3.0,smoothstep(0.0,38.0,absf(game_speed))) if absf(target_speed)>absf(game_speed) else 3.0
		if smooth_brake>0.05:
			speed_rate = 24.0
		game_speed = move_toward(game_speed,target_speed,speed_rate*delta)
		# A fictional arcade slide state, not a real vehicle model.
		var wants_slide: float = smoothstep(0.15,0.72,absf(steer))*smoothstep(0.5,5.0,absf(game_speed))*maxf(smooth_throttle,1.0 if handbrake else 0.0)
		if reverse_engaged:
			wants_slide = 0.0
		drift_factor = move_toward(drift_factor,wants_slide,delta*(4.0 if wants_slide>drift_factor else 2.5))
		slide_direction = lerpf(slide_direction,steer,1.0-exp(-4.0*delta))
		var turn: float = steer*lerpf(1.35,0.85,drift_factor)*smoothstep(0.0,4.0,absf(game_speed))
		if game_speed<0.0:
			turn = -turn
		var yaw_error: float = turn-angular_velocity.y
		apply_torque(Vector3.UP*clampf(yaw_error*inertia.y*8.0,-7000.0,7000.0))
		var target_dir: Vector3 = flat_forward.rotated(Vector3.UP,-slide_direction*drift_factor*0.58)
		travel_heading = travel_heading.lerp(target_dir,1.0-exp(-lerpf(9.0,3.8,drift_factor)*delta)).normalized()
		var desired: Vector3 = travel_heading*game_speed
		var correction: Vector3 = (desired-flat_velocity)*5.0
		apply_central_force(correction.limit_length(24.0)*mass)
	arcade_slide = drift_factor
	visuals.call("update_visuals",delta,travels,steer,drift_factor,slide_direction,game_speed,smooth_throttle,smooth_brake,handbrake)
	if global_position.y < -8.0:
		reset_car()
