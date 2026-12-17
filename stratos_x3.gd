extends "res://airliner.gd"
# Original fictional, non-combat research jet artwork. Its super-speed effect
# is an arcade travel multiplier, not an aerodynamic model.
const ARCADE_MAX_SPEED: float = 10200.0
var super_speed: float = 0.0
var arcade_cap: float = ARCADE_MAX_SPEED

func model_scene_path() -> String:
	return "res://AircraftModels/StratosX3.tscn"

func _ready() -> void:
	super._ready()
	aircraft_name = "STRATOS-X3"
	loop_arcade_world = true
	chase_distance = 42.0
	chase_height = 9.0
	reset(false)

func reset(airborne: bool = false) -> void:
	super_speed = 0.0
	super.reset(airborne)

func game_travel_velocity() -> Vector3:
	if on_ground or disabled or velocity.length_squared()<0.001:
		return velocity
	var horizontal := Vector3(velocity.x,0,velocity.z)
	var target: float = lerpf(horizontal.length(),arcade_cap,super_speed)
	if horizontal.length_squared()>0.001:
		horizontal = horizontal.normalized()*target
	return Vector3(horizontal.x,velocity.y,horizontal.z).limit_length(arcade_cap)

func sync_aircraft_visuals(delta: float) -> void:
	super.sync_aircraft_visuals(delta)
	# A fictional game-only fast travel effect, eased in and out.
	var target: float = 0.0 if on_ground or disabled else smoothstep(0.55,1.0,throttle)
	# Arcade energy meter: strong stick movement consumes the bonus, releasing
	# power or maneuvering gradually sheds the extra game travel speed.
	var activity: float = clampf(absf(pitch_rate)+absf(roll_rate),0.0,1.0)
	target *= 1.0-activity*0.65
	if spoilers:
		target *= 0.20
	super_speed = lerpf(super_speed,target,1.0-exp(-delta*(0.45 if target>super_speed else 0.75)))

