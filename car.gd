extends Node3D
## Original 1990s-inspired wedge coupe. Front is -Z. All units are meters.
var paint: StandardMaterial3D
var dark: StandardMaterial3D
var glass: StandardMaterial3D
var rubber: StandardMaterial3D
var alloy: StandardMaterial3D
var lamp: StandardMaterial3D
var tail: StandardMaterial3D
var amber: StandardMaterial3D
var palette: Array[Color] = [Color("#d73732"), Color("#2762bf"), Color("#e4ba35"), Color("#d4d7db"), Color("#2d997e")]
var paint_index: int = 0

func mat(c: Color, rough: float = 0.7, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _ready() -> void:
	paint = mat(palette[0], 0.48, 0.1)
	dark = mat(Color("#232832"))
	glass = mat(Color("#304b65"), 0.3, 0.2)
	rubber = mat(Color("#17191d"))
	alloy = mat(Color("#a2aab0"), 0.45, 0.25)
	lamp = mat(Color("#e2e3c7"))
	tail = mat(Color("#b72029"))
	amber = mat(Color("#e89c36"))
	build_body()
	build_cabin()
	build_details()
	for side in [-1.0, 1.0]:
		for z in [-1.32, 1.32]:
			build_wheel(side, z)

func next_paint() -> void:
	paint_index = (paint_index + 1) % palette.size()
	paint.albedo_color = palette[paint_index]

# Explicit flat normals and convex polygons triangulated into a mesh.
func panel(points: Array, material: Material, outward: Vector3) -> void:
	if points.size() < 3:
		return
	var a: Vector3 = points[0]
	var b: Vector3 = points[1]
	var c: Vector3 = points[2]
	var n: Vector3 = (b - a).cross(c - a).normalized()
	if n.length_squared() < 0.00001:
		return
	if n.dot(outward) < 0.0:
		n = -n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for i in range(1, points.size() - 1):
		var tri: Array = [points[0], points[i], points[i + 1]]
		var u: Vector3 = tri[1] - tri[0]
		var v: Vector3 = tri[2] - tri[0]
		if u.cross(v).dot(n) > 0.0:
			tri = [tri[0], tri[2], tri[1]]
		for p in tri:
			st.set_normal(n)
			st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)

func box_at(pos: Vector3, size: Vector3, material: Material, yaw: float = 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)
	return mi

func ring(z: float, w: float, top: float, bottom: float) -> Array:
	return [
		Vector3(-w * 0.88, bottom, z), Vector3(-w, bottom + 0.09, z),
		Vector3(-w, top - 0.13, z), Vector3(-w * 0.83, top, z),
		Vector3(w * 0.83, top, z), Vector3(w, top - 0.13, z),
		Vector3(w, bottom + 0.09, z), Vector3(w * 0.88, bottom, z)
	]

func build_body() -> void:
	# Raised lower side edges create polygonal wheel openings.
	var specs: Array = [
		[-2.20,0.78,0.58,0.22],[-2.00,0.92,0.68,0.20],
		[-1.76,0.98,0.75,0.21],[-1.60,1.00,0.82,0.52],
		[-1.32,1.00,0.86,0.65],[-1.04,1.00,0.83,0.52],
		[-0.88,0.97,0.80,0.23],[-0.48,0.94,0.82,0.21],
		[0.65,0.97,0.89,0.21],[0.88,1.01,0.91,0.23],
		[1.04,1.02,0.92,0.52],[1.32,1.02,0.93,0.65],
		[1.60,1.02,0.91,0.52],[1.76,0.99,0.89,0.23],
		[2.10,0.93,0.86,0.23],[2.22,0.85,0.76,0.26]]
	var rings: Array = []
	for s in specs:
		rings.append(ring(s[0],s[1],s[2],s[3]))
	for i in range(rings.size()-1):
		var r: Array = rings[i]
		var t: Array = rings[i+1]
		for j in range(8):
			var k: int = (j+1)%8
			var mid: Vector3 = (r[j]+r[k]+t[j]+t[k])*0.25
			var direction := Vector3(mid.x, mid.y-0.55, 0)
			if j == 3:
				direction = Vector3.UP
			if j == 7:
				direction = Vector3.DOWN
			panel([r[j], r[k], t[k], t[j]], dark if j == 7 else paint, direction)
	panel(rings[0], paint, Vector3.FORWARD)
	panel(rings[-1], paint, Vector3.BACK)
	box_at(Vector3(0,0.30,0), Vector3(1.30,0.15,3.78), dark)

