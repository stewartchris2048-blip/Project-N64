extends Node3D
# Batched decorative scenery. The game retains a flat ground collision surface.
func batch(mesh: Mesh, mat: Material, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i,transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func cube(pos: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(size),pos)

func build(field: Material, forest: Material, asphalt: Material, concrete: Material, roof: Material, white: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 704
	var plots: Array[Transform3D] = []
	var peaks: Array[Transform3D] = []
	var desert: Array[Transform3D] = []
	var snow: Array[Transform3D] = []
	var woods: Array[Transform3D] = []
	var rivers: Array[Transform3D] = []
	var roads: Array[Transform3D] = []
	var buildings: Array[Transform3D] = []
	var roofs: Array[Transform3D] = []
	var markings: Array[Transform3D] = []
	for x in range(-31,32):
		for z in range(-33,34):
			var p := Vector3(float(x)*1850.0,0,float(z)*1750.0)
			if absf(p.x)<3000.0 and absf(p.z)<4200.0:
				continue
			if rng.randf()<0.82:
				var target: Array[Transform3D] = plots
				if p.x>15000.0:
					target = desert
				elif p.z< -25000.0:
					target = snow
				elif p.x< -15000.0:
					target = woods
				# Distinct, separated decorative land patches; not coplanar overlays.
				target.append(cube(p+Vector3.DOWN*0.30,Vector3(rng.randf_range(1100,1640),0.18,rng.randf_range(1100,1550))))
				if target==woods and rng.randf()<0.3:
					peaks.append(cube(p+Vector3.UP*18.0,Vector3(90,36,90)))
			if absf(p.x)>8000.0 and rng.randf()<0.10:
				var height: float = rng.randf_range(180.0,850.0)
				peaks.append(cube(p+Vector3.UP*height*0.5,Vector3(rng.randf_range(500,1200),height,rng.randf_range(600,1350))))
	for center in [Vector3(-11500,0,-13000),Vector3(14000,0,15000),Vector3(8000,0,-19000),Vector3(-15000,0,12500)]:
		roads.append(cube(center,Vector3(60,0.04,2200)))
		for i in range(40):
			markings.append(cube(center+Vector3(0,0.05,-1050.0+float(i)*53.0),Vector3(0.8,0.02,20)))
		for i in range(5):
			var p: Vector3 = center+Vector3(100,6,-200+float(i)*40)
			buildings.append(cube(p,Vector3(30,12,30)))
			roofs.append(cube(p+Vector3.UP*6.5,Vector3(31,1,31)))
	for center in [Vector3(9000,0,8000),Vector3(-8000,0,-5000),Vector3(14000,0,-9000),Vector3(-13000,0,18000),Vector3(26000,0,32000),Vector3(-31000,0,-18000),Vector3(42000,0,-35000),Vector3(-42000,0,31000)]:
		for i in range(12):
			roads.append(cube(center+Vector3(0,0.01,float(i)*130),Vector3(900,0.03,10)))
			for j in range(10):
				var height: float = rng.randf_range(5,32)
				var p: Vector3 = center+Vector3(-430+float(j)*85,height*0.5,float(i)*130+35)
				buildings.append(cube(p,Vector3(28,height,35)))
				roofs.append(cube(p+Vector3.UP*(height*0.5+0.4),Vector3(29,0.8,36)))
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var mountain := CylinderMesh.new()
	mountain.top_radius = 0.10
	mountain.bottom_radius = 0.50
	mountain.height = 1.0
	mountain.radial_segments = 7
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_color = Color("#bd9e73")
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color("#c7d1d1")
	var river_mat := StandardMaterial3D.new()
	river_mat.albedo_color = Color("#4a8196")
	for i in range(65):
		var zz: float = -55000.0+float(i)*1700.0
		var xx: float = -6500.0+sin(float(i)*0.20)*3500.0
		rivers.append(cube(Vector3(xx,-0.12,zz),Vector3(240,0.16,1670)))
	batch(unit,field,plots)
	batch(unit,sand_mat,desert)
	batch(unit,snow_mat,snow)
	batch(unit,forest,woods)
	batch(unit,river_mat,rivers)
	batch(mountain,forest,peaks)
	batch(unit,asphalt,roads)
	batch(unit,concrete,buildings)
	batch(unit,roof,roofs)
	batch(unit,white,markings)
