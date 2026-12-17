extends RefCounted
# A purely visual, original cockpit set. Three distinct cabin styles.
func bar(world: Node3D, root: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var n: MeshInstance3D = world.box(root,(a+b)*0.5,Vector3(width,width,a.distance_to(b)),mat)
	n.look_at(root.to_global(b),Vector3.UP if absf((b-a).normalized().dot(Vector3.UP))<0.98 else Vector3.FORWARD)
func ring(root: Node3D, at: Vector3, radius: float, mat: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius*0.78
	mesh.outer_radius = radius
	mesh.rings = 24
	mesh.ring_segments = 8
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	n.rotation.x = PI/2.0
	root.add_child(n)
func build(world: Node3D, root: Node3D, style: int) -> void:
	var dark: Material = world.mat(Color("#252a30"))
	var trim: Material = world.mat(Color("#747e83") if style!=0 else Color("#b4a88e"))
	var seat: Material = world.mat(Color("#4a535c"))
	var screen: Material = world.mat(Color("#173a44"))
	var cream: Material = world.mat(Color("#d4d9d3"))
	var width: float = 0.78 if style==2 else (1.20 if style==1 else 0.70)
	var roof: float = 0.56 if style==2 else 0.72
	var half: float = width
	world.box(root,Vector3(0,-0.76,0.20),Vector3(width*2.0,0.10,2.6),dark)
	world.box(root,Vector3(0,-0.39,-0.91),Vector3(width*2.0,0.47,0.35),dark)
	world.box(root,Vector3(0,-0.14,-1.03),Vector3(width*2.05,0.09,0.46),trim)
	# Outside-facing windows are open gaps between solid frames.
	for side in [-1.0,1.0]:
		world.box(root,Vector3(side*half,-0.38,0.04),Vector3(0.11,0.65,1.75),dark)
		world.box(root,Vector3(side*half,-0.04,0.05),Vector3(0.11,0.08,1.8),trim)
		bar(world,root,Vector3(side*half,-0.10,-1.08),Vector3(side*half*0.82,roof,-0.58),0.075,trim)
		bar(world,root,Vector3(side*half,-0.08,0.75),Vector3(side*half*0.82,roof,0.65),0.075,trim)
		bar(world,root,Vector3(side*half*0.82,roof,-0.58),Vector3(side*half*0.82,roof,0.65),0.09,trim)
		world.box(root,Vector3(side*half,-0.29,0.18),Vector3(0.10,0.06,0.70),cream)
		world.box(root,Vector3(side*half*0.48,-0.59,0.20),Vector3(half*0.70,0.14,0.58),seat)
		world.box(root,Vector3(side*half*0.48,-0.27,0.51),Vector3(half*0.70,0.66,0.14),seat)
		world.box(root,Vector3(side*half*0.48,0.10,0.52),Vector3(half*0.47,0.18,0.15),seat)
		if style!=2:
			ring(root,Vector3(side*half*0.48,-0.32,-0.54),0.16,trim)
			world.box(root,Vector3(side*half*0.48,-0.32,-0.54),Vector3(0.25,0.04,0.05),dark)
	bar(world,root,Vector3(-half*0.82,roof,-0.58),Vector3(half*0.82,roof,-0.58),0.07,trim)
	bar(world,root,Vector3(-half*0.82,roof,0.65),Vector3(half*0.82,roof,0.65),0.07,trim)
	if style!=2:
		world.box(root,Vector3(0,roof+0.04,0.12),Vector3(width*1.64,0.10,1.44),trim)
	else:
		bar(world,root,Vector3(0,roof,-0.58),Vector3(0,roof,0.65),0.065,trim)
	world.box(root,Vector3(0,-0.30,0.88),Vector3(width*1.90,1.12,0.12),dark)
	world.box(root,Vector3(0,-0.47,-0.08),Vector3(0.26,0.45,0.90),trim)
	for j in range(4):
		world.box(root,Vector3(-0.075+float(j)*0.05,-0.21,-0.32),Vector3(0.025,0.15,0.045),dark)
	for i in range(5):
		var x: float = -width*0.77+float(i)*width*0.385
		if style==0:
			var dial := CylinderMesh.new()
			dial.top_radius = 0.085
			dial.bottom_radius = 0.085
			dial.height = 0.025
			dial.radial_segments = 24
			var n := MeshInstance3D.new()
			n.mesh = dial
			n.rotation.x = PI/2.0
			n.position = Vector3(x,-0.31,-0.72)
			n.material_override = screen
			root.add_child(n)
			ring(root,n.position+Vector3.BACK*0.015,0.087,trim)
			var needle := Node3D.new()
			needle.position = n.position+Vector3.BACK*0.035
			root.add_child(needle)
			world.box(needle,Vector3(0,0.026,0),Vector3(0.008,0.060,0.008),cream)
			world.needles.append(needle)
		else:
			var sw: float = width*0.33
			world.box(root,Vector3(x,-0.31,-0.73),Vector3(sw,0.24,0.035),trim)
			world.box(root,Vector3(x,-0.31,-0.705),Vector3(sw*0.9,0.20,0.02),screen)
			var display := Label3D.new()
			display.font_size = 24
			display.pixel_size = 0.0028
			display.modulate = Color("#a6e5c8")
			display.position = Vector3(x,-0.31,-0.689)
			root.add_child(display)
			world.jet_displays.append(display)
		for j in range(3):
			world.box(root,Vector3(x+float(j-1)*0.045,-0.47,-0.72),Vector3(0.026,0.026,0.035),cream)
	if style==2:
		world.box(root,Vector3(0,-0.42,-0.40),Vector3(0.05,0.28,0.05),dark)
		world.box(root,Vector3(0,-0.28,-0.40),Vector3(0.09,0.06,0.08),trim)
	# Decorative nose visible through the windscreen when looking downward.
	var hood: MeshInstance3D = world.box(root,Vector3(0,-0.39,-1.62),Vector3(width*1.2,0.16,1.12),trim)
	hood.rotation.x = -0.12
