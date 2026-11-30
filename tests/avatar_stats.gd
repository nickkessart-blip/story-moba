extends SceneTree

func _init() -> void:
	for id in ["kenta", "ten", "rin", "mira", "grom"]:
		var path := "res://assets_src/models/heroes/%s_body.res" % id
		if not ResourceLoader.exists(path):
			print(id, " missing")
			continue
		var am := load(path) as ArrayMesh
		var tris := 0
		var mats: Array[String] = []
		for s in am.get_surface_count():
			var arrays := am.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and not idx.is_empty():
				tris += idx.size() / 3
			else:
				tris += arrays[Mesh.ARRAY_VERTEX].size() / 3
			var m := am.surface_get_material(s)
			mats.append(m.resource_name if m else "?")
		print("AVSTATS %s tris=%d surfaces=%d mats=%s" % [id, tris, am.get_surface_count(), mats])
	quit()
