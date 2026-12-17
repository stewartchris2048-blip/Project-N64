extends Node3D

var car: Node3D
var camera: Camera3D
var angle: float = -0.92
var pitch: float = 0.28
var distance: float = 6.3
var auto_spin: bool = false
var dragging: bool = false
var last_gamepad_buttons: Dictionary = {}
var status: Label
var title_label: Label
var track_label: Label
var selected_track: int = 0

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#172536")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d2d9e4")
	env.ambient_light_energy = 0.48
	world.environment = env
	add_child(world)
	add_light(Vector3(-50,-32,0),Color("#fff0dc"),1.1)
	add_light(Vector3(-28,145,0),Color("#9dbdff"),0.55)
	var base := CylinderMesh.new()
	base.top_radius = 3.05
	base.bottom_radius = 3.20
	base.height = 0.18
	base.radial_segments = 48
	base.rings = 0
	place_mesh(base,Vector3(0,-0.095,0),Color("#394756"))
	var ring := CylinderMesh.new()
	ring.top_radius = 3.22
	ring.bottom_radius = 3.22
	ring.height = 0.045
	ring.radial_segments = 48
	ring.rings = 0
	place_mesh(ring,Vector3(0,-0.19,0),Color("#687c8d"))
	var ground := PlaneMesh.new()
	ground.size = Vector2(200,200)
	place_mesh(ground,Vector3(0,-0.24,0),Color("#223141"))
	var shadow := CylinderMesh.new()
	shadow.top_radius = 1.0
	shadow.bottom_radius = 1.0
	shadow.height = 0.005
	shadow.radial_segments = 20
	shadow.rings = 0
	var sh := place_mesh(shadow,Vector3(0,0.003,0),Color("#29333e"))
	sh.scale = Vector3(1.03,1,1.95)
	sh.position.z = -0.155
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		last_gamepad_buttons[JOY_BUTTON_START] = Input.is_joy_button_pressed(pads[0],JOY_BUTTON_START)
	selected_track = 1
	get_tree().set_meta("drift_mode",true)
	make_car()
	camera = Camera3D.new()
	camera.fov = 48
	camera.near = 0.1
	camera.far = 80
	add_child(camera)
	camera.make_current()
	build_ui()
	update_camera()

