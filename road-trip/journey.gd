extends Node3D
# Original, lightweight fictional desert road-trip adventure.
const CHUNK: float = 240.0
const RADIUS: int = 3
var chunks: Dictionary = {}
var supplies: Dictionary = {}
var collected: Dictionary = {}
var materials: Dictionary = {}
var car: CharacterBody3D
var walker: CharacterBody3D
var exterior: Node3D
var cabin: Node3D
var wheel_nodes: Array[Node3D] = []
var camera: Camera3D
var sun: DirectionalLight3D
var environment: Environment
var driving: bool = true
var chase: bool = false
var fuel: float = 72.0
var distance: float = 0.0
var speed: float = 0.0
var clock: float = 8.5
var heading: float = 0.0
var look_yaw: float = 0.0
var look_pitch: float = 0.0
var found: int = 0
var status: Label
var help: Label
var message: Label
var message_time: float = 0.0
var active_chunk: int = 999999
var pressed: Dictionary = {}

func material(name_key: String, color: Color, roughness: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	if materials.has(name_key):
		return materials[name_key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metal
	materials[name_key] = m
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

func solid(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	box(body,Vector3.ZERO,size,mat)
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)

func cylinder(parent: Node3D, pos: Vector3, radius: float, length: float, mat: Material, segments: int = 12, wheel: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = segments
	mesh.rings = 0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	if wheel:
		node.rotation.z = PI/2.0
	parent.add_child(node)
	return node

func text3d(parent: Node3D, pos: Vector3, value: String, scale_value: float = 0.016) -> void:
	var label := Label3D.new()
	label.text = value
	label.font_size = 48
	label.pixel_size = scale_value
	label.outline_size = 4
	label.position = pos
	parent.add_child(label)

func _ready() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#b4d1df")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e6ddc9")
	environment.ambient_light_energy = 0.75
	environment.fog_enabled = true
	environment.fog_light_color = Color("#b4d1df")
	environment.fog_density = 0.0025
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-32,0)
	sun.light_color = Color("#fff1d5")
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	add_child(sun)
	make_car()
	walker = CharacterBody3D.new()
	walker.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	var walker_col := CollisionShape3D.new()
	walker_col.shape = capsule
	walker.add_child(walker_col)
	add_child(walker)
	walker.position = Vector3(4,0.85,0)
	walker.collision_layer = 0
	walker.collision_mask = 1
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.04
	camera.far = 850.0
	add_child(camera)
	camera.make_current()
	build_hud()
	refresh_chunks(0)
	update_view()
	notice("Welcome to Desert Miles. Follow the road and explore the stops.")

func make_car() -> void:
	car = CharacterBody3D.new()
	car.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.7,1.15,3.9)
	var col := CollisionShape3D.new()
	col.shape = shape
	car.add_child(col)
	add_child(car)
	car.position = Vector3(0,0.72,0)
	exterior = Node3D.new()
	car.add_child(exterior)
	var paint := material("paint",Color("#7a9b85"),0.42,0.18)
	var trim := material("trim",Color("#343737"))
	var glass := material("glass",Color("#405b66"),0.22,0.14)
	var chrome := material("chrome",Color("#b9bab1"),0.36,0.35)
	var rubber := material("rubber",Color("#262626"))
	var lamp := material("lamp",Color("#f7e5b7"))
	var red := material("redlamp",Color("#9f342a"))
	box(exterior,Vector3(0,-0.12,0),Vector3(1.76,0.65,4.05),paint)
	box(exterior,Vector3(0,0.18,-1.34),Vector3(1.64,0.12,1.30),paint)
	box(exterior,Vector3(0,0.21,1.4),Vector3(1.61,0.12,1.04),paint)
	box(exterior,Vector3(0,0.46,0.15),Vector3(1.55,0.62,1.98),glass)
	box(exterior,Vector3(0,0.79,0.15),Vector3(1.59,0.12,2.0),paint)
	for side in [-1.0,1.0]:
		for z in [-0.82,0.12,1.10]:
			box(exterior,Vector3(side*0.77,0.47,z),Vector3(0.055,0.64,0.075),paint)
		box(exterior,Vector3(side*0.90,0.30,-0.60),Vector3(0.19,0.13,0.18),trim)
		box(exterior,Vector3(side*0.89,0.10,0.40),Vector3(0.04,0.07,0.20),chrome)
		box(exterior,Vector3(side*0.64,-0.03,-2.04),Vector3(0.40,0.23,0.065),lamp)
		box(exterior,Vector3(side*0.64,-0.02,2.04),Vector3(0.40,0.20,0.065),red)
		for z in [-1.26,1.25]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side*0.86,-0.39,z)
			exterior.add_child(pivot)
			cylinder(pivot,Vector3.ZERO,0.33,0.22,rubber,24,true)
			cylinder(pivot,Vector3(side*0.116,0,0),0.20,0.035,chrome,24,true)
			wheel_nodes.append(pivot)
	box(exterior,Vector3(0,-0.26,-2.07),Vector3(1.85,0.15,0.16),chrome)
	box(exterior,Vector3(0,-0.26,2.07),Vector3(1.85,0.15,0.16),chrome)
	box(exterior,Vector3(0,-0.02,-2.05),Vector3(0.7,0.20,0.065),trim)
	cabin = Node3D.new()
	car.add_child(cabin)
	box(cabin,Vector3(0,0.17,-1.32),Vector3(1.62,0.12,1.27),paint)
	box(cabin,Vector3(0,0.14,-0.66),Vector3(1.58,0.29,0.40),trim)
	box(cabin,Vector3(-0.38,0.31,-0.55),Vector3(0.54,0.13,0.12),trim)
	for i in range(2):
		cylinder(cabin,Vector3(-0.52+0.26*i,0.32,-0.48),0.10,0.03,lamp,24).rotation.x = PI/2.0
	var ring := TorusMesh.new()
	ring.inner_radius = 0.14
	ring.outer_radius = 0.19
	ring.rings = 24
	ring.ring_segments = 10
	var steering := MeshInstance3D.new()
	steering.mesh = ring
	steering.material_override = rubber
	steering.position = Vector3(-0.38,0.16,-0.33)
	steering.rotation.x = PI/2.0-0.25
	cabin.add_child(steering)
	box(cabin,Vector3(-0.38,0.16,-0.33),Vector3(0.29,0.04,0.04),trim)
	box(cabin,Vector3(0,0.79,0.15),Vector3(1.62,0.08,1.95),paint)
	for side in [-1.0,1.0]:
		var pillar := box(cabin,Vector3(side*0.77,0.48,-0.82),Vector3(0.08,0.66,0.09),paint)
		pillar.rotation.x = -0.12
		box(cabin,Vector3(side*0.77,-0.02,0.15),Vector3(0.10,0.35,1.9),trim)

