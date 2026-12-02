class_name HeroAvatar
extends Node3D
## Скелетный CC0-герой (Quaternius Universal rig) вместо Node3D-манекена.
##
## Одежда собирается из нескольких Quaternius-аутфитов: меши сливаются по
## материалу в один ArrayMesh, поэтому 3 материала = 3 draw call вместо 10.
## Анимации — UAL1 (CC0) без ретаргета, оружие — KayKit (CC0), материалы —
## общий cel-шейдер проекта. Узел сам читает состояние Unit.

const UAL1 := preload("res://assets_src/thirdparty/quaternius/anim/ual1.glb")
const RANGER_M := "res://assets_src/thirdparty/quaternius/outfits/Male_Ranger.gltf"
const PEASANT_M := "res://assets_src/thirdparty/quaternius/outfits/Male_Peasant.gltf"
const PEASANT_F := "res://assets_src/thirdparty/quaternius/outfits/Female_Peasant.gltf"
const TEX := "res://assets_src/textures/heroes/"

const KENTA_SKIN := preload("res://assets_src/textures/heroes/kenta_skin.png")
const FEMALE_SKIN := preload("res://assets_src/textures/heroes/female_skin.png")
const EYE_PATH := "res://assets_src/textures/heroes/eye_brown.png"
const BASE_F := "res://assets_src/thirdparty/quaternius/base/Superhero_Female_FullBody.gltf"
const BASE_M := "res://assets_src/thirdparty/quaternius/base/Superhero_Male_FullBody.gltf"
const HAIR_BUNS := "res://assets_src/thirdparty/quaternius/base/Hair_Buns.gltf"
const HAIR_LONG := "res://assets_src/thirdparty/quaternius/base/Hair_Long.gltf"
const HAIR_BEARD := "res://assets_src/thirdparty/quaternius/base/Hair_Beard.gltf"
const HEAD_CROP := ["Head", "neck_01"]

const SWORD_E := "res://assets_src/thirdparty/kaykit/weapons/sword_E.gltf"
const SWORD_B := "res://assets_src/thirdparty/kaykit/weapons/sword_B.gltf"
const BOW := "res://assets_src/thirdparty/kaykit/weapons/bow_A_withString.gltf"
const STAFF := "res://assets_src/thirdparty/kaykit/weapons/staff_A.gltf"
const HAMMER := "res://assets_src/thirdparty/kaykit/weapons/hammer_A.gltf"

const RANGER_PARTS := ["Male_Ranger_Body", "Male_Ranger_Body_Belt_1", "Male_Ranger_Body_Belt_2",
	"Male_Ranger_Legs", "Male_Ranger_Arms", "Male_Ranger_Arms_Bracer", "Male_Ranger_Head_Hood"]
const RANGER_PARTS_OPEN := RANGER_PARTS
const HOOD_M := ["Male_Ranger_Head_Hood"]
const HOOD_F := ["Female_Ranger_Head_Hood"]
const PEASANT_M_PARTS := ["Male_Peasant_Arms", "Male_Peasant_Body", "Male_Peasant_Feet", "Male_Peasant_Legs"]
const PEASANT_F_PARTS := ["Female_Peasant_Arms", "Female_Peasant_Body", "Female_Peasant_Feet", "Female_Peasant_Legs"]