func add_light(rot: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = rot
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = energy > 1.0
	add_child(light)

func place_mesh(mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = m
	instance.position = pos
	add_child(instance)
	return instance

func ui_label(parent: Node, pos: Vector2, value: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.text = value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	for y in [0,207]:
		var bar := ColorRect.new()
		bar.position = Vector2(0,y)
		bar.size = Vector2(320,33 if y > 0 else 31)
		bar.color = Color("#101a26")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)
	ui_label(root,Vector2(9,2),"PROJECT DRIFT",10,Color("#91aabd"))
	title_label = ui_label(root,Vector2(9,12),"R34 DRIFT / RWD" if get_tree().get_meta("drift_mode",false) else "SKYLINE GT-R R34",13,Color("#f0f3ed"))
	ui_label(root,Vector2(254,10),"V0.1.4",11,Color("#e2ae5f"))
	status = ui_label(root,Vector2(9,209),"A/D orbit   W/S zoom   C paint   R reset",10,Color("#eef0e7"))
	ui_label(root,Vector2(9,222),"G: drive   C: paint",9,Color("#a3bacd"))
	var panel := ColorRect.new()
	panel.position = Vector2(0,168)
	panel.size = Vector2(320,39)
	panel.color = Color("#101a26")
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	track_label = ui_label(root,Vector2(9,170),"",10,Color("#e2ae5f"))
	var track_button := Button.new()
	track_button.text = "RESET VIEW"
	track_button.position = Vector2(9,185)
	track_button.size = Vector2(143,20)
	track_button.add_theme_font_size_override("font_size",9)
	track_button.pressed.connect(reset_view)
	root.add_child(track_button)
	var drive_button := Button.new()
	drive_button.text = "DRIVE >"
	drive_button.position = Vector2(158,185)
	drive_button.size = Vector2(153,20)
	drive_button.add_theme_font_size_override("font_size",10)
	drive_button.pressed.connect(start_drive)
	root.add_child(drive_button)
	refresh_track()
	var layout := func():
		var viewport_size: Vector2 = get_viewport().get_visible_rect().size
		var ui_scale: float = minf(viewport_size.x/320.0,viewport_size.y/240.0)
		layer.scale = Vector2.ONE*ui_scale
		var logical: Vector2 = viewport_size/ui_scale
		root.size = logical
		for child in root.get_children():
			if not child.has_meta("original_position"):
				child.set_meta("original_position",child.position)
				child.set_meta("original_size",child.size)
			var original: Vector2 = child.get_meta("original_position")
			var original_size: Vector2 = child.get_meta("original_size")
			child.position = original
			if original.y >= 168.0:
				child.position.y += logical.y-240.0
			if child is ColorRect:
				child.size = Vector2(logical.x,original_size.y)
			elif original.x >= 254.0:
				child.position.x += logical.x-320.0
			elif original.x >= 158.0:
				child.position.x += (logical.x-320.0)*0.5
				child.size.x = original_size.x+(logical.x-320.0)*0.5
			elif child is Button:
				child.size.x = original_size.x+(logical.x-320.0)*0.5
	get_viewport().size_changed.connect(layout)
	layout.call()

func refresh_track() -> void:
	track_label.text = "01  COASTAL CIRCUIT / RACE" if selected_track==0 else "02  SWITCHBACK PARK / DRIFT"
	get_tree().set_meta("track_id",selected_track)

func cycle_track() -> void:
	selected_track = 1
	refresh_track()

func start_drive() -> void:
	get_tree().change_scene_to_file("res://circuit.tscn")

func _process(delta: float) -> void:
	var orbit: float = float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var zoom: float = float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var tilt: float = 0.0
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		var x := Input.get_joy_axis(id,JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(id,JOY_AXIS_LEFT_Y)
		if absf(x)>0.18:
			orbit += x
		if absf(y)>0.18:
			tilt = y
		var z := Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y)
		if absf(z)>0.18:
			zoom += z
		pad_button(id,JOY_BUTTON_A,1)
		pad_button(id,JOY_BUTTON_B,2)
		pad_button(id,JOY_BUTTON_Y,3)
		pad_button(id,JOY_BUTTON_DPAD_RIGHT,4)
		pad_button(id,JOY_BUTTON_DPAD_LEFT,4)
		pad_button(id,JOY_BUTTON_X,5)
		pad_button(id,JOY_BUTTON_START,6)
	if absf(orbit)>0.05 or absf(zoom)>0.05 or absf(tilt)>0.05:
		auto_spin = false
	angle += (orbit*1.6 + (0.30 if auto_spin else 0.0))*delta
	pitch = clampf(pitch-tilt*delta,0.12,0.95)
	distance = clampf(distance+zoom*3.5*delta,4.1,10.0)
	update_camera()

func pad_button(id: int, button: JoyButton, action: int) -> void:
	var held := Input.is_joy_button_pressed(id,button)
	if held and not last_gamepad_buttons.get(button,false):
		if action == 1:
			car.call("next_paint")
		elif action == 2:
			reset_view()
		elif action == 3:
			auto_spin = not auto_spin
		elif action == 4:
			cycle_track()
		elif action == 5:
			swap_car()
		elif action == 6:
			start_drive()
	last_gamepad_buttons[button] = held

func reset_view() -> void:
	angle = -0.92
	pitch = 0.28
	distance = 6.3
	auto_spin = false

func update_camera() -> void:
	var target := Vector3(0,0.63,-0.155)
	camera.position = target+Vector3(sin(angle)*cos(pitch),sin(pitch),-cos(angle)*cos(pitch))*distance
	camera.look_at(target,Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_T: swap_car()
			KEY_M: cycle_track()
			KEY_G: start_drive()
			KEY_C: car.call("next_paint")
			KEY_R: reset_view()
			KEY_SPACE: auto_spin = not auto_spin
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				auto_spin = false
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(4.1,distance-0.45)
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(10.0,distance+0.45)
	if event is InputEventMouseMotion and dragging:
		angle -= event.relative.x*0.012
		pitch = clampf(pitch+event.relative.y*0.008,0.12,0.95)

func make_car() -> void:
	car = preload("res://car.tscn").instantiate()
	car.set("drift_mode",bool(get_tree().get_meta("drift_mode",false)))
	add_child(car)

func swap_car() -> void:
	get_tree().set_meta("drift_mode",true)
	remove_child(car)
	car.queue_free()
	make_car()
	title_label.text = "R34 DRIFT / RWD" if get_tree().get_meta("drift_mode",false) else "SKYLINE GT-R R34"
