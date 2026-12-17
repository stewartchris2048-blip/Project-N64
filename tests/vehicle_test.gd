extends SceneTree
const DRIVER = preload("res://driver.gd")
var failures: int = 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
func run() -> void:
	set_meta("drift_mode",true)
	var world := Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	ground.collision_layer = 2
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1000,1,1000)
	col.shape = shape
	ground.position.y = -0.5
	ground.add_child(col)
	world.add_child(ground)
	var car := DRIVER.new()
	car.position.y = 0.54
	world.add_child(car)
	car.test_controls = {"throttle":0.0}
	await frames(240)
	check(car.grounded==4,"Suspension contacts")
	check(car.model!=null and car.wheel_pivots.size()==4,"Visual assemblies")
	car.test_controls = {"throttle":1.0}
	await frames(240)
	check(car.speed_mps()>5.0,"Arcade movement")
	car.test_controls = {"throttle":1.0,"steer":1.0}
	await frames(120)
	check(car.drift_factor>0.2,"Arcade slide engaged")
	check(absf(car.model.rotation.y)<0.001,"Model yaw matches game body")
	car.test_controls = {"throttle":0.0,"steer":0.0}
	await frames(120)
	check(car.drift_factor<0.2,"Slide releases")
	car.reset_car()
	await frames(120)
	check(car.global_position.y>0.25,"Reset and suspension clearance")
	world.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
