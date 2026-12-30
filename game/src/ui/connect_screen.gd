class_name ConnectScreen
extends Control

signal solo_requested
signal host_requested
signal join_requested(target: String)
signal cancel_requested
signal quit_requested
signal settings_changed

var _settings: MenuSettings
var _sounds := Soundboard.new()

@onready var _address: LineEdit = %Address
@onready var _solo: Button = %Solo
@onready var _host: Button = %Host
@onready var _join: Button = %Join
@onready var _cancel: Button = %Cancel
@onready var _length: Button = %Length
@onready var _sound: Button = %Sound
@onready var _shake: Button = %Shake
@onready var _rumble: Button = %Rumble
@onready var _tips: Button = %Tips
@onready var _quit: Button = %Quit
@onready var _status: Label = %Status


func _ready() -> void:
	_solo.pressed.connect(solo_requested.emit)
	_host.pressed.connect(host_requested.emit)
	_join.pressed.connect(func() -> void: join_requested.emit(_address.text))
	_address.text_submitted.connect(func(text: String) -> void: join_requested.emit(text))
	_cancel.pressed.connect(cancel_requested.emit)
	_quit.pressed.connect(quit_requested.emit)
	_length.pressed.connect(func() -> void: _change(_settings.next_length))
	_sound.pressed.connect(func() -> void: _change(func() -> void: _settings.sound = MenuSettings.next_amount(_settings.sound)))
	_shake.pressed.connect(func() -> void: _change(func() -> void: _settings.shake = MenuSettings.next_amount(_settings.shake)))
	_rumble.pressed.connect(func() -> void:
		_change(func() -> void: _settings.rumble = MenuSettings.next_amount(_settings.rumble))
		Rumble.play(0.5, 0.8, 0.25))
	_tips.pressed.connect(func() -> void: _change(_settings.toggle_tips))
	add_child(_sounds)
	set_busy(false)
	for button: Button in [_solo, _host, _length, _sound, _shake, _rumble, _tips, _join, _cancel, _quit]:
		button.pressed.connect(_sounds.play.bind("press", 0.6))
		button.focus_entered.connect(_sounds.play.bind("move", 0.5))


func setup(settings: MenuSettings) -> void:
	_settings = settings
	_address.text = settings.address
	_show_settings()


## Remembered straight away, even if the game is closed from here.
func _change(what: Callable) -> void:
	what.call()
	_show_settings()
	settings_changed.emit()


func _show_settings() -> void:
	_sound.text = "Sound %d%%" % roundi(_settings.sound * 100)
	_shake.text = "Shake %d%%" % roundi(_settings.shake * 100)
	_rumble.text = "Rumble %d%%" % roundi(_settings.rumble * 100)
	_tips.text = "Tips on" if _settings.tips else "Tips off"
	_length.text = "Match length: two halves of %d minutes" % roundi(_settings.half_minutes)


func set_busy(busy: bool) -> void:
	_solo.disabled = busy
	_host.disabled = busy
	_join.disabled = busy
	_length.disabled = busy
	_address.editable = not busy
	_quit.visible = not busy
	_cancel.visible = busy
	(_cancel if busy else _solo).grab_focus()


func show_status(text: String) -> void:
	_status.text = text
