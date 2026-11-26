class_name Portraits
extends RefCounted
## Портреты героев из assets/ui/portraits. Расширение может быть png/jpg/webp.

const EXTENSIONS := ["png", "jpg", "webp", "svg"]


static func for_hero(id: String) -> Texture2D:
	for ext in EXTENSIONS:
		var path := "res://assets/ui/portraits/%s.%s" % [id, ext]
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is Texture2D:
				return res
	return null


static func id_for_speaker(speaker: String) -> String:
	match speaker:
		"Атлас":
			return "atlas"
		"Кэнта":
			return "kenta"
		"Рин":
			return "rin"
		_:
			return ""
