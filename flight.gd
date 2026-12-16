extends Node3D
const AIRCRAFT = preload("res://aircraft.gd")
var plane: Node3D
var chase: Camera3D
var cockpit: Camera3D
var cockpit_geo: Node3D
var cockpit_mode: bool = false
var hud: Label
var status: Label
var pad_last: Dictionary = {}

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	parent.add_child(n)
	return n

func _ready() -> void:
	build_world()
	plane = AIRCRAFT.new()
	add_child(plane)
	build_cameras()
	build_hud()

func build_world() -> void:
	var world := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#92b7d4")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#e2e8f2")
	e.ambient_light_energy = 0.72
	e.fog_enabled = true
	e.fog_light_color = Color("#92b7d4")
	e.fog_density = 0.00065
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-35,0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	var water := mat(Color("#4f8ea6"))
	var grass := mat(Color("#708b55"))
	var field := mat(Color("#82915b"))
	var asphalt := mat(Color("#4c5056"))
	var concrete := mat(Color("#91918b"))
	var white := mat(Color("#ece9d9"))
	var roof := mat(Color("#555f64"))
	var forest := mat(Color("#3f6848"))
	box(self,Vector3(0,-1.2,0),Vector3(16000,1,16000),water)
	box(self,Vector3(-130,-0.52,0),Vector3(3700,1,4500),grass)
	box(self,Vector3(0,-0.01,-500),Vector3(30,0.02,1000),asphalt)
	for side in [-1.0,1.0]:
		box(self,Vector3(side*14.5,0.012,-500),Vector3(0.24,0.02,990),white)
	for i in range(25):
		box(self,Vector3(0,0.012,-40.0-float(i)*38.0),Vector3(0.65,0.02,15),white)
	for end in [-12.0,-988.0]:
		for i in range(8):
			box(self,Vector3(-11.0+float(i)*3.0,0.013,end),Vector3(1.5,0.02,9),white)
	box(self,Vector3(65,0.0,-160),Vector3(85,0.025,150),concrete)
	box(self,Vector3(32,0.0,-160),Vector3(42,0.025,13),asphalt)
	box(self,Vector3(55,0.0,-500),Vector3(10,0.025,670),asphalt)
	box(self,Vector3(26,0.0,-800),Vector3(48,0.025,10),asphalt)
	for i in range(4):
		var p := Vector3(91,5.5,-105.0-float(i)*33.0)
		box(self,p,Vector3(18,11,25),concrete)
		box(self,p+Vector3.UP*5.8,Vector3(19,0.6,26),roof)
	box(self,Vector3(110,8,-25),Vector3(7,16,7),concrete)
	box(self,Vector3(110,17,-25),Vector3(11,4,11),roof)
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	for i in range(55):
		var p := Vector3(rng.randf_range(-1700,1700),0,rng.randf_range(-2000,2000))
		if absf(p.x)<180.0 and p.z>-1150.0 and p.z<150.0:
			continue
		box(self,p+Vector3.DOWN*0.025,Vector3(rng.randf_range(70,230),0.01,rng.randf_range(70,250)),field)
	for i in range(70):
		var p := Vector3(rng.randf_range(-1200,1200),0,rng.randf_range(-1600,1600))
		if absf(p.x)<170.0 and p.z>-1200.0 and p.z<200.0:
			continue
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = rng.randf_range(3.0,6.0)
		mesh.height = rng.randf_range(10.0,18.0)
		mesh.radial_segments = 5
		var tree := MeshInstance3D.new()
		tree.mesh = mesh
		tree.material_override = forest
		tree.position = p+Vector3.UP*mesh.height*0.5
		add_child(tree)
	for i in range(10):
		var mesh := CylinderMesh.new()
		mesh.top_radius = rng.randf_range(20,65)
		mesh.bottom_radius = rng.randf_range(150,320)
		mesh.height = rng.randf_range(120,320)
		mesh.radial_segments = 6
		var peak := MeshInstance3D.new()
		peak.mesh = mesh
		peak.material_override = forest
		peak.position = Vector3(-1450.0+float(i%2)*200.0,mesh.height*0.5-12.0,-2000.0+float(i)*400.0)
		add_child(peak)

