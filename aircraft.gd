extends Node3D
# Lightweight fictionalized C172-style aircraft for an arcade flight game.
const GROUND_HEIGHT: float = 1.10
var velocity := Vector3.ZERO
var loop_arcade_world: bool = false
# Stylized weather state and game feel; not an aerodynamic or training model.
var weather_clock: float = 0.0
var wind_drift := Vector3.ZERO
var wind_activity: float = 0.0
var air_resistance: float = 0.0
var throttle: float = 0.0
var pitch: float = 0.0
var bank: float = 0.0
var roll_rate: float = 0.0
var pitch_rate: float = 0.0
var yaw_rate: float = 0.0
var total_pitch: float = 0.0
var total_roll: float = 0.0
var heading: float = 0.0
var flap_index: int = 0
var on_ground: bool = true
var stalled: bool = false
var brake: bool = false
var propeller: Node3D
var aileron_l: Node3D
var aileron_r: Node3D
var elevator: Node3D
var rudder: Node3D
var flaps: Array[Node3D] = []
var exterior: Node3D
var test_controls: Dictionary = {}
# Fictional game handling profiles; not aircraft training data.
var aircraft_name: String = "C172"
var is_jet: bool = false
var ground_height: float = GROUND_HEIGHT
var chase_distance: float = 12.0
var chase_height: float = 3.5
var game_mass: float = 1050.0
var game_wing: float = 16.2
var game_thrust: float = 3350.0
var game_speed_scale: float = 105.0
var game_drag_scale: float = 1.0
var game_control_speed: float = 30.0
var game_roll: float = 1.45
var game_pitch: float = 0.70
var gear_down: bool = true
var gear_extension: float = 1.0
var spoilers: bool = false
var engine_level: float = 0.0
var engine_audio: AudioStreamPlayer
var ground_roll: float = 105.0
var ground_braking: float = 3500.0
# Shared arcade contact solver; damage is a fictional gameplay state.
const SURFACE_Y: float = 0.075
const CONTACT_SKIN: float = 0.025
var contact_meshes: Array[MeshInstance3D] = []
var contact_bounds: Array[AABB] = []
var contact_vertices: Array[PackedVector3Array] = []
var rear_wheels: Array[int] = []
var damage: float = 0.0
var disabled: bool = false
var damage_spin := Vector3.ZERO
var contact_flash: float = 0.0
var landing_assist_time: float = 0.0
var cosmetic_debris: Array[Dictionary] = []
var scuff_materials: Array[StandardMaterial3D] = []
var original_colors: Array[Color] = []
var last_clearance: float = 0.0
const WRECK_EFFECT = preload("res://wreck_effect.gd")
var wreck: Node3D
var wreck_variant: int = 0
# Only the explicit offline baking tool enables this. Normal play loads saved scenes.
var bake_model_only: bool = false
var loaded_model_path: String = ""

func gather_contact_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh!=null:
			contact_meshes.append(mesh_node)
			contact_bounds.append(mesh_node.mesh.get_aabb())
			var vertices := PackedVector3Array()
			for surface in range(mesh_node.mesh.get_surface_count()):
				var arrays: Array = mesh_node.mesh.surface_get_arrays(surface)
				if arrays[Mesh.ARRAY_VERTEX]!=null:
					vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
			contact_vertices.append(vertices)
			if mesh_node.has_meta("rear_wheel"):
				rear_wheels.append(contact_meshes.size()-1)
			if mesh_node.material_override is StandardMaterial3D:
				var m := mesh_node.material_override as StandardMaterial3D
				if not scuff_materials.has(m):
					scuff_materials.append(m)
					original_colors.append(m.albedo_color)
	for child in node.get_children():
		gather_contact_meshes(child)

func active_contact(node: Node3D) -> bool:
	# Exterior can be hidden by the cockpit camera, but still has physical bounds.
	var current: Node3D = node
	while current!=null and current!=exterior:
		if not current.visible:
			return false
		current = current.get_parent() as Node3D
	return true

func bounds_low(index: int) -> float:
	var tr: Transform3D = contact_meshes[index].global_transform
	var bounds: AABB = contact_bounds[index]
	var center: Vector3 = tr*bounds.get_center()
	var half: Vector3 = bounds.size*0.5
	return center.y-absf(tr.basis.x.y)*half.x-absf(tr.basis.y.y)*half.y-absf(tr.basis.z.y)*half.z

func actual_mesh_low(index: int) -> float:
	var tr: Transform3D = contact_meshes[index].global_transform
	var axis := Vector3(tr.basis.x.y,tr.basis.y.y,tr.basis.z.y)
	var minimum: float = INF
	for point in contact_vertices[index]:
		minimum = minf(minimum,axis.dot(point))
	return minimum+tr.origin.y if minimum!=INF else bounds_low(index)

func lowest_surface() -> float:
	var low: float = INF
	for i in range(contact_meshes.size()):
		var node: MeshInstance3D = contact_meshes[i]
		if not is_instance_valid(node) or not active_contact(node):
			continue
		if bounds_low(i)<low:
			low = minf(low,actual_mesh_low(i))
	return low if low!=INF else global_position.y-ground_height