func refresh_chunks(index: int) -> void:
	if index == active_chunk:
		return
	active_chunk = index
	for key in chunks.keys():
		if absi(int(key)-index)>RADIUS:
			chunks[key].queue_free()
			chunks.erase(key)
			supplies.erase(key)
	for i in range(index-RADIUS,index+RADIUS+1):
		if not chunks.has(i):
			make_chunk(i)

func make_chunk(index: int) -> void:
	var group := Node3D.new()
	group.position.z = -float(index)*CHUNK-CHUNK*0.5
	add_child(group)
	chunks[index] = group
	var sand := material("sand",Color("#bda17a"))
	var road := material("road",Color("#4b4b47"))
	var white := material("line",Color("#d8cfb8"))
	var gravel := material("gravel",Color("#978671"))
	var rock := material("rock",Color("#98795d"))
	var shrub := material("shrub",Color("#787653"))
	box(group,Vector3(0,-0.16,0),Vector3(430,0.26,CHUNK),sand)
	box(group,Vector3(0,-0.024,0),Vector3(10.5,0.04,CHUNK),road)
	for side in [-1.0,1.0]:
		box(group,Vector3(side*5.9,-0.028,0),Vector3(1.3,0.03,CHUNK),gravel)
		box(group,Vector3(side*4.95,0.005,0),Vector3(0.11,0.012,CHUNK),white)
	for i in range(12):
		box(group,Vector3(0,0.009,-110.0+20.0*i),Vector3(0.12,0.012,7.0),white)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8151+index*7919
	for i in range(22):
		var side: float = -1.0 if i%2==0 else 1.0
		var pos := Vector3(side*rng.randf_range(13,185),0,rng.randf_range(-116,116))
		var height: float = rng.randf_range(0.25,1.15)
		var mesh := SphereMesh.new()
		mesh.radius = height*0.7
		mesh.height = height
		mesh.radial_segments = 7
		mesh.rings = 3
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = shrub if i%3==0 else rock
		node.position = pos+Vector3.UP*height*0.3
		group.add_child(node)
	for i in range(4):
		var hill := CylinderMesh.new()
		hill.top_radius = rng.randf_range(5,17)
		hill.bottom_radius = rng.randf_range(22,45)
		hill.height = rng.randf_range(8,28)
		hill.radial_segments = 7
		hill.rings = 0
		var n := MeshInstance3D.new()
		n.mesh = hill
		n.material_override = rock
		n.position = Vector3((1.0 if i%2==0 else -1.0)*rng.randf_range(125,180),hill.height*0.42,rng.randf_range(-90,90))
		group.add_child(n)
	if posmod(index,2)==0:
		make_stop(group,index,1.0 if posmod(index,4)==0 else -1.0)