func build_cameras() -> void:
	chase = Camera3D.new()
	chase.fov = 70.0
	chase.far = 9500.0
	add_child(chase)
	chase.position = plane.to_global(Vector3(0,2.8,11.0))
	chase.look_at(plane.global_position)
	chase.make_current()
	cockpit = Camera3D.new()
	cockpit.position = Vector3(-0.23,0.48,-0.16)
	cockpit.fov = 81.0
	cockpit.near = 0.035
	cockpit.far = 9500.0
	plane.add_child(cockpit)
	cockpit_geo = Node3D.new()
	plane.add_child(cockpit_geo)
	var dark := mat(Color("#252a30"))
	var trim := mat(Color("#d8d6c8"))
	box(cockpit_geo,Vector3(0,0.09,-0.76),Vector3(1.08,0.26,0.52),dark)
	box(cockpit_geo,Vector3(0,0.20,-0.68),Vector3(1.08,0.09,0.24),dark)
	box(cockpit_geo,Vector3(0,0.78,-0.45),Vector3(1.17,0.10,1.1),trim)
	for s in [-1.0,1.0]:
		box(cockpit_geo,Vector3(s*0.54,0.45,-0.83),Vector3(0.055,0.68,0.07),trim)
		box(cockpit_geo,Vector3(s*0.54,0.10,-0.1),Vector3(0.07,0.3,1.4),trim)
	for i in range(5):
		var dial := CylinderMesh.new()
		dial.top_radius = 0.067
		dial.bottom_radius = 0.067
		dial.height = 0.015
		dial.radial_segments = 12
		var n := MeshInstance3D.new()
		n.mesh = dial
		n.material_override = trim
		n.rotation.x = PI/2
		n.position = Vector3(-0.41+float(i)*0.20,0.12,-0.49)
		cockpit_geo.add_child(n)
	cockpit_geo.visible = false

func label(parent: Node, pos: Vector2, value: String, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.text = value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",Color("#fff4dc"))
	l.add_theme_color_override("font_shadow_color",Color("#1d242b"))
	l.add_theme_constant_override("shadow_offset_x",1)
	l.add_theme_constant_override("shadow_offset_y",1)
	parent.add_child(l)
	return l

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	label(layer,Vector2(6,3),"PROJECT N64 / FLIGHT V0.1.1",10)
	hud = label(layer,Vector2(6,16),"",11)
	status = label(layer,Vector2(6,75),"",11)
	label(layer,Vector2(6,213),"W/S pitch  A/D roll  Q/E yaw  SHIFT/CTRL power",9)
	label(layer,Vector2(6,226),"SPACE brake  F flaps  C view  R runway  H air",9)

func toggle_view() -> void:
	cockpit_mode = not cockpit_mode
	plane.get("exterior").visible = not cockpit_mode
	cockpit_geo.visible = cockpit_mode
	if cockpit_mode:
		cockpit.make_current()
	else:
		chase.make_current()

func cycle_flaps() -> void:
	plane.set("flap_index",(int(plane.get("flap_index"))+1)%3)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C: toggle_view()
			KEY_F: cycle_flaps()
			KEY_R: plane.call("reset",false)
			KEY_H: plane.call("reset",true)

func _process(delta: float) -> void:
	var speed: float = plane.call("speed_mps")
	var target: Vector3 = plane.to_global(Vector3(0,2.8,11.0))
	chase.global_position = chase.global_position.lerp(target,1.0-exp(-delta*4.0))
	chase.look_at(plane.global_position-plane.global_basis.z*5.0,Vector3.UP)
	var climb: Vector3 = plane.get("velocity")
	hud.text = "SPD %03d KT\nALT %05d FT\nPWR %03d%%   FLAP %d\nV/S %+05d FPM" % [roundi(speed*1.94384),roundi(maxf(0.0,plane.position.y-1.10)*3.28084),roundi(float(plane.get("throttle"))*100.0),int(plane.get("flap_index")),roundi(climb.y*196.85)]
	status.text = "STALL" if plane.get("stalled") else ("GROUND" if plane.get("on_ground") else "AIRBORNE")
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		for button in [JOY_BUTTON_Y,JOY_BUTTON_X,JOY_BUTTON_B,JOY_BUTTON_START]:
			var held: bool = Input.is_joy_button_pressed(id,button)
			if held and not pad_last.get(button,false):
				match button:
					JOY_BUTTON_Y: toggle_view()
					JOY_BUTTON_X: cycle_flaps()
					JOY_BUTTON_B: plane.call("reset",false)
					JOY_BUTTON_START: plane.call("reset",true)
			pad_last[button] = held