func rear_wheel_surface() -> float:
	var low: float = INF
	for i in rear_wheels:
		if active_contact(contact_meshes[i]):
			low = minf(low,actual_mesh_low(i))
	return low

# Visual support pose, based on game model geometry rather than real aircraft data.
func fit_ground_pose() -> void:
	if disabled or rear_wheels.is_empty() or (is_jet and gear_extension<0.95):
		return
	if pitch>0.0 and rear_wheel_surface()-lowest_surface()>0.045:
		var lo: float = 0.0
		var hi: float = pitch
		for i in range(7):
			pitch = (lo+hi)*0.5
			update_basis()
			if rear_wheel_surface()-lowest_surface()>0.045:
				hi = pitch
			else:
				lo = pitch
		pitch = lo
		update_basis()
	global_position.y += CONTACT_SKIN-clearance()

func clearance() -> float:
	if is_instance_valid(wreck):
		return float(wreck.call("clearance"))
	return lowest_surface()-SURFACE_Y

func correct_ground_penetration() -> float:
	var gap: float = clearance()
	if gap<CONTACT_SKIN:
		global_position.y += CONTACT_SKIN-gap
	return gap

func sync_aircraft_visuals(_delta: float) -> void:
	pass

func update_damage_appearance() -> void:
	for i in range(scuff_materials.size()):
		scuff_materials[i].albedo_color = original_colors[i].lerp(Color("#66676a"),damage*0.42)

func clear_debris() -> void:
	if is_instance_valid(wreck):
		wreck.free()
		wreck = null
	if is_instance_valid(exterior):
		exterior.visible = true
	for item in cosmetic_debris:
		var node: Node3D = item["node"]
		if is_instance_valid(node):
			node.free()
	cosmetic_debris.clear()

func spawn_cosmetic_debris() -> void:
	if is_instance_valid(wreck):
		return
	var sources: Array[MeshInstance3D] = []
	for mesh_node in contact_meshes:
		if is_instance_valid(mesh_node) and active_contact(mesh_node):
			sources.append(mesh_node)
	wreck_variant += 1
	wreck = WRECK_EFFECT.new()
	add_child(wreck)
	wreck.top_level = true
	wreck.global_transform = Transform3D.IDENTITY
	var span: float = 34.5 if aircraft_name=="737-800" else (15.1 if is_jet else 10.9)
	var length: float = 36.2 if aircraft_name=="737-800" else (15.8 if is_jet else 5.15)
	wreck.call("begin",self,sources,span,length,velocity,wreck_variant)
	exterior.visible = false

func update_debris(delta: float) -> void:
	if is_instance_valid(wreck):
		wreck.call("step",delta)

func register_contact(severity: float) -> void:
	contact_flash = maxf(contact_flash,0.35)
	damage = clampf(damage+severity,0.0,1.0)
	update_damage_appearance()
	if damage>=0.75 and not disabled:
		disabled = true
		throttle = 0.0
		engine_level = 0.0
		damage_spin = Vector3(pitch_rate,0.0,roll_rate)
		spawn_cosmetic_debris()

func solve_ground(was_grounded: bool, delta: float) -> void:
	# Every pose is projected above the ground using transformed mesh bounds.
	# This also catches a complete crossing between physics frames.
	# Above every model's decorative bounds, skip costly exact vertex contact tests.
	if not was_grounded and global_position.y>160.0:
		on_ground = false
		last_clearance = maxf(0.0,global_position.y-ground_height)
		return
	var gap: float = clearance()
	if gap<=CONTACT_SKIN or (was_grounded and velocity.y<=0.0):
		var incoming: float = maxf(-velocity.y,0.0)
		global_position.y += CONTACT_SKIN-gap
		# Non-upright contact ends the arcade flight without replacing the visual pose.
		# Do not rebuild the orientation from ground-mode Euler angles.
		if basis.y.dot(Vector3.UP)<=0.85:
			disabled = true
			on_ground = true
			throttle = 0.0
			velocity = Vector3.ZERO
			roll_rate = 0.0
			pitch_rate = 0.0
			yaw_rate = 0.0
			last_clearance = clearance()
			return
		var awkward: float = 1.0-clampf(basis.y.dot(Vector3.UP),0.0,1.0)
		var gear_penalty: float = 1.0-gear_extension if is_jet else 0.0
		if not was_grounded:
			# Forgiving game landing assist: settle an upright, gear-down visual model.
			# This is a gameplay rule, not a physical landing envelope.
			var assisted: bool = (not is_jet or gear_extension>=0.95) and basis.y.dot(Vector3.UP)>0.85
			if assisted:
				landing_assist_time = 0.35
			# Stylized game damage, independent of any real aircraft limits.
			var severity: float = clampf(incoming*0.045+awkward*0.55+gear_penalty*0.25-0.09,0.0,1.0)
			if not assisted and severity>0.015:
				register_contact(severity)
			if disabled:
				last_clearance = clearance()
				return
			# Arcade contacts settle on the floor rather than repeatedly bouncing.
			velocity.y = 0.0
			# Preserve horizontal game motion at transition. Ground drag acts over time.
		else:
			velocity.y = maxf(velocity.y,0.0)
		on_ground = velocity.y<0.65
		if on_ground:
			velocity.y = 0.0
			if not disabled:
				# Gentle contacts recover to a supported attitude, not a snap through the floor.
				bank = move_toward(bank,0.0,delta*1.8)
				# Maintain the selected takeoff attitude while supported.
				pitch = clampf(pitch,-0.08,deg_to_rad(12.0))
				update_basis()
				if rear_wheels.is_empty() or (is_jet and gear_extension<0.95):
					correct_ground_penetration()
				else:
					fit_ground_pose()
	else:
		on_ground = false
	last_clearance = clearance()