func trim_ring(parent: Node3D, pos: Vector3, radius: float, m: Material) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius-0.045
	ring.outer_radius = radius+0.045
	ring.rings = 40
	ring.ring_segments = 8
	var n := MeshInstance3D.new()
	n.mesh = ring
	n.material_override = m
	n.rotation.x = PI/2.0
	n.position = pos
	parent.add_child(n)

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var white := material(Color("#d1d5d9"))
	white.metallic = 0.35
	white.roughness = 0.29
	var titanium := material(Color("#687985"))
	titanium.metallic = 0.63
	titanium.roughness = 0.32
	var dark := material(Color("#212933"))
	dark.roughness = 0.45
	var gold := material(Color("#b88a52"))
	gold.metallic = 0.50
	var glass := material(Color("#183c50"))
	glass.metallic = 0.28
	glass.roughness = 0.13
	var rubber := material(Color("#222326"))
	var sections: Array = [[-13.8,0.02,0.02,-0.06],[-12.8,0.16,0.14,-0.02],[-11.0,0.35,0.28,0.0],[-9.0,0.58,0.42,0.03],[-6.8,0.81,0.64,0.04],[-4.3,0.96,0.76,0.04],[-1.5,1.05,0.79,0.0],[2.0,1.07,0.75,0.0],[5.0,0.98,0.66,0.0],[8.8,0.76,0.53,0.03],[11.4,0.46,0.36,0.12],[12.4,0.14,0.14,0.16]]
	loft(exterior,sections,white)
	# Canopy roots remain embedded in the main body.
	var canopy: Array = [[-8.2,0.06,0.03,0.38],[-7.4,0.25,0.14,0.50],[-6.2,0.43,0.34,0.58],[-4.8,0.49,0.41,0.60],[-3.4,0.40,0.27,0.57],[-2.7,0.15,0.06,0.60]]
	loft(exterior,canopy,glass)
	for s in [-1.0,1.0]:
		skin_panel(exterior,sections,s,0.10,-3.5,0.12,9.6,gold)
		skin_panel(exterior,sections,s,-0.24,2.7,0.12,5.5,titanium)
		for z in [-1.0,1.0,3.0,5.0,7.0]:
			skin_panel(exterior,sections,s,-0.05,z,0.23,0.60,titanium,true)
		# Broad stylized shoulders blend into fuselage; actual gaps for hinged artwork.
		wing(exterior,s,0.38,4.15,-5.2,-1.8,11.4,7.0,-0.18,0.43,white,[[1.3,4.0,0.65]])
		wing(exterior,s,4.15,8.5,-1.8,4.7,7.0,1.55,-0.13,0.24,titanium,[[4.35,8.15,0.65]])
		var a := attached_panel(s,4.35,8.15,-1.50,4.18,6.75,1.99,-0.127,-0.085,0.10,0.70,1.0,titanium)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		flaps.append(attached_panel(s,1.3,4.0,-4.37,-1.94,10.33,7.18,-0.17,-0.13,0.17,0.70,1.0,white))
		# Side pods are nested into the wing shoulders, rather than suspended in space.
		var pod := Node3D.new()
		pod.name = "SidePod"
		pod.position = Vector3(s*2.12,-0.20,2.15)
		exterior.add_child(pod,true)
		loft(pod,[[-5.0,0.33,0.28,0.08],[-4.4,0.70,0.59,0.02],[-3.0,0.81,0.67,0.0],[1.0,0.78,0.63,0.0],[4.6,0.61,0.52,0.03],[6.4,0.41,0.39,0.07]],titanium)
		trim_ring(pod,Vector3(0,0.08,-4.98),0.31,gold)
		cylinder_at(pod,Vector3(0,0.08,-4.95),0.30,0.12,dark)
		trim_ring(pod,Vector3(0,0.07,6.39),0.39,titanium)
		cylinder_at(pod,Vector3(0,0.07,6.37),0.35,0.08,dark)
		var fan := Node3D.new()
		fan.position = Vector3(0,0.08,-5.01)
		pod.add_child(fan)
		fans.append(fan)
		for j in range(14):
			var angle: float = TAU*float(j)/14.0
			var blade := box(fan,Vector3(sin(angle)*0.13,cos(angle)*0.13,0),Vector3(0.043,0.22,0.035),titanium)
			blade.rotation.z = -angle
		cylinder_at(fan,Vector3(0,0,-0.04),0.065,0.10,gold)
		# Small navigation lights sit on the outer wing surface.
		var lamp := material(Color("#d35850") if s<0.0 else Color("#49ad80"))
		lamp.emission_enabled = true
		lamp.emission = lamp.albedo_color
		box(exterior,Vector3(s*8.43,-0.072,5.15),Vector3(0.13,0.12,0.25),lamp)
		# Tailplanes and main gear have embedded roots.
		wing(exterior,s,0.22,3.2,8.05,9.85,3.8,1.65,0.20,0.13,white,[[0.65,3.0,0.64]])
		gear_leg(Vector3(s*1.56,-0.44,2.4),false,rubber,titanium)
		gear_nodes.back().scale = Vector3.ONE*0.90
	# A single centered tail with integrated movable trailing artwork.
	shape(exterior,PackedVector3Array([Vector3(-0.15,0.18,6.4),Vector3(-0.10,3.8,9.5),Vector3(-0.08,3.8,10.1),Vector3(-0.12,0.18,10.5),Vector3(0.15,0.18,6.4),Vector3(0.10,3.8,9.5),Vector3(0.08,3.8,10.1),Vector3(0.12,0.18,10.5)]),[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]],titanium)
	rudder = Node3D.new()
	rudder.position = Vector3(0,1.9,10.5)
	exterior.add_child(rudder)
	shape(rudder,PackedVector3Array([Vector3(-0.08,-1.65,-0.05),Vector3(-0.06,1.85,-0.46),Vector3(-0.06,1.85,0.19),Vector3(-0.08,-1.65,1.1),Vector3(0.08,-1.65,-0.05),Vector3(0.06,1.85,-0.46),Vector3(0.06,1.85,0.19),Vector3(0.08,-1.65,1.1)]),[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]],gold)
	elevator = Node3D.new()
	elevator.position = Vector3(0,0.23,11.0)
	exterior.add_child(elevator)
	for s in [-1.0,1.0]:
		var panel := attached_panel(s,0.65,3.0,8.31,9.73,3.49,1.79,0.21,0.247,0.08,0.70,1.0,titanium)
		panel.reparent(elevator,true)
	gear_leg(Vector3(0,-0.39,-7.5),true,rubber,titanium)
	gear_nodes.back().scale = Vector3.ONE*0.97
