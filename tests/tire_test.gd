extends SceneTree
const TIRE = preload("res://tire_model.gd")
var failures: int = 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _initialize() -> void:
	var cap: float = TIRE.capacity(3800.0,1.2)
	check(absf(cap-4560.0)<0.01,"Reference tire load")
	check(TIRE.capacity(0.0,1.2)==0.0,"Airborne load")
	check(TIRE.force(10.0,0.0,10.0,cap,0.9,12.0).length()<0.01,"Pure rolling")
	var samples: int = 0
	for vx in [-35.0,-5.0,0.0,5.0,35.0]:
		for vy in [-40.0,-5.0,0.0,5.0,40.0]:
			for rim in [-50.0,-10.0,0.0,10.0,50.0]:
				var result: Vector2 = TIRE.force(vx,vy,rim,cap,0.87,11.0)
				check(result.is_finite(),"Finite force")
				check(result.length()<=cap+0.01,"Combined traction bound")
				check(result.dot(Vector2(vx-rim,vy))<=0.01,"Contact patch cannot generate energy")
				check(result.y*vy<=0.01,"Lateral force opposes slip")
				samples += 1
	for vx in [-30.0,0.0,30.0]:
		for vy in [-30.0,0.0,30.0]:
			for drive in [-12000.0,0.0,12000.0]:
				for locked in [false,true]:
					var force: Vector2 = TIRE.arcade_force(vx,vy,drive,cap,0.5,locked,true)
					check(force.is_finite(),"Arcade finite force")
					check(force.length()<=cap+0.01,"Arcade friction circle")
					check(force.y*vy<=0.01,"Arcade lateral friction direction")
					samples += 1
	print("Tire model samples: ",samples," failures: ",failures)
	quit(0 if failures==0 else 1)
