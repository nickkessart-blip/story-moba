class_name InputFrame
extends RefCounted
## Ввод одного тика. Пока используется локально; для коопа уйдёт по RPC.

var tick: int = 0
var move: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.ZERO
var ability: int = -1
var cast: bool = false
