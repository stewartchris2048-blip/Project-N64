extends Node3D
const AIRCRAFT = preload("res://aircraft.gd")
const AIRLINER = preload("res://airliner.gd")
const BUSINESS_JET = preload("res://business_jet.gd")
const EXTRA = preload("res://extra_aircraft.gd")
const REGION = preload("res://region_world.gd")
const SUPERJUMBO = preload("res://superjumbo.gd")
const GLOBE = preload("res://globe_view.gd")
const COASTAL = preload("res://coastal_jet.gd")
const CARGO = preload("res://cargo_jet.gd")
const STRATOS = preload("res://stratos_x3.gd")
const AIRCRAFT_COUNT: int = 13
const AIRCRAFT_NAMES: Array[String] = ["C172","737-800","BUSINESS JET","TWIN PROP","REGIONAL","JUMBO","FALCON-X","DELTA-X","AURORA-X","SUPERJUMBO","COASTAL JET","CARGO JET","STRATOS-X3"]
var plane: Node3D
var chase: Camera3D
var cockpit: Camera3D
var cockpit_geo: Node3D
var cockpit_mode: bool = false
var hud: Label
var status: Label
var pad_last: Dictionary = {}
var needles: Array[Node3D] = []
var jet_displays: Array[Label3D] = []
var selected_aircraft: int = 0
var selecting: bool = true
var zoom: float = 1.0
var hud_layer: CanvasLayer
var menu_layer: CanvasLayer
var choice_label: Label
var systems_label: Label
var controls_label: Label
var camera_snap: bool = true
var orbit_mode: bool = false
var orbit_azimuth: float = 0.0
var orbit_elevation: float = 0.25
var orbit_drag: bool = false
var camera_label: Label
var damage_label: Label
var weather_label: Label
var map_environment: Environment
var graphics_high: bool = true
var sun_light: DirectionalLight3D
var last_camera_anchor: Vector3 = Vector3.ZERO
var altitude_input: SpinBox
var globe_view: CanvasLayer

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

func textured(c: Color, scale_value: float, amount: float) -> StandardMaterial3D:
	var m := mat(c)
	var noise := FastNoiseLite.new()
	noise.seed = 64
	noise.frequency = 0.16
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.generate_mipmaps = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0,Color(1.0-amount,1.0-amount,1.0-amount))
	ramp.set_color(1,Color.WHITE)
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE*scale_value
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
	spawn_aircraft()
	build_hud()
	build_selector()
	update_menu()

func spawn_aircraft() -> void:
	if is_instance_valid(chase):
		remove_child(chase)
		chase.queue_free()
	if is_instance_valid(plane):
		remove_child(plane)
		plane.queue_free()
	needles.clear()
	jet_displays.clear()
	cockpit_mode = false
	zoom = 1.0
	orbit_mode = selecting
	orbit_azimuth = 0.0
	orbit_elevation = 0.25
	orbit_drag = false
	match selected_aircraft:
		1: plane = AIRLINER.new()
		2: plane = BUSINESS_JET.new()
		0: plane = AIRCRAFT.new()
		9: plane = SUPERJUMBO.new()
		10: plane = COASTAL.new()
		11: plane = CARGO.new()
		12: plane = STRATOS.new()
		_:
			var extra := EXTRA.new()
			extra.variant = selected_aircraft-3
			plane = extra
	add_child(plane)
	build_cameras()
	plane.set_physics_process(not selecting)
	camera_snap = true

func choose_aircraft(index: int) -> void:
	selected_aircraft = posmod(index,AIRCRAFT_COUNT)
	spawn_aircraft()
	update_menu()

func open_globe() -> void:
	if is_instance_valid(globe_view):
		return
	globe_view = GLOBE.new()
	add_child(globe_view)
	globe_view.call("setup",graphics_high)
	globe_view.connect("closed",close_globe)
	menu_layer.visible = false

func close_globe() -> void:
	if is_instance_valid(globe_view):
		globe_view.queue_free()
	globe_view = null
	menu_layer.visible = true
	camera_snap = true

