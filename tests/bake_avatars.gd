extends Node3D
## Bake merged CC0 avatar meshes into res://assets_src/models/heroes/<id>_body.res.
## Run once after changing parts/atlases:
##   $env:BAKE_AVATARS='1'
##   godot --headless --path . res://tests/bake_avatars.tscn

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets_src/models/heroes")
	for id in HeroAvatar.CONFIGS.keys():
		var av := HeroAvatar.new()
		add_child(av)
		var ok := av.build(String(id))
		var mi := av.find_child("MergedBody", true, false) as MeshInstance3D
		print("BAKE %s ok=%s mesh=%s" % [id, ok, mi.mesh if mi else null])
		av.queue_free()
		await get_tree().process_frame
	print("BAKE DONE")
	get_tree().quit()
