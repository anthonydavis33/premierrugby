class_name ConnectScreen
extends Control

signal solo_requested
signal host_requested
signal join_requested(target: String)
signal cancel_requested

@onready var _address: LineEdit = %Address
@onready var _solo: Button = %Solo
@onready var _host: Button = %Host
@onready var _join: Button = %Join
@onready var _cancel: Button = %Cancel
@onready var _status: Label = %Status


func _ready() -> void:
	_solo.pressed.connect(solo_requested.emit)
	_host.pressed.connect(host_requested.emit)
	_join.pressed.connect(func() -> void: join_requested.emit(_address.text))
	_address.text_submitted.connect(func(text: String) -> void: join_requested.emit(text))
	_cancel.pressed.connect(cancel_requested.emit)
	set_busy(false)


func set_busy(busy: bool) -> void:
	_solo.disabled = busy
	_host.disabled = busy
	_join.disabled = busy
	_address.editable = not busy
	_cancel.visible = busy
	(_cancel if busy else _solo).grab_focus()


func show_status(text: String) -> void:
	_status.text = text