func reset_flight(airborne: bool = false) -> void:
	plane.call("reset",airborne)
	if airborne and is_instance_valid(altitude_input):
		plane.position.y = (float(altitude_input.value)*0.3048+float(plane.get("ground_height"))) if altitude_input.value>0.0 else 260.0
		plane.set("last_clearance",plane.call("clearance"))
	plane.reset_physics_interpolation()
	plane.get("exterior").visible = not cockpit_mode
	cockpit_geo.visible = cockpit_mode
	camera_snap = true

func start_flight() -> void:
	selecting = false
	orbit_mode = false
	menu_layer.visible = false
	hud_layer.visible = true
	reset_flight(is_instance_valid(altitude_input) and altitude_input.value>0.0)
	plane.set_physics_process(true)
	var audio: AudioStreamPlayer = plane.get("engine_audio")
	if audio!=null and not audio.playing:
		audio.play()

func open_selector() -> void:
	selecting = true
	spawn_aircraft()
	update_menu()

func update_menu() -> void:
	if not selecting:
		return
	plane.set_physics_process(false)
	var audio: AudioStreamPlayer = plane.get("engine_audio")
	if audio!=null:
		audio.stop()
	plane.position = Vector3(60,float(plane.get("ground_height")),-165)
	plane.rotation.y = -0.55
	plane.call("correct_ground_penetration")
	choice_label.text = "%02d / %s" % [selected_aircraft+1,AIRCRAFT_NAMES[selected_aircraft]]
	orbit_mode = true
	orbit_azimuth = plane.rotation.y+2.25
	orbit_elevation = 0.25
	hud_layer.visible = false
	menu_layer.visible = true
	camera_snap = true

func build_selector() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 5
	menu_layer.scale = Vector2(2,2)
	add_child(menu_layer)
	panel(menu_layer,Vector2(12,12),Vector2(300,55))
	label(menu_layer,Vector2(20,16),"AIRCRAFT SELECTION",12)
	choice_label = label(menu_layer,Vector2(20,34),"",15)
	panel(menu_layer,Vector2(360,12),Vector2(268,70))
	label(menu_layer,Vector2(368,16),"START HEIGHT (FT) / 0 = RUNWAY",10)
	altitude_input = SpinBox.new()
	altitude_input.position = Vector2(368,31)
	altitude_input.size = Vector2(145,30)
	altitude_input.min_value = 0.0
	altitude_input.max_value = 40000.0
	altitude_input.step = 100.0
	altitude_input.value = 0.0
	altitude_input.get_line_edit().add_theme_font_size_override("font_size",12)
	menu_layer.add_child(altitude_input)
	var globe_button := Button.new()
	globe_button.text = "EARTH FLIGHT"
	globe_button.position = Vector2(517,31)
	globe_button.size = Vector2(104,30)
	globe_button.add_theme_font_size_override("font_size",10)
	globe_button.pressed.connect(open_globe)
	menu_layer.add_child(globe_button)
	panel(menu_layer,Vector2(12,268),Vector2(616,80))
	for i in range(AIRCRAFT_COUNT):
		var choice := Button.new()
		choice.text = AIRCRAFT_NAMES[i]
		choice.position = Vector2(20+float(i%7)*67.0,274+float(i/7)*34.0)
		choice.size = Vector2(64,30)
		choice.add_theme_font_size_override("font_size",8)
		choice.pressed.connect(choose_aircraft.bind(i))
		menu_layer.add_child(choice)
	label(menu_layer,Vector2(497,275),"1-0 / D-pad",10)
	label(menu_layer,Vector2(497,288),"K: graphics",10)
	var launch := Button.new()
	launch.text = "FLY"
	launch.position = Vector2(497,308)
	launch.size = Vector2(123,30)
	launch.pressed.connect(start_flight)
	menu_layer.add_child(launch)


