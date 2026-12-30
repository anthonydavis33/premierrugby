class_name ConnectScreen
extends Control

signal solo_requested
signal host_requested
signal join_requested(target: String)
signal cancel_requested
signal quit_requested

var _settings: MenuSettings

@onready var _address: LineEdit = %Address
@onready var _solo: Button = %Solo
@onready var _host: Button = %Host
@onready var _join: Button = %Join
@onready var _cancel: Button = %Cancel
@onready var _length: Button = %Length
@onready var _quit: Button = %Quit
@onready var _status: Label = %Status


func _ready() -> void:
	_solo.pressed.connect(solo_requested.emit)
	_host.pressed.connect(host_requested.emit)
	_join.pressed.connect(func() -> void: join_requested.emit(_address.text))
	_address.text_submitted.connect(func(text: String) -> void: join_requested.emit(text))
	_cancel.pressed.connect(cancel_requested.emit)
	_quit.pressed.connect(quit_requested.emit)
	_length.pressed.connect(func() -> void:
		_settings.next_length()
		_show_length())
	set_busy(false)


func setup(settings: MenuSettings) -> void:
	_settings = settings
	_address.text = settings.address
	_show_length()


func _show_length() -> void:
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
