class_name LootDrop
extends Node3D
## Материальный лут из сундуков/элит: 3D-модель, кольцо, автоподбор при подходе.
## Ресурсы/зелья начисляются локально; в коопе это личный лут.

const DIR := "res://assets_src/thirdparty/loot/"
const MODELS := {
	"gold": DIR + "Gold_Bars_Stack_Small.gltf",
	"nugget": DIR + "Gold_Nugget_Medium.gltf",
	"copper": DIR + "Copper_Bar.gltf",
	"potion": DIR + "Potion_1.gltf",
	"scroll": DIR + "Scroll_1.gltf",
	"torch": DIR + "torch.gltf",
	"lantern": DIR + "lantern.gltf",
	"pickaxe": DIR + "pickaxe.gltf",
}
const PICKUP_RADIUS := 1.5
const LIFE := 22.0
const ARM_TIME := 0.35

var kind := "gold"
var amount := 3

var _model: Node3D
var _ring: MeshInstance3D
var _t := 0.0
var _taken := false
var _spawn_y := 0.0


static func spawn(parent: Node, pos: Vector3, drop_kind: String, drop_amount := 3) -> LootDrop:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var d := LootDrop.new()
	d.kind = drop_kind
	d.amount = maxi(drop_amount, 1)
	d.name = "Loot_%s" % drop_kind
	parent.add_child(d)
	d.global_position = Vector3(pos.x, 0.16, pos.z)
	return d


func _ready() -> void:
	add_to_group("loot_drop")
	var path := String(MODELS.get(kind, MODELS["gold"]))
	var ps := load(path) as PackedScene
	if ps != null:
		_model = ps.instantiate() as Node3D
		if _model != null:
			add_child(_model)
			NodeAvatar.dress_meshes(_model, Color.WHITE)
			_model.scale = Vector3.ONE * 0.55
			for n in _model.find_children("*", "MeshInstance3D", true, false):
				(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring = Fx.ring_node(0.55, Color(1.0, 0.80, 0.32, 0.45))
	_ring.position.y = 0.02
	add_child(_ring)
	_spawn_y = position.y


func _process(delta: float) -> void:
	_t += delta
	if _taken:
		return
	if _model != null:
		_model.position.y = sin(_t * 2.4) * 0.10 + 0.18
		_model.rotation.y += delta * 1.6
	if _ring != null:
		var pulse := 1.0 + sin(_t * 3.0) * 0.08
		_ring.scale = Vector3(pulse, 1.0, pulse)
	if _t >= LIFE:
		_fade_out()
		return
	if _t < ARM_TIME:
		return
	var hero := _local_hero()
	if hero != null and hero.global_position.distance_to(global_position) <= PICKUP_RADIUS:
		_collect(hero)


func _collect(hero: Hero) -> void:
	if _taken:
		return
	_taken = true
	var at := global_position + Vector3(0.0, 0.5, 0.0)
	match kind:
		"potion":
			var before := hero.hp
			hero.set_hp(minf(hero.hp + 35.0, hero.max_hp))
			Juice.heal_number(at, hero.hp - before)
			Sfx.play("heal")
		"scroll":
			Progress.add_embers(amount)
			Juice.loot_number(at, amount)
			Sfx.play("click")
		_:
			Progress.add_embers(amount)
			Juice.loot_number(at, amount)
			Sfx.play("click")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.22)
	tw.tween_property(self, "position:y", position.y + 0.6, 0.22)
	tw.chain().tween_callback(queue_free)


func _fade_out() -> void:
	_taken = true
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.3)
	tw.tween_callback(queue_free)


func _local_hero() -> Hero:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var h := n as Hero
			if h.is_player and h.is_local and h.alive:
				return h
	return null