# Partition pavement into disjoint rectangles, avoiding coplanar intersections.
func pavement(rects: Array[Rect2], mats: Array[Material]) -> void:
	var xs: Array[float] = []
	var zs: Array[float] = []
	for r in rects:
		for x in [r.position.x,r.end.x]:
			if not xs.has(x):
				xs.append(x)
		for z in [r.position.y,r.end.y]:
			if not zs.has(z):
				zs.append(z)
	xs.sort()
	zs.sort()
	var surfaces: Array[SurfaceTool] = []
	for m in mats:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(m)
		surfaces.append(st)
	var counts: Array[int] = []
	counts.resize(mats.size())
	counts.fill(0)
	for i in range(xs.size()-1):
		for j in range(zs.size()-1):
			var center := Vector2((xs[i]+xs[i+1])*0.5,(zs[j]+zs[j+1])*0.5)
			var chosen: int = -1
			for k in range(rects.size()):
				if rects[k].has_point(center):
					chosen = k
			if chosen<0:
				continue
			var a := Vector3(xs[i],0.0,zs[j])
			var b := Vector3(xs[i+1],0.0,zs[j])
			var c := Vector3(xs[i+1],0.0,zs[j+1])
			var d := Vector3(xs[i],0.0,zs[j+1])
			for v in [a,b,c,a,c,d]:
				surfaces[chosen].set_normal(Vector3.UP)
				surfaces[chosen].add_vertex(v)
			counts[chosen] += 1
	for i in range(surfaces.size()):
		if counts[i]==0:
			continue
		var node := MeshInstance3D.new()
		node.mesh = surfaces[i].commit()
		add_child(node)