func damaged_motion(delta: float) -> void:
	throttle = 0.0
	engine_level = 0.0
	velocity = Vector3.ZERO
	on_ground = true
	if engine_audio!=null:
		engine_audio.volume_db = lerpf(engine_audio.volume_db,-45.0,delta*2.0)
	if is_instance_valid(wreck):
		update_debris(delta)
		global_position = wreck.get("focus")
		velocity = wreck.get("visual_velocity")
		last_clearance = clearance()

func toggle_gear() -> void:
	if is_jet and not on_ground:
		gear_down = not gear_down

func toggle_spoilers() -> void:
	if is_jet:
		spoilers = not spoilers

func create_engine_audio() -> void:
	# Original synthetic loop, no external sound assets.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = 22050
	var bytes := PackedByteArray()
	bytes.resize(44100)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 if is_jet else 64
	var filtered: float = 0.0
	for i in range(22050):
		var t: float = float(i)/22050.0
		filtered = lerpf(filtered,rng.randf_range(-1.0,1.0),0.14)
		var wave: float = (sin(TAU*t*82.0)*0.15+sin(TAU*t*164.0)*0.07+filtered*0.60) if is_jet else (sin(TAU*t*36.0)*0.44+sin(TAU*t*72.0)*0.19+filtered*0.16)
		bytes.encode_s16(i*2,roundi(wave*15000.0))
	wav.data = bytes
	engine_audio = AudioStreamPlayer.new()
	engine_audio.stream = wav
	engine_audio.volume_db = -32.0
	add_child(engine_audio)
	engine_audio.play()


func material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.36
	m.metallic_specular = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	n.name = "Panel"
	parent.add_child(n,true)
	return n

