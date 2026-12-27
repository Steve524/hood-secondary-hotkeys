extends Node

## Secondary Hotkeys: the second keys themselves. The Settings UI is panel.gd.
##
## Two ways to give something a second key:
## - `seconds`: an input action (the game's, or one a mod registered) gets one
##   more event in the InputMap. Everything that asks about the action sees it.
## - `links`: for mods that read a key directly and have no action. Pressing the
##   second key also presses the original key.
##
## Keys are stored as text codes: "key:<physical keycode>" or "mouse:<button>".

const SAVE_PATH := "user://secondary_hotkeys.cfg"
const SETTINGS_SCRIPT := "res://scripts/ui/settings_block.gd"
const SYNC_SECONDS := 0.5

## A second key was set, cleared or dropped.
signal changed

var hood
var mod: Dictionary
## action name -> key code
var seconds: Dictionary = {}
## [original code, second code] pairs. No key is ever on both sides, so links
## can't loop. "" is a side the player has not picked yet.
var links: Array = []

## action name -> the InputEvent this mod put in the InputMap
var _added: Dictionary = {}
## original code -> the second key holding it down
var _held: Dictionary = {}
## mod id -> all of its script text, to tell which mod an action belongs to
var _sources: Dictionary = {}
var _panels: Array[Node] = []


func _mod_init(_hood, _mod: Dictionary) -> void:
	hood = _hood
	mod = _mod
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_load()
	sync()
	# Mods can add actions at any time, and rebinding a main key in Settings
	# wipes the action's other keys. Checking again covers both.
	var timer := Timer.new()
	timer.wait_time = SYNC_SECONDS
	timer.ignore_time_scale = true
	timer.autostart = true
	timer.timeout.connect(sync)
	add_child(timer)
	hood.ui.on_node(SETTINGS_SCRIPT, _add_panel)


func _mod_settings(box: VBoxContainer, _hood) -> void:
	box.add_child(hood.ui.text("Set your second keys in Settings > KEYBINDS. Hotkeys from other mods are at the bottom of that list."))


func _add_panel(block: Node) -> void:
	var panel: Node = load(String(mod.dir).path_join("panel.gd")).new()
	panel.name = "SecondaryHotkeys"
	panel.setup(self, block)
	block.add_child(panel)
	_panels.append(panel)


## Quitting, or the mod was turned off. The game saves every key it finds in the
## InputMap to its own settings, so take ours out and let it save once more.
## Without this, second keys would live on after the mod is gone.
func _exit_tree() -> void:
	for original: String in _held:
		_send(original, _held[original], false)
	_held.clear()
	for panel: Variant in _panels:
		if is_instance_valid(panel):
			panel.remove()
	if _added.is_empty():
		return
	for action: String in _added:
		_take_out(action)
	_added.clear()
	if is_instance_valid(GameConfig):
		GameConfig.save_settings()


# --- Second keys on actions ---------------------------------------------------

## Puts every second key that is missing back into the InputMap. A key that is
## already on its action is left exactly as it is: other mods park an action's
## events for a while (Better UI's free camera) and count on finding them again.
func sync() -> void:
	var dropped := false
	for action: String in seconds.keys():
		if not InputMap.has_action(action):
			_added.erase(action)
			continue
		var events := InputMap.action_get_events(action)
		if _added.has(action) and events.has(_added[action]):
			continue
		_added.erase(action)
		if events.is_empty() and GameConfig.BINDABLE.has(action):
			continue  # A mod switched the action off for now
		var code: String = seconds[action]
		if code_of(main_event(action)) == code:
			# The player made it the main key.
			seconds.erase(action)
			dropped = true
			continue
		var there := events.filter(func(event: InputEvent) -> bool: return code_of(event) == code)
		if there.is_empty():
			there = [event_of(code)]
			InputMap.action_add_event(action, there[0])
		_added[action] = there[0]
	if dropped:
		_changed()


func set_second(action: String, code: String) -> void:
	if main_event(action) == null and GameConfig.BINDABLE.has(action):
		# Nothing in the KEYBOARD column yet: fill that first.
		clear_second(action)
		GameConfig.set_action_event(action, event_of(code))
	else:
		_take_out(action)
		seconds[action] = code
		sync()
	_changed()


func clear_second(action: String) -> void:
	_take_out(action)
	if seconds.erase(action):
		_changed()


func reset() -> void:
	for action: String in seconds:
		_take_out(action)
	seconds.clear()
	links.clear()
	_changed()


## The action's first keyboard or mouse event that is not ours, or null.
func main_event(action: String) -> InputEvent:
	if InputMap.has_action(action):
		for event: InputEvent in InputMap.action_get_events(action):
			if code_of(event) != "" and event != _added.get(action):
				return event
	return null


func _take_out(action: String) -> void:
	if _added.has(action) and InputMap.has_action(action) \
			and InputMap.action_get_events(action).has(_added[action]):
		InputMap.action_erase_event(action, _added[action])


# --- Other mods' actions ------------------------------------------------------

## Actions that came from mods and are not in the game's own keybind list.
func mod_actions() -> Array[String]:
	var out: Array[String] = []
	for action: StringName in InputMap.get_actions():
		var text := String(action)
		if not GameConfig.BINDABLE.has(text) and not GameConfig.DEFAULT_KEYS.has(text) \
				and not text.begins_with("ui_") and not ProjectSettings.has_setting("input/" + text):
			out.append(text)
	return out


