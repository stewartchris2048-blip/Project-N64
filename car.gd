extends Node3D
## 1999 Skyline GT-R (BNR34), stylized original geometry. Front is -Z; meters.
var paint: StandardMaterial3D
var dark: StandardMaterial3D
var glass: StandardMaterial3D
var rubber: StandardMaterial3D
var alloy: StandardMaterial3D
var lamp: StandardMaterial3D
var tail: StandardMaterial3D
var amber: StandardMaterial3D
var palette: Array[Color] = [Color("#245bb4"), Color("#c7cbd0"), Color("#edece6"), Color("#3b294a"), Color("#25292e"), Color("#b92c31")]
var paint_index: int = 0
var panel_batches: Dictionary = {}
var drift_mode: bool = false
var build_static_wheels: bool = true
var wheel_nodes: Array[Node3D] = []

func mat(c: Color, rough: float = 0.7, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _ready() -> void:
	paint = mat(palette[0], 0.24, 0.32)
	dark = mat(Color("#232832"))
	glass = mat(Color("#253c50"), 0.14, 0.35)
	rubber = mat(Color("#17191d"))
	alloy = mat(Color("#a2aab0"), 0.27, 0.55)
	lamp = mat(Color("#e2e3c7"))
	tail = mat(Color("#b72029"))
	amber = mat(Color("#e89c36"))
	build_body()
	build_cabin()
	build_details()
	if drift_mode:
		paint.albedo_color = Color("#eee9dd")
		alloy.albedo_color = Color("#d9b56a")
		build_livery()
	if build_static_wheels:
		for side in [-1.0, 1.0]:
			for z in [-1.49, 1.175]:
				build_wheel(side, z)
	flush_panels()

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
	var st: SurfaceTool
	if panel_batches.has(material):
		st = panel_batches[material]
	else:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material)
		panel_batches[material] = st
	for i in range(1, points.size() - 1):
		var tri: Array = [points[0], points[i], points[i + 1]]
		var u: Vector3 = tri[1] - tri[0]
		var v: Vector3 = tri[2] - tri[0]
		if u.cross(v).dot(n) > 0.0:
			tri = [tri[0], tri[2], tri[1]]
		for p in tri:
			var normal: Vector3 = n
			if material == paint and points.size() == 4 and absf(n.z) < 0.5 and p.y < 0.95:
				var rounded := Vector3(p.x, (p.y-0.57)*1.7, n.z).normalized()
				if rounded.dot(n) > 0.4:
					normal = n.lerp(rounded,0.35).normalized()
			st.set_normal(normal)
			st.add_vertex(p)

func flush_panels() -> void:
	for tool in panel_batches.values():
		var st: SurfaceTool = tool
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
	panel_batches.clear()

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
	var shoulder: float = maxf(bottom+0.035,top-0.18)
	return [
		Vector3(-w*0.88,bottom,z),Vector3(-w*0.96,bottom+0.025,z),
		Vector3(-w,shoulder,z),Vector3(-w*0.98,top-0.10,z),
		Vector3(-w*0.88,top-0.025,z),Vector3(-w*0.64,top,z),
		Vector3(w*0.64,top,z),Vector3(w*0.88,top-0.025,z),
		Vector3(w*0.98,top-0.10,z),Vector3(w,shoulder,z),
		Vector3(w*0.96,bottom+0.025,z),Vector3(w*0.88,bottom,z)
	]

