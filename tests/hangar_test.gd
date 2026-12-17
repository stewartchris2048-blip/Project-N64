extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var world := preload("res://flight.tscn").instantiate()
	root.add_child(world)
	assert(world.aircraft_buttons.size()==18)
	for index in range(18):
		world.choose_aircraft(index)
		assert(world.plane.loaded_model_path.ends_with(".tscn"))
		assert(world.cockpit_geo.get_child_count()>30)
		assert(world.cockpit.position.is_equal_approx(world.cabin_eye))
		world.toggle_view()
		world.orbit_by(0.45,0.25)
		assert(world.cockpit_mode and absf(world.cockpit.rotation.y)>0.3)
		world.toggle_orbit()
		assert(world.cockpit.rotation.is_zero_approx())
		world.toggle_view()
		await process_frame
	world.choose_aircraft(12)
	var p: Node3D = world.plane
	p.reset(true)
	p.super_speed = 0.8
	p.throttle = 0.0
	var before: float = p.super_speed
	p.sync_aircraft_visuals(1.0/60.0)
	assert(p.super_speed<before and p.super_speed>0.0)
	print("Hangar and free-look checks passed")
	quit(0)