func window_panel(p: Array, outward: Vector3, inset: float = 0.075) -> void:
	panel(p, paint, outward)
	var center := Vector3.ZERO
	for v in p:
		center += v
	center /= float(p.size())
	var normal: Vector3 = (p[1]-p[0]).cross(p[2]-p[0]).normalized()
	if normal.dot(outward) < 0:
		normal = -normal
	var inner: Array = []
	for v in p:
		inner.append(v.lerp(center,inset)+normal*0.012)
	panel(inner,glass,outward)

func build_cabin() -> void:
	var fl := Vector3(-0.80,0.81,-0.95)
	var fr := Vector3(0.80,0.81,-0.95)
	var rl := Vector3(-0.83,0.91,1.22)
	var rr := Vector3(0.83,0.91,1.22)
	var tl := Vector3(-0.60,1.33,-0.35)
	var tr := Vector3(0.60,1.33,-0.35)
	var bl := Vector3(-0.59,1.32,0.53)
	var br := Vector3(0.59,1.32,0.53)
	window_panel([fl,fr,tr,tl],Vector3(0,1,-1))
	window_panel([rl,bl,br,rr],Vector3(0,1,1))
	panel([tl,tr,br,bl],paint,Vector3.UP)
	for side in [-1.0,1.0]:
		var f: Vector3 = fl if side < 0 else fr
		var r: Vector3 = rl if side < 0 else rr
		var t: Vector3 = tl if side < 0 else tr
		var b: Vector3 = bl if side < 0 else br
		var lower_mid: Vector3 = f.lerp(r,0.59)
		var upper_mid: Vector3 = t.lerp(b,0.72)
		window_panel([f,lower_mid,upper_mid,t],Vector3(side,0,0))
		window_panel([lower_mid,r,b,upper_mid],Vector3(side,0,0),0.12)

func build_details() -> void:
	box_at(Vector3(0,0.33,-2.205),Vector3(1.36,0.16,0.07),dark)
	box_at(Vector3(0,0.23,-2.12),Vector3(1.64,0.065,0.30),dark)
	box_at(Vector3(0,0.42,2.22),Vector3(1.50,0.13,0.06),dark)
	for s in [-1.0,1.0]:
		box_at(Vector3(s*0.52,0.51,-2.203),Vector3(0.42,0.12,0.055),lamp)
		box_at(Vector3(s*0.76,0.43,-2.205),Vector3(0.12,0.075,0.055),amber)
		box_at(Vector3(s*0.55,0.66,2.217),Vector3(0.46,0.13,0.06),tail)
		box_at(Vector3(s*0.25,0.66,2.222),Vector3(0.13,0.10,0.06),lamp)
		box_at(Vector3(s*0.94,0.28,0.02),Vector3(0.12,0.10,1.72),dark)
		box_at(Vector3(s*0.94,0.91,-0.56),Vector3(0.28,0.10,0.19),paint)
		box_at(Vector3(s*1.04,0.91,-0.51),Vector3(0.05,0.055,0.12),glass)
		box_at(Vector3(s*0.97,0.74,0.43),Vector3(0.025,0.035,0.20),dark)
		box_at(Vector3(s*0.63,0.96,1.72),Vector3(0.12,0.23,0.18),paint)
		box_at(Vector3(s*0.67,0.27,2.22),Vector3(0.15,0.10,0.12),alloy)
	box_at(Vector3(0,1.09,1.74),Vector3(1.79,0.085,0.34),paint)
	box_at(Vector3(0,0.57,2.255),Vector3(0.31,0.13,0.025),alloy)

func cylinder_at(pos: Vector3, radius: float, depth: float, material: Material, segments: int = 12) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = segments
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.rotation.z = PI/2
	mi.position = pos
	add_child(mi)

func build_wheel(side: float, z: float) -> void:
	var x: float = side * 0.91
	cylinder_at(Vector3(x,0.36,z),0.35,0.26,rubber)
	cylinder_at(Vector3(side*1.048,0.36,z),0.235,0.028,alloy)
	cylinder_at(Vector3(side*1.066,0.36,z),0.198,0.018,dark)
	for i in range(5):
		var a: float = TAU*float(i)/5.0
		var spoke := box_at(Vector3(side*1.08,0.36+cos(a)*0.105,z+sin(a)*0.105),Vector3(0.024,0.20,0.055),alloy)
		spoke.rotation.x = a
	cylinder_at(Vector3(side*1.10,0.36,z),0.067,0.030,alloy,10)