func build_body() -> void:
	# Reference-derived station loft: short blunt nose, broad front fenders,
	# taper at the doors, rear haunches, rounded bumper corners.
	var specs: Array = [
		[-2.30,0.72,0.755,0.295],[-2.26,0.80,0.78,0.275],
		[-2.17,0.855,0.81,0.235],[-1.99,0.87,0.825,0.205],
		[-1.87,0.88,0.84,0.22],[-1.79,0.89,0.845,0.48],
		[-1.69,0.8925,0.85,0.60],[-1.49,0.8925,0.86,0.685],
		[-1.29,0.8925,0.865,0.60],[-1.19,0.88,0.87,0.48],
		[-1.11,0.86,0.875,0.22],[-0.97,0.835,0.88,0.20],
		[-0.55,0.823,0.885,0.20],[0.25,0.825,0.90,0.20],
		[0.70,0.86,0.92,0.21],[0.795,0.88,0.925,0.22],
		[0.875,0.8925,0.93,0.48],[0.975,0.8925,0.935,0.60],
		[1.175,0.8925,0.94,0.685],[1.375,0.8925,0.94,0.60],
		[1.475,0.89,0.94,0.48],[1.555,0.88,0.94,0.22],
		[1.72,0.86,0.93,0.21],[1.83,0.84,0.915,0.23],
		[1.91,0.80,0.89,0.25],[1.94,0.75,0.85,0.29]]
	var rings: Array = []
	for spec in specs:
		var section: Array = ring(spec[0],spec[1],spec[2],spec[3])
		# Pull the lower skirt inward while letting the middle bumper bulge rearward.
		if float(spec[0]) > 1.55:
			var blend: float = clampf((float(spec[0])-1.55)/0.39,0.0,1.0)
			for index in [0,11]:
				var p: Vector3 = section[index]
				p.z -= 0.085*blend
				p.x *= 1.0-0.07*blend
				section[index] = p
			for index in [1,10]:
				var p: Vector3 = section[index]
				p.z -= 0.045*blend
				section[index] = p
			for index in [2,9]:
				var p: Vector3 = section[index]
				p.z += 0.04*blend
				section[index] = p
		rings.append(section)
	for i in range(rings.size()-1):
		var r: Array = rings[i]
		var t: Array = rings[i+1]
		for j in range(12):
			var k: int = (j+1)%12
			var mid: Vector3 = (r[j]+r[k]+t[k]+t[j])*0.25
			var direction := Vector3(mid.x,mid.y-0.55,0)
			if j >= 4 and j <= 6:
				direction = Vector3.UP
			if j == 11:
				direction = Vector3.DOWN
			panel([r[j],r[k],t[k],t[j]],dark if j == 11 else paint,direction)
	# Front is built as individual bumper fascia pieces instead of a solid cap.
	build_rear_fascia()
	box_at(Vector3(0,0.24,-0.19),Vector3(1.25,0.10,3.38),dark)
	build_fascia()

func front_quad(x1: float, x2: float, y1: float, y2: float, z: float, material: Material) -> void:
	panel([Vector3(x1,y1,z),Vector3(x2,y1,z),Vector3(x2,y2,z),Vector3(x1,y2,z)],material,Vector3.FORWARD)

func build_fascia() -> void:
	# Dark backing recessed behind the front painted bumper pieces.
	front_quad(-0.73,0.73,0.295,0.75,-2.255,dark)
	front_quad(-0.74,0.74,0.745,0.765,-2.30,paint)
	front_quad(-0.75,0.75,0.295,0.35,-2.30,paint)
	front_quad(-0.75,0.75,0.51,0.565,-2.31,paint)
	front_quad(-0.75,0.75,0.565,0.595,-2.30,paint)
	for side in [-1.0,1.0]:
		var sign_x: float = side
		front_quad(sign_x*0.40,sign_x*0.50,0.35,0.51,-2.31,paint)
		front_quad(sign_x*0.69,sign_x*0.75,0.35,0.51,-2.29,paint)
		front_quad(sign_x*0.27,sign_x*0.31,0.595,0.745,-2.30,paint)
		front_quad(sign_x*0.50,sign_x*0.70,0.43,0.51,-2.30,paint)
		panel([Vector3(sign_x*0.75,0.295,-2.30),Vector3(sign_x*0.80,0.275,-2.26),Vector3(sign_x*0.80,0.78,-2.26),Vector3(sign_x*0.75,0.755,-2.30)],paint,Vector3(sign_x,0,-1))
	# Thin lower lip and recessed intercooler fins.
	panel([Vector3(-0.74,0.285,-2.31),Vector3(0.74,0.285,-2.31),Vector3(0.79,0.245,-2.21),Vector3(-0.79,0.245,-2.21)],dark,Vector3.DOWN)
	for i in range(5):
		front_quad(-0.38,0.38,0.36+float(i)*0.027,0.367+float(i)*0.027,-2.272,alloy)
	front_quad(-0.255,0.255,0.606,0.732,-2.265,dark)