## {mod name: its actions}, for the Settings list.
func mod_actions_by_mod() -> Dictionary:
	var rows: Array = hood.autoload("HoodModLoader").list().filter(func(row): return row.get("running", false))
	var out := {}
	for action in mod_actions():
		var owner_name := "Other mods"
		for row: Dictionary in rows:
			if action.begins_with(String(row.id) + "_") or _source_of(row).contains("\"%s\"" % action):
				owner_name = String(row.name)
				break
		out.get_or_add(owner_name, []).append(action)
	return out


func label_of(action: String) -> String:
	if GameConfig.BINDABLE.has(action):
		return GameConfig.bind_label(action)
	return hood.t(action.capitalize())


func _source_of(row: Dictionary) -> String:
	var id := String(row.id)
	if not _sources.has(id):
		var folder := String(row.get("folder", ""))
		_sources[id] = _read_scripts(folder) if folder != "" else ""
	return _sources[id]


func _read_scripts(dir: String) -> String:
	var text := ""
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gd":
			text += FileAccess.get_file_as_string(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		text += _read_scripts(dir.path_join(sub))
	return text


# --- Key links ----------------------------------------------------------------

## Sets one side (0 original, 1 second) of link `index`; one past the end adds a
## link. Returns why not, or "".
func set_link(index: int, side: int, code: String) -> String:
	for link: Array in links:
		if link[1 - side] == code:
			return "That key is already on the other side of a link."
	if index == links.size():
		links.append(["", ""])
	links[index][side] = code
	_changed()
	return ""


func remove_link(index: int) -> void:
	links.remove_at(index)
	_changed()


func _input(event: InputEvent) -> void:
	if links.is_empty() or not event.is_pressed() or event.is_echo():
		return
	var code := code_of(event)
	if code == "":
		return
	for link: Array in links:
		if link[1] == code and link[0] != "" and not _held.has(link[0]) and not _typing():
			_held[link[0]] = code
			_send(link[0], code, true)
			set_process(true)


## Only runs while a link is held. Asking whether the key is still down, instead
## of waiting for its release event, means a link can't get stuck.
func _process(_delta: float) -> void:
	for original: String in _held.keys():
		var second: String = _held[original]
		if not _is_down(second):
			_held.erase(original)
			_send(original, second, false)
	set_process(not _held.is_empty())


func _send(code: String, second: String, pressed: bool) -> void:
	var event := event_of(code) as InputEventWithModifiers
	event.device = 0
	event.pressed = pressed
	# Mods tell F6 from Shift+F6. The second key itself doesn't count: with Alt
	# as the second key, the mod should see a plain key.
	event.ctrl_pressed = _modifier_down(KEY_CTRL, second)
	event.shift_pressed = _modifier_down(KEY_SHIFT, second)
	event.alt_pressed = _modifier_down(KEY_ALT, second)
	if event is InputEventKey:
		# Some mods check the printed key instead of its position.
		event.keycode = DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
		event.key_label = event.keycode
	else:
		var root := get_tree().root
		event.position = root.get_final_transform() * root.get_mouse_position()
		event.global_position = event.position
	Input.parse_input_event(event)


static func _modifier_down(key: Key, second: String) -> bool:
	return second != "key:%d" % key and Input.is_physical_key_pressed(key)


static func _is_down(code: String) -> bool:
	var number := int(code.get_slice(":", 1))
	if code.begins_with("key:"):
		return Input.is_physical_key_pressed(number)
	return Input.is_mouse_button_pressed(number)


## A text box has the keyboard (chat, a search field, a phone app).
func _typing() -> bool:
	var root := get_tree().root
	var views: Array = [root]
	views.append_array(root.find_children("*", "Viewport", true, false))
	return views.any(func(view: Viewport) -> bool:
		var focus := view.gui_get_focus_owner()
		return (focus is LineEdit or focus is TextEdit) and focus.is_visible_in_tree())


# --- Shared -------------------------------------------------------------------

## Labels of everything else that already answers `code`.
func users_of(code: String, except_action: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	for action in GameConfig.bind_conflicts(except_action, event_of(code)):
		out.append(label_of(action))
	for action in mod_actions():
		if action != except_action and InputMap.action_get_events(action).any(
				func(event: InputEvent) -> bool: return code_of(event) == code):
			out.append(label_of(action))
	return out


static func code_of(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		return "key:%d" % key if key != KEY_NONE else ""
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index
	return ""


static func event_of(code: String) -> InputEvent:
	var number := int(code.get_slice(":", 1))
	var event: InputEvent
	if code.begins_with("key:"):
		event = InputEventKey.new()
		event.physical_keycode = number
	else:
		event = InputEventMouseButton.new()
		event.button_index = number
	event.device = -1
	return event


static func _is_code(value: Variant) -> bool:
	return value is String and (value.begins_with("key:") or value.begins_with("mouse:")) \
		and int(value.get_slice(":", 1)) > 0


func _changed() -> void:
	_save()
	changed.emit()


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("keys", "seconds", seconds)
	file.set_value("keys", "links", links.filter(func(link): return link[0] != "" and link[1] != ""))
	file.save(SAVE_PATH)


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		return
	var saved: Variant = file.get_value("keys", "seconds", {})
	if saved is Dictionary:
		for action: Variant in saved:
			if _is_code(saved[action]):
				seconds[String(action)] = saved[action]
	var pairs: Variant = file.get_value("keys", "links", [])
	if pairs is Array:
		for link: Variant in pairs:
			if link is Array and link.size() == 2 and _is_code(link[0]) and _is_code(link[1]):
				links.append(link)