func build_world() -> void:
	var world := WorldEnvironment.new()
	var e := Environment.new()
	map_environment = e
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#386da3")
	sky_material.sky_horizon_color = Color("#b4cbd9")
	sky_material.ground_bottom_color = Color("#777d85")
	sky_material.ground_horizon_color = Color("#b4cbd9")
	sky_material.sky_curve = 0.23
	sky.sky_material = sky_material
	e.sky = sky
	e.background_color = Color("#b4cbd9")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#c8ddf0")
	e.ambient_light_energy = 0.58
	e.fog_enabled = true
	e.fog_light_color = Color("#92b7d4")
	e.fog_density = 0.000018
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-35,0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100.0
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 1.0
	sun_light = sun
	add_child(sun)
	var water := mat(Color("#4f8ea6"))
	var grass := textured(Color("#81935e"),0.024,0.16)
	var field := textured(Color("#939d67"),0.035,0.16)
	var asphalt := textured(Color("#575b60"),0.08,0.09)
	var concrete := textured(Color("#a2a39b"),0.20,0.18)
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	var white := mat(Color("#ece9d9"))
	var roof := mat(Color("#555f64"))
	var forest := mat(Color("#3f6848"))
	var glass := mat(Color("#355367"))
	var yellow := mat(Color("#e9bc55"))
	var dark := mat(Color("#31383d"))
	# Continuous land across the entire playable boundary; no competing ocean
	# underneath the grass, which previously shared the same distant depth.
	var land := PlaneMesh.new()
	land.size = Vector2(220000,220000)
	var land_node := MeshInstance3D.new()
	land_node.name = "ContinuousLand"
	land_node.mesh = land
	land_node.material_override = grass
	land_node.position.y = -0.50
	land_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land_node)
	var rects: Array[Rect2] = [
		Rect2(25,-410,175,360),
		Rect2(48,-2250,18,2140),
		Rect2(15,-175,55,18),
		Rect2(15,-900,55,18),
		Rect2(15,-2210,55,18),
		Rect2(-22.5,-2400,45,2400)]
	var materials: Array[Material] = [concrete,asphalt,asphalt,asphalt,asphalt,asphalt]
	pavement(rects,materials)
	for side in [-1.0,1.0]:
		box(self,Vector3(side*21.9,0.07,-1200),Vector3(0.28,0.02,2390),white)
	for i in range(58):
		box(self,Vector3(0,0.055,-45.0-float(i)*40.0),Vector3(0.75,0.02,16),white)
	for end in [-15.0,-2385.0]:
		for i in range(12):
			box(self,Vector3(-19.25+float(i)*3.5,0.06,end),Vector3(1.65,0.02,11),white)
	for i in range(4):
		var p := Vector3(91,5.5,-105.0-float(i)*33.0)
		box(self,p,Vector3(18,11,25),concrete)
		box(self,p+Vector3.UP*5.8,Vector3(19,0.6,26),roof)
		box(self,p+Vector3(-9.02,-1.2,0),Vector3(0.10,8.2,18),dark)
		for slat in range(6):
			box(self,p+Vector3(-9.08,-4.8+float(slat)*1.35,0),Vector3(0.08,0.045,18),roof)
		for window in range(4):
			box(self,p+Vector3(9.04,2.4,-8.0+float(window)*5.0),Vector3(0.06,1.25,3.0),glass)
	box(self,Vector3(110,8,-25),Vector3(7,16,7),concrete)
	box(self,Vector3(110,17,-25),Vector3(11,4,11),roof)
	box(self,Vector3(110,17.5,-25),Vector3(11.1,2.5,11.1),glass)
	box(self,Vector3(110,19.4,-25),Vector3(12,0.4,12),roof)
	box(self,Vector3(110,21,-25),Vector3(0.12,3,0.12),dark)
	box(self,Vector3(57,0.075,-1180),Vector3(0.20,0.015,2080),yellow)
	for i in range(59):
		for s in [-1.0,1.0]:
			box(self,Vector3(s*23.1,0.07,-20.0-float(i)*40.0),Vector3(0.18,0.14,0.18),white)
	for i in range(6):
		box(self,Vector3(40.0+float(i)*7.0,0.10,-125),Vector3(0.12,0.01,16),yellow)
		box(self,Vector3(40.0+float(i)*7.0,0.10,-133),Vector3(5.0,0.01,0.12),yellow)
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	# Regular non-overlapping farmland tiles, outside the entire airport footprint.
	for x in range(-8,9):
		for z in range(-12,8):
			var p := Vector3(float(x)*230.0,0,float(z)*230.0)
			if absf(p.x)<345.0 and p.z>-2640.0 and p.z<230.0:
				continue
			if rng.randf()>0.29:
				continue
			box(self,p+Vector3.DOWN*0.30,Vector3(rng.randf_range(150,220),0.10,rng.randf_range(150,220)),field).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(70):
		var p := Vector3(rng.randf_range(-1200,1200),0,rng.randf_range(-2650,1800))
		if absf(p.x)<260.0 and p.z>-2600.0 and p.z<200.0:
			continue
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = rng.randf_range(3.0,6.0)
		mesh.height = rng.randf_range(10.0,18.0)
		mesh.radial_segments = 8
		var tree := MeshInstance3D.new()
		tree.mesh = mesh
		tree.material_override = forest
		tree.position = p+Vector3.UP*mesh.height*0.5
		add_child(tree)
		box(self,p+Vector3.UP*2.0,Vector3(0.8,4.0,0.8),dark)
	for i in range(10):
		var mesh := CylinderMesh.new()
		mesh.top_radius = rng.randf_range(20,65)
		mesh.bottom_radius = rng.randf_range(150,320)
		mesh.height = rng.randf_range(120,320)
		mesh.radial_segments = 12
		var peak := MeshInstance3D.new()
		peak.mesh = mesh
		peak.material_override = forest
		peak.position = Vector3(-1450.0+float(i%2)*200.0,mesh.height*0.5-12.0,-2000.0+float(i)*400.0)
		add_child(peak)
	# Small distant settlement, roads and field boundaries for visual scale.
	for i in range(4):
		var z: float = 650.0+float(i)*100.0
		box(self,Vector3(720,0.015,z),Vector3(450,0.02,8),asphalt)
		for j in range(9):
			var x: float = 520.0+float(j)*48.0
			var height: float = rng.randf_range(4.0,9.0)
			box(self,Vector3(x,height*0.5,z+22),Vector3(15,height,18),concrete)
			box(self,Vector3(x,height+0.3,z+22),Vector3(16,0.6,19),roof)
	box(self,Vector3(720,0.12,800),Vector3(8,0.03,430),asphalt)

	var region := REGION.new()
	add_child(region)
	region.call("build",field,forest,asphalt,concrete,roof,white)

