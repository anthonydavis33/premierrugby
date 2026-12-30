class_name MenuSettings
extends RefCounted
## What the menu remembers between runs, on this computer only.

const PATH: String = "user://settings.cfg"
const HALF_LENGTHS: Array[float] = [2.0, 3.0, 5.0, 7.0, 10.0]

var address: String = "127.0.0.1"
var half_minutes: float = 7.0


func load_from(path: String = PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	address = str(file.get_value("join", "address", address))
	var minutes := float(file.get_value("match", "half_minutes", half_minutes))
	if minutes in HALF_LENGTHS:
		half_minutes = minutes


func save_to(path: String = PATH) -> void:
	var file := ConfigFile.new()
	file.set_value("join", "address", address)
	file.set_value("match", "half_minutes", half_minutes)
	file.save(path)


func next_length() -> void:
	half_minutes = HALF_LENGTHS[(HALF_LENGTHS.find(half_minutes) + 1) % HALF_LENGTHS.size()]
