extends Node3D
# Generic stylized game-object fragmentation and particle effects.
# This is a visual effect, not a real-world aircraft failure model.
var pieces: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var elapsed: float = 0.0
var effect_size: float = 1.0
var rng := RandomNumberGenerator.new()
var smoke_mesh: SphereMesh
var smoke_material: StandardMaterial3D
var flame_material: StandardMaterial3D
var flash_material: StandardMaterial3D
var flash: MeshInstance3D
var focus: Vector3 = Vector3.ZERO
var floor_y: float = 0.10
var core: Node3D
var visual_velocity: Vector3 = Vector3.ZERO
var visual_materials: Array[StandardMaterial3D] = []
var initial_tints: Array[Color] = []
var cosmetic_panels: Array[MeshInstance3D] = []
var released_panels: int = 0
var large_visual_panels: Array[MeshInstance3D] = []

# Select decorative scene panels only. This is a scripted visual effect,
# independent of aircraft speed, contact location, or failure mechanics.
func is_cosmetic_panel(source: MeshInstance3D) -> bool:
	var parent: Node = source.get_parent()
	if parent==null or not parent.has_meta("aircraft_role"):
		return false
	var role: String = str(parent.get_meta("aircraft_role"))
	return role.begins_with("Flap_") or role.begins_with("Spoiler_") or role.ends_with("Aileron")

func release_visual_panel() -> void:
	if cosmetic_panels.is_empty() and (released_panels!=0 or large_visual_panels.is_empty()):
		return
	var panel: MeshInstance3D = large_visual_panels.pop_front() if released_panels==0 and not large_visual_panels.is_empty() else cosmetic_panels.pop_front()
	if not is_instance_valid(panel):
		return
	# Leave a separate cosmetic mesh at the current visual position.
	# No extra impact force or aircraft structural calculation is applied.
	panel.reparent(self,true)
	var bounds: AABB = panel.mesh.get_aabb()
	var low: float = piece_low(panel,bounds)
	panel.global_position.y += floor_y-low
	# Artistic offset makes the discarded mesh visible beside the main model.
	panel.global_position += core.global_basis.x*(effect_size*1.5 if released_panels%2==0 else -effect_size*1.5)
	released_panels += 1


func color_material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

# Keep the main visual shell intact. Only peripheral mesh groups separate.
func group_for(point: Vector3, span: float) -> int:
	if absf(point.x)>span*0.25:
		return 1 if point.x<0.0 else 2
	return 0

func begin(aircraft: Node3D, sources: Array[MeshInstance3D], _span: float, length: float, motion: Vector3, variant: int) -> void:
	rng.seed = variant
	focus = aircraft.global_position
	effect_size = clampf(length*0.13,0.7,4.0)
	var group_count: int = 1
	# Bounded presentation velocity: generic arcade debris, not an impact model.
	var visual_drift: Vector3 = Vector3(motion.x,0.0,motion.z)
	var groups: Array[Node3D] = []
	var source_transforms: Array[Transform3D] = []
	for i in range(group_count):
		var group := Node3D.new()
		add_child(group)
		group.global_transform = aircraft.global_transform
		groups.append(group)
	for source in sources:
		source_transforms.append(aircraft.global_transform.affine_inverse()*source.global_transform)
	for i in range(sources.size()):
		var source: MeshInstance3D = sources[i]
		var relative: Transform3D = source_transforms[i]
		var group: Node3D = groups[0]
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		var original: Material = source.material_override
		if original==null and source.mesh.get_surface_count()>0:
			original = source.mesh.surface_get_material(0)
		if original is StandardMaterial3D:
			var tint := original.duplicate() as StandardMaterial3D
			copy.material_override = tint
			visual_materials.append(tint)
			initial_tints.append(tint.albedo_color)
		else:
			copy.material_override = original
		group.add_child(copy)
		copy.transform = relative
		if is_cosmetic_panel(source):
			cosmetic_panels.append(copy)
		# Select one authored visual mesh by its scene name, not impact data.
		if str(source.name).contains("Wing_"):
			large_visual_panels.append(copy)
	for i in range(groups.size()):
		var group: Node3D = groups[i]
		if group.get_child_count()==0:
			group.free()
			continue
		var bounds := AABB()
		var first: bool = true
		for child in group.get_children():
			var mesh_node := child as MeshInstance3D
			var child_bounds: AABB = mesh_node.transform*mesh_node.mesh.get_aabb()
			bounds = child_bounds if first else bounds.merge(child_bounds)
			first = false
		var pivot: Vector3 = bounds.get_center()
		for child in group.get_children():
			(child as Node3D).position -= pivot
		group.global_position = aircraft.global_transform*pivot
		bounds.position -= pivot
		# Bounded artistic separation, independent of the flight parameters.
		var outward: Vector3 = Vector3(pivot.x,0,pivot.z).normalized()
		var v: Vector3 = visual_drift if i==0 else visual_drift*rng.randf_range(0.88,1.0)+aircraft.global_basis*outward*effect_size*0.35
		var spin := Vector3.ZERO if i==0 else Vector3(rng.randf_range(-1.0,1.0),rng.randf_range(-0.6,0.6),rng.randf_range(-1.0,1.0))
		if i==0:
			core = group
			focus = core.global_position
			visual_velocity = v
		pieces.append({"node":group,"bounds":bounds,"v":v,"spin":spin,"rest":false})
		if piece_low(group,bounds)<floor_y:
			support_piece(group,bounds)
	if is_instance_valid(core):
		focus = core.global_position
	cosmetic_panels.shuffle()
	large_visual_panels.shuffle()
	setup_effects()