func build_cameras() -> void:
	chase = Camera3D.new()
	chase.fov = 64.0
	chase.near = 3.0
	chase.far = 120000.0
	chase.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(chase)
	chase.position = plane.global_position+plane.global_basis.z*float(plane.get("chase_distance"))+Vector3.UP*float(plane.get("chase_height"))
	chase.look_at(plane.global_position)
	chase.make_current()
	cockpit = Camera3D.new()
	cockpit.position = Vector3(-0.23,0.48,-0.16)
	cockpit.fov = 81.0
	cockpit.near = 0.35
	cockpit.far = 120000.0
	plane.add_child(cockpit)
	cockpit_geo = Node3D.new()
	plane.add_child(cockpit_geo)
	if selected_aircraft!=0:
		build_jet_cockpit()
		if selected_aircraft>=2:
			# Compact jet cabin: scale existing stylized digital panel around eye point.
			var old_eye: Vector3 = cockpit.position
			var new_eye := Vector3(-0.30,0.55,-5.7)
			if selected_aircraft>=3:
				var model_scale: float = plane.get("exterior").scale.x
				new_eye = Vector3(0.0 if selected_aircraft>=6 else -0.28,0.60,-5.0)*model_scale
			if selected_aircraft==9:
				new_eye = Vector3(-0.8,1.6,-30.2)
			if selected_aircraft==10:
				new_eye = Vector3(-0.35,0.65,-7.4)
			if selected_aircraft==11:
				new_eye = Vector3(-0.75,1.1,-20.2)
			if selected_aircraft==12:
				new_eye = Vector3(0.0,0.83,-5.4)
			cockpit_geo.scale = Vector3.ONE*0.50
			cockpit_geo.position = new_eye-old_eye*0.50
			cockpit.position = new_eye
		cockpit_geo.visible = false
		return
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
		dial.radial_segments = 24
		var n := MeshInstance3D.new()
		n.mesh = dial
		n.material_override = dark
		n.rotation.x = PI/2
		n.position = Vector3(-0.41+float(i)*0.20,0.12,-0.49)
		cockpit_geo.add_child(n)
		var needle := Node3D.new()
		needle.position = n.position+Vector3.BACK*0.013
		cockpit_geo.add_child(needle)
		box(needle,Vector3(0,0.025,0),Vector3(0.006,0.055,0.006),trim)
		needles.append(needle)
	for i in range(7):
		box(cockpit_geo,Vector3(-0.28+float(i)*0.09,0.02,-0.48),Vector3(0.025,0.025,0.035),trim)
	var yoke := TorusMesh.new()
	yoke.inner_radius = 0.083
	yoke.outer_radius = 0.108
	yoke.rings = 24
	yoke.ring_segments = 8
	var yoke_instance := MeshInstance3D.new()
	yoke_instance.mesh = yoke
	yoke_instance.rotation.x = PI/2
	yoke_instance.position = Vector3(-0.23,0.18,-0.31)
	yoke_instance.material_override = dark
	cockpit_geo.add_child(yoke_instance)
	cockpit_geo.visible = false

func build_jet_cockpit() -> void:
	cockpit.position = Vector3(-0.58,1.02,-14.4)
	var dark := mat(Color("#292e35"))
	var trim := mat(Color("#777d83"))
	var screen := mat(Color("#183440"))
	box(cockpit_geo,Vector3(0,0.38,-15.35),Vector3(2.75,0.72,0.55),dark)
	box(cockpit_geo,Vector3(0,0.81,-15.45),Vector3(2.82,0.12,0.55),trim)
	box(cockpit_geo,Vector3(0,1.75,-15.1),Vector3(2.65,0.15,1.20),trim)
	for s in [-1.0,1.0]:
		box(cockpit_geo,Vector3(s*1.26,1.23,-15.45),Vector3(0.10,1.05,0.13),trim)
		box(cockpit_geo,Vector3(s*1.35,0.43,-14.3),Vector3(0.13,0.68,1.80),dark)
	box(cockpit_geo,Vector3(0,1.23,-15.5),Vector3(0.09,1.0,0.12),trim)
	for i in range(5):
		var x: float = -1.05+float(i)*0.51
		box(cockpit_geo,Vector3(x,0.48,-15.065),Vector3(0.46,0.42,0.03),screen)
		var display := Label3D.new()
		display.font_size = 24
		display.pixel_size = 0.006
		display.modulate = Color("#91d6bf")
		display.position = Vector3(x,0.48,-15.04)
		cockpit_geo.add_child(display)
		jet_displays.append(display)
	box(cockpit_geo,Vector3(0,0.20,-14.55),Vector3(0.40,0.35,0.85),dark)
	for s in [-1.0,1.0]:
		box(cockpit_geo,Vector3(s*0.09,0.43,-14.68),Vector3(0.06,0.22,0.06),trim)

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

