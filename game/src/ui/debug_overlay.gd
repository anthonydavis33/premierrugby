class_name DebugOverlay
extends CanvasLayer

@onready var _label: Label = $Panel/Label


func show_text(text: String) -> void:
	_label.text = text
	$Panel.reset_size()
