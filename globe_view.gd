extends CanvasLayer
# Educational, accelerated miniature-world sightseeing game.
# No real aircraft dynamics, ground collisions, routes, or real navigation.
signal closed
var globe: MeshInstance3D
var camera: Camera3D
var toy: Node3D
var height_control: HSlider
var speed_control: HSlider
var caption: Label
var view_button: Button
var radial := Vector3(0.30,0.25,0.92).normalized()
var tangent := Vector3.ZERO
var turn: float = 0.0
var overview: bool = false
var paused: bool = false

func label_at(parent: Node, content: String, pos: Vector2, size: int = 12) -> Label:
	var n := Label.new()
	n.text = content
	n.position = pos
	n.add_theme_font_size_override("font_size",size)
	parent.add_child(n)
	return n

func toy_part(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = mat
	part.position = pos
	parent.add_child(part)

func setup(high: bool) -> void:
	layer = 20
	var scale_factor: float = 2.0 if high else 1.0
	var ui := Control.new()
	ui.scale = Vector2.ONE*scale_factor
	ui.size = Vector2(640,360)
	add_child(ui)
	var container := SubViewportContainer.new()
	container.size = Vector2(640,360)
	container.stretch = true
	ui.add_child(container)
	var view := SubViewport.new()
	view.size = Vector2i(640,360)
	view.own_world_3d = true
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	container.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#07121e")
	view.add_child(env)
	globe = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 10.0
	sphere.height = 20.0
	sphere.radial_segments = 128
	sphere.rings = 64
	globe.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = Color("#225b83")
	var image_path: String = "res://WorldAssets/BlueMarble.png"
	var found: bool = ResourceLoader.exists(image_path)
	if found:
		mat.albedo_texture = load(image_path) as Texture2D
		mat.albedo_color = Color.WHITE
	globe.material_override = mat
	view.add_child(globe)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.02
	camera.far = 100.0
	view.add_child(camera)
	camera.make_current()
	# A tiny original toy glider is only a visual indicator.
	toy = Node3D.new()
	view.add_child(toy)
	toy_part(toy,Vector3.ZERO,Vector3(0.035,0.025,0.17),Color("#f4e8cc"))
	toy_part(toy,Vector3(0,0,0.005),Vector3(0.23,0.012,0.065),Color("#e4b45f"))
	toy_part(toy,Vector3(0,0.018,0.068),Vector3(0.013,0.045,0.042),Color("#e4b45f"))
	toy_part(toy,Vector3(0,0.002,0.065),Vector3(0.085,0.012,0.035),Color("#f4e8cc"))
	label_at(ui,"EARTH FLIGHT  /  NASA BLUE MARBLE" if found else "EARTH FLIGHT / NO IMAGERY",Vector2(12,8),14)
	label_at(ui,"Miniature sightseeing world",Vector2(12,27),10)
	var close := Button.new()
	close.text = "BACK"
	close.position = Vector2(565,8)
	close.size = Vector2(64,30)
	close.pressed.connect(func(): closed.emit())
	ui.add_child(close)
	view_button = Button.new()
	view_button.text = "GLOBE VIEW"
	view_button.position = Vector2(448,8)
	view_button.size = Vector2(110,30)
	view_button.pressed.connect(func(): overview = not overview)
	ui.add_child(view_button)
	var controls := Panel.new()
	controls.position = Vector2(8,280)
	controls.size = Vector2(624,72)
	ui.add_child(controls)
	label_at(ui,"VIEW HEIGHT",Vector2(17,286),10)
	height_control = HSlider.new()
	height_control.position = Vector2(17,300)
	height_control.size = Vector2(170,20)
	height_control.min_value = 0.35
	height_control.max_value = 3.0
	height_control.step = 0.01
	height_control.value = 0.70
	ui.add_child(height_control)
	label_at(ui,"TOUR SPEED",Vector2(205,286),10)
	speed_control = HSlider.new()
	speed_control.position = Vector2(205,300)
	speed_control.size = Vector2(170,20)
	speed_control.min_value = 0.0
	speed_control.max_value = 1.0
	speed_control.step = 0.01
	speed_control.value = 0.35
	ui.add_child(speed_control)
	var pause := Button.new()
	pause.text = "PAUSE / GO"
	pause.position = Vector2(495,291)
	pause.size = Vector2(126,30)
	pause.pressed.connect(func(): paused = not paused)
	ui.add_child(pause)
	caption = label_at(ui,"",Vector2(17,329),10)
	label_at(ui,"A/D steer  W/S height  Shift/Ctrl pace",Vector2(314,329),10)
	tangent = Vector3.UP.cross(radial).normalized()
	update_camera()

func advance_tour(delta: float, steer: float) -> void:
	turn = lerpf(turn,steer,1.0-exp(-delta*3.0))
	tangent = tangent.rotated(radial,turn*delta*1.5).normalized()
	if paused:
		return
	var axis: Vector3 = radial.cross(tangent).normalized()
	var travel: float = float(speed_control.value)*delta*0.22
	radial = radial.rotated(axis,travel).normalized()
	tangent = tangent.rotated(axis,travel).normalized()

func update_camera() -> void:
	var height: float = height_control.value
	var center: Vector3 = radial*(10.0+height)
	toy.global_position = center
	toy.look_at(center+tangent,radial)
	toy.rotate_object_local(Vector3.BACK,-turn*0.25)
	toy.visible = not overview
	if overview:
		camera.global_position = radial*27.0
		camera.look_at(Vector3.ZERO,tangent)
	else:
		camera.global_position = center-tangent*0.36+radial*0.16
		camera.look_at(center+tangent*0.60-radial*0.42,radial)
	view_button.text = "FLYOVER" if overview else "GLOBE VIEW"
	caption.text = "Height %d%%  |  Pace %d%%  |  NASA / Reto Stockli" % [roundi((height-0.35)/2.65*100.0),roundi(speed_control.value*100.0)]

func _process(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	var steer: float = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var rise: float = float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))-float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	var pace: float = float(Input.is_physical_key_pressed(KEY_SHIFT))-float(Input.is_physical_key_pressed(KEY_CTRL))
	height_control.value += rise*delta*0.7
	speed_control.value += pace*delta*0.4
	advance_tour(delta,steer)
	update_camera()