func make_stop(group: Node3D, index: int, side: float) -> void:
	var base := Node3D.new()
	base.position = Vector3(side*19.0,0,-5.0)
	group.add_child(base)
	var plaster := material("plaster",Color("#c7b598"))
	var roof := material("roof",Color("#796754"))
	var dark := material("inside",Color("#625b50"))
	var metal := material("shelf",Color("#83847b"))
	var accent := material("accent",Color("#a94e3c"))
	box(base,Vector3(0,-0.01,3.5),Vector3(15,0.05,17),material("gravel",Color("#978671")))
	box(base,Vector3(0,0.02,0),Vector3(8,0.06,6),dark)
	solid(base,Vector3(0,1.55,-3),Vector3(8,3.1,0.22),plaster)
	for s in [-1.0,1.0]:
		solid(base,Vector3(s*4,1.55,0),Vector3(0.22,3.1,6),plaster)
		solid(base,Vector3(s*2.65,1.55,3),Vector3(2.7,3.1,0.22),plaster)
	solid(base,Vector3(0,2.76,3),Vector3(2.6,0.68,0.22),plaster)
	box(base,Vector3(0,3.17,0),Vector3(8.6,0.24,6.7),roof)
	box(base,Vector3(0,2.89,3.16),Vector3(4.8,0.40,0.07),accent)
	text3d(base,Vector3(0,2.89,3.23),"ROADSIDE  /  SUPPLIES",0.012)
	for j in range(3):
		box(base,Vector3(-2.8,0.35+j*0.55,-2.35),Vector3(1.5,0.10,0.7),metal)
	for s in [-1.0,1.0]:
		box(base,Vector3(-2.8+s*0.70,0.85,-2.35),Vector3(0.06,1.7,0.68),metal)
	box(base,Vector3(2.3,0.5,-1.2),Vector3(1.9,1.0,0.7),dark)
	box(base,Vector3(2.3,1.05,-1.2),Vector3(2.0,0.10,0.8),metal)
	var marker := box(base,Vector3(0,0.34,-1.5),Vector3(0.45,0.56,0.31),material("supply",Color("#e1ab53")))
	box(marker,Vector3(0,0.31,0),Vector3(0.22,0.08,0.13),dark)
	text3d(marker,Vector3(0,0.50,0),"SUPPLY",0.009)
	if collected.has(index):
		marker.hide()
	else:
		supplies[index] = marker
	var pole := cylinder(base,Vector3(-side*8,1.7,5),0.10,3.4,metal)
	box(pole,Vector3(0,1.4,0),Vector3(1.8,0.9,0.15),accent)
	text3d(pole,Vector3(0,1.4,0.10),"STOP",0.014)

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status = Label.new()
	status.position = Vector2(20,14)
	status.add_theme_font_size_override("font_size",21)
	root.add_child(status)
	help = Label.new()
	root.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 20
	help.offset_top = -68
	help.add_theme_font_size_override("font_size",17)
	message = Label.new()
	root.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	message.offset_left = -290
	message.offset_right = 290
	message.offset_top = -125
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size",21)
	for l in [status,help,message]:
		l.add_theme_color_override("font_shadow_color",Color("#181715"))
		l.add_theme_constant_override("shadow_offset_x",2)
		l.add_theme_constant_override("shadow_offset_y",2)

func notice(value: String) -> void:
	message.text = value
	message_time = 4.0

func interact() -> void:
	if driving:
		if absf(speed)>1.0:
			notice("Stop the car before getting out.")
			return
		driving = false
		walker.position = car.position+car.global_basis.x*1.7
		walker.position.y = 0.85
		look_yaw = heading
		look_pitch = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		if walker.position.distance_to(car.position)<3.2:
			driving = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			look_pitch = 0.0
		else:
			pickup()

func pickup() -> void:
	if driving:
		notice("Get out to explore supplies.")
		return
	for key in supplies.keys():
		var node: Node3D = supplies[key]
		if is_instance_valid(node) and node.visible and walker.global_position.distance_to(node.global_position)<2.4:
			collected[key] = true
			node.hide()
			fuel = minf(100.0,fuel+38.0)
			found += 1
			notice("Supply found! Journey energy replenished.")
			return
	notice("No supplies within reach.")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: interact()
			KEY_F: pickup()
			KEY_C: chase = not chase
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_R: recover()
	if event is InputEventMouseMotion and not driving and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		look_yaw -= event.relative.x*0.003
		look_pitch = clampf(look_pitch-event.relative.y*0.003,-1.1,1.1)
	if event is InputEventMouseButton and event.pressed and not driving:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func recover() -> void:
	if driving:
		car.position.x = 0.0
	else:
		walker.position = car.position+Vector3(2,0.13,0)
	speed = 0.0
	fuel = maxf(fuel,15.0)
	notice("Roadside recovery.")