func rear_quad(x1: float, x2: float, y1: float, y2: float, z: float, material: Material) -> void:
	panel([Vector3(x1,y1,z),Vector3(x2,y1,z),Vector3(x2,y2,z),Vector3(x1,y2,z)],material,Vector3.BACK)

func rear_band(low: Array, high: Array, material: Material) -> void:
	for i in range(low.size()-1):
		panel([low[i],low[i+1],high[i+1],high[i]],material,Vector3.BACK)

func rear_row(y: float, z: float, width: float, corner_z: float) -> Array:
	return [Vector3(-width,y,corner_z),Vector3(-width*0.82,y,z),Vector3(0,y,z+0.008),Vector3(width*0.82,y,z),Vector3(width,y,corner_z)]

func build_rear_fascia() -> void:
	# Sculpted R34-inspired rear contour. The lower edge is tucked under the bumper.
	var rows: Array = [
		rear_row(0.285,1.855,0.62,1.855),
		rear_row(0.325,1.92,0.69,1.895),
		rear_row(0.415,1.985,0.75,1.955),
		rear_row(0.49,1.982,0.76,1.95),
		rear_row(0.53,1.947,0.76,1.935),
		rear_row(0.77,1.947,0.735,1.935),
		rear_row(0.84,1.94,0.70,1.935),
		rear_row(0.85,1.94,0.48,1.94)]
	for i in range(rows.size()-1):
		rear_band(rows[i],rows[i+1],paint)
	# Trunk seam, plate surround and narrow dark lower insert.
	rear_quad(-0.60,0.60,0.811,0.821,1.963,dark)
	rear_quad(-0.54,0.54,0.503,0.512,1.979,dark)
	rear_quad(-0.215,0.215,0.55,0.65,1.961,dark)
	rear_quad(-0.43,0.43,0.315,0.335,1.937,dark)
	# Join each horizontal fascia edge to the true last loft station so the corners are closed.
	var edge: Array = ring(1.94,0.75,0.85,0.29)
	for index in [0,11]:
		var p: Vector3 = edge[index]
		p.z -= 0.085
		p.x *= 0.93
		edge[index] = p
	for index in [1,10]:
		var p: Vector3 = edge[index]
		p.z -= 0.045
		edge[index] = p
	for index in [2,9]:
		var p: Vector3 = edge[index]
		p.z += 0.04
		edge[index] = p
	for side in [-1.0,1.0]:
		var right: bool = side > 0.0
		var outer_indices: Array = [11,10,9,8,7,6] if right else [0,1,2,3,4,5]
		var column: int = 4 if right else 0
		var match_rows: Array = [0,1,2,4,6,7]
		for k in range(outer_indices.size()-1):
			var a: Vector3 = edge[outer_indices[k]]
			var b: Vector3 = edge[outer_indices[k+1]]
			var c: Vector3 = rows[match_rows[k+1]][column]
			var d: Vector3 = rows[match_rows[k]][column]
			panel([a,b,c,d],paint,Vector3(side,0,1))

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
	# More forward windscreen base, stock two-door side-glass silhouette.
	var fl := Vector3(-0.735,0.875,-1.11)
	var fr := Vector3(0.735,0.875,-1.11)
	var rl := Vector3(-0.735,0.935,1.40)
	var rr := Vector3(0.735,0.935,1.40)
	var tl := Vector3(-0.59,1.30,-0.37)
	var tr := Vector3(0.59,1.30,-0.37)
	var bl := Vector3(-0.58,1.29,0.63)
	var br := Vector3(0.58,1.29,0.63)
	window_panel([fl,fr,tr,tl],Vector3(0,1,-1),0.04)
	window_panel([rl,bl,br,rr],Vector3(0,1,1),0.10)
	var roof_fl := Vector3(-0.48,1.35,-0.28)
	var roof_fr := Vector3(0.48,1.35,-0.28)
	var roof_bl := Vector3(-0.48,1.35,0.51)
	var roof_br := Vector3(0.48,1.35,0.51)
	panel([roof_fl,roof_fr,roof_br,roof_bl],paint,Vector3.UP)
	panel([tl,tr,roof_fr,roof_fl],paint,Vector3.UP)
	panel([bl,roof_bl,roof_br,br],paint,Vector3.UP)
	panel([tl,roof_fl,roof_bl,bl],paint,Vector3(-1,1,0))
	panel([tr,br,roof_br,roof_fr],paint,Vector3(1,1,0))
	for side in [-1.0,1.0]:
		var f: Vector3 = fl if side < 0 else fr
		var r: Vector3 = rl if side < 0 else rr
		var t: Vector3 = tl if side < 0 else tr
		var b: Vector3 = bl if side < 0 else br
		var lower_mid: Vector3 = f.lerp(r,0.60)
		var upper_mid: Vector3 = t.lerp(b,0.67)
		window_panel([f,lower_mid,upper_mid,t],Vector3(side,0,0),0.045)
		window_panel([lower_mid,r,b,upper_mid],Vector3(side,0,0),0.17)