func shape(parent: Node3D, points: PackedVector3Array, faces: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	var center := Vector3.ZERO
	for v in points:
		center += v
	center /= float(points.size())
	for face in faces:
		for i in range(1,face.size()-1):
			var a: Vector3 = points[face[0]]
			var b: Vector3 = points[face[i]]
			var c: Vector3 = points[face[i+1]]
			st.add_vertex(a)
			if (b-a).cross(c-a).dot((a+b+c)/3.0-center)>0.0:
				st.add_vertex(c)
				st.add_vertex(b)
			else:
				st.add_vertex(b)
				st.add_vertex(c)
	st.generate_normals()
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.name = "ShapedMesh"
	parent.add_child(n,true)

func loft(parent: Node3D, sections: Array, m: Material) -> void:
	var points := PackedVector3Array()
	var faces: Array = []
	const SIDES: int = 56
	for section in sections:
		for i in range(SIDES):
			var a: float = TAU*float(i)/float(SIDES)
			points.append(Vector3(cos(a)*float(section[1]),float(section[3])+sin(a)*float(section[2]),float(section[0])))
	for s in range(sections.size()-1):
		for i in range(SIDES):
			var j: int = (i+1)%SIDES
			faces.append([s*SIDES+i,s*SIDES+j,(s+1)*SIDES+j,(s+1)*SIDES+i])
	var front: Array = []
	var rear: Array = []
	for i in range(SIDES):
		front.append(SIDES-1-i)
		rear.append((sections.size()-1)*SIDES+i)
	faces.append(front)
	faces.append(rear)
	shape(parent,points,faces,m)
	var section_node: Node = parent.get_child(parent.get_child_count()-1)
	section_node.name = "Fuselage" if parent==exterior and parent.get_child_count()==1 else "CurvedSection_%03d" % parent.get_child_count()

func wing(parent: Node3D, side: float, root_x: float, tip_x: float, root_z: float, tip_z: float, root_chord: float, tip_chord: float, y: float, thickness: float, m: Material, cuts: Array = []) -> void:
	# Artwork cutouts: subdivide the span at each moving panel's edges.
	# The solid wing ends before the hinge only in those spans.
	if cuts.is_empty():
		wing_piece(parent,side,root_x,tip_x,root_z,tip_z,root_chord,tip_chord,y,thickness,m,y+0.05)
		return
	var stations: Array[float] = [root_x,tip_x]
	for cut in cuts:
		stations.append(clampf(float(cut[0]),root_x,tip_x))
		stations.append(clampf(float(cut[1]),root_x,tip_x))
	stations.sort()
	for i in range(stations.size()-1):
		var x0: float = stations[i]
		var x1: float = stations[i+1]
		if x1-x0<0.001:
			continue
		var fraction: float = 1.0
		for cut in cuts:
			if (x0+x1)*0.5>float(cut[0]) and (x0+x1)*0.5<float(cut[1]):
				fraction = minf(fraction,float(cut[2]))
		var t0: float = inverse_lerp(root_x,tip_x,x0)
		var t1: float = inverse_lerp(root_x,tip_x,x1)
		wing_piece(parent,side,x0,x1,lerpf(root_z,tip_z,t0),lerpf(root_z,tip_z,t1),lerpf(root_chord,tip_chord,t0)*fraction,lerpf(root_chord,tip_chord,t1)*fraction,y+t0*0.05,thickness*(1.0-t0*0.25),m,y+t1*0.05)

func wing_piece(parent: Node3D, side: float, root_x: float, tip_x: float, root_z: float, tip_z: float, root_chord: float, tip_chord: float, y: float, thickness: float, m: Material, tip_y: float = 0.0) -> void:
	# Rounded leading edge and tapered trailing edge using a multi-section airfoil.
	var profile: Array[Vector2] = [Vector2(0.0,0.0),Vector2(0.035,0.38),Vector2(0.14,0.86),Vector2(0.32,1.0),Vector2(0.62,0.66),Vector2(1.0,0.0),Vector2(0.62,-0.20),Vector2(0.28,-0.36),Vector2(0.08,-0.23)]
	var pts := PackedVector3Array()
	var faces: Array = []
	for station in range(4):
		var t: float = float(station)/3.0
		for v in profile:
			pts.append(Vector3(lerpf(root_x,tip_x,t)*side,lerpf(y,tip_y,t)+v.y*thickness*(1.0-t*0.25),lerpf(root_z,tip_z,t)+v.x*lerpf(root_chord,tip_chord,t)))
	var n: int = profile.size()
	for station in range(3):
		for i in range(n):
			var j: int = (i+1)%n
			faces.append([station*n+i,station*n+j,(station+1)*n+j,(station+1)*n+i])
	var cap_a: Array = []
	var cap_b: Array = []
	for i in range(n):
		cap_a.append(n-1-i)
		cap_b.append(3*n+i)
	faces.append(cap_a)
	faces.append(cap_b)
	shape(parent,pts,faces,m)
	var wing_node: Node = parent.get_child(parent.get_child_count()-1)
	wing_node.name = ("%sWing_%03d" % ["Left" if side<0.0 else "Right",parent.get_child_count()])

# Editable artwork panels seated against the existing wing mesh.
# Stations use the same illustrative coordinates as the surrounding mesh.
func attached_panel(side: float, x0: float, x1: float, z0: float, z1: float, c0: float, c1: float, y0: float, y1: float, thickness: float, start_fraction: float, end_fraction: float, m: Material) -> Node3D:
	var hinge0 := Vector3(side*x0,y0,z0+c0*start_fraction)
	var hinge1 := Vector3(side*x1,y1,z1+c1*start_fraction)
	var pivot := Node3D.new()
	pivot.position = (hinge0+hinge1)*0.5
	pivot.rotation.y = -atan2(side*(hinge1.z-hinge0.z),maxf(x1-x0,0.001))
	exterior.add_child(pivot,true)
	var inverse: Transform3D = pivot.transform.affine_inverse()
	var corners := PackedVector3Array([
		hinge0+Vector3(0,thickness*0.5,-c0*0.012),
		hinge1+Vector3(0,thickness*0.5,-c1*0.012),
		Vector3(side*x1,y1+thickness*0.5,z1+c1*end_fraction),
		Vector3(side*x0,y0+thickness*0.5,z0+c0*end_fraction),
		hinge0+Vector3(0,-thickness*0.5,-c0*0.012),
		hinge1+Vector3(0,-thickness*0.5,-c1*0.012),
		Vector3(side*x1,y1-thickness*0.5,z1+c1*end_fraction),
		Vector3(side*x0,y0-thickness*0.5,z0+c0*end_fraction)])
	for i in range(corners.size()):
		corners[i] = inverse*corners[i]
	shape(pivot,corners,[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]],m)
	pivot.get_child(0).name = "AttachedSurface"
	pivot.set_meta("fitted_panel",true)
	return pivot

# Flush decorative patches following the original curved mesh.
func surface_x(sections: Array, z: float, y: float) -> float:
	for i in range(sections.size()-1):
		var a: Array = sections[i]
		var b: Array = sections[i+1]
		if z>=float(a[0]) and z<=float(b[0]):
			var t: float = inverse_lerp(float(a[0]),float(b[0]),z)
			var rx: float = lerpf(float(a[1]),float(b[1]),t)
			var ry: float = lerpf(float(a[2]),float(b[2]),t)
			var cy: float = lerpf(float(a[3]),float(b[3]),t)
			return rx*sqrt(maxf(0.0,1.0-pow((y-cy)/maxf(ry,0.01),2.0)))
	return 0.0

