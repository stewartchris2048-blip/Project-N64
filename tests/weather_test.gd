extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var p := preload("res://aircraft.gd").new()
	root.add_child(p)
	p.set_physics_process(false)
	p.reset(true)
	p.pitch = 0.35
	p.update_basis()
	var initial: float = p.pitch
	for i in range(180):
		p.update_weather(1.0/60.0)
		p.weather_attitude(Vector3.ZERO,1.0/60.0)
	assert(absf(p.pitch)<initial,"Neutral pitch settles")
	assert(p.wind_drift.length()>0.0,"Weather evolves")
	assert(p.basis.is_finite(),"Weather attitude stays finite")
	assert(absf(p.basis.determinant()-1.0)<0.001,"Orientation stays normalized")
	p.reset(true)
	assert(p.wind_drift==Vector3.ZERO,"Reset clears wind")
	print("Weather checks passed")
	quit(0)
