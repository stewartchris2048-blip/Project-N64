extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var world := preload("res://flight.tscn").instantiate()
	root.add_child(world)
	world.choose_aircraft(12)
	var p: Node3D = world.plane
	assert(p.aircraft_name=="STRATOS-X3")
	assert(p.loaded_model_path.ends_with("StratosX3.tscn"))
	assert(p.flaps.size()==2 and p.gear_nodes.size()==3 and p.fans.size()==2)
	assert(p.contact_meshes.size()>40)
	assert(world.get_node_or_null("ContinuousLand")!=null)
	assert(world.chase.far>30000.0 and world.cockpit.far>30000.0)
	p.reset(true)
	p.super_speed = 1.0
	p.velocity = Vector3(0,0,-100)
	assert(is_equal_approx(p.speed_mps(),10200.0))
	p.reset(false)
	assert(is_zero_approx(p.super_speed))
	print("Stratos and continuous land checks passed")
	quit(0)
