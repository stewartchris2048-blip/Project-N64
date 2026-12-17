extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var p := preload("res://aircraft.gd").new()
	root.add_child(p)
	p.set_physics_process(false)
	p.reset(false)
	p.bank = PI
	p.update_basis()
	var original: Basis = p.basis
	p.on_ground = false
	p.position.y = -1.0
	p.solve_ground(false,1.0/60.0)
	assert(p.basis.is_equal_approx(original),"Ground contact must retain the displayed pose")
	assert(p.disabled)
	p.damaged_motion(1.0/60.0)
	assert(p.basis.is_equal_approx(original))
	assert(p.clearance()>=-0.001)
	p.reset(false)
	assert(not p.disabled)
	assert(p.basis.y.dot(Vector3.UP)>0.95)
	print("Ground pose checks passed")
	quit(0)
