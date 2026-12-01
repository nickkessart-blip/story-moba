extends Node


func _ready() -> void:
	var ui := MissionSelectUI.new()
	add_child(ui)
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()
