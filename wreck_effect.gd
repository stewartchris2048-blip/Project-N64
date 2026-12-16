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

func color_material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func group_for(point: Vector3, span: float, length: float, count: int) -> int:
	if absf(point.x)>span*0.18:
		return count+(0 if point.x<0.0 else 2)+(0 if point.z<0.0 else 1)
	return clampi(int(floor((point.z/length+0.5)*float(count))),0,count-1)

# Clip a generic mesh polygon against a visual subdivision plane.
func slice_polygon(poly: Array[Vector3], edge: float, keep_above: bool) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if poly.is_empty():
		return result
	var a: Vector3 = poly[poly.size()-1]
	var a_inside: bool = a.z>=edge if keep_above else a.z<=edge
	for b in poly:
		var b_inside: bool = b.z>=edge if keep_above else b.z<=edge
		if a_inside!=b_inside and absf(b.z-a.z)>0.00001:
			result.append(a.lerp(b,clampf((edge-a.z)/(b.z-a.z),0.0,1.0)))
		if b_inside:
			result.append(b)
		a = b
		a_inside = b_inside
	return result

func visual_section(source: MeshInstance3D, low: float, high: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles: int = 0
	for surface in range(source.mesh.get_surface_count()):
		var arrays: Array = source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var n: int = indices.size() if not indices.is_empty() else vertices.size()
		for i in range(0,n-2,3):
			var poly: Array[Vector3] = []
			for j in range(3):
				poly.append(vertices[indices[i+j] if not indices.is_empty() else i+j])
			poly = slice_polygon(poly,low,true)
			poly = slice_polygon(poly,high,false)
			for j in range(1,poly.size()-1):
				st.add_vertex(poly[0])
				st.add_vertex(poly[j])
				st.add_vertex(poly[j+1])
				triangles += 1
	if triangles==0:
		return null
	st.generate_normals()
	var result := MeshInstance3D.new()
	result.mesh = st.commit()
	result.material_override = source.material_override if source.material_override!=null else source.mesh.surface_get_material(0)
	return result

func begin(aircraft: Node3D, sources: Array[MeshInstance3D], span: float, length: float, motion: Vector3, variant: int) -> void:
	rng.seed = variant
	focus = aircraft.global_position
	effect_size = clampf(length*0.13,0.7,4.0)
	var group_count: int = 3+posmod(variant,2)
	# Bounded presentation velocity: generic arcade debris, not an impact model.
	var visual_drift: Vector3 = Vector3(motion.x,0.0,motion.z).limit_length(24.0)
	var groups: Array[Node3D] = []
	var source_transforms: Array[Transform3D] = []
	for i in range(group_count+4):
		var group := Node3D.new()
		add_child(group)
		group.global_transform = aircraft.global_transform
		groups.append(group)
	for source in sources:
		source_transforms.append(aircraft.global_transform.affine_inverse()*source.global_transform)
	for i in range(sources.size()):
		var source: MeshInstance3D = sources[i]
		var relative: Transform3D = source_transforms[i]
		var bounds: AABB = source.mesh.get_aabb()
		if i==0 and bounds.size.z>length*0.65:
			# Cosmetic subdivision of the long mesh into arbitrary visual segments.
			for j in range(group_count):
				var lo: float = bounds.position.z+bounds.size.z*float(j)/float(group_count)
				var hi: float = bounds.position.z+bounds.size.z*float(j+1)/float(group_count)
				var fragment: MeshInstance3D = visual_section(source,lo,hi)
				if fragment==null:
					continue
				groups[j].add_child(fragment)
				fragment.transform = relative
			continue
		var center: Vector3 = relative*bounds.get_center()
		var group: Node3D = groups[group_for(center,span,length,group_count)]
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		copy.material_override = source.material_override
		group.add_child(copy)
		copy.transform = relative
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
		var v: Vector3 = visual_drift*rng.randf_range(0.88,1.0)+aircraft.global_basis*outward*effect_size*0.35+Vector3(rng.randf_range(-0.35,0.35),rng.randf_range(0.2,0.8),rng.randf_range(-0.35,0.35))
		pieces.append({"node":group,"bounds":bounds,"v":v,"spin":Vector3(rng.randf_range(-1.6,1.6),rng.randf_range(-1.0,1.0),rng.randf_range(-1.6,1.6)),"rest":false})
		if piece_low(group,bounds)<floor_y:
			support_piece(group,bounds)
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
	flash.scale = Vector3.ONE*effect_size*0.35
	for i in range(26):
		var puff := MeshInstance3D.new()
		puff.mesh = smoke_mesh
		puff.material_override = flame_material if i<8 else smoke_material
		add_child(puff)
		effects.append({"node":puff,"age":rng.randf_range(0.0,1.0),"flame":i<8,"offset":Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*effect_size})

func step(delta: float) -> void:
	elapsed += delta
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
				v.y = maxf(0.0,-v.y*0.20)
				var planar := Vector3(v.x,0.0,v.z)
				planar = planar.move_toward(Vector3.ZERO,3.0*delta)
				v.x = planar.x
				v.z = planar.z
				spin *= exp(-delta*2.0)
				if elapsed>0.35:
					# Ease onto a stable flat resting pose instead of freezing on an edge.
					var yaw: float = node.global_rotation.y
					var flat := Basis(Vector3.UP,yaw)
					node.global_basis = node.global_basis.orthonormalized().slerp(flat,1.0-exp(-delta*1.8))
					support_piece(node,bounds)
				if elapsed>2.0 and v.length()<0.25 and spin.length()<0.20:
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
	if not pieces.is_empty():
		focus = average/float(pieces.size())
	if flash!=null:
		flash.visible = elapsed<0.32
		flash.scale = Vector3.ONE*effect_size*(0.35+elapsed*4.0)
	for i in range(effects.size()):
		var item: Dictionary = effects[i]
		var node: MeshInstance3D = item["node"]
		var flame: bool = item["flame"]
		var life: float = 0.7 if flame else 3.5
		var age: float = fposmod(float(item["age"])+delta/life,1.0)
		var offset: Vector3 = item["offset"]
		node.global_position = Vector3(focus.x,floor_y+effect_size*0.35,focus.z)+offset*(1.0+age*0.7)+Vector3.UP*age*effect_size*(1.5 if flame else 5.0)
		node.scale = Vector3.ONE*effect_size*(0.15+sin(age*PI)*(0.30 if flame else 0.70))
		node.visible = elapsed<18.0 if flame else elapsed<25.0
		item["age"] = age
		effects[i] = item