func panel(parent: Node, pos: Vector2, size: Vector2) -> ColorRect:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = size
	bg.color = Color(0.035,0.065,0.085,0.76)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	return bg

func build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.scale = Vector2(2,2)
	add_child(hud_layer)
	panel(hud_layer,Vector2(8,8),Vector2(156,86))
	label(hud_layer,Vector2(14,10),"PROJECT N64  /  V0.15.0",10)
	hud = label(hud_layer,Vector2(14,24),"",12)
	hud.add_theme_constant_override("line_spacing",0)
	panel(hud_layer,Vector2(491,8),Vector2(141,73))
	status = label(hud_layer,Vector2(497,10),"",12)
	systems_label = label(hud_layer,Vector2(497,26),"",11)
	camera_label = label(hud_layer,Vector2(497,43),"CHASE",10)
	damage_label = label(hud_layer,Vector2(497,58),"",10)
	weather_label = label(hud_layer,Vector2(14,108),"",10)
	panel(hud_layer,Vector2(8,321),Vector2(624,31))
	controls_label = label(hud_layer,Vector2(14,322),"W/S pitch  A/D roll  Q/E yaw  Shift/Ctrl power  Drag/arrows: orbit  K graphics",10)
	label(hud_layer,Vector2(14,335),"Space brake  F flaps  G gear  B spoilers  C view  V orbit  +/- zoom  M aircraft",10)

func toggle_graphics() -> void:
	graphics_high = not graphics_high
	get_tree().root.content_scale_size = Vector2i(1280,720) if graphics_high else Vector2i(640,360)
	var ui_scale: float = 2.0 if graphics_high else 1.0
	hud_layer.scale = Vector2.ONE*ui_scale
	menu_layer.scale = Vector2.ONE*ui_scale
	if is_instance_valid(sun_light):
		sun_light.shadow_enabled = graphics_high

func adjust_zoom(amount: float) -> void:
	zoom = clampf(zoom+amount,0.55,1.8)

func toggle_view() -> void:
	if plane.get("disabled"):
		return
	cockpit_mode = not cockpit_mode
	orbit_mode = false
	plane.get("exterior").visible = not cockpit_mode
	cockpit_geo.visible = cockpit_mode
	if cockpit_mode:
		cockpit.make_current()
	else:
		chase.make_current()

func enable_orbit() -> void:
	if orbit_mode:
		return
	var offset: Vector3 = chase.global_position-plane.global_position
	orbit_azimuth = atan2(offset.x,offset.z)
	orbit_elevation = clampf(atan2(offset.y,Vector2(offset.x,offset.z).length()),-0.70,1.30)
	orbit_mode = true
	if cockpit_mode:
		cockpit_mode = false
		plane.get("exterior").visible = not bool(plane.get("disabled"))
		cockpit_geo.visible = false
		chase.make_current()

func orbit_by(horizontal: float, vertical: float) -> void:
	enable_orbit()
	orbit_azimuth = wrapf(orbit_azimuth+horizontal,-PI,PI)
	orbit_elevation = clampf(orbit_elevation+vertical,-1.20,1.35)

func toggle_orbit() -> void:
	if orbit_mode and not selecting:
		orbit_mode = false
	else:
		enable_orbit()

