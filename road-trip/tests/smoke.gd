extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene := preload("res://journey.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.chunks.size()==7)
	assert(scene.car!=null and scene.walker!=null and scene.camera!=null)
	scene.refresh_chunks(12)
	await process_frame
	assert(scene.chunks.size()==7)
	scene.refresh_chunks(0)
	scene.interact()
	assert(not scene.driving)
	scene.interact()
	assert(scene.driving)
	print("Desert Miles smoke checks passed")
	quit(0)
