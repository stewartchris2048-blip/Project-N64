extends SceneTree
const DRIVER = preload("res://driver.gd")
var failures: int = 0
var course: Node3D
var car: RigidBody3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func run() -> void:
	for drift in [false,true]:
		set_meta("drift_mode",drift)
		course = Node3D.new()
		root.add_child(course)
		var ground := StaticBody3D.new()
		ground.collision_layer = 2
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1000,1,1000)
		col.shape = shape
		ground.position.y = -0.5
		ground.add_child(col)
		course.add_child(ground)
		car = DRIVER.new()
		car.position.y = 0.54
		course.add_child(car)
		car.set("test_controls",{"throttle":0.0})
		await frames(240)
		check(car.get("grounded")==4,"Settled four-wheel contact")
		check(car.global_position.y>0.32 and car.global_position.y<0.75,"Settled ride height")
		car.set("test_controls",{"throttle":1.0})
		await frames(480)
		var speed: float = car.linear_velocity.length()
		check(speed>8.0 and speed<45.0,"Four-second acceleration")
		check(absf(car.linear_velocity.x)<2.0,"Straight-line stability")
		car.set("test_controls",{"brake":1.0})
		await frames(180)
		check(car.linear_velocity.length()<speed,"Brake reduces speed")
		check(car.global_position.y>0.28,"Braking underbody clearance")
		car.call("reset_car")
		car.set("test_controls",{"throttle":0.0})
		await frames(180)
		car.linear_velocity = Vector3(18.0,0.0,0.0)
		await frames(180)
		check(car.linear_velocity.length()<17.5,"Coasting lateral slide dissipates speed")
		check(car.global_position.y>0.28,"Slide underbody clearance")
		# Full-throttle broadside: the previous regression only tested coasting.
		car.call("reset_car")
		car.set("test_controls",{"throttle":0.0})
		await frames(180)
		car.linear_velocity = Vector3(18.0,0.0,0.0)
		car.set("test_controls",{"throttle":1.0})
		await frames(120)
		var sideways: float = absf(car.linear_velocity.dot(car.global_basis.x))
		check(sideways<14.0,"Powered broadside slide loses lateral speed")
		check(car.linear_velocity.length()<19.5,"Powered broadside does not accelerate indefinitely")
		if drift:
			car.call("reset_car")
			car.set("test_controls",{"throttle":0.0})
			await frames(180)
			car.linear_velocity = Vector3(0.0,0.0,-18.0)
			car.set("test_controls",{"handbrake":true,"steer":0.25})
			await frames(24)
			var wheel_speeds: Array = car.get("omega")
			check(absf(wheel_speeds[2])+absf(wheel_speeds[3])<0.01,"Handbrake locks rear wheels")
			check(absf(wheel_speeds[0])+absf(wheel_speeds[1])>20.0,"Handbrake leaves front wheels rolling")
			check(car.linear_velocity.length()>13.0,"Handbrake does not instantly stop the car")
			check(float(car.get("rear_grip_scale"))<0.60,"Handbrake releases rear directional grip")
			car.set("test_controls",{"throttle":0.8,"steer":0.25})
			await frames(12)
			check(float(car.get("rear_slip_state"))>0.35,"Rear breakaway persists after handbrake release")
			car.set("steer",1.0)
			car.call("update_steering",30.0,30.0)
			var angles: Array = car.get("steering_angles")
			check(absf(angles[0]-deg_to_rad(65.0))<0.01,"Permanent 65 degree angle kit at speed")
		print("Vehicle ", "RWD" if drift else "AWD", " launch speed=",speed," final slide speed=",car.linear_velocity.length()," height=",car.global_position.y)
		course.queue_free()
		await process_frame
	quit(0 if failures==0 else 1)