func cycle_flaps() -> void:
	plane.set("flap_index",(int(plane.get("flap_index"))+1)%3)

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(globe_view):
		return
	if event is InputEventMouseMotion and orbit_drag:
		orbit_by(-event.relative.x*0.009,event.relative.y*0.009)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT or event.button_index==MOUSE_BUTTON_RIGHT:
			orbit_drag = event.pressed
			if orbit_drag:
				enable_orbit()
			get_viewport().set_input_as_handled()
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
			adjust_zoom(-0.12)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			adjust_zoom(0.12)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_K:
			toggle_graphics()
			return
		if selecting:
			match event.physical_keycode:
				KEY_1: choose_aircraft(0)
				KEY_2: choose_aircraft(1)
				KEY_3: choose_aircraft(2)
				KEY_4: choose_aircraft(3)
				KEY_5: choose_aircraft(4)
				KEY_6: choose_aircraft(5)
				KEY_7: choose_aircraft(6)
				KEY_8: choose_aircraft(7)
				KEY_9: choose_aircraft(8)
				KEY_0: choose_aircraft(9)
				KEY_LEFT: choose_aircraft(selected_aircraft-1)
				KEY_RIGHT: choose_aircraft(selected_aircraft+1)
				KEY_ENTER: start_flight()
			return
		match event.physical_keycode:
			KEY_C: toggle_view()
			KEY_V: toggle_orbit()
			KEY_F: cycle_flaps()
			KEY_G: plane.call("toggle_gear")
			KEY_B: plane.call("toggle_spoilers")
			KEY_R: reset_flight(false)
			KEY_H: reset_flight(true)
			KEY_M: open_selector()
			KEY_EQUAL,KEY_KP_ADD: adjust_zoom(-0.12)
			KEY_MINUS,KEY_KP_SUBTRACT: adjust_zoom(0.12)

