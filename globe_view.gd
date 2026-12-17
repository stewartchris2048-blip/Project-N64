extends CanvasLayer
# Independent educational sightseeing viewer. No flight or navigation simulation.
signal closed
var globe: MeshInstance3D
var camera: Camera3D
var height_control: Slider
var caption: Label
var lat: float = 0.15
var lon: float = 0.0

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
	sphere.radial_segments = 96
	sphere.rings = 48
	globe.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#225b83")
	var image_path: String = "res://WorldAssets/BlueMarble.png"
	var found: bool = ResourceLoader.exists(image_path)
	if found:
		mat.albedo_texture = load(image_path) as Texture2D
		mat.albedo_color = Color.WHITE
	globe.material_override = mat
	view.add_child(globe)
	camera = Camera3D.new()
	camera.fov = 55.0
	camera.near = 0.05
	camera.far = 100.0
	view.add_child(camera)
	camera.make_current()
	var title := Label.new()
	title.text = "EARTH SIGHTSEEING  /  NASA BLUE MARBLE" if found else "EARTH VIEW  /  IMAGERY NOT INSTALLED"
	title.position = Vector2(12,8)
	ui.add_child(title)
	var close := Button.new()
	close.text = "BACK"
	close.position = Vector2(565,8)
	close.size = Vector2(64,30)
	close.pressed.connect(func(): closed.emit())
	ui.add_child(close)
	height_control = HSlider.new()
	height_control.position = Vector2(18,318)
	height_control.size = Vector2(260,24)
	height_control.min_value = 14.0
	height_control.max_value = 48.0
	height_control.value = 30.0
	ui.add_child(height_control)
	caption = Label.new()
	caption.position = Vector2(18,342)
	ui.add_child(caption)
	var credit := Label.new()
	credit.text = "WASD / arrows: explore  |  NASA / Reto Stockli"
	credit.position = Vector2(285,325)
	credit.add_theme_font_size_override("font_size",10)
	ui.add_child(credit)
	update_camera()

func update_camera() -> void:
	var direction := Vector3(cos(lat)*sin(lon),sin(lat),cos(lat)*cos(lon))
	camera.position = direction*height_control.value
	camera.look_at(Vector3.ZERO)
	caption.text = "VIEW HEIGHT: %d%%  (illustrative zoom)" % roundi((height_control.value-14.0)/34.0*100.0)

func _process(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	var x: float = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var y: float = float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))-float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	lon = wrapf(lon+x*delta*0.65,-PI,PI)
	lat = clampf(lat+y*delta*0.65,-1.50,1.50)
	update_camera()