## parts: список файлов и имён мешей (объединяются в один скин).
## atlases: имя материала -> наша painted-текстура.
## weapon_scale/rot: подгонка KayKit-оружия под hand_r.
const CONFIGS := {
	"kenta": {
		"parts": [
			{"file": RANGER_M, "meshes": RANGER_PARTS},
			{"file": PEASANT_M, "meshes": ["Male_Peasant_Feet"]},
			{"file": BASE_M, "meshes": ["SuperHero_Male", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
		],
		"atlases": {"MI_Ranger": TEX + "kenta_ranger_atlas.png", "MI_Peasant": TEX + "kenta_peasant_atlas.png"},
		"skin": KENTA_SKIN,
		"weapon": SWORD_E, "weapon_scale": 0.30, "weapon_rot": Vector3(90, 0, 0), "weapon_pos": Vector3(0, 0.08, 0),
		"attack": "Sword_Attack",
		"scarf": Color(0.34, 0.22, 0.55), "eyes": true, "mask": "cloth",
		"hair": Color(0.10, 0.10, 0.12),
		"skins": [
			{},
			{"cloth_tint": Color(1.35, 1.22, 0.72), "scarf": Color(0.72, 0.58, 0.24), "eye_color": Color(1.0, 0.92, 0.55), "mask": "hood",
				"accessory": "res://assets_src/models/heroes/accessories/kenta_mask.glb", "accessory_pos": Vector3(0, 0.06, 0), "accessory_tint": Color(1.15, 0.95, 0.55)},
			{"cloth_tint": Color(0.44, 0.30, 0.34), "scarf": Color(0.62, 0.10, 0.10), "eye_color": Color(1.0, 0.22, 0.18)},
		],
		"scale": 0.97,
	},
	"ten": {
		"parts": [
			{"file": RANGER_M, "meshes": RANGER_PARTS},
			{"file": PEASANT_M, "meshes": ["Male_Peasant_Feet"]},
			{"file": BASE_M, "meshes": ["SuperHero_Male", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
		],
		"atlases": {"MI_Ranger": TEX + "ten_ranger_atlas.png", "MI_Peasant": TEX + "ten_peasant_atlas.png"},
		"skin": KENTA_SKIN,
		"weapon": SWORD_B, "weapon_scale": 0.45, "weapon_rot": Vector3(90, 0, 0), "weapon_pos": Vector3(0, 0.08, 0),
		"attack": "Sword_Attack",
		"scarf": Color(0.24, 0.10, 0.16), "eyes": true, "mask": "cloth",
		"eye_color": Color(1.0, 0.28, 0.22),
		"hair": Color(0.08, 0.06, 0.10),
		"tint": Color(0.78, 0.76, 0.95),
		"skins": [
			{},
			{"cloth_tint": Color(1.28, 1.24, 1.34), "hair": Color(0.82, 0.80, 0.78), "scarf": Color(0.55, 0.52, 0.58),
				"accessory": "res://assets_src/models/heroes/accessories/ten_collar.glb"},
			{"cloth_tint": Color(1.32, 0.52, 0.54), "hair": Color(0.08, 0.05, 0.06), "scarf": Color(0.85, 0.12, 0.10), "eye_color": Color(1.0, 0.15, 0.12),
				"accessory": "res://assets_src/models/heroes/accessories/ten_collar.glb", "accessory_tint": Color(1.2, 0.55, 0.55)},
		],
		"scale": 0.97,
	},
	"rin": {
		"parts": [
			{"file": PEASANT_F, "meshes": PEASANT_F_PARTS},
			{"file": BASE_F, "meshes": ["Superhero_Female", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
			{"file": HAIR_BUNS, "meshes": ["Hair_Buns"]},
		],
		"atlases": {"MI_Peasant": TEX + "rin_peasant_atlas.png"},
		"skin": FEMALE_SKIN,
		"weapon": BOW, "weapon_scale": 0.55, "weapon_rot": Vector3(0, 0, 90), "weapon_pos": Vector3(0, 0.08, 0.16),
		"attack": "Spell_Simple_Shoot",
		"scarf": Color(0.55, 0.12, 0.12), "eyes": false, "mask": "cloth",
		"hair": Color(0.55, 0.15, 0.10),
		"tint": Color(1.0, 0.80, 0.80),
		"skins": [
			{},
			{"cloth_tint": Color(0.85, 1.28, 0.82), "hair": Color(0.78, 0.62, 0.30), "scarf": Color(0.32, 0.52, 0.34),
				"accessory": "res://assets_src/models/heroes/accessories/rin_goggles.glb", "accessory_pos": Vector3(0, 0.075, -0.045), "accessory_scale": 0.82},
			{"cloth_tint": Color(0.55, 0.66, 1.32), "hair": Color(0.10, 0.09, 0.12), "scarf": Color(0.24, 0.34, 0.62),
				"accessory": "res://assets_src/models/heroes/accessories/rin_goggles.glb", "accessory_pos": Vector3(0, 0.075, -0.045), "accessory_scale": 0.82, "accessory_tint": Color(0.7, 0.85, 1.2)},
		],
		"scale": 0.97,
	},
	"mira": {
		"parts": [
			{"file": PEASANT_F, "meshes": PEASANT_F_PARTS},
			{"file": BASE_F, "meshes": ["Superhero_Female", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
			{"file": HAIR_LONG, "meshes": ["Hair_Long"]},
		],
		"atlases": {"MI_Peasant": TEX + "mira_peasant_atlas.png"},
		"skin": FEMALE_SKIN,
		"weapon": STAFF, "weapon_scale": 0.60, "weapon_rot": Vector3(0, 0, 0), "weapon_pos": Vector3(0, 0.08, 0.14),
		"attack": "Spell_Simple_Shoot",
		"scarf": Color(0.62, 0.58, 0.72), "eyes": false, "mask": "cloth",
		"hair": Color(0.82, 0.80, 0.72),
		"tint": Color(1.08, 1.04, 1.02),
		"skins": [
			{},
			{"cloth_tint": Color(1.32, 1.12, 0.64), "hair": Color(0.88, 0.72, 0.38), "scarf": Color(0.72, 0.58, 0.28),
				"accessory": "res://assets_src/models/heroes/accessories/mira_circlet.glb", "accessory_pos": Vector3(0, 0.03, 0)},
			{"cloth_tint": Color(0.56, 0.64, 1.28), "hair": Color(0.10, 0.10, 0.14), "scarf": Color(0.28, 0.36, 0.62)},
		],
		"scale": 0.97,
	},
	"grom": {
		"parts": [
			{"file": PEASANT_M, "meshes": PEASANT_M_PARTS},
			{"file": RANGER_M, "meshes": ["Male_Ranger_Acc_Pauldron"]},
			{"file": BASE_M, "meshes": ["SuperHero_Male", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
			{"file": HAIR_BEARD, "meshes": ["Hair_Beard"]},
		],
		"atlases": {"MI_Peasant": TEX + "grom_peasant_atlas.png", "MI_Ranger": TEX + "grom_ranger_atlas.png"},
		"skin": KENTA_SKIN,
		"weapon": HAMMER, "weapon_scale": 0.45, "weapon_rot": Vector3(0, 0, 0), "weapon_pos": Vector3(0.04, 0.05, 0.06),
		"attack": "Sword_Attack",
		"scarf": Color(0.30, 0.18, 0.12), "eyes": false, "mask": "none",
		"hair": Color(0.26, 0.18, 0.12),
		"tint": Color(0.90, 0.92, 0.95),
		"skins": [
			{},
			{"cloth_tint": Color(1.28, 0.90, 0.55), "hair": Color(0.72, 0.32, 0.12), "scarf": Color(0.62, 0.32, 0.14),
				"accessory": "res://assets_src/models/heroes/accessories/grom_helm.glb", "accessory_pos": Vector3(0, 0.07, 0)},
			{"cloth_tint": Color(0.58, 0.72, 1.26), "hair": Color(0.86, 0.86, 0.84), "scarf": Color(0.36, 0.46, 0.62),
				"accessory": "res://assets_src/models/heroes/accessories/grom_helm.glb", "accessory_pos": Vector3(0, 0.07, 0), "accessory_tint": Color(0.75, 0.85, 1.15)},
		],
		"scale": 1.05,
	},
	"villager_m": {
		"parts": [
			{"file": PEASANT_M, "meshes": PEASANT_M_PARTS},
			{"file": BASE_M, "meshes": ["SuperHero_Male", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
		],
		"atlases": {"MI_Peasant": TEX + "grom_peasant_atlas.png"},
		"skin": KENTA_SKIN,
		"attack": "Sword_Attack",
		"scarf": Color(0.0, 0.0, 0.0, 0.0), "eyes": false, "mask": "none",
		"hair": Color(0.26, 0.18, 0.12),
		"tint": Color(1.0, 1.0, 1.0),
		"scale": 0.97,
	},
	"villager_f": {
		"parts": [
			{"file": PEASANT_F, "meshes": PEASANT_F_PARTS},
			{"file": BASE_F, "meshes": ["Superhero_Female", "Eyebrows", "Eyes"], "crop": HEAD_CROP},
			{"file": HAIR_LONG, "meshes": ["Hair_Long"]},
		],
		"atlases": {"MI_Peasant": TEX + "mira_peasant_atlas.png"},
		"skin": FEMALE_SKIN,
		"attack": "Sword_Attack",
		"scarf": Color(0.0, 0.0, 0.0, 0.0), "eyes": false, "mask": "none",
		"hair": Color(0.42, 0.30, 0.18),
		"tint": Color(1.0, 1.0, 1.0),
		"scale": 0.97,
	},
}

const FADE := 0.16
const BAKED := "res://assets_src/models/heroes/%s_body.res"
const RIGGED := "res://assets_src/models/heroes/%s_rig.res"
const SKINNED := "res://assets_src/models/heroes/%s_skin.res"

var unit: Unit
var model: Node3D
var skeleton: Skeleton3D
var ap: AnimationPlayer
var weapon: Node3D
var cfg: Dictionary = {}

var _state := "idle"
var _loc_speed := 0.0
var _anim_speed := 1.0
var _attack_anim := "Sword_Attack"
var _oneshot_left := 0.0
var _attack_was := false
var _sway := 0.0
var _scarf: MeshInstance3D
var _mask_root: Node3D
var _head_root: Node3D
var _head_idx := -1
var _face_offset := Vector3(0.0, 0.055, 0.13)
var _accessory: Node3D


func build(hero_id: String, skin_index := 0, overrides: Dictionary = {}) -> bool:
	var t0 := Time.get_ticks_usec()
	var base: Dictionary = CONFIGS.get(hero_id, {})
	if base.is_empty():
		return false
	cfg = base.duplicate(true)
	var variants: Array = cfg.get("skins", [])
	if skin_index >= 0 and skin_index < variants.size():
		var variant: Dictionary = variants[skin_index]
		for k in variant.keys():
			cfg[k] = variant[k]
	for k in overrides.keys():
		cfg[k] = overrides[k]
	var parts: Array = cfg["parts"]
	if parts.is_empty():
		return false

	var bake := OS.get_environment("BAKE_AVATARS") != ""
	var baked_path := BAKED % hero_id
	var rig_path := RIGGED % hero_id
	var skin_path := SKINNED % hero_id
	var use_baked := not bake and ResourceLoader.exists(baked_path) \
			and ResourceLoader.exists(rig_path) and ResourceLoader.exists(skin_path)

	var am: ArrayMesh = null
	var skin_res: Skin = null
	var skel_path := NodePath("..")
	var group_names: Array = []
	if use_baked:
		model = (load(rig_path) as PackedScene).instantiate()
		add_child(model)
		skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
		if skeleton == null:
			push_warning("HeroAvatar: no Skeleton3D in baked rig for %s" % hero_id)
			return false
		skin_res = load(skin_path) as Skin
		am = load(baked_path) as ArrayMesh
	else:
		model = (load(String(parts[0]["file"])) as PackedScene).instantiate()
		add_child(model)
		skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
		if skeleton == null:
			push_warning("HeroAvatar: no Skeleton3D for %s" % hero_id)
			return false
		var first_mi := _find_mesh(model, String(parts[0]["meshes"][0]))
		if first_mi == null:
			push_warning("HeroAvatar: no source mesh for %s" % hero_id)
			return false
		skin_res = first_mi.skin
		skel_path = first_mi.skeleton
		if skin_res == null:
			push_warning("HeroAvatar: no skin on source mesh for %s" % hero_id)
		# --- merge all selected meshes by material
		var groups := {}
		for part in parts:
			var root: Node3D = model
			if String(part["file"]) != String(parts[0]["file"]):
				root = (load(String(part["file"])) as PackedScene).instantiate()
				add_child(root)
			for mesh_name in part["meshes"]:
				var mi := _find_mesh(root, String(mesh_name))
				if mi != null:
					_accumulate(groups, mi, part.get("crop", []))
			if root != model:
				root.queue_free()
		group_names = groups.keys()
		am = ArrayMesh.new()
		for gname in group_names:
			_add_group_surface(am, groups[gname])
		_strip_meshes(model)
		if bake:
			_bake_rig(model, rig_path, skin_res, skin_path)

	var merged := MeshInstance3D.new()
	merged.name = "MergedBody"
	merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	merged.skin = skin_res
	merged.skeleton = skel_path
	merged.set_meta("keep_mat", true)
	merged.mesh = am
	skeleton.add_child(merged)
	var names: Array = group_names.duplicate()
	if names.is_empty() and am != null:
		for i in am.get_surface_count():
			var src_mat := am.surface_get_material(i)
			names.append(src_mat.resource_name if src_mat != null else "")
	for i in names.size():
		merged.set_surface_override_material(i, _make_material(String(names[i])))
	if bake and not group_names.is_empty():
		# Запекаем материалы в меш, чтобы рантайм не создавал их каждый раз.
		for i in am.get_surface_count():
			am.surface_set_material(i, merged.get_surface_override_material(i))
		ResourceSaver.save(am, baked_path)
		print("AVATAR baked %s" % baked_path)

	scale = Vector3.ONE * float(cfg.get("scale", 0.97))
	_attack_anim = String(cfg.get("attack", "Sword_Attack"))
	_build_rig()
	_attach_weapon()
	_build_scarf()
	_build_mask(hero_id)
	_attach_accessory()
	ap.play("Idle", 0.0)
	if OS.get_environment("AVATAR_DEBUG") != "":
		print("AVATAR build_ms=%.1f surfaces=%d baked=%s" % [
			(Time.get_ticks_usec() - t0) / 1000.0, am.get_surface_count(), ResourceLoader.exists(baked_path)])
	return true


# ---------------------------------------------------------------- merge

func _bake_rig(model: Node3D, rig_path: String, skin_res: Skin, skin_path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(model)
	if err == OK:
		var e2 := ResourceSaver.save(packed, rig_path)
		print("AVATAR rig %s err=%s" % [rig_path, e2])
	else:
		push_warning("HeroAvatar: pack rig failed %s" % err)
	if skin_res != null:
		ResourceSaver.save(skin_res, skin_path)


func _find_mesh(root: Node, mesh_name: String) -> MeshInstance3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.name == mesh_name:
			return n as MeshInstance3D
		for c in n.get_children():
			stack.append(c)
	return null


func _strip_meshes(root: Node) -> void:
	var to_free: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			to_free.append(n)
		for c in n.get_children():
			stack.append(c)
	for n in to_free:
		n.get_parent().remove_child(n)
		n.queue_free()


func _new_group() -> Dictionary:
	return {
		"verts": [], "normals": [], "tangents": [], "uvs": [], "uv2s": [],
		"colors": [], "bones": [], "weights": [], "indices": [],
	}


func _accumulate(groups: Dictionary, mi: MeshInstance3D, crop_bones: Array = []) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	var xf := mi.transform
	var basis := xf.basis
	var nrm_basis := basis.inverse().transposed()
	var sk := mi.get_parent() as Skeleton3D
	var allowed := {}
	if not crop_bones.is_empty() and sk != null:
		for bn in crop_bones:
			var bi := sk.find_bone(String(bn))
			if bi >= 0:
				allowed[bi] = true
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		if arrays.is_empty():
			continue
		var verts = arrays[Mesh.ARRAY_VERTEX]
		if not verts is PackedVector3Array or verts.is_empty():
			continue
		var key := _material_name(mesh.surface_get_material(s), mi)
		if not groups.has(key):
			groups[key] = _new_group()
		var g: Dictionary = groups[key]
		var bones = arrays[Mesh.ARRAY_BONES]
		var weights = arrays[Mesh.ARRAY_WEIGHTS]
		var idx = arrays[Mesh.ARRAY_INDEX]
		if allowed.is_empty():
			var base: int = g["verts"].size()
			for i in verts.size():
				_append_one(g, arrays, i, xf, basis, nrm_basis)
			if idx is PackedInt32Array and not idx.is_empty():
				for v in idx:
					g["indices"].append(int(v) + base)
			else:
				for i in verts.size():
					g["indices"].append(base + i)
			continue
		# crop by dominant bone (head/neck only)
		var dom := PackedInt32Array()
		dom.resize(verts.size())
		dom.fill(-1)
		if bones is PackedInt32Array and weights is PackedFloat32Array:
			for i in verts.size():
				var best := -1
				var bw := -1.0
				for k in 4:
					var oi: int = i * 4 + k
					if oi < bones.size() and oi < weights.size() and weights[oi] > bw:
						bw = weights[oi]
						best = bones[oi]
				dom[i] = best
		var remap := {}
		var count: int = idx.size() if idx is PackedInt32Array and not idx.is_empty() else verts.size()
		for t in range(0, count - 2, 3):
			var a := int(idx[t]) if idx is PackedInt32Array and not idx.is_empty() else t
			var b := int(idx[t + 1]) if idx is PackedInt32Array and not idx.is_empty() else t + 1
			var c := int(idx[t + 2]) if idx is PackedInt32Array and not idx.is_empty() else t + 2
			if not allowed.has(dom[a]) or not allowed.has(dom[b]) or not allowed.has(dom[c]):
				continue
			for old in [a, b, c]:
				if not remap.has(old):
					remap[old] = _append_one(g, arrays, old, xf, basis, nrm_basis)
				g["indices"].append(int(remap[old]))


func _append_one(g: Dictionary, arrays: Array, i: int, xf: Transform3D, basis: Basis, nrm_basis: Basis) -> int:
	var verts = arrays[Mesh.ARRAY_VERTEX]
	var ni: int = g["verts"].size()
	g["verts"].append(basis * verts[i] + xf.origin)
	var normals = arrays[Mesh.ARRAY_NORMAL]
	if normals is PackedVector3Array and i < normals.size():
		g["normals"].append((nrm_basis * normals[i]).normalized())
	else:
		g["normals"].append(Vector3.UP)
	var tangents = arrays[Mesh.ARRAY_TANGENT]
	if tangents is PackedFloat32Array and i * 4 + 3 < tangents.size():
		var t := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
		g["tangents"].append_array([t.x, t.y, t.z, tangents[i * 4 + 3]])
	else:
		g["tangents"].append_array([1.0, 0.0, 0.0, 1.0])
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	if uvs is PackedVector2Array and i < uvs.size():
		g["uvs"].append(uvs[i])
	else:
		g["uvs"].append(Vector2.ZERO)
	var uv2s = arrays[Mesh.ARRAY_TEX_UV2]
	if uv2s is PackedVector2Array and i < uv2s.size():
		g["uv2s"].append(uv2s[i])
	else:
		g["uv2s"].append(Vector2.ZERO)
	var colors = arrays[Mesh.ARRAY_COLOR]
	if colors is PackedColorArray and i < colors.size():
		g["colors"].append(colors[i])
	else:
		g["colors"].append(Color.WHITE)
	var bones = arrays[Mesh.ARRAY_BONES]
	var weights = arrays[Mesh.ARRAY_WEIGHTS]
	if bones is PackedInt32Array and i * 4 + 3 < bones.size() and \
			weights is PackedFloat32Array and i * 4 + 3 < weights.size():
		g["bones"].append_array([bones[i * 4], bones[i * 4 + 1], bones[i * 4 + 2], bones[i * 4 + 3]])
		g["weights"].append_array([weights[i * 4], weights[i * 4 + 1], weights[i * 4 + 2], weights[i * 4 + 3]])
	else:
		g["bones"].append_array([0, 0, 0, 0])
		g["weights"].append_array([1.0, 0.0, 0.0, 0.0])
	return ni


func _add_group_surface(am: ArrayMesh, g: Dictionary) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(g["verts"])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(g["normals"])
	arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array(g["tangents"])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(g["uvs"])
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(g["uv2s"])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(g["colors"])
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(g["bones"])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(g["weights"])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(g["indices"])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _material_name(mat: Material, mi: MeshInstance3D) -> String:
	if mat is BaseMaterial3D:
		var n := String((mat as BaseMaterial3D).resource_name)
		if n != "":
			if n.contains("Regular") or n.contains("Superhero") or n.contains("SuperHero"):
				return "SKIN"
			return n
	return mi.name


func _make_material(mat_name: String) -> ShaderMaterial:
	var tex: Texture2D = null
	var tint: Color = cfg.get("cloth_tint", cfg.get("tint", Color(0.86, 0.88, 0.92)))
	var solid := false
	if mat_name.contains("Eye") and not mat_name.contains("Eyebrow"):
		tex = load(EYE_PATH)
		tint = Color.WHITE
	elif mat_name.contains("Hair") or mat_name.contains("Eyebrow"):
		solid = true
		tint = cfg.get("hair", Color(0.12, 0.10, 0.10))
	elif mat_name.contains("Skin") or mat_name == "SKIN":
		tex = cfg.get("skin", KENTA_SKIN)
		tint = cfg.get("skin_tint", Color.WHITE)
	else:
		var atlases: Dictionary = cfg.get("atlases", {})
		var path := String(atlases.get(mat_name, ""))
		if path != "":
			tex = load(path)
	var base := Cel.material("paint", tint, 1.0, 1.0, true, 3.0, 0.18, false)
	var m := base.duplicate() as ShaderMaterial
	m.resource_name = mat_name
	m.set_shader_parameter("use_texture", tex != null and not solid)
	if tex != null:
		m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("texture_strength", 0.92)
	m.set_shader_parameter("rim_color", Color(0.55, 0.62, 0.95))
	m.set_shader_parameter("rim_strength", 0.32)
	if mat_name.contains("Eye"):
		return m
	if not (mat_name.contains("Ranger") or mat_name.contains("Peasant")):
		return m
	var outlined := Cel.outlined(m, Color(0.015, 0.022, 0.040), 0.013)
	outlined.resource_name = mat_name
	return outlined


# ---------------------------------------------------------------- rig / animations

func _build_rig() -> void:
	var ual_root := UAL1.instantiate()
	var ual_ap := _find_ap(ual_root)
	if ual_ap == null:
		ual_root.free()
		push_warning("HeroAvatar: no AnimationPlayer in UAL1")
		return
	ual_ap.owner = null
	ual_ap.get_parent().remove_child(ual_ap)
	model.add_child(ual_ap)
	ual_ap.root_node = NodePath("..")
	ap = ual_ap
	ual_root.free()


func _process(delta: float) -> void:
	if unit == null:
		unit = _find_unit()
	if unit == null or ap == null:
		return
	if not unit.alive:
		if _state != "dead":
			_state = "dead"
			ap.play("Death01", 0.12)
		return
	if _state == "dead":
		_state = "idle"

	if OS.get_environment("AVATAR_DEBUG") != "" and Engine.get_process_frames() % 60 == 0:
		print("AVATAR alive=%s anim=%s t=%.2f state=%s rot=%s pos=%s" % [
			unit.alive, ap.current_animation, ap.current_animation_position, _state,
			global_rotation_degrees, global_position])

	_tick_scarf(delta)
	_tick_face()
	_tick_oneshot(delta)

	if unit._attack_active and not _attack_was:
		_play_oneshot(_attack_anim, 0.34)
	_attack_was = unit._attack_active

	if _oneshot_left > 0.0:
		return

	var speed := maxf(Vector2(unit.velocity.x, unit.velocity.z).length(), unit._observed_speed)
	# Сглаженная скорость и гистерезис не дают анимации дёргаться на пороге.
	_loc_speed = lerpf(_loc_speed, speed, 1.0 - exp(-12.0 * delta))
	var jog_threshold := unit.move_speed * (0.48 if _state == "Jog_Fwd" else 0.58)
	var next := "Idle"
	if _loc_speed > jog_threshold:
		next = "Jog_Fwd"
	elif _loc_speed > 0.18:
		next = "Walk"
	if next != _state:
		_state = next
		ap.play(next, FADE)
	var target_scale := 1.0
	if next == "Jog_Fwd":
		target_scale = clampf(_loc_speed / maxf(unit.move_speed, 0.1), 0.85, 1.65)
	elif next == "Walk":
		target_scale = clampf(_loc_speed / 2.2, 0.8, 1.35)
	_anim_speed = lerpf(_anim_speed, target_scale, 1.0 - exp(-8.0 * delta))
	ap.speed_scale = _anim_speed


func _tick_oneshot(delta: float) -> void:
	if _oneshot_left <= 0.0:
		return
	_oneshot_left = maxf(_oneshot_left - delta, 0.0)
	if _oneshot_left <= 0.0 and unit.alive:
		_state = ""
		_play_locomotion_now()


## Каст: для дальних/магов — Spell_Simple_Shoot, для ближников — их attack-клип.
func play_cast(kind: int) -> void:
	if ap == null:
		return
	var anim := _attack_anim
	if kind <= 2 and ap.has_animation("Spell_Simple_Shoot"):
		anim = "Spell_Simple_Shoot"
	_play_oneshot(anim, 0.52 if kind <= 2 else 0.32)


func _play_oneshot(anim: String, duration: float) -> void:
	if ap == null or not ap.has_animation(anim):
		return
	var a := ap.get_animation(anim)
	var speed := a.length / maxf(duration, 0.05)
	_oneshot_left = duration
	ap.speed_scale = clampf(speed, 0.6, 2.6)
	ap.play(anim, 0.06)


func _play_locomotion_now() -> void:
	if unit == null or ap == null:
		return
	var speed := maxf(Vector2(unit.velocity.x, unit.velocity.z).length(), unit._observed_speed)
	var next := "Idle"
	if speed > unit.move_speed * 0.55:
		next = "Jog_Fwd"
	elif speed > 0.18:
		next = "Walk"
	_state = next
	ap.speed_scale = 1.0
	ap.play(next, FADE)


# ---------------------------------------------------------------- weapon / cloth / mask

func _attach_weapon() -> void:
	var path := String(cfg.get("weapon", ""))
	if path == "" or skeleton == null:
		return
	var ps: PackedScene = load(path)
	if ps == null:
		push_warning("HeroAvatar: missing weapon %s" % path)
		return
	var attach := BoneAttachment3D.new()
	attach.name = "WeaponHand"
	attach.bone_name = "hand_r"
	skeleton.add_child(attach)
	weapon = ps.instantiate() as Node3D
	attach.add_child(weapon)
	weapon.scale = Vector3.ONE * float(cfg.get("weapon_scale", 0.4))
	weapon.rotation_degrees = cfg.get("weapon_rot", Vector3(90, 0, 0))
	weapon.position = cfg.get("weapon_pos", Vector3.ZERO)
	_apply_weapon_materials(weapon)


func _apply_weapon_materials(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.set_meta("keep_mat", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var mesh := mi.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var src := mesh.surface_get_material(s)
				var albedo: Texture2D = null
				if src is BaseMaterial3D:
					albedo = (src as BaseMaterial3D).albedo_texture
				var base := Cel.material("paint", Color(0.94, 0.96, 1.0), 1.0, 1.0, false, 3.0, 0.35, false)
				var m := base.duplicate() as ShaderMaterial
				m.set_shader_parameter("use_texture", albedo != null)
				if albedo != null:
					m.set_shader_parameter("albedo_tex", albedo)
				m.set_shader_parameter("texture_strength", 0.85)
				mi.set_surface_override_material(s, Cel.outlined(m, Color(0.02, 0.025, 0.04), 0.008))
		for c in n.get_children():
			stack.append(c)


func _build_scarf() -> void:
	var col: Color = cfg.get("scarf", Color.TRANSPARENT)
	if col.a <= 0.01 or skeleton == null:
		return
	_scarf = MeshInstance3D.new()
	_scarf.name = "Scarf"
	_scarf.mesh = _scarf_mesh(0.15, 0.55, _state)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scarf.material_override = mat
	_scarf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scarf.set_meta("keep_mat", true)
	add_child(_scarf)
	_scarf.position = Vector3(0.0, 1.50, -0.24)
	_scarf.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	_scarf.set_meta("scarf_color", col)


func _tick_scarf(delta: float) -> void:
	if _scarf == null:
		return
	_sway += delta
	var wind := sin(_sway * 2.3) * 0.10 + sin(_sway * 3.7) * 0.04
	_scarf.rotation_degrees = Vector3(-12.0 + wind * 14.0, wind * 10.0, wind * 6.0)


func _scarf_mesh(width: float, length: float, _state_name: String) -> ArrayMesh:
	var col: Color = cfg.get("scarf", Color(0.4, 0.2, 0.6))
	var segs := 6
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in segs + 1:
		var t := float(i) / float(segs)
		var w := width * (1.0 - 0.85 * t) + 0.015
		var x := sin(t * 3.0 + _sway) * 0.05 * t + 0.04 * t
		var y := -t * length
		var z := -t * length * 0.18 + sin(t * 4.0) * 0.03
		verts.append(Vector3(x - w * 0.5, y, z))
		verts.append(Vector3(x + w * 0.5, y, z))
		normals.append(Vector3.FORWARD)
		normals.append(Vector3.FORWARD)
		var c := col.darkened(0.25).lerp(col.lightened(0.15), t)
		colors.append(c)
		colors.append(c)
	for i in segs:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _ensure_head_root() -> bool:
	if _head_root != null:
		return true
	if skeleton == null:
		return false
	var idx := skeleton.find_bone("Head")
	if idx < 0:
		idx = skeleton.find_bone("head")
	if idx < 0:
		return false
	_head_idx = idx
	_head_root = Node3D.new()
	_head_root.name = "HeadRoot"
	add_child(_head_root)
	_tick_face()
	return true


func _build_mask(hero_id: String) -> void:
	if skeleton == null:
		return
	if not _ensure_head_root():
		return
	var mask_kind := String(cfg.get("mask", "none"))
	if mask_kind == "none" and not bool(cfg.get("eyes", false)):
		return
	_face_offset = Vector3(0.0, 0.04, 0.105 if mask_kind == "cloth" else 0.09)
	_mask_root = Node3D.new()
	_mask_root.name = "MaskRoot"
	_mask_root.position = _face_offset
	_head_root.add_child(_mask_root)
	if mask_kind == "cloth":
		var cloth := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.15, 0.07)
		cloth.mesh = quad
		var cm := StandardMaterial3D.new()
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.albedo_color = Color(0.10, 0.10, 0.13)
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.material_override = cm
		cloth.set_meta("keep_mat", true)
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloth.position = Vector3(0.0, -0.005, 0.0)
		_mask_root.add_child(cloth)
	if bool(cfg.get("eyes", false)):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.84, 0.36) if not cfg.has("eye_color") else cfg["eye_color"]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for i in 2:
			var q := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.044, 0.012)
			q.mesh = quad
			q.material_override = mat
			q.position = Vector3(-0.043 if i == 0 else 0.043, 0.06, 0.015)
			q.rotation_degrees.z = -9.0 if i == 0 else 9.0
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.set_meta("keep_mat", true)
			_mask_root.add_child(q)
	_tick_face()


func _attach_accessory() -> void:
	var path := String(cfg.get("accessory", ""))
	if path == "" or not _ensure_head_root():
		return
	if not ResourceLoader.exists(path):
		push_warning("HeroAvatar: missing accessory %s" % path)
		return
	var ps := load(path) as PackedScene
	if ps == null:
		return
	_accessory = ps.instantiate() as Node3D
	if _accessory == null:
		return
	_accessory.name = "Accessory"
	_accessory.position = cfg.get("accessory_pos", Vector3.ZERO)
	_accessory.rotation_degrees = cfg.get("accessory_rot", Vector3.ZERO)
	_accessory.scale = Vector3.ONE * float(cfg.get("accessory_scale", 1.0))
	_head_root.add_child(_accessory)
	var tint: Color = cfg.get("accessory_tint", Color.WHITE)
	var stack: Array[Node] = [_accessory]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.set_meta("keep_mat", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var mesh := mi.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var src := mesh.surface_get_material(s)
				var color := Color(0.72, 0.58, 0.28)
				if src is BaseMaterial3D:
					color = (src as BaseMaterial3D).albedo_color
				color = Color(color.r * tint.r, color.g * tint.g, color.b * tint.b, color.a)
				var m := Cel.material("flat", color, 0.0, 0.3, true, 3.0, 0.30, false)
				mi.set_surface_override_material(s, Cel.outlined(m, Color(0.015, 0.022, 0.040), 0.010))
		for c in n.get_children():
			stack.append(c)


func _tick_face() -> void:
	if _head_root == null or skeleton == null or _head_idx < 0:
		return
	var bone := skeleton.get_bone_global_pose(_head_idx)
	_head_root.global_transform = skeleton.global_transform * bone


# ---------------------------------------------------------------- utils

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null


func _find_unit() -> Unit:
	var n: Node = get_parent()
	while n != null:
		if n is Unit:
			return n as Unit
		n = n.get_parent()
	return null
