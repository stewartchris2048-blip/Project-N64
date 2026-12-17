extends Node3D
const DRIVER = preload("res://driver.gd")
var road_half: float = 3.5
var drift_track: bool = false
var drift_label: Label
var path_points: Array[Vector3] = []
var car: RigidBody3D
var chase: Camera3D
var cockpit: Camera3D
var wheel: Node3D
var interior: Node3D
var speed_label: Label
var mode_label: Label
var cockpit_mode: bool = false
var pad_last: bool = false
var reset_last: bool = false
var garage_last: bool = false
var lap_label: Label
var lap_start: float = 0.0
var lap_count: int = 0
var checkpoint: bool = false
var last_segment: int = 0
var time_elapsed: float = 0.0
var track_length: float = 0.0

func material(color: Color, unlit: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if unlit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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

func solid_box(pos: Vector3, size: Vector3, m: Material, grass: bool = false, yaw: float = 0.0) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = yaw
	add_child(b)
	box(b,Vector3.ZERO,size,m)
	var sh := BoxShape3D.new()
	sh.size = size
	var col := CollisionShape3D.new()
	col.shape = sh
	b.add_child(col)
	if grass:
		b.set_meta("grass",true)
		b.collision_layer = 2

func _ready() -> void:
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		garage_last = Input.is_joy_button_pressed(pads[0],JOY_BUTTON_START)
	drift_track = true
	get_tree().set_meta("drift_mode",true)
	road_half = 4.0
	build_environment()
	build_track()
	car = DRIVER.new()
	var direction: Vector3 = (path_points[1]-path_points[0]).normalized()
	car.position = path_points[0]+Vector3.UP*(0.49 if get_tree().get_meta("drift_mode",false) else 0.54)
	car.rotation.y = atan2(-direction.x,-direction.z)
	add_child(car)
	build_cameras()
	build_hud()

func build_environment() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#91b5d0")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#dce8f2")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_light_color = Color("#91b5d0")
	e.fog_density = 0.0035
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.light_color = Color("#fff2d2")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 85.0
	add_child(sun)
	var grass := material(Color("#6e8a50"))
	grass.albedo_texture = surface_texture(Color("#a2ad87"),0.28)
	grass.uv1_triplanar = true
	grass.uv1_scale = Vector3(0.45,0.45,0.45)
	solid_box(Vector3(0,-0.55,0),Vector3(750,1,750),grass,true)

func surface_texture(base: Color, strength: float) -> ImageTexture:
	var img := Image.create(128,128,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201
	for y in range(128):
		for x in range(128):
			var shade: float = rng.randf_range(-strength,strength)
			img.set_pixel(x,y,Color(clampf(base.r+shade,0.0,1.0),clampf(base.g+shade,0.0,1.0),clampf(base.b+shade,0.0,1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func sample_track() -> void:
	# Closed Catmull-Rom loop: long main straight, sweeping turns, hairpin and esses.
	var anchors: Array[Vector3] = [
		Vector3(-48,0,125),Vector3(-48,0,-5),Vector3(-48,0,-110),
		Vector3(-15,0,-165),Vector3(65,0,-155),Vector3(110,0,-95),
		Vector3(77,0,-40),Vector3(24,0,-20),Vector3(37,0,35),
		Vector3(105,0,64),Vector3(125,0,132),Vector3(65,0,180),
		Vector3(-13,0,175)]
	if drift_track:
		# Closed purpose-built layout: long entry, linked S curves, wide sweepers
		# and a rounded hairpin; all dimensions are metres.
		anchors = [
			Vector3(-72,0,62),Vector3(-72,0,4),Vector3(-65,0,-44),
			Vector3(-37,0,-78),Vector3(5,0,-80),Vector3(34,0,-54),
			Vector3(24,0,-19),Vector3(44,0,9),Vector3(79,0,-6),
			Vector3(111,0,9),Vector3(122,0,46),Vector3(95,0,82),
			Vector3(48,0,91),Vector3(10,0,67),Vector3(-30,0,89)]
	for i in range(anchors.size()):
		var a: Vector3 = anchors[posmod(i-1,anchors.size())]
		var b: Vector3 = anchors[i]
		var c: Vector3 = anchors[(i+1)%anchors.size()]
		var d: Vector3 = anchors[(i+2)%anchors.size()]
		var steps: int = maxi(6,ceili(b.distance_to(c)/5.0))
		for j in range(steps):
			var t: float = float(j)/float(steps)
			var p: Vector3 = 0.5*((2.0*b)+(-a+c)*t+(2.0*a-5.0*b+4.0*c-d)*t*t+(-a+3.0*b-3.0*c+d)*t*t*t)
			path_points.append(p*(0.67 if drift_track else 0.52))
	if drift_track:
		# Smooth curvature at spline knots to keep the wide inside edge usable.
		for pass_index in range(5):
			var previous: Array[Vector3] = path_points.duplicate()
			for i in range(previous.size()):
				path_points[i] = previous[i]*0.5+(previous[posmod(i-1,previous.size())]+previous[(i+1)%previous.size()])*0.25

func side_at(i: int) -> Vector3:
	var t: Vector3 = (path_points[(i+1)%path_points.size()]-path_points[posmod(i-1,path_points.size())]).normalized()
	return t.cross(Vector3.UP).normalized()

func quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	for v in [a,c,b,a,d,c]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)

func strip(st: SurfaceTool,i: int,left: float,right: float,y: float) -> void:
	var j: int = (i+1)%path_points.size()
	var a: Vector3 = path_points[i]+side_at(i)*left+Vector3.UP*y
	var b: Vector3 = path_points[i]+side_at(i)*right+Vector3.UP*y
	var c: Vector3 = path_points[j]+side_at(j)*right+Vector3.UP*y
	var d: Vector3 = path_points[j]+side_at(j)*left+Vector3.UP*y
	quad(st,a,b,c,d)

func batch(m: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	return st

func finish(st: SurfaceTool, collision: bool = false) -> void:
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	add_child(n)
	if collision:
		n.create_trimesh_collision()

func build_track() -> void:
	sample_track()
	var asphalt := material(Color("#4b4c52"))
	asphalt.albedo_texture = surface_texture(Color("#77777a"),0.24)
	asphalt.uv1_triplanar = true
	asphalt.uv1_scale = Vector3(0.8,0.8,0.8)
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var white := material(Color("#e5e3d4"))
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	var red := material(Color("#b43e35"))
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edge := material(Color("#90928b"))
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	var road := batch(asphalt)
	var lines := batch(white)
	var red_curbs := batch(red)
	var white_curbs := batch(white)
	var shoulders := batch(edge)
	for i in range(path_points.size()):
		var j: int = (i+1)%path_points.size()
		track_length += path_points[i].distance_to(path_points[j])
		strip(road,i,-road_half,road_half,0.0)
		strip(shoulders,i,-road_half-0.35,-road_half,-0.012)
		strip(shoulders,i,road_half,road_half+0.35,-0.012)
		strip(lines,i,-road_half+0.09,-road_half+0.17,0.012)
		strip(lines,i,road_half-0.17,road_half-0.09,0.012)
		var curb: SurfaceTool = red_curbs if i%2==0 else white_curbs
		strip(curb,i,-road_half-0.24,-road_half,0.025)
		strip(curb,i,road_half,road_half+0.24,0.025)
	finish(road)
	finish(shoulders)
	finish(lines)
	finish(red_curbs)
	finish(white_curbs)
	var start: Vector3 = path_points[0]
	var dir: Vector3 = (path_points[1]-start).normalized()
	var across: Vector3 = side_at(0)
	var angle: float = atan2(-dir.x,-dir.z)
	var black := material(Color("#292e35"))
	var tile_count: int = ceili(road_half*2.0/0.8)
	var tile_width: float = road_half*2.0/float(tile_count)
	for i in range(tile_count):
		for j in range(2):
			var tile := box(self,start+across*(-road_half+(float(i)+0.5)*tile_width)+dir*(float(j)*0.75)+Vector3.UP*0.025,Vector3(tile_width,0.03,0.75),white if (i+j)%2==0 else black)
			tile.rotation.y = angle
	if drift_track:
		build_drift_scenery()
	else:
		build_scenery()

func build_drift_scenery() -> void:
	var orange := material(Color("#e67d37"))
	var white := material(Color("#eae5d9"))
	var rubber := material(Color("#303238"))
	var concrete := material(Color("#8c9091"))
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = 0.38
	tire_mesh.bottom_radius = 0.38
	tire_mesh.height = 0.23
	tire_mesh.radial_segments = 24
	tire_mesh.rings = 0
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.035
	cone_mesh.bottom_radius = 0.16
	cone_mesh.height = 0.37
	cone_mesh.radial_segments = 20
	for i in range(0,path_points.size(),4):
		var p: Vector3 = path_points[i]
		var side: Vector3 = side_at(i)
		for s in [-1.0,1.0]:
			var cone := MeshInstance3D.new()
			cone.mesh = cone_mesh
			cone.material_override = orange
			cone.position = p+side*s*(road_half+0.22)+Vector3.UP*0.19
			add_child(cone)
		# Outer visual tire stacks, leaving generous unobstructed run-off.
		if i%12==0:
			var p_outer: Vector3 = p+side*(road_half+3.0)
			if not on_asphalt(p_outer):
				for layer in range(2):
					var tire := MeshInstance3D.new()
					tire.mesh = tire_mesh
					tire.material_override = rubber
					tire.position = p_outer+Vector3.UP*(0.115+0.23*layer)
					add_child(tire)
	# Paddock and timing tower outside the driving surface.
	for i in range(3):
		var p: Vector3 = path_points[0]+(path_points[1]-path_points[0]).normalized()*(7.0+float(i)*9.0)-side_at(0)*(road_half+8.0)
		box(self,p+Vector3.UP*1.65,Vector3(7,3.3,8),concrete)
		box(self,p+Vector3.UP*3.4,Vector3(7.6,0.2,8.6),rubber)
		for j in range(3):
			box(self,p+Vector3(3.51,1.7,-2.5+float(j)*2.5),Vector3(0.04,1.9,1.8),rubber)
			for k in range(4):
				box(self,p+Vector3(3.54,1.03+float(k)*0.42,-2.5+float(j)*2.5),Vector3(0.025,0.035,1.8),concrete)
	var start: Vector3 = path_points[0]
	var side: Vector3 = side_at(0)
	for s in [-1.0,1.0]:
		box(self,start+side*s*(road_half+1.2)+Vector3.UP*2.5,Vector3(0.35,5,0.35),white)
	box(self,start+Vector3.UP*5.0,Vector3(2.0*(road_half+1.2)+0.4,0.7,0.4),rubber)

func build_scenery() -> void:
	var rail := material(Color("#a7afb6"))
	var post := material(Color("#525a62"))
	var green := material(Color("#31583c"))
	var bark := material(Color("#64523d"))
	var building := material(Color("#b3b4a6"))
	var roof := material(Color("#535b68"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6408
	# Roadside barriers at selected bends; frequent posts provide optical flow.
	for i in range(0,path_points.size(),3):
		var side: Vector3 = side_at(i)
		var p: Vector3 = path_points[i]
		var next: Vector3 = path_points[(i+1)%path_points.size()]
		var dir: Vector3 = (next-p).normalized()
		var yaw: float = atan2(-dir.x,-dir.z)
		for sign_side in [-1.0,1.0]:
			var marker: Vector3 = p+side*sign_side*(road_half+0.9)
			box(self,marker+Vector3.UP*0.44,Vector3(0.17,0.88,0.17),post)
			box(self,marker+Vector3.UP*0.79,Vector3(0.22,0.17,0.22),rail)
		if i>35 and i<90:
			var n := box(self,p+side*(road_half+1.1)+Vector3.UP*0.53,Vector3(0.18,0.52,3.0),rail)
			n.rotation.y = yaw
	for i in range(95):
		var index: int = rng.randi_range(0,path_points.size()-1)
		var p: Vector3 = path_points[index]+side_at(index)*rng.randf_range(road_half+4.0,road_half+14.0)*(1.0 if i%2==0 else -1.0)
		var near_road: bool = false
		for q in path_points:
			if q.distance_to(p)<road_half+3.0:
				near_road = true
				break
		if near_road:
			continue
		var height: float = rng.randf_range(3.0,6.5)
		box(self,p+Vector3.UP*height*0.23,Vector3(0.32,height*0.46,0.32),bark)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.15
		cone.bottom_radius = height*0.32
		cone.height = height*0.78
		cone.radial_segments = 5
		cone.rings = 0
		var leaf := MeshInstance3D.new()
		leaf.mesh = cone
		leaf.material_override = green
		leaf.position = p+Vector3.UP*height*0.65
		add_child(leaf)
	for i in range(4):
		var p: Vector3 = path_points[0]+(path_points[1]-path_points[0]).normalized()*(6.0+float(i)*9.0)-side_at(0)*(road_half+7.0)
		box(self,p+Vector3.UP*1.8,Vector3(6,3.6,8),building)
		box(self,p+Vector3.UP*3.7,Vector3(6.6,0.25,8.6),roof)
		for j in range(3):
			box(self,p+Vector3(3.02,1.8,-2.5+float(j)*2.5),Vector3(0.04,1.1,1.8),roof)
	# Tall start gantry and painted banner.
	var p: Vector3 = path_points[0]
	var side: Vector3 = side_at(0)
	for s in [-1.0,1.0]:
		box(self,p+side*s*(road_half+1.3)+Vector3.UP*3.0,Vector3(0.45,6,0.45),rail)
	box(self,p+Vector3.UP*5.8,Vector3(2.0*(road_half+1.3)+0.4,1.0,0.5),roof)

func build_cameras() -> void:
	chase = Camera3D.new()
	chase.fov = 72.0
	chase.near = 0.08
	chase.far = 350.0
	add_child(chase)
	chase.global_position = car.to_global(Vector3(0,2.0,5.8))
	chase.look_at(car.global_position+Vector3.UP*0.3,Vector3.UP)
	chase.make_current()
	# Cockpit belongs to the sprung chassis, so actual suspension pitch and roll are visible.
	interior = Node3D.new()
	car.add_child(interior)
	var dash := material(Color("#24272b"))
	var trim := material(Color("#40434a"))
	var rim := material(Color("#151719"))
	var instrument := material(Color("#dedbd0"),true)
	box(interior,Vector3(0,0.26,-1.65),Vector3(1.48,0.055,1.18),material(Color("#eee9dd") if car.get("drift_mode") else Color("#245bb4")))
	box(interior,Vector3(0,0.31,-0.90),Vector3(1.49,0.19,0.60),dash)
	box(interior,Vector3(0.34,0.44,-0.77),Vector3(0.57,0.19,0.21),rim)
	box(interior,Vector3(0.34,0.44,-0.64),Vector3(0.48,0.135,0.025),trim)
	for i in range(3):
		var x: float = 0.19+float(i)*0.15
		var dial := CylinderMesh.new()
		dial.top_radius = 0.052
		dial.bottom_radius = 0.052
		dial.height = 0.009
		dial.radial_segments = 32
		var n := MeshInstance3D.new()
		n.mesh = dial
		n.material_override = instrument
		n.rotation.x = PI/2
		n.position = Vector3(x,0.445,-0.621)
		interior.add_child(n)
		box(interior,Vector3(x,0.447,-0.612),Vector3(0.006,0.068,0.004),rim).rotation.z = -0.55
	box(interior,Vector3(0,0.23,-0.64),Vector3(0.25,0.35,0.25),trim)
	box(interior,Vector3(0,0.39,-0.49),Vector3(0.17,0.15,0.21),dash)
	for s in [-1.0,1.0]:
		box(interior,Vector3(s*0.72,0.12,0.02),Vector3(0.12,0.57,1.70),dash)
		box(interior,Vector3(s*0.70,0.40,0.02),Vector3(0.12,0.07,1.70),trim)
		box(interior,Vector3(s*0.69,0.61,0.66),Vector3(0.10,0.49,0.14),trim)
		var pillar := box(interior,Vector3(s*0.64,0.58,-0.79),Vector3(0.075,0.72,0.09),trim)
		pillar.rotation.x = 0.64
		pillar.rotation.z = s*0.16
	box(interior,Vector3(0,0.85,0.20),Vector3(1.42,0.065,1.45),trim)
	box(interior,Vector3(0,0.75,-0.65),Vector3(0.24,0.08,0.04),trim)
	box(interior,Vector3(0,-0.20,0.02),Vector3(1.45,0.10,2.1),dash)
	box(interior,Vector3(0,0.22,0.94),Vector3(1.42,0.78,0.12),dash)
	# Close the footwell with an opaque firewall and kick panels.
	box(interior,Vector3(0,0.035,-0.98),Vector3(1.48,0.54,0.10),dash)
	for s in [-1.0,1.0]:
		box(interior,Vector3(s*0.70,0.035,-0.65),Vector3(0.12,0.50,0.68),dash)
	box(interior,Vector3(0,-0.20,-0.78),Vector3(1.48,0.10,0.65),dash)
	# Right-hand-drive 3-spoke steering wheel, no hands.
	wheel = Node3D.new()
	wheel.position = Vector3(0.34,0.32,-0.43)
	wheel.rotation.x = -0.23
	interior.add_child(wheel)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.145
	torus.outer_radius = 0.185
	torus.rings = 32
	torus.ring_segments = 16
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.rotation.x = PI/2
	ring.material_override = rim
	wheel.add_child(ring)
	for a in [0.0,TAU/3.0,TAU*2.0/3.0]:
		var spoke := box(wheel,Vector3(sin(a)*0.08,cos(a)*0.08,0),Vector3(0.038,0.16,0.028),trim)
		spoke.rotation.z = -a
	box(wheel,Vector3.ZERO,Vector3(0.13,0.10,0.045),rim)
	cockpit = Camera3D.new()
	cockpit.position = Vector3(0.34,0.65,0.10)
	cockpit.rotation.x = -0.055
	cockpit.fov = 78.0
	cockpit.near = 0.035
	cockpit.far = 350.0
	car.add_child(cockpit)
	interior.visible = false

func label(parent: Node, pos: Vector2, text_value: String, font: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.text = text_value
	l.add_theme_font_size_override("font_size",font)
	l.add_theme_color_override("font_color",Color("#fff4dc"))
	l.add_theme_color_override("font_shadow_color",Color("#10131a"))
	l.add_theme_constant_override("shadow_offset_x",1)
	l.add_theme_constant_override("shadow_offset_y",1)
	parent.add_child(l)
	return l

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	label(layer,Vector2(7,4),"SWITCHBACK PARK / V0.2.0" if drift_track else "COASTAL CIRCUIT / V0.2.0",10)
	if car.get("drift_mode"):
		drift_label = label(layer,Vector2(7,30),"ANGLE 00",10)
	lap_label = label(layer,Vector2(7,17),"LAP 1",11)
	mode_label = label(layer,Vector2(242,4),"CHASE",10)
	speed_label = label(layer,Vector2(224,197),"000 MPH",20)
	label(layer,Vector2(7,226),"WASD  SPACE drift  C view  R reset  G garage",9)
	var layout := func():
		var viewport_size: Vector2 = get_viewport().get_visible_rect().size
		var ui_scale: float = minf(viewport_size.x/320.0,viewport_size.y/240.0)
		layer.scale = Vector2.ONE*ui_scale
		var logical: Vector2 = viewport_size/ui_scale
		for child in layer.get_children():
			if not child.has_meta("original_position"):
				child.set_meta("original_position",child.position)
			var original: Vector2 = child.get_meta("original_position")
			child.position = original
			if original.x >= 224.0:
				child.position.x += logical.x-320.0
			if original.y >= 197.0:
				child.position.y += logical.y-240.0
	get_viewport().size_changed.connect(layout)
	layout.call()

func toggle_camera() -> void:
	cockpit_mode = not cockpit_mode
	interior.visible = cockpit_mode
	# Opaque exterior cabin is hidden for the cockpit view; interior supplies its own geometry.
	car.get("model").visible = not cockpit_mode
	for pivot in car.get("wheel_pivots"):
		pivot.visible = not cockpit_mode
	if cockpit_mode:
		cockpit.make_current()
	else:
		chase.make_current()
	mode_label.text = "COCKPIT" if cockpit_mode else "CHASE"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C: toggle_camera()
			KEY_R: car.call("reset_car")
			KEY_G: get_tree().change_scene_to_file("res://showroom.tscn")

func _process(delta: float) -> void:
	if car == null:
		return
	var speed: float = car.linear_velocity.length()
	if drift_label!=null:
		var lateral: float = car.linear_velocity.dot(car.global_basis.x)
		var longitudinal: float = car.linear_velocity.dot(-car.global_basis.z)
		var angle_deg: float = rad_to_deg(atan2(absf(lateral),maxf(absf(longitudinal),0.5)))
		var arcade: float = float(car.get("drift_factor"))
		drift_label.text = "SLIDE %02d%%%s" % [roundi(arcade*100.0),"  HB" if car.get("handbrake") else ""]
	var steer: float = car.get("steer")
	wheel.rotation.z = lerpf(wheel.rotation.z,steer*2.4,1.0-exp(-12.0*delta))
	var upright_forward: Vector3 = -car.global_basis.z
	upright_forward.y = 0.0
	if upright_forward.length_squared()<0.001:
		upright_forward = Vector3.FORWARD
	upright_forward = upright_forward.normalized()
	var cam_dir: Vector3 = upright_forward
	var flat_vel := Vector3(car.linear_velocity.x,0.0,car.linear_velocity.z)
	if flat_vel.length()>2.0 and flat_vel.dot(upright_forward)>0.0:
		cam_dir = upright_forward.slerp(flat_vel.normalized(),float(car.get("drift_factor"))*0.45).normalized()
	var target: Vector3 = car.global_position-cam_dir*(5.5+speed*0.025)+Vector3.UP*(1.85+speed*0.005)
	chase.global_position = chase.global_position.lerp(target,1.0-exp(-7.0*delta))
	chase.look_at(car.global_position+cam_dir*2.0+Vector3.UP*0.35,Vector3.UP)
	chase.fov = lerpf(72.0,86.0,clampf(speed/65.0,0.0,1.0))
	cockpit.fov = lerpf(78.0,86.0,clampf(speed/65.0,0.0,1.0))
	speed_label.text = "%03d MPH" % roundi(speed*2.236936)
	time_elapsed += delta
	var nearest: int = 0
	var best: float = INF
	for i in range(path_points.size()):
		var d: float = car.global_position.distance_squared_to(path_points[i])
		if d<best:
			best = d
			nearest = i
	if nearest>path_points.size()/2 and nearest<path_points.size()*0.8 and best<pow(road_half+1.0,2.0):
		checkpoint = true
	if checkpoint and last_segment>path_points.size()*0.85 and nearest<path_points.size()*0.10 and best<pow(road_half+1.0,2.0):
		lap_count += 1
		checkpoint = false
		lap_start = time_elapsed
	last_segment = nearest
	lap_label.text = "LAP %d   %05.1f" % [lap_count+1,time_elapsed-lap_start]
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		var held: bool = Input.is_joy_button_pressed(id,JOY_BUTTON_Y)
		var reset: bool = Input.is_joy_button_pressed(id,JOY_BUTTON_B)
		if held and not pad_last:
			toggle_camera()
		if reset and not reset_last:
			car.call("reset_car")
		pad_last = held
		reset_last = reset
		var garage: bool = Input.is_joy_button_pressed(id,JOY_BUTTON_START)
		if garage and not garage_last:
			get_tree().change_scene_to_file("res://showroom.tscn")
		garage_last = garage

func on_asphalt(point: Vector3) -> bool:
	point.y = 0.0
	for i in range(path_points.size()):
		var a: Vector3 = path_points[i]
		var b: Vector3 = path_points[(i+1)%path_points.size()]
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(point,a,b)
		if closest.distance_squared_to(point)<pow(road_half+0.24,2.0):
			return true
	return false
