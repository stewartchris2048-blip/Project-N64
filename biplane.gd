extends "res://aircraft.gd"
# Original stylized vintage sightseeing aircraft.
var variant: int = 0
func model_scene_path() -> String:
	return "res://AircraftModels/" + ("Sunbird.tscn" if variant==0 else "Barnstormer.tscn")
func _ready() -> void:
	super._ready()
	aircraft_name = "SUNBIRD" if variant==0 else "BARNSTORMER"
	chase_distance = 16.0
	chase_height = 4.5
	reset(false)
func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var paint := material(Color("#e6b754") if variant==0 else Color("#a74a3d"))
	var ivory := material(Color("#e5e0cc"))
	var metal := material(Color("#8b8e8b"))
	var rubber := material(Color("#23252a"))
	var glass := material(Color("#35566a"))
	var span: float = 4.5 if variant==0 else 5.4
	var sections: Array = [[-2.9,0.23,0.23,0.0],[-2.6,0.48,0.48,0.0],[-1.8,0.56,0.57,0.0],[-0.6,0.53,0.58,0.0],[0.5,0.49,0.53,0.0],[1.8,0.31,0.34,0.07],[3.0,0.13,0.15,0.10]]
	loft(exterior,sections,paint)
	for side in [-1.0,1.0]:
		skin_panel(exterior,sections,side,0.10,-0.5,0.20,2.6,ivory)
		skin_panel(exterior,sections,side,0.27,-0.65,0.28,0.70,glass,true)
		wing(exterior,side,0.1,span,-1.50,-1.05,1.75,1.30,-0.16,0.13,paint)
		wing(exterior,side,0.08,span,-1.66,-1.20,1.70,1.25,1.34,0.15,ivory,[[0.7,2.0,0.64],[2.15,span-0.25,0.64]])
		var x0: float = 2.15
		var x1: float = span-0.25
		var t0: float = inverse_lerp(0.08,span,x0)
		var t1: float = inverse_lerp(0.08,span,x1)
		var panel := attached_panel(side,x0,x1,lerpf(-1.66,-1.20,t0),lerpf(-1.66,-1.20,t1),lerpf(1.70,1.25,t0),lerpf(1.70,1.25,t1),1.34+t0*0.05,1.34+t1*0.05,0.07,0.70,1.0,paint)
		if side<0.0:
			aileron_l = panel
		else:
			aileron_r = panel
		var f0: float = inverse_lerp(0.08,span,0.7)
		var f1: float = inverse_lerp(0.08,span,2.0)
		flaps.append(attached_panel(side,0.7,2.0,lerpf(-1.66,-1.20,f0),lerpf(-1.66,-1.20,f1),lerpf(1.70,1.25,f0),lerpf(1.70,1.25,f1),1.34+f0*0.05,1.34+f1*0.05,0.07,0.70,1.0,ivory))
		for fraction in [0.38,0.78]:
			var x: float = side*span*fraction
			strut(Vector3(x,-0.08,-0.85),Vector3(x,1.34,-1.12),metal)
			strut(Vector3(x,-0.08,0.12),Vector3(x,1.34,-0.10),metal)
		strut(Vector3(side*0.40,0.25,-1.2),Vector3(side*0.85,1.34,-1.24),metal)
		wing(exterior,side,0.08,1.8,2.05,2.35,0.85,0.54,0.20,0.08,ivory)
		wheel_at(Vector3(side*0.86,-0.89,0.36),0.30,rubber,metal)
		strut(Vector3(side*0.34,-0.20,0.36),Vector3(side*0.86,-0.89,0.36),metal)
	wheel_at(Vector3(0,-0.89,-1.65),0.22,rubber,metal)
	strut(Vector3(0,-0.30,-1.65),Vector3(0,-0.89,-1.65),metal)
	box(exterior,Vector3(0,0.55,-0.83),Vector3(0.73,0.24,0.05),glass).rotation.x = -0.28
	shape(exterior,PackedVector3Array([Vector3(-0.06,0.1,1.75),Vector3(-0.06,1.25,2.50),Vector3(-0.06,1.15,2.85),Vector3(-0.06,0.1,2.85),Vector3(0.06,0.1,1.75),Vector3(0.06,1.25,2.50),Vector3(0.06,1.15,2.85),Vector3(0.06,0.1,2.85)]),[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]],paint)
	rudder = Node3D.new()
	rudder.position = Vector3(0,0.66,2.85)
	exterior.add_child(rudder)
	box(rudder,Vector3(0,0,0.16),Vector3(0.10,0.95,0.34),ivory)
	elevator = Node3D.new()
	elevator.position = Vector3(0,0.23,2.75)
	exterior.add_child(elevator)
	box(elevator,Vector3(0,0,0.12),Vector3(3.1,0.09,0.35),paint)
	propeller = Node3D.new()
	propeller.position = Vector3(0,0,-2.97)
	exterior.add_child(propeller)
	box(propeller,Vector3.ZERO,Vector3(0.12,2.15,0.08),rubber)
	for side in [-1.0,1.0]:
		box(propeller,Vector3(0,side*1.00,0),Vector3(0.12,0.15,0.08),ivory)