func skin_panel(parent: Node3D, sections: Array, side: float, y: float, z: float, height: float, width: float, m: Material, rounded: bool = false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	var points := PackedVector3Array()
	var cols: int = clampi(ceili(width/0.25),4,96)
	const ROWS: int = 4
	for r in range(ROWS+1):
		var fraction: float = float(r)/float(ROWS)
		var yy: float = y+(fraction-0.5)*height
		var taper: float = 0.78 if rounded and (r==0 or r==ROWS) else 1.0
		for c in range(cols+1):
			var zz: float = z+(float(c)/float(cols)-0.5)*width*taper
			var xx: float = surface_x(sections,zz,yy)
			points.append(Vector3(side*(xx+0.012),yy,zz))
	for r in range(ROWS):
		for c in range(cols):
			var i: int = r*(cols+1)+c
			var j: int = i+cols+1
			for index in ([i,j,i+1,i+1,j,j+1] if side>0.0 else [i,i+1,j,i+1,j+1,j]):
				st.add_vertex(points[index])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = m
	node.name = "SkinDetail"
	parent.add_child(node,true)

func strut(a: Vector3,b: Vector3,m: Material) -> void:
	var n := box(exterior,(a+b)*0.5,Vector3(0.075,0.075,a.distance_to(b)),m)
	n.look_at(to_global(b),Vector3.UP)
	n.name = "Strut_%03d" % exterior.get_child_count()

func wheel_at(pos: Vector3, radius: float, m: Material, hub: Material) -> void:
	for i in range(2):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius if i==0 else radius*0.48
		mesh.bottom_radius = mesh.top_radius
		mesh.height = 0.17 if i==0 else 0.18
		mesh.radial_segments = 24
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = m if i==0 else hub
		n.rotation.z = PI/2.0
		n.position = pos
		if i==0 and pos.z>0.0:
			n.set_meta("rear_wheel",true)
		n.name = "Wheel" if i==0 else "Hub"
		exterior.add_child(n,true)

func model_scene_path() -> String:
	return "res://AircraftModels/C172.tscn"

func tag_model_part(node: Node3D, role: String) -> void:
	if is_instance_valid(node):
		node.set_meta("aircraft_role",role)
		node.name = role

func mark_extra_roles() -> void:
	pass

func bind_extra_role(_node: Node3D, _role: String) -> void:
	pass

func mark_model_roles() -> void:
	tag_model_part(propeller,"Propeller")
	tag_model_part(aileron_l,"LeftAileron")
	tag_model_part(aileron_r,"RightAileron")
	tag_model_part(elevator,"Elevator")
	tag_model_part(rudder,"Rudder")
	for i in range(flaps.size()):
		tag_model_part(flaps[i],"Flap_%02d" % (i+1))
	mark_extra_roles()

func bind_model_roles(node: Node) -> void:
	if node is Node3D and node.has_meta("aircraft_role"):
		var part := node as Node3D
		var role: String = str(node.get_meta("aircraft_role"))
		match role:
			"Propeller": propeller = part
			"LeftAileron": aileron_l = part
			"RightAileron": aileron_r = part
			"Elevator": elevator = part
			"Rudder": rudder = part
			_:
				if role.begins_with("Flap_"):
					flaps.append(part)
				else:
					bind_extra_role(part,role)
	for child in node.get_children():
		bind_model_roles(child)

func _ready() -> void:
	if bake_model_only:
		build_model()
		mark_model_roles()
	else:
		var path: String = model_scene_path()
		var saved: PackedScene = load(path) as PackedScene
		if saved==null:
			push_error("Missing editable aircraft scene: "+path)
			exterior = Node3D.new()
			add_child(exterior)
			set_physics_process(false)
			return
		exterior = saved.instantiate() as Node3D
		add_child(exterior)
		bind_model_roles(exterior)
		loaded_model_path = path
		if aileron_l==null or aileron_r==null or elevator==null or rudder==null:
			push_error("Aircraft scene is missing required animation role metadata: "+path)
			set_physics_process(false)
	gather_contact_meshes(exterior)
	reset(false)
	if not bake_model_only:
		create_engine_audio()

func build_model() -> void:
	exterior = Node3D.new()
	add_child(exterior)
	var cream := material(Color("#ece8da"))
	var blue := material(Color("#397a9c"))
	var glass := material(Color("#385c73"))
	var dark := material(Color("#252c32"))
	var metal := material(Color("#a5a9a6"))
	var fuselage_sections: Array = [[-2.10,0.27,0.26,0.02],[-1.99,0.34,0.31,0.02],[-1.70,0.43,0.39,0.04],[-1.30,0.49,0.43,0.06],[-0.85,0.58,0.55,0.10],[-0.38,0.59,0.57,0.10],[0.65,0.57,0.55,0.10],[0.98,0.49,0.44,0.08],[1.3,0.40,0.38,0.04],[2.05,0.25,0.25,0.09],[2.7,0.16,0.18,0.11],[3.05,0.12,0.14,0.12]]
	loft(exterior,fuselage_sections,cream)
	for s in [-1.0,1.0]:
		skin_panel(exterior,fuselage_sections,s,0.25,-0.46,0.38,0.76,glass,true)
		skin_panel(exterior,fuselage_sections,s,0.24,0.26,0.34,0.57,glass,true)
		skin_panel(exterior,fuselage_sections,s,-0.02,0.17,0.035,0.17,metal)
		skin_panel(exterior,fuselage_sections,s,-0.14,-1.45,0.055,0.34,dark)
		box(exterior,Vector3(s*5.45,0.78,-0.39),Vector3(0.11,0.12,0.28),material(Color("#c83f39") if s<0.0 else Color("#42a96e")))
		skin_panel(exterior,fuselage_sections,s,-0.14,-0.12,0.10,1.55,blue)
		wing(exterior,s,0.12,5.45,-0.92,-0.62,1.55,1.04,0.72,0.14,cream,[[0.65,2.45,0.63],[2.5,5.05,0.65]])
		wing(exterior,s,5.12,5.45,-0.63,-0.62,1.10,1.04,0.74,0.15,blue)
		strut(Vector3(s*0.46,-0.19,0.42),Vector3(s*3.20,0.77,-0.28),metal)
		wing(exterior,s,0.05,1.70,2.03,2.30,0.78,0.52,0.19,0.08,cream)
		var a := attached_panel(s,2.5,5.05,-0.786,-0.642,1.32,1.08,0.745,0.77,0.065,0.70,1.02,blue)
		if s<0.0:
			aileron_l = a
		else:
			aileron_r = a
		var flap := attached_panel(s,0.65,2.45,-0.89,-0.79,1.50,1.33,0.725,0.742,0.075,0.68,1.02,cream)
		flaps.append(flap)
		wheel_at(Vector3(s*0.95,-0.84,0.55),0.26,dark,metal)
		strut(Vector3(s*0.34,-0.28,0.55),Vector3(s*0.95,-0.84,0.55),metal)
	box(exterior,Vector3(0,0.43,-0.91),Vector3(0.87,0.35,0.06),glass).rotation.x = -0.35
	shape(exterior,PackedVector3Array([Vector3(-0.055,0.15,1.94),Vector3(-0.055,1.30,2.64),Vector3(-0.055,1.30,3.05),Vector3(-0.055,0.15,3.13),Vector3(0.055,0.15,1.94),Vector3(0.055,1.30,2.64),Vector3(0.055,1.30,3.05),Vector3(0.055,0.15,3.13)]),[[0,1,2,3],[4,7,6,5],[1,5,6,2],[0,4,5,1],[3,2,6,7]],cream)
	rudder = Node3D.new()
	rudder.position = Vector3(0,0.73,3.02)
	exterior.add_child(rudder)
	box(rudder,Vector3(0,0,0.16),Vector3(0.10,0.95,0.32),blue)
	elevator = Node3D.new()
	elevator.position = Vector3(0,0.22,2.65)
	exterior.add_child(elevator)
	box(elevator,Vector3(0,0,0.15),Vector3(3.1,0.10,0.46),blue)
	wheel_at(Vector3(0,-0.85,-1.50),0.25,dark,metal)
	strut(Vector3(0,-0.25,-1.5),Vector3(0,-0.85,-1.5),metal)
	propeller = Node3D.new()
	propeller.position = Vector3(0,0.04,-2.16)
	exterior.add_child(propeller)
	box(propeller,Vector3.ZERO,Vector3(0.11,1.90,0.07),dark)
	box(propeller,Vector3(0,0.88,0),Vector3(0.11,0.14,0.07),cream)
	box(propeller,Vector3(0,-0.88,0),Vector3(0.11,0.14,0.07),cream)
	var spinner := SphereMesh.new()
	spinner.radius = 0.16
	spinner.height = 0.32
	spinner.radial_segments = 24
	spinner.rings = 12
	var nose := MeshInstance3D.new()
	nose.mesh = spinner
	nose.material_override = metal
	nose.position.z = -0.10
	propeller.add_child(nose)

func reset(airborne: bool = false) -> void:
	weather_clock = 0.0
	wind_drift = Vector3.ZERO
	wind_activity = 0.0
	air_resistance = 0.0
	clear_debris()
	damage = 0.0
	disabled = false
	damage_spin = Vector3.ZERO
	contact_flash = 0.0
	landing_assist_time = 0.0
	update_damage_appearance()
	position = Vector3(0,ground_height,-100.0)
	velocity = Vector3.ZERO
	pitch = 0.0
	bank = 0.0
	roll_rate = 0.0
	pitch_rate = 0.0
	yaw_rate = 0.0
	total_pitch = 0.0
	total_roll = 0.0
	heading = 0.0
	throttle = 0.0
	flap_index = 0
	on_ground = not airborne
	stalled = false
	gear_down = true
	gear_extension = 1.0
	spoilers = false
	engine_level = 0.0
	if airborne:
		position = Vector3(0,260,100)
		velocity = Vector3(0,0,-(86.0 if is_jet else 42.0))
		gear_down = not is_jet
		gear_extension = 0.0 if is_jet else 1.0
		pitch = deg_to_rad(3.0)
		throttle = 0.65
	update_basis()
	sync_aircraft_visuals(0.0)
	if not airborne:
		global_position.y += CONTACT_SKIN-clearance()
		fit_ground_pose()
	last_clearance = clearance()

func update_basis() -> void:
	basis = Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,bank)