func pad_edge(id: int, button: int) -> bool:
	var now: bool = Input.is_joy_button_pressed(id,button)
	var was: bool = pressed.get(button,false)
	pressed[button] = now
	return now and not was

func _physics_process(dt: float) -> void:
	var steer_input: float = float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
	var forward_input: float = float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		var lx: float = Input.get_joy_axis(id,JOY_AXIS_LEFT_X)
		var ly: float = Input.get_joy_axis(id,JOY_AXIS_LEFT_Y)
		if absf(lx)>0.18:
			steer_input = -lx
		if driving:
			var trigger: float = Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)-Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT)
			if absf(trigger)>0.12:
				forward_input = trigger
		else:
			if absf(ly)>0.18:
				forward_input = -ly
			look_yaw -= Input.get_joy_axis(id,JOY_AXIS_RIGHT_X)*dt*1.8
			look_pitch = clampf(look_pitch-Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y)*dt*1.2,-1.1,1.1)
		if pad_edge(id,JOY_BUTTON_A):
			interact()
		if pad_edge(id,JOY_BUTTON_X):
			pickup()
		if pad_edge(id,JOY_BUTTON_Y):
			chase = not chase
	if driving:
		var target: float = forward_input*18.0 if forward_input>=0.0 else forward_input*5.0
		if fuel<=0.0:
			target = 0.0
		if Input.is_physical_key_pressed(KEY_SPACE):
			target = 0.0
		speed = move_toward(speed,target,dt*(4.0 if absf(target)>absf(speed) else 8.0))
		heading += steer_input*dt*0.85*clampf(absf(speed)/3.0,0.0,1.0)*(1.0 if speed>=0.0 else -1.0)
		car.rotation.y = heading
		var old := car.position
		car.velocity = -car.global_basis.z*speed
		car.move_and_slide()
		car.position.y = 0.72
		car.position.x = clampf(car.position.x,-100.0,100.0)
		var moved: float = car.position.distance_to(old)
		distance += moved
		fuel = maxf(0.0,fuel-moved*0.028)
		if car.get_slide_collision_count()>0:
			speed *= 0.75
		for w in wheel_nodes:
			w.rotation.x -= speed*dt/0.33
	else:
		if Input.is_physical_key_pressed(KEY_LEFT):
			look_yaw += dt*1.7
		if Input.is_physical_key_pressed(KEY_RIGHT):
			look_yaw -= dt*1.7
		var basis_y := Basis(Vector3.UP,look_yaw)
		var input := Vector3(-steer_input,0,-forward_input).limit_length(1.0)
		walker.velocity = basis_y*input*3.6
		walker.move_and_slide()
		walker.position.y = 0.85
		walker.position.x = clampf(walker.position.x,-100.0,100.0)
	var pos: Vector3 = car.position if driving else walker.position
	refresh_chunks(floori(-pos.z/CHUNK))
	clock = fposmod(clock+dt*0.025,24.0)
	update_view()

func update_view() -> void:
	exterior.visible = not driving or chase
	cabin.visible = driving and not chase
	if driving:
		if chase:
			camera.position = car.to_global(Vector3(0,2.3,5.7))
			camera.look_at(car.position+Vector3.UP*0.25)
		else:
			camera.position = car.to_global(Vector3(-0.38,0.57,0.23))
			camera.rotation = Vector3(-0.035,heading,0.0)
	else:
		camera.position = walker.position+Vector3.UP*0.65
		camera.rotation = Vector3(look_pitch,look_yaw,0.0)

func _process(dt: float) -> void:
	var daylight: float = clampf(sin((clock-6.0)/24.0*TAU)*0.85+0.30,0.12,1.0)
	sun.light_energy = daylight*1.15
	sun.rotation_degrees.x = -20.0-daylight*42.0
	environment.ambient_light_energy = 0.28+daylight*0.48
	environment.background_color = Color("#30394b").lerp(Color("#b4d1df"),daylight)
	environment.fog_light_color = environment.background_color
	message_time = maxf(0.0,message_time-dt)
	message.visible = message_time>0.0
	status.text = "DESERT MILES  /  v0.1.0\n%03d  JOURNEY SPEED     %03d%% FUEL\n%.2f km   |   %02d:%02d   |   SUPPLIES %d" % [roundi(absf(speed)*2.2) if driving else 0,roundi(fuel),distance/1000.0,int(clock),int(fposmod(clock,1.0)*60.0),found]
	help.text = "W/S travel   A/D steer   E exit   C camera   R recover\nController: RT/LT travel   A interact   Y camera" if driving else "WASD walk   Mouse look   E enter/interact   F supplies\nEsc releases mouse   Controller: sticks / A / X"
