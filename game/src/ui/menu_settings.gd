class_name MenuSettings
extends RefCounted
## What the game remembers between runs, on this computer only.

const PATH: String = "user://settings.cfg"
const HALF_LENGTHS: Array[float] = [2.0, 3.0, 5.0, 7.0, 10.0]
const AMOUNTS: Array[float] = [1.0, 0.7, 0.4, 0.0]

## The ones in use. Main loads them. Tests get the defaults and never touch the file.
static var current := MenuSettings.new()

var address: String = "127.0.0.1"
var half_minutes: float = 7.0
## Each 0 to 1.
var sound: float = 0.7
var shake: float = 1.0
var rumble: float = 1.0
var tips: bool = true
## How often each of Coach's tips has been shown.
var tips_seen: Dictionary = {}
## Where to remember tips as they are shown, or "".
var tips_path: String = ""


func load_from(path: String = PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	address = str(file.get_value("join", "address", address))
	var minutes := float(file.get_value("match", "half_minutes", half_minutes))
	if minutes in HALF_LENGTHS:
		half_minutes = minutes
	sound = clampf(float(file.get_value("feel", "sound", sound)), 0.0, 1.0)
	shake = clampf(float(file.get_value("feel", "shake", shake)), 0.0, 1.0)
	rumble = clampf(float(file.get_value("feel", "rumble", rumble)), 0.0, 1.0)
	tips = bool(file.get_value("tips", "on", tips))
	var seen: Variant = file.get_value("tips", "seen", {})
	if seen is Dictionary:
		tips_seen = seen


func save_to(path: String = PATH) -> void:
	var file := ConfigFile.new()
	file.set_value("join", "address", address)
	file.set_value("match", "half_minutes", half_minutes)
	file.set_value("feel", "sound", sound)
	file.set_value("feel", "shake", shake)
	file.set_value("feel", "rumble", rumble)
	file.set_value("tips", "on", tips)
	file.set_value("tips", "seen", tips_seen)
	file.save(path)


func next_length() -> void:
	half_minutes = HALF_LENGTHS[(HALF_LENGTHS.find(half_minutes) + 1) % HALF_LENGTHS.size()]


static func next_amount(now: float) -> float:
	return AMOUNTS[(AMOUNTS.find(now) + 1) % AMOUNTS.size()]


## Turning tips back on starts them from the beginning.
func toggle_tips() -> void:
	tips = not tips
	if tips:
		tips_seen = {}


## Saves only this, so launch options in use are not remembered along with it.
func count_tip(key: String) -> void:
	tips_seen[key] = int(tips_seen.get(key, 0)) + 1
	if tips_path.is_empty():
		return
	var file := ConfigFile.new()
	file.load(tips_path)
	file.set_value("tips", "seen", tips_seen)
	file.save(tips_path)