# Game-only orientation integrator. Local axes remain valid through vertical and inverted poses.
func read_attitude() -> void:
	var front: Vector3 = -basis.z
	pitch = asin(clampf(front.y,-1.0,1.0))
	bank = atan2(basis.x.y,basis.y.y)
	if Vector2(front.x,front.z).length()>0.001:
		heading = atan2(basis.z.x,basis.z.z)

func rotate_flight(input: Vector3, authority: float, delta: float) -> void:
	var response: float = 1.0-exp(-delta*(3.5 if input.length_squared()>0.01 else 4.5))
	roll_rate = lerpf(roll_rate,input.y*game_roll*authority,response)
	pitch_rate = lerpf(pitch_rate,input.x*game_pitch*authority,response)
	# Rudder is a modest local-axis input, not a direct turn of the travel vector.
	yaw_rate = lerpf(yaw_rate,input.z*0.12*authority,1.0-exp(-delta*1.8))
	var local_rate := Vector3(pitch_rate,yaw_rate,roll_rate)
	var amount: float = local_rate.length()*delta
	if amount>0.000001:
		basis = (basis*Basis(local_rate.normalized(),amount)).orthonormalized()
	total_roll += roll_rate*delta
	total_pitch += pitch_rate*delta
	read_attitude()

# Fictional weather pattern shared by the aircraft roster.
func update_weather(delta: float) -> void:
	weather_clock += delta
	var pattern: float = sin(weather_clock*0.21+position.x*0.0003)
	var gust: float = sin(weather_clock*0.63+position.z*0.0005)
	wind_activity = clampf(0.40+pattern*0.23+gust*0.18,0.0,1.0)
	var target := Vector3(pattern*1.6,0.0,cos(weather_clock*0.17)*0.7)
	wind_drift = wind_drift.lerp(target,1.0-exp(-delta*0.8))

