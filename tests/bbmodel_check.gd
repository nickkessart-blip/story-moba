extends Node3D
## QA: проверяет загрузку всех .bbmodel через BBModel без запуска игры.
## Сканирует assets_src/models рекурсивно, чтобы новые модели попадали в проверку
## автоматически.

func _ready() -> void:
	var paths: Array = []
	_collect("res://assets_src/models", paths)
	paths.sort()
	var failures := 0
	for p in paths:
		var model := BBModel.load_model(p)
		if model == null:
			print("BBCHECK FAIL ", p)
			failures += 1
			continue
		var meshes := 0
		var surfaces := 0
		var tris := 0
		var aabb := AABB()
		var first := true
		for child in model.get_children():
			if child is MeshInstance3D:
				meshes += 1
				var mi := child as MeshInstance3D
				if mi.mesh is ArrayMesh:
					var am := mi.mesh as ArrayMesh
					surfaces += am.get_surface_count()
					for s in am.get_surface_count():
						var arrays := am.surface_get_arrays(s)
						var idx = arrays[Mesh.ARRAY_INDEX]
						if idx is PackedInt32Array and not idx.is_empty():
							tris += idx.size() / 3
						else:
							var verts = arrays[Mesh.ARRAY_VERTEX]
							if verts is PackedVector3Array:
								tris += verts.size() / 3
				var box := mi.get_aabb()
				box.position *= mi.scale
				box.size *= mi.scale
				if first:
					aabb = box
					first = false
				else:
					aabb = aabb.merge(box)
		print("BBCHECK %s meshes=%d surfaces=%d tris=%d aabb=%s" % [p, meshes, surfaces, tris, aabb])
		var parts := BBModel.load_parts(p)
		if parts != null:
			var names: Array = []
			_collect_names(parts, names, 0)
			print("BBPARTS %s nodes=%d [%s]" % [p, names.size(), ", ".join(names.slice(0, 8))])
		model.queue_free()
		if parts != null:
			parts.queue_free()
	print("BBCHECK DONE models=%d failures=%d" % [paths.size(), failures])
	get_tree().quit()


func _collect_names(node: Node, out: Array, depth: int) -> void:
	if depth > 3:
		return
	for child in node.get_children():
		if child is MeshInstance3D:
			continue
		out.append(child.name)
		_collect_names(child, out, depth + 1)


func _collect(dir_path: String, out: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := dir_path + "/" + name
		if dir.current_is_dir():
			_collect(full, out)
		elif name.ends_with(".bbmodel"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
