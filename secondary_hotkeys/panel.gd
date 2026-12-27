extends Node

## The SECOND KEY column, the mod hotkeys and the key links in Settings >
## KEYBINDS. Lives inside the game's settings block; main.gd owns the keys.

const HELP := "Click, then press a key or mouse button. Both keys work.\n\nRight-click clears it. Esc cancels."
const MOD_HELP := "A hotkey from a mod. Click SECOND KEY, then press a key or mouse button. Both keys work.\n\nRight-click clears it. Esc cancels."
const LINK_HELP := "For hotkeys that aren't in the list. First pick the key the mod already uses, then your second key. Pressing the second key presses the first one for you."
## Three key columns in the width the game's two had, so the list never gets
## wider than the window it is in (Better UI shows Settings on a small laptop).
const CELL := Vector2(103, 36)
const NAME_STRETCH := 1.3

var main: Node
var block: Node
var list: VBoxContainer
## Buttons added to the game's own rows: action -> Button
var _game_cells: Dictionary = {}
## Everything added to the list, for remove()
var _made: Array[Node] = []
## The game's own controls that were resized: [control, {property: old value}]
var _resized: Array = []
## The mod and link rows, rebuilt on every change
var _rows: Array[Node] = []
var _waiting: Button
var _on_key: Callable


func setup(main_node: Node, settings_block: Node) -> void:
	main = main_node
	block = settings_block
	list = block.bind_list


func _ready() -> void:
	_add_column()
	refresh()
	main.changed.connect(refresh)
	block.visibility_changed.connect(_on_visibility_changed)
	block.get_node("%ResetBindsButton").pressed.connect(main.reset)


func remove() -> void:
	for node in _made + _rows:
		if is_instance_valid(node):
			node.queue_free()
	for change: Array in _resized:
		if is_instance_valid(change[0]):
			for property: StringName in change[1]:
				change[0].set(property, change[1][property])
	queue_free()


func _on_visibility_changed() -> void:
	_stop()
	if block.is_visible_in_tree():
		refresh()


# --- Building -----------------------------------------------------------------

func _add_column() -> void:
	var head := list.get_node_or_null(^"BindHeader")
	if head != null:
		_insert(head, _head_label("SECOND KEY"))
	for action: String in GameConfig.BINDABLE:
		var row := list.get_node_or_null("Bind_" + action) as Control
		if row == null:
			continue
		var cell := _action_cell(action)
		_insert(row, cell)
		_describe(cell, row, action)
		_game_cells[action] = cell


## Between the KEYBOARD and CONTROLLER columns.
func _insert(row: Node, control: Control) -> void:
	row.add_child(control)
	row.move_child(control, 2)
	UITheme.apply_tree(control)
	_made.append(control)
	for i in row.get_child_count():
		var part := row.get_child(i) as Control
		if part != control:
			var old := {}
			for property: StringName in [&"custom_minimum_size", &"size_flags_horizontal",
					&"size_flags_stretch_ratio", &"clip_text", &"text_overrun_behavior"]:
				old[property] = part.get(property)
			_resized.append([part, old])
		_fit(part, i == 0)


## Columns share the row by ratio, so every row lines up at any width.
func _fit(part: Control, is_name: bool) -> void:
	part.custom_minimum_size.x = 0.0 if is_name else CELL.x
	part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	part.size_flags_stretch_ratio = NAME_STRETCH if is_name else 1.0
	part.set(&"clip_text", true)
	part.set(&"text_overrun_behavior", TextServer.OVERRUN_TRIM_ELLIPSIS)


func refresh() -> void:
	for action: String in _game_cells:
		_show_second(_game_cells[action], action)
	for row in _rows:
		row.queue_free()
	_rows.clear()
	_add_mod_rows()
	_add_link_rows()
	if block.has_method(&"_refresh_bind_rows"):
		block.call(&"_refresh_bind_rows")  # The game's red "also bound" tint


func _add_mod_rows() -> void:
	var groups: Dictionary = main.mod_actions_by_mod()
	for mod_name: String in groups:
		_add_heading([_head_label(mod_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT)])
		for action: String in groups[mod_name]:
			var name_label := _name_label(main.label_of(action))
			var second := _action_cell(action)
			_show_second(second, action)
			var row := _add_row([name_label, _fixed_cell(main.main_event(action)), second,
				_fixed_cell(GameConfig.pad_event(action))])
			_hook_row(row, main.label_of(action), MOD_HELP)