# Gentle neutral-pitch assist and gust movement, deliberately game-tuned.
# Sustained player input keeps the full free rotation controls.
func weather_attitude(input: Vector3, delta: float) -> void:
	var upright: float = smoothstep(0.25,0.95,basis.y.dot(Vector3.UP))
	var idle: float = 1.0-smoothstep(0.03,0.24,absf(input.x))
	var motion: float = smoothstep(0.0,1.0,velocity.length()/maxf(game_speed_scale,1.0))
	var settle: float = -pitch*idle*upright*(0.18+motion*0.30)
	var flutter: float = sin(weather_clock*1.7)*wind_activity*0.014
	basis = (basis*Basis(Vector3.RIGHT,(settle+flutter)*delta)).orthonormalized()
	read_attitude()

func controls(delta: float) -> Vector3:
	var p: float = float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var r: float = float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
	var y: float = float(Input.is_physical_key_pressed(KEY_Q))-float(Input.is_physical_key_pressed(KEY_E))
	var increase: float = float(Input.is_physical_key_pressed(KEY_SHIFT))-float(Input.is_physical_key_pressed(KEY_CTRL))
	brake = Input.is_physical_key_pressed(KEY_SPACE)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id: int = pads[0]
		var x: float = Input.get_joy_axis(id,JOY_AXIS_LEFT_X)
		var z: float = Input.get_joy_axis(id,JOY_AXIS_LEFT_Y)
		var bumper_yaw: float = float(Input.is_joy_button_pressed(id,JOY_BUTTON_LEFT_SHOULDER))-float(Input.is_joy_button_pressed(id,JOY_BUTTON_RIGHT_SHOULDER))
		if absf(x)>0.12:
			r = -x
		if absf(z)>0.12:
			p = z
		if absf(bumper_yaw)>0.01:
			y = bumper_yaw
		increase += maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT))-maxf(0.0,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT))
		brake = brake or Input.is_joy_button_pressed(id,JOY_BUTTON_A)
	throttle = clampf(throttle+increase*delta*0.45,0.0,1.0)
	if not test_controls.is_empty():
		p = float(test_controls.get("pitch",0.0))
		r = float(test_controls.get("roll",0.0))
		y = float(test_controls.get("yaw",0.0))
		throttle = float(test_controls.get("throttle",throttle))
		brake = bool(test_controls.get("brake",false))
	return Vector3(p,r,y).clamp(Vector3(-1,-1,-1),Vector3.ONE)

func game_travel_velocity() -> Vector3:
	return velocity

func speed_mps() -> float:
	return game_travel_velocity().length()