func _process(delta: float) -> void:
	if is_instance_valid(globe_view):
		return
	if orbit_drag and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		orbit_drag = false
	if not selecting:
		var orbit_x: float = float(Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_LEFT))
		var orbit_y: float = float(Input.is_physical_key_pressed(KEY_UP))-float(Input.is_physical_key_pressed(KEY_DOWN))
		if absf(orbit_x)+absf(orbit_y)>0.01:
			orbit_by(orbit_x*delta*1.8,orbit_y*delta*1.5)
	var active_pads := Input.get_connected_joypads()
	if not active_pads.is_empty():
		var pad: int = active_pads[0]
		if selecting or Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_STICK):
			var ox: float = Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X)
			var oy: float = Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y)
			if absf(ox)>0.15 or absf(oy)>0.15:
				orbit_by(-ox*delta*2.1,oy*delta*1.6)
	if plane.get("disabled") and cockpit_mode:
		enable_orbit()
	var speed: float = plane.call("speed_mps")
	var distance: float = float(plane.get("chase_distance"))*zoom
	var height: float = float(plane.get("chase_height"))*zoom
	var render_pose: Transform3D = plane.get_global_transform_interpolated()
	var render_anchor: Vector3 = render_pose.origin
	# Keep ground inside the view even at the highest selectable start height.
	# Larger chase near plane at altitude improves distant depth separation.
	chase.near = clampf(render_anchor.y*0.001,3.0,12.0)
	if is_instance_valid(map_environment):
		map_environment.fog_density = lerpf(0.000018,0.000004,smoothstep(1000.0,12000.0,render_anchor.y))
	var target: Vector3 = render_anchor+render_pose.basis.z*distance+Vector3.UP*height
	if orbit_mode:
		var direction := Vector3(sin(orbit_azimuth)*cos(orbit_elevation),sin(orbit_elevation),cos(orbit_azimuth)*cos(orbit_elevation))
		target = render_anchor+direction*distance
	target.y = maxf(target.y,1.6)
	# Follow translation immediately; smooth only the relative camera offset.
	var anchor: Vector3 = render_anchor
	var old_offset: Vector3 = chase.global_position-last_camera_anchor
	chase.global_position = target if camera_snap else anchor+old_offset.lerp(target-anchor,1.0-exp(-delta*7.0))
	last_camera_anchor = anchor
	chase.global_position.y = maxf(chase.global_position.y,1.6)
	camera_snap = false
	cockpit.fov = clampf(81.0*zoom,45.0,100.0)
	var aim: Vector3 = render_anchor if orbit_mode else render_anchor-render_pose.basis.z*distance*0.18
	if chase.global_position.distance_to(aim)>0.1:
		var look_direction: Vector3 = (aim-chase.global_position).normalized()
		var camera_up: Vector3 = Vector3.FORWARD if absf(look_direction.dot(Vector3.UP))>0.995 else Vector3.UP
		chase.look_at(aim,camera_up)
	var climb: Vector3 = plane.get("velocity")
	hud.text = "SPD %03d KT\nALT %05d FT\nPWR %03d%%   FLAP %d\nV/S %+05d FPM" % [roundi(speed*1.94384),roundi(maxf(0.0,float(plane.get("last_clearance")))*3.28084),roundi(float(plane.get("throttle"))*100.0),int(plane.get("flap_index")),roundi(climb.y*196.85)]
	weather_label.text = "WIND  %s" % ("GUSTY" if float(plane.get("wind_activity"))>0.60 else ("BREEZY" if float(plane.get("wind_activity"))>0.30 else "CALM"))
	if selected_aircraft==12:
		weather_label.text += "\nMACH %.2f  /  ARCADE" % (speed/340.0)
	camera_label.text = "COCKPIT" if cockpit_mode else ("ORBIT" if orbit_mode else "CHASE")
	var damage: float = float(plane.get("damage"))
	damage_label.text = "RESET: R / B" if plane.get("disabled") else ("LANDING ASSIST" if float(plane.get("landing_assist_time"))>0.0 else ("DAMAGE %02d%%" % roundi(damage*100.0) if damage>0.0 else "AIRFRAME OK"))
	damage_label.add_theme_color_override("font_color",Color("#ffba85") if damage>0.0 else Color("#b8d5cb"))
	status.text = str(plane.get("aircraft_name"))+" / "+("STALL" if plane.get("stalled") else ("GND" if plane.get("on_ground") else "AIR"))
	systems_label.text = ("GEAR "+("DN" if plane.get("gear_down") else "UP")+("  SPL" if plane.get("spoilers") else "")) if plane.get("is_jet") else "FIXED GEAR"
	if jet_displays.size()==5:
		jet_displays[0].text = "%03d KT" % roundi(speed*1.94384)
		jet_displays[1].text = "%05d FT" % roundi(plane.position.y*3.28084)
		jet_displays[2].text = "PWR\n%03d%%" % roundi(float(plane.get("throttle"))*100.0)
		jet_displays[3].text = "V/S\n%+05d" % roundi(climb.y*196.85)
		jet_displays[4].text = "FLAP %d" % int(plane.get("flap_index"))
	if plane.get("disabled"):
		status.text = "FLIGHT ENDED"
		plane.get("exterior").visible = false
	status.add_theme_color_override("font_color",Color("#ffbc70") if plane.get("stalled") or plane.get("disabled") else Color("#d7f1e3"))
	if needles.size()==5:
		needles[0].rotation.z = 2.2-speed*0.055
		needles[1].rotation.z = -plane.position.y*0.006
		needles[2].rotation.z = -float(plane.get("heading"))
		needles[3].rotation.z = -climb.y*0.10
		needles[4].rotation.z = 2.0-float(plane.get("throttle"))*4.0
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		for button in [JOY_BUTTON_Y,JOY_BUTTON_X,JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_BACK,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			var held: bool = Input.is_joy_button_pressed(id,button)
			if held and not pad_last.get(button,false):
				if selecting:
					match button:
						JOY_BUTTON_DPAD_LEFT: choose_aircraft(selected_aircraft-1)
						JOY_BUTTON_DPAD_RIGHT: choose_aircraft(selected_aircraft+1)
						JOY_BUTTON_START: start_flight()
				else:
					match button:
						JOY_BUTTON_Y: toggle_view()
						JOY_BUTTON_X: cycle_flaps()
						JOY_BUTTON_B: reset_flight(false)
						JOY_BUTTON_START: reset_flight(true)
						JOY_BUTTON_BACK: open_selector()
						JOY_BUTTON_LEFT_SHOULDER: plane.call("toggle_gear")
						JOY_BUTTON_RIGHT_SHOULDER: plane.call("toggle_spoilers")
						JOY_BUTTON_DPAD_UP: adjust_zoom(-0.12)
						JOY_BUTTON_DPAD_DOWN: adjust_zoom(0.12)
			pad_last[button] = held