func piece_low(node: Node3D, bounds: AABB) -> float:
	var center: Vector3 = node.global_transform*bounds.get_center()
	var half: Vector3 = bounds.size*0.5
	var b: Basis = node.global_basis
	return center.y-absf(b.x.y)*half.x-absf(b.y.y)*half.y-absf(b.z.y)*half.z

func support_piece(node: Node3D, bounds: AABB) -> void:
	node.global_position.y += floor_y-piece_low(node,bounds)

func clearance() -> float:
	var low: float = INF
	for item in pieces:
		low = minf(low,piece_low(item["node"],item["bounds"])-floor_y)
	return 0.0 if low==INF else low

func setup_effects() -> void:
	smoke_mesh = SphereMesh.new()
	smoke_mesh.radius = 1.0
	smoke_mesh.height = 2.0
	smoke_mesh.radial_segments = 7
	smoke_mesh.rings = 4
	smoke_material = color_material(Color("#45474b"))
	flame_material = color_material(Color("#ff9e35"),true)
	flash_material = color_material(Color("#ffe5a0"),true)
	flash = MeshInstance3D.new()
	flash.mesh = smoke_mesh
	flash.material_override = flash_material
	add_child(flash)
	flash.global_position = focus
	flash.visible = false
	flash.scale = Vector3.ONE*effect_size*0.35
	for i in range(26):
		var puff := MeshInstance3D.new()
		puff.mesh = smoke_mesh
		puff.material_override = flame_material if i<8 else smoke_material
		add_child(puff)
		puff.visible = false
		effects.append({"node":puff,"age":rng.randf_range(0.0,1.0),"flame":i<8,"offset":Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*effect_size})

func step(delta: float) -> void:
	elapsed += delta
	# A small, variable number of cosmetic panels are left behind over time.
	var visual_count: int = 2+posmod(int(rng.seed),2)
	if released_panels<visual_count and elapsed>0.4+float(released_panels)*0.85:
		release_visual_panel()
	# Non-graphic cosmetic wear eases in; no change to movement or structural simulation.
	var wear: float = smoothstep(0.0,2.2,elapsed)*0.20
	for i in range(visual_materials.size()):
		visual_materials[i].albedo_color = initial_tints[i].lerp(Color("#55585e"),wear)
	var average := Vector3.ZERO
	for i in range(pieces.size()):
		var item: Dictionary = pieces[i]
		var node: Node3D = item["node"]
		var bounds: AABB = item["bounds"]
		var v: Vector3 = item["v"]
		var spin: Vector3 = item["spin"]
		if not bool(item["rest"]):
			v.y -= 9.81*delta
			node.global_position += v*delta
			node.rotate_object_local(Vector3.RIGHT,spin.x*delta)
			node.rotate_object_local(Vector3.UP,spin.y*delta)
			node.rotate_object_local(Vector3.BACK,spin.z*delta)
			if piece_low(node,bounds)<=floor_y:
				support_piece(node,bounds)
				v.y = 0.0 if absf(v.y)<0.8 else maxf(0.0,-v.y*0.20)
				var planar := Vector3(v.x,0.0,v.z)
				planar = (planar*exp(-delta*0.22)).move_toward(Vector3.ZERO,2.5*delta)
				v.x = planar.x
				v.z = planar.z
				spin *= exp(-delta*2.0)
				if elapsed>0.35 and node!=core:
					# Only loose decorative panels use the flat resting pose.
					var yaw: float = node.global_rotation.y
					var flat := Basis(Vector3.UP,yaw)
					node.global_basis = node.global_basis.orthonormalized().slerp(flat,1.0-exp(-delta*1.8))
					# Keep settling in contact, without artificial bounce at rest.
					support_piece(node,bounds)
				if elapsed>2.0 and v.length()<0.25 and spin.length()<0.20:
					if node!=core:
						node.global_basis = Basis(Vector3.UP,node.global_rotation.y)
					support_piece(node,bounds)
					v = Vector3.ZERO
					spin = Vector3.ZERO
					item["rest"] = true
			if piece_low(node,bounds)<floor_y:
				support_piece(node,bounds)
		item["v"] = v
		item["spin"] = spin
		pieces[i] = item
		average += node.global_position
		if node==core:
			visual_velocity = v
	if is_instance_valid(core):
		focus = core.global_position
	elif not pieces.is_empty():
		focus = average/float(pieces.size())
	if flash!=null:
		flash.visible = false
		flash.scale = Vector3.ONE*effect_size*(0.35+elapsed*4.0)
	for i in range(effects.size()):
		var item: Dictionary = effects[i]
		var node: MeshInstance3D = item["node"]
		var flame: bool = item["flame"]
		var life: float = 0.7 if flame else 3.5
		var age: float = fposmod(float(item["age"])+delta/life,1.0)
		var offset: Vector3 = item["offset"]
		node.global_position = Vector3(focus.x,floor_y+effect_size*0.35,focus.z)+offset*(1.0+age*0.7)+Vector3.UP*age*effect_size*(1.5 if flame else 5.0)
		node.scale = Vector3.ONE*effect_size*(0.15+sin(age*PI)*(0.30 if flame else 0.70))*smoothstep(0.0,1.1,elapsed)
		node.visible = (elapsed>0.8 and elapsed<18.0) if flame else (elapsed>0.15 and elapsed<25.0)
		item["age"] = age
		effects[i] = item
