extends SceneTree


func _init() -> void:
	var dir := "res://assets_src/thirdparty/loot/"
	for n in ["Gold_Bars_Stack_Small", "Gold_Nugget_Medium", "Copper_Bar", "Potion_1", "Scroll_1", "torch", "lantern", "pickaxe"]:
		var path: String = dir + n + ".gltf"
		var ps := load(path) as PackedScene
		print(n, " ps=", ps != null)
		if ps != null:
			var inst := ps.instantiate()
			var meshes := inst.find_children("*", "MeshInstance3D", true, false)
			print("  meshes=", meshes.size(), " node=", inst.name)
			inst.free()
	quit()
