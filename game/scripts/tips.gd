extends Control
## Short tips for somebody's first games. They appear beside what they explain, never stop the game and
## go away by themselves. Each is shown once. Options can turn them off, or start them again.
const Access := preload("res://scripts/access.gd")
var ui
var _now := ""
var _card: PanelContainer

func _ready() -> void:
	name = "Tips"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 70

## Shows a tip once. low: near the bottom of the screen, when the top is busy.
func show_once(id: String, title: String, text: String, low := false) -> void:
	done()
	if not Access.tips or id in Access.learned or ui.save_path == "" and not Access.tips_in_tests:
		return
	_now = id
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", ui._box(ui.PANEL, 14, 14, 4, ui.GOLD))
	var row: HBoxContainer = ui._hbox(14)
	_card.add_child(row)
	var face: Control = ui._mugshot([33, 2, 3, 4], ui.GOLD, "happy")
	face.custom_minimum_size = Vector2(84, 92)
	face.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(face)
	var v: VBoxContainer = ui._vbox(4)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(ui._label(title, 21, ui.GOLD, true))
	v.add_child(ui._label(text, 17, ui.CREAM, false, true))
	add_child(_card)
	var wide := 470.0 * minf(ui.U, 1.25)
	v.get_child(1).custom_minimum_size.x = wide - 84 - 14 - 32      # so it knows its height at once
	_card.resized.connect(_put.bind(low))
	_card.modulate.a = 0.0
	_settle(_card, low)
	ui.pad.say(ui.Lang.t(title) + ". " + ui.Lang.t(text))
	_card.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			done())

## Wrapped text reports its real height only after a layout pass.
func _settle(card: Control, low: bool) -> void:
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(card) or card.is_queued_for_deletion():
			return
		card.reset_size()
	_put(low)
	card.modulate.a = 1.0

func _put(low: bool) -> void:
	_card.position = Vector2(12, ui.H - _card.size.y - 20) if low else Vector2(12, 112)

## The step it was about is over.
func done() -> void:
	if _now == "":
		return
	Access.learned.append(_now)
	_now = ""
	_card.queue_free()
	ui._save_settings()