# Flat low-poly round rear lamps, with two different diameters per side.
func rear_disc(x: float, y: float, z: float, radius: float, thickness: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thickness
	mesh.radial_segments = 40
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.rotation.x = PI/2
	mi.position = Vector3(x,y,z)
	add_child(mi)

func build_details() -> void:
	# Distinct rounded rectangular stock headlamps with individual reflector patches.
	var lens := mat(Color("#b7c4ce"),0.28,0.1)
	var reflector := mat(Color("#f1f0df"),0.32,0.12)
	front_quad(-0.036,0.036,0.653,0.708,-2.28,alloy)
	front_quad(0.012,0.046,0.647,0.675,-2.284,tail)
	for s in [-1.0,1.0]:
		panel([Vector3(s*0.30,0.602,-2.306),Vector3(s*0.69,0.602,-2.306),Vector3(s*0.75,0.62,-2.29),Vector3(s*0.765,0.71,-2.285),Vector3(s*0.73,0.751,-2.30),Vector3(s*0.30,0.745,-2.306)],dark,Vector3.FORWARD)
		panel([Vector3(s*0.316,0.615,-2.312),Vector3(s*0.68,0.615,-2.312),Vector3(s*0.735,0.635,-2.303),Vector3(s*0.748,0.70,-2.298),Vector3(s*0.72,0.735,-2.308),Vector3(s*0.318,0.732,-2.312)],lens,Vector3.FORWARD)
		for j in range(2):
			var cx: float = s*(0.40+float(j)*0.17)
			front_quad(cx-0.052,cx+0.052,0.638,0.71,-2.319,reflector)
		front_quad(s*0.59,s*0.675,0.465,0.50,-2.31,amber)
		# Fender marker, sculpted skirt, mirror and handle.
		box_at(Vector3(s*0.861,0.71,-1.03),Vector3(0.015,0.04,0.075),amber)
		box_at(Vector3(s*0.817,0.235,-0.15),Vector3(0.075,0.08,1.80),paint)
		box_at(Vector3(s*0.817,0.197,-0.15),Vector3(0.065,0.022,1.80),dark)
		box_at(Vector3(s*0.80,0.955,-0.87),Vector3(0.23,0.095,0.17),paint)
		box_at(Vector3(s*0.84,0.955,-0.78),Vector3(0.13,0.06,0.012),glass)
		box_at(Vector3(s*0.832,0.78,0.28),Vector3(0.016,0.033,0.16),dark)
		# Door shut lines follow the side surface, not a floating rectangle.
		panel([Vector3(s*0.843,0.76,-0.97),Vector3(s*0.846,0.76,-0.955),Vector3(s*0.835,0.27,-0.88),Vector3(s*0.832,0.27,-0.895)],dark,Vector3(s,0,0))
		panel([Vector3(s*0.847,0.76,0.53),Vector3(s*0.850,0.76,0.545),Vector3(s*0.838,0.27,0.45),Vector3(s*0.835,0.27,0.435)],dark,Vector3(s,0,0))
		# Four iconic circular tail lights, larger outer and smaller inner.
		for outer in [true,false]:
			var x: float = s*(0.61 if outer else 0.365)
			var rad: float = 0.108 if outer else 0.085
			rear_disc(x,0.705,1.951,rad+0.009,0.014,dark)
			rear_disc(x,0.705,1.962,rad,0.010,tail)
			rear_disc(x,0.705,1.969,rad*0.64,0.005,mat(Color("#d93236")))
		var foot := box_at(Vector3(s*0.59,1.035,1.64),Vector3(0.052,0.20,0.105),paint)
		foot.rotation.x = -0.29
		var endplate := box_at(Vector3(s*0.795,1.13,1.69),Vector3(0.018,0.075,0.205),paint)
		endplate.rotation.x = -0.10
	var wing := box_at(Vector3(0,1.145,1.69),Vector3(1.60,0.036,0.22),paint)
	wing.rotation.x = -0.10
	rear_quad(-0.10,0.10,0.35,0.39,1.98,dark)
	rear_quad(-0.155,0.155,0.566,0.624,1.975,alloy)
	box_at(Vector3(0.25,0.795,1.96),Vector3(0.07,0.035,0.013),alloy)
	box_at(Vector3(0.29,0.795,1.972),Vector3(0.025,0.035,0.010),tail)
	rear_disc(-0.59,0.23,1.90,0.052,0.13,alloy)
	rear_disc(-0.59,0.23,1.969,0.039,0.008,dark)

func cylinder_at(pos: Vector3, radius: float, depth: float, material: Material, segments: int = 12) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = maxi(segments,32)
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.rotation.z = PI/2
	mi.position = pos
	add_child(mi)

func build_wheel(side: float, z: float) -> void:
	var x: float = side * 0.765
	cylinder_at(Vector3(x,0.33,z),0.329,0.248,rubber,20)
	cylinder_at(Vector3(side*0.891,0.33,z),0.249,0.022,alloy,20)
	cylinder_at(Vector3(side*0.905,0.33,z),0.224,0.012,dark,20)
	for i in range(6):
		var a: float = TAU*float(i)/6.0
		var spoke := box_at(Vector3(side*0.915,0.33+cos(a)*0.136,z+sin(a)*0.136),Vector3(0.018,0.18,0.043),alloy)
		spoke.rotation.x = a
	cylinder_at(Vector3(side*0.928,0.33,z),0.067,0.021,alloy,12)

func build_livery() -> void:
	var teal := mat(Color("#007d83"))
	var black := mat(Color("#20252d"))
	for s in [-1.0,1.0]:
		var x: float = s*0.831
		panel([Vector3(x,0.39,-0.90),Vector3(x,0.39,0.68),Vector3(x,0.77,0.30),Vector3(x,0.77,-0.12)],teal,Vector3(s,0,0))
		panel([Vector3(x+s*0.003,0.40,-0.65),Vector3(x+s*0.003,0.40,-0.39),Vector3(x+s*0.003,0.76,0.12),Vector3(x+s*0.003,0.76,-0.14)],black,Vector3(s,0,0))
		var decal := Label3D.new()
		decal.text = "64"
		decal.font_size = 48
		decal.pixel_size = 0.004
		decal.modulate = Color("#f8f3e4")
		decal.position = Vector3(s*0.84,0.58,0.04)
		decal.rotation.y = s*PI/2
		add_child(decal)