func _physics_process(delta: float) -> void:
	contact_flash = move_toward(contact_flash,0.0,delta)
	landing_assist_time = move_toward(landing_assist_time,0.0,delta)
	if disabled:
		damaged_motion(delta)
		return
	var was_grounded: bool = on_ground
	var input: Vector3 = controls(delta)
	update_weather(delta)
	var speed: float = velocity.length()
	var authority: float = smoothstep(game_control_speed*0.27,game_control_speed,speed)
	engine_level = lerpf(engine_level,throttle,1.0-exp(-delta*(1.25 if is_jet else 7.0)))
	gear_extension = move_toward(gear_extension,1.0 if gear_down else 0.0,delta*0.38)
	if engine_audio!=null:
		engine_audio.pitch_scale = lerpf(0.70,1.55,engine_level)
		engine_audio.volume_db = lerpf(-34.0,-17.0,engine_level)
	if on_ground:
		# Ground steering is gradual and fades as speed increases.
		var steering_strength: float = smoothstep(0.25,6.0,speed)*lerpf(0.42,0.08,smoothstep(8.0,40.0,speed))
		yaw_rate = lerpf(yaw_rate,input.z*steering_strength,1.0-exp(-delta*2.0))
		heading = wrapf(heading+yaw_rate*delta,-PI,PI)
		pitch = clampf(pitch+input.x*delta*0.55*authority,0.0,deg_to_rad(12.0))
		if absf(input.x)<0.01:
			pitch = move_toward(pitch,0.0,delta*0.30)
		bank = move_toward(bank,0.0,delta*2.0)
		roll_rate = 0.0
		pitch_rate = 0.0
		update_basis()
	else:
		rotate_flight(input,authority,delta)
		weather_attitude(input,delta)
	var forward: Vector3 = -basis.z
	var up: Vector3 = basis.y
	var right: Vector3 = basis.x
	var forward_speed: float = velocity.dot(forward)
	var aoa: float = atan2(-velocity.dot(up),maxf(forward_speed,1.0))
	var backward_flow: float = 1.0-smoothstep(0.0,5.0,forward_speed)
	var stall_amount: float = maxf(smoothstep(0.24,0.65,absf(aoa)),backward_flow)
	stalled = not on_ground and (stall_amount>0.5 or speed<game_control_speed*0.76)
	var flap: float = float(flap_index)*0.5
	var lift_coefficient: float = clampf(0.32+aoa*4.5+flap*0.30,-1.1,1.65)*lerpf(1.0,0.38,stall_amount)
	var density_scale: float = exp(-maxf(position.y,0.0)/8500.0)
	var pressure: float = 0.5*1.15*density_scale*speed*speed
	var lift_direction: Vector3 = up
	if speed>0.1:
		lift_direction = (up-velocity.normalized()*up.dot(velocity.normalized())).normalized()
	var force: Vector3 = forward*(game_thrust*(engine_level if is_jet else throttle)*clampf(1.0-speed/game_speed_scale,0.22,1.0))
	force += Vector3.DOWN*game_mass*9.81
	var lift_scale: float = 0.62 if spoilers else 1.0
	force += lift_direction*pressure*game_wing*lift_coefficient*lift_scale
	if speed>0.01:
		force -= velocity.normalized()*pressure*game_wing*game_drag_scale*(0.035+0.065*lift_coefficient*lift_coefficient+flap*0.035+stall_amount*0.10+(0.045*gear_extension if is_jet else 0.0)+(0.12 if spoilers else 0.0))
		force -= right*clampf(velocity.dot(right)*game_mass*0.32,-game_mass*2.5,game_mass*2.5)
	if on_ground:
		var ground_forward := Vector3(forward.x,0,forward.z).normalized()
		var ground_right := ground_forward.cross(Vector3.UP)
		force -= ground_right*clampf(velocity.dot(ground_right)*game_mass*1.90,-game_mass*4.0,game_mass*4.0)
		var rolling: float = velocity.dot(ground_forward)
		force -= ground_forward*clampf(rolling*game_mass*0.38,-(ground_braking if brake else ground_roll),(ground_braking if brake else ground_roll))
	velocity += force/game_mass*delta
	# Additional arcade resistance and ambient drift. Values are game feel
	# controls rather than measurements of actual aircraft.
	air_resistance = 0.0
	if not on_ground:
		air_resistance = smoothstep(0.0,1.0,speed/maxf(game_speed_scale,1.0))*0.045
		velocity *= exp(-air_resistance*delta)
		velocity += wind_drift*delta*0.16
	if on_ground and landing_assist_time>0.0:
		# Brief game-only settling state; normal control returns automatically.
		velocity.y = minf(velocity.y,0.0)
	position += game_travel_velocity()*delta
	if not position.is_finite() or absf(position.y)>30000.0:
		reset(false)
	elif maxf(absf(position.x),absf(position.z))>79000.0:
		if loop_arcade_world and not on_ground:
			position.x = wrapf(position.x,-79000.0,79000.0)
			position.z = wrapf(position.z,-79000.0,79000.0)
			reset_physics_interpolation()
		else:
			reset(false)
	aileron_l.rotation.x = lerpf(aileron_l.rotation.x,-input.y*0.38,1.0-exp(-delta*12.0))
	aileron_r.rotation.x = lerpf(aileron_r.rotation.x,input.y*0.38,1.0-exp(-delta*12.0))
	elevator.rotation.x = lerpf(elevator.rotation.x,-input.x*0.35,1.0-exp(-delta*12.0))
	rudder.rotation.y = lerpf(rudder.rotation.y,input.z*0.38,1.0-exp(-delta*12.0))
	for f in flaps:
		f.rotation.x = move_toward(f.rotation.x,-flap*0.45,delta*0.8)
	if propeller!=null:
		propeller.rotation.z = fposmod(propeller.rotation.z+delta*(5.0+throttle*80.0),TAU)
	sync_aircraft_visuals(delta)
	solve_ground(was_grounded,delta)
	if on_ground and velocity.length()<0.35 and throttle<0.02:
		velocity = Vector3.ZERO
	update_debris(delta)
