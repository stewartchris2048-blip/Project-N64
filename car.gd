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

func mat(c: Color, rough: float = 0.7, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _ready() -> void:
	paint = mat(palette[0], 0.40, 0.12)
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
		for z in [-1.39, 1.275]:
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
			st.set_normal(n)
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
	return [
		Vector3(-w*0.89,bottom,z),Vector3(-w*0.96,bottom+0.045,z),
		Vector3(-w,maxf(bottom+0.06,0.55),z),Vector3(-w*0.99,top-0.115,z),
		Vector3(-w*0.87,top-0.027,z),Vector3(-w*0.64,top,z),
		Vector3(w*0.64,top,z),Vector3(w*0.87,top-0.027,z),
		Vector3(w*0.99,top-0.115,z),Vector3(w,maxf(bottom+0.06,0.55),z),
		Vector3(w*0.96,bottom+0.045,z),Vector3(w*0.89,bottom,z)
	]

func build_body() -> void:
	# 4.60 m overall body, 1.785 m nominal fender width, 2.665 m wheelbase.
	# A low nose, subtly rising hood, separate rounded shoulders and short trunk.
	var specs: Array = [
		[-2.30,0.775,0.76,0.22],[-2.23,0.845,0.79,0.19],
		[-1.89,0.855,0.80,0.20],[-1.77,0.875,0.81,0.26],
		[-1.69,0.8925,0.82,0.49],[-1.59,0.8925,0.83,0.60],
		[-1.39,0.8925,0.84,0.69],[-1.19,0.8925,0.85,0.60],
		[-1.09,0.88,0.86,0.49],[-1.01,0.85,0.87,0.26],
		[-0.75,0.83,0.88,0.23],[0.25,0.83,0.89,0.23],
		[0.80,0.86,0.91,0.24],[0.895,0.88,0.92,0.26],
		[0.975,0.8925,0.93,0.49],[1.075,0.8925,0.94,0.60],
		[1.275,0.8925,0.94,0.69],[1.475,0.8925,0.94,0.60],
		[1.575,0.89,0.94,0.49],[1.655,0.875,0.94,0.26],
		[2.08,0.855,0.93,0.22],[2.24,0.83,0.91,0.22],
		[2.30,0.79,0.84,0.26]]
	var rings: Array = []
	for spec in specs:
		rings.append(ring(spec[0],spec[1],spec[2],spec[3]))
	for i in range(rings.size()-1):
		var r: Array = rings[i]
		var t: Array = rings[i+1]
		for j in range(12):
			var k: int = (j+1)%12
			var mid: Vector3 = (r[j]+r[k]+t[j]+t[k])*0.25
			var direction := Vector3(mid.x,mid.y-0.55,0)
			if j >= 4 and j <= 6:
				direction = Vector3.UP
			if j == 11:
				direction = Vector3.DOWN
			panel([r[j],r[k],t[k],t[j]],dark if j == 11 else paint,direction)
	panel(rings[0],paint,Vector3.FORWARD)
	panel(rings[-1],paint,Vector3.BACK)
	box_at(Vector3(0,0.28,0),Vector3(1.26,0.13,3.70),dark)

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
	# Longer windshield rake, curved roof shoulders and flowing C-pillar.
	var fl := Vector3(-0.738,0.865,-0.93)
	var fr := Vector3(0.738,0.865,-0.93)
	var rl := Vector3(-0.738,0.925,1.48)
	var rr := Vector3(0.738,0.925,1.48)
	var tl := Vector3(-0.57,1.30,-0.22)
	var tr := Vector3(0.57,1.30,-0.22)
	var bl := Vector3(-0.56,1.29,0.72)
	var br := Vector3(0.56,1.29,0.72)
	window_panel([fl,fr,tr,tl],Vector3(0,1,-1),0.045)
	window_panel([rl,bl,br,rr],Vector3(0,1,1),0.10)
	var roof_fl := Vector3(-0.43,1.36,-0.14)
	var roof_fr := Vector3(0.43,1.36,-0.14)
	var roof_bl := Vector3(-0.43,1.35,0.63)
	var roof_br := Vector3(0.43,1.35,0.63)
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
		var lower_mid: Vector3 = f.lerp(r,0.54)
		var upper_mid: Vector3 = t.lerp(b,0.62)
		window_panel([f,lower_mid,upper_mid,t],Vector3(side,0,0),0.055)
		window_panel([lower_mid,r,b,upper_mid],Vector3(side,0,0),0.15)

# Flat low-poly round rear lamps, with two different diameters per side.
func rear_disc(x: float, y: float, z: float, radius: float, thickness: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thickness
	mesh.radial_segments = 16
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.rotation.x = PI/2
	mi.position = Vector3(x,y,z)
	add_child(mi)

func build_details() -> void:
	# Rectangular grille and deep three-part bumper intakes.
	box_at(Vector3(0,0.685,-2.309),Vector3(0.51,0.12,0.035),dark)
	box_at(Vector3(0,0.395,-2.309),Vector3(0.83,0.25,0.035),dark)
	for i in range(5):
		box_at(Vector3(0,0.315+float(i)*0.042,-2.331),Vector3(0.79,0.009,0.009),alloy)
	box_at(Vector3(0,0.185,-2.27),Vector3(1.60,0.055,0.14),dark)
	box_at(Vector3(0.12,0.69,-2.335),Vector3(0.068,0.055,0.008),alloy)
	box_at(Vector3(0.15,0.677,-2.342),Vector3(0.032,0.027,0.006),tail)
	for s in [-1.0,1.0]:
		# Angular R34 headlamp housing; two brighter projector regions.
		panel([Vector3(s*0.29,0.62,-2.313),Vector3(s*0.77,0.65,-2.313),Vector3(s*0.78,0.755,-2.313),Vector3(s*0.32,0.752,-2.313)],dark,Vector3.FORWARD)
		panel([Vector3(s*0.33,0.638,-2.321),Vector3(s*0.73,0.665,-2.321),Vector3(s*0.735,0.739,-2.321),Vector3(s*0.35,0.737,-2.321)],lamp,Vector3.FORWARD)
		box_at(Vector3(s*0.51,0.69,-2.33),Vector3(0.026,0.088,0.009),alloy)
		box_at(Vector3(s*0.67,0.37,-2.313),Vector3(0.21,0.16,0.033),dark)
		box_at(Vector3(s*0.70,0.50,-2.315),Vector3(0.12,0.036,0.035),amber)
		# Fender marker, door sill, mirror and handle.
		box_at(Vector3(s*0.849,0.70,-0.96),Vector3(0.017,0.047,0.10),amber)
		box_at(Vector3(s*0.84,0.24,-0.08),Vector3(0.083,0.12,1.70),paint)
		box_at(Vector3(s*0.84,0.18,-0.08),Vector3(0.085,0.035,1.74),dark)
		box_at(Vector3(s*0.80,0.955,-0.66),Vector3(0.25,0.11,0.18),paint)
		box_at(Vector3(s*0.84,0.955,-0.558),Vector3(0.15,0.07,0.012),glass)
		box_at(Vector3(s*0.837,0.77,0.34),Vector3(0.02,0.032,0.17),dark)
		# Four iconic circular tail lights, larger outer and smaller inner.
		for outer in [true,false]:
			var x: float = s*(0.64 if outer else 0.38)
			var rad: float = 0.124 if outer else 0.094
			rear_disc(x,0.685,2.315,rad+0.013,0.035,dark)
			rear_disc(x,0.685,2.340,rad,0.024,tail)
			rear_disc(x,0.685,2.354,rad*0.66,0.008,mat(Color("#d93236")))
		box_at(Vector3(s*0.59,1.045,1.84),Vector3(0.075,0.21,0.17),paint)
		box_at(Vector3(s*0.82,1.15,1.86),Vector3(0.025,0.095,0.30),paint)
	box_at(Vector3(0,1.16,1.86),Vector3(1.67,0.045,0.29),paint)
	box_at(Vector3(0,0.40,2.314),Vector3(1.42,0.13,0.04),dark)
	box_at(Vector3(0,0.57,2.325),Vector3(0.30,0.115,0.035),alloy)
	box_at(Vector3(0.25,0.83,2.317),Vector3(0.07,0.035,0.013),alloy)
	box_at(Vector3(0.29,0.83,2.33),Vector3(0.025,0.035,0.010),tail)
	rear_disc(-0.59,0.25,2.33,0.067,0.13,alloy)
	rear_disc(-0.59,0.25,2.399,0.045,0.012,dark)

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
	var x: float = side * 0.765
	cylinder_at(Vector3(x,0.33,z),0.329,0.248,rubber,16)
	cylinder_at(Vector3(side*0.891,0.33,z),0.230,0.022,alloy,16)
	cylinder_at(Vector3(side*0.905,0.33,z),0.205,0.012,dark,16)
	for i in range(6):
		var a: float = TAU*float(i)/6.0
		var spoke := box_at(Vector3(side*0.915,0.33+cos(a)*0.123,z+sin(a)*0.123),Vector3(0.018,0.17,0.043),alloy)
		spoke.rotation.x = a
	cylinder_at(Vector3(side*0.928,0.33,z),0.067,0.021,alloy,12)