func _add_link_rows() -> void:
	_add_heading([_head_label("KEY LINKS", HORIZONTAL_ALIGNMENT_LEFT), _head_label("MOD'S KEY"), _head_label("SECOND KEY"), _head_label("")])
	for i in main.links.size() + 1:
		var link: Array = main.links[i] if i < main.links.size() else ["", ""]
		var cells: Array[Control] = [_name_label(main.hood.t("Link %d") % (i + 1) if i < main.links.size() else "New link")]
		for side in 2:
			var cell := _cell()
			cell.text = _key_text(link[side])
			cell.pressed.connect(_listen.bind(cell, _set_link.bind(i, side)))
			cells.append(cell)
		var remove_cell := _cell()
		remove_cell.text = "Remove"
		remove_cell.disabled = i == main.links.size()
		remove_cell.pressed.connect(func() -> void: main.remove_link(i))
		cells.append(remove_cell)
		_hook_row(_add_row(cells), "Key links", LINK_HELP)


func _add_heading(labels: Array) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	list.add_child(gap)
	_rows.append(gap)
	_add_row(labels)


func _add_row(controls: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for i in controls.size():
		row.add_child(controls[i])
		_fit(controls[i], i == 0)
	list.add_child(row)
	UITheme.apply_tree(row)
	_rows.append(row)
	return row


func _name_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	return label


func _head_label(text: String, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UITheme.font_title())
	label.add_theme_font_size_override("font_size", UITheme.FONT_SM)
	label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	label.horizontal_alignment = align
	return label


func _cell() -> Button:
	var button := Button.new()
	button.custom_minimum_size = CELL
	button.focus_mode = Control.FOCUS_NONE
	Juicy.attach(button)
	return button


## A mod's own key: shown, not changed here.
func _fixed_cell(event: InputEvent) -> Button:
	var button := _cell()
	button.text = GameConfig.format_event(event)
	button.disabled = true
	return button


func _action_cell(action: String) -> Button:
	var button := _cell()
	button.pressed.connect(_listen.bind(button, _set_second.bind(action)))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			main.clear_second(action))
	return button


func _show_second(button: Button, action: String) -> void:
	var code := String(main.seconds.get(action, ""))
	button.text = _key_text(code)
	button.remove_theme_color_override(&"font_color")
	if code != "" and not main.users_of(code, action).is_empty():
		button.add_theme_color_override(&"font_color", UITheme.ERROR)


func _key_text(code: String) -> String:
	return GameConfig.format_event(main.event_of(code)) if code != "" else "-"


# --- The description panel on the right ---------------------------------------

func _describe(cell: Button, row: Control, action: String) -> void:
	cell.mouse_entered.connect(func() -> void:
		var hover: Variant = block.get(&"_hover_rows")
		if hover != null:
			hover.select(row)
		var code := String(main.seconds.get(action, ""))
		var others: PackedStringArray = main.users_of(code, action) if code != "" else PackedStringArray()
		block.setting_hovered.emit(main.label_of(action), HELP,
			"Also bound to %s." % ", ".join(others) if not others.is_empty() else ""))


func _hook_row(row: Control, title: String, text: String) -> void:
	var hover: Variant = block.get(&"_hover_rows")
	if hover != null:
		hover.hook(row, func() -> void: block.setting_hovered.emit(title, text, ""))


# --- Picking a key ------------------------------------------------------------

func _listen(button: Button, on_key: Callable) -> void:
	block.pad_back()  # Stops the game's own "press a key", if it was waiting
	_stop()
	_waiting = button
	_on_key = on_key
	button.text = "Press a key..."
	button.add_theme_color_override(&"font_color", UITheme.ACCENT)


func _stop() -> void:
	if _waiting != null:
		_waiting = null
		refresh()


func _input(event: InputEvent) -> void:
	if _waiting == null or not event.is_pressed() or event.is_echo():
		return
	var code: String = main.code_of(event)
	if code == "" or (event is InputEventMouseButton and event.device == Pad.VIRTUAL_DEVICE):
		return
	get_viewport().set_input_as_handled()
	var on_key := _on_key
	_stop()
	if code != "key:%d" % KEY_ESCAPE:
		on_key.call(code)


func _set_second(code: String, action: String) -> void:
	if code == main.code_of(main.main_event(action)):
		UIManager.toast("That's already the main key.", UIManager.ToastKind.INFO, 2.0)
		return
	_confirm(code, main.users_of(code, action), main.set_second.bind(action, code))


func _set_link(code: String, index: int, side: int) -> void:
	var take := func() -> void:
		var problem: String = main.set_link(index, side, code)
		if problem != "":
			UIManager.toast(problem, UIManager.ToastKind.WARN, 3.0)
	if side == 0:
		take.call()  # Being used already is the point of the mod's key
	else:
		_confirm(code, main.users_of(code), take)


## Asks first when something else uses the key, with the game's own card.
func _confirm(code: String, others: PackedStringArray, take: Callable) -> void:
	var window: Node = block
	while window != null and not window.has_method(&"ask"):
		window = window.get_parent()
	if others.is_empty() or window == null:
		take.call()
		return
	window.ask("ALREADY BOUND", "%s is already bound to %s." % [_key_text(code), ", ".join(others)], "BIND ANYWAY", take)
