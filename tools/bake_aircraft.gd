extends SceneTree
# Explicit one-time migration. Existing edited model scenes are never replaced.
const AIRCRAFT = preload("res://aircraft.gd")
const AIRLINER = preload("res://airliner.gd")
const BUSINESS = preload("res://business_jet.gd")
const EXTRA = preload("res://extra_aircraft.gd")
const SUPERJUMBO = preload("res://superjumbo.gd")
const COASTAL = preload("res://coastal_jet.gd")
const CARGO = preload("res://cargo_jet.gd")
const STRATOS = preload("res://stratos_x3.gd")
const NOVA = preload("res://nova_jet.gd")
const SILVER = preload("res://silver_jet.gd")
const BIPLANE = preload("res://biplane.gd")
const SKYLINER = preload("res://skyliner.gd")

func _initialize() -> void:
	call_deferred("run")

func own_children(node: Node, scene_root: Node) -> void:
	var index: int = 0
	for child in node.get_children():
		index += 1
		if str(child.name).begins_with("@"):
			var kind: String = child.get_class()
			if child is MeshInstance3D and child.mesh!=null:
				kind = child.mesh.get_class()
			child.name = "%s_%03d" % [kind,index]
		child.owner = scene_root
		own_children(child,scene_root)

func run() -> void:
	var folder: String = ProjectSettings.globalize_path("res://AircraftModels")
	var err: int = DirAccess.make_dir_recursive_absolute(folder)
	if err!=OK:
		push_error("Cannot create AircraftModels: "+str(err))
		quit(1)
		return
	for index in range(18):
		var plane: Node3D
		match index:
			0: plane = AIRCRAFT.new()
			1: plane = AIRLINER.new()
			2: plane = BUSINESS.new()
			9: plane = SUPERJUMBO.new()
			10: plane = COASTAL.new()
			11: plane = CARGO.new()
			12: plane = STRATOS.new()
			13: plane = NOVA.new()
			14: plane = SILVER.new()
			15,16:
				var bi := BIPLANE.new()
				bi.variant = index-15
				plane = bi
			17: plane = SKYLINER.new()
			_:
				var extra := EXTRA.new()
				extra.variant = index-3
				plane = extra
		var path: String = plane.call("model_scene_path")
		if FileAccess.file_exists(path):
			print("Preserving existing editable scene: ",path)
			plane.free()
			continue
		plane.set("bake_model_only",true)
		root.add_child(plane)
		plane.set_physics_process(false)
		var model: Node3D = plane.get("exterior")
		if model==null or model.get_child_count()==0:
			push_error("Empty model: "+path)
			quit(1)
			return
		model.name = path.get_file().get_basename()
		own_children(model,model)
		var packed := PackedScene.new()
		err = packed.pack(model)
		if err==OK:
			err = ResourceSaver.save(packed,path)
		if err!=OK:
			push_error("Saving editable model failed: "+path+" "+str(err))
			quit(1)
			return
		print("Baked ",path," with ",model.get_child_count()," direct parts")
		plane.free()
	print("Eighteen editable model scenes ready")
	quit(0)
