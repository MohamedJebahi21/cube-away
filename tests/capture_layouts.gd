extends SceneTree
## Local visual capture harness for layout review.
##
##   godot --path . --script res://tests/capture_layouts.gd
##
## Renders the entry scenes at fixed sizes into artifacts/layout-check/. Run it
## windowed (not --headless): the headless renderer cannot read back the image.
## The output folder is Git-ignored, so captures never enter the repository.

const TARGETS: Array[Dictionary] = [
	{"name": "home-portrait", "scene": "res://scenes/home_menu.tscn", "size": Vector2i(720, 1280)},
	{"name": "home-small", "scene": "res://scenes/home_menu.tscn", "size": Vector2i(360, 640)},
	{"name": "home-landscape", "scene": "res://scenes/home_menu.tscn", "size": Vector2i(1280, 720)},
	{"name": "campaign-portrait", "scene": "res://scenes/main.tscn", "size": Vector2i(720, 1280)},
	{"name": "campaign-small", "scene": "res://scenes/main.tscn", "size": Vector2i(360, 640)},
	{"name": "arrow-hunt-portrait", "scene": "res://scenes/arrow_hunt.tscn", "size": Vector2i(720, 1280)},
	{"name": "arrow-hunt-small", "scene": "res://scenes/arrow_hunt.tscn", "size": Vector2i(360, 640)},
]
const OUTPUT_DIRECTORY := "res://artifacts/layout-check"


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIRECTORY))
	for target in TARGETS:
		var packed := load(str(target.scene)) as PackedScene
		if packed == null:
			print("SKIP %s (scene did not load)" % target.scene)
			continue
		var viewport := SubViewport.new()
		viewport.size = target.size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		viewport.add_child(packed.instantiate())
		for frame in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var path := "%s/%s.png" % [OUTPUT_DIRECTORY, target.name]
		image.save_png(path)
		print("SAVED %s (%dx%d)" % [path, image.get_width(), image.get_height()])
		viewport.queue_free()
		await process_frame
	quit()
