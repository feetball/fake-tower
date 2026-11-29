class_name MainMenuPanel
extends Control
## Title, tagline, name field and the main menu items, laid out in a column
## on the left over the backdrop. Join opens an inline address/port form.
## On the web, hosting is disabled (browsers cannot accept connections) and the join
## form is open, defaulting to WebSocket.
## In the browser demo (core/edition.gd) Host and Join are not listed, the solo list is open
## with only the demo's mode enabled, and a panel lists what the full game adds (online play
## among it) and points at the store.

signal settings_requested
signal how_to_play_requested

const NAME_MAX := 16
const WEB_DEFAULT_PORT := 27271 ## Session.DEFAULT_WS_PORT

const SOLO_MODES: Array[Array] = [
	["solo", "Fly with an AI tower", "An AI approach controller talks you down by text, with two AI aircraft on frequency."],
	["solo_impostor", "Spot the impostor", "Two AI controllers both claim to be the tower. One wants you dead. Check every instruction."],
	["solo_controller", "Be the controller", "You run the radar. Four AI pilots fly what you send them by text."],
	["pilot_far", "Free flight", "Fly the ILS 27 on your own, no controller on frequency."],
]

var _name: LineEdit
var _join_form: VBoxContainer
var _solo_form: VBoxContainer
var _address: LineEdit
var _port: LineEdit
var _status: Label
var _items: Array[Button] = []
var _web := OS.has_feature("web")
var _trial := Edition.is_trial()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Touch layouts make every item a finger-sized target: tighten the gaps so the whole
	# column (with the join form open) still fits a 1080-high canvas.
	var compact := TouchMode.active()
	var col := UiKit.vbox(0)
	col.position = Vector2(150.0, 0.0)
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 150.0
	col.offset_right = 150.0 + 620.0
	col.offset_top = 70.0 if compact else 150.0
	col.offset_bottom = -30.0 if compact else -90.0
	add_child(col)

	var title := UiKit.label("FAKE TOWER", &"Title")
	col.add_child(title)
	col.add_child(UiKit.spacer(4.0))
	var tagline := UiKit.label("Two voices claim to be the tower. One is lying.", &"Tagline")
	col.add_child(tagline)
	col.add_child(UiKit.spacer(24.0 if compact else 64.0))

	col.add_child(UiKit.heading("Your name on the frequency"))
	col.add_child(UiKit.spacer(10.0))
	_name = UiKit.line_edit("Name", UiSettings.get_value("name", ""), NAME_MAX)
	_name.custom_minimum_size = Vector2(440.0, 0.0)
	_name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_name.text_submitted.connect(func(_t: String) -> void: _focus_target().grab_focus())
	col.add_child(_name)
	col.add_child(UiKit.spacer(16.0 if compact else 34.0))

	var menu := UiKit.vbox(2)
	# Pull the items left by their hover-rule padding so their text lines up with the title.
	var menu_margin := MarginContainer.new()
	menu_margin.add_theme_constant_override(&"margin_left", -22)
	menu_margin.add_child(menu)
	col.add_child(menu_margin)
	# The demo leaves both out (its panel lists online play) so the open solo list fits a
	# 16:9 page. The join form is still built, hidden, for open_join_form().
	if not _trial:
		_add_item(menu, "Host Game", _on_host)
		if _web:
			_items[0].disabled = true
			menu.add_child(_note("Browsers can only join games: someone else hosts, or runs a server."))
		_add_item(menu, "Join Game", _toggle_join)
	_join_form = _build_join_form()
	menu.add_child(_join_form)
	if _web and not _trial:
		_join_form.visible = true
	_add_item(menu, "Solo Practice", _toggle_solo)
	_solo_form = _build_solo_form()
	menu.add_child(_solo_form)
	if _trial:
		_solo_form.visible = true
	_add_item(menu, "How to Play", func() -> void: how_to_play_requested.emit())
	_add_item(menu, "Settings", func() -> void: settings_requested.emit())
	# A browser tab cannot be quit, and iOS apps must not quit themselves.
	if not _web and not OS.has_feature("ios"):
		_add_item(menu, "Quit", func() -> void: get_tree().quit())

	col.add_child(UiKit.spacer(12.0 if compact else 24.0))
	_status = UiKit.label("", &"Dim", true)
	_status.custom_minimum_size = Vector2(560.0, 0.0)
	col.add_child(_status)

	var footer := UiKit.label("KFTW  ·  FALLOW RIDGE REGIONAL  ·  ILS RWY 27", &"MonoSmall")
	footer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_right = -60.0
	footer.offset_bottom = -44.0
	footer.modulate = Color(1, 1, 1, 0.55)
	add_child(footer)
	if _trial:
		add_child(_build_trial_panel())

	Sess.connect_signal(&"error", _on_session_error)


func focus_default() -> void:
	if _name.text.strip_edges() == "":
		_name.grab_focus()
	elif _web and not _trial:
		_address.grab_focus()
	else:
		_focus_target().grab_focus()


## Where focus goes after the name: the demo's one solo mode, else the first menu item.
func _focus_target() -> Control:
	if _trial:
		return _solo_button(0)
	return _first_item()


func _solo_button(i: int) -> Button:
	return _solo_form.find_child("SoloMode%d" % i, true, false) as Button


func _first_item() -> Button:
	for b in _items:
		if not b.disabled:
			return b
	return _items[0]


func show_message(msg: String, warn: bool = true) -> void:
	_status.text = msg
	_status.add_theme_color_override(&"font_color", UiTheme.AMBER if warn else UiTheme.DIM)


func open_join_form() -> void:
	_join_form.visible = not _trial


## A small line under a menu item, indented like the forms.
func _note(text: String) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 24)
	margin.add_theme_constant_override(&"margin_bottom", 8)
	margin.add_child(UiKit.label(text, &"Small"))
	return margin


func _add_item(box: VBoxContainer, text: String, cb: Callable) -> void:
	var b := UiKit.button(text, &"MenuItem", cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380.0, 0.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(b)
	_items.append(b)


func _build_join_form() -> VBoxContainer:
	_address = UiKit.line_edit("wss://server or host" if _web else "Host address", UiSettings.get_value("join_address", ""), 128)
	_address.custom_minimum_size = Vector2(270.0, 0.0)
	_address.text_submitted.connect(func(_t: String) -> void: _on_join())
	_port = UiKit.line_edit("Port", str(UiSettings.get_value("join_port", _default_join_port())), 5)
	_port.custom_minimum_size = Vector2(96.0, 0.0)
	_port.text_submitted.connect(func(_t: String) -> void: _on_join())
	var connect_btn := UiKit.button("Connect", &"Primary", _on_join)
	var row := UiKit.hbox(10, [_address, _port, connect_btn])
	var hint := UiKit.label("Ask the host for the address shown in their lobby: host, host:port, or a ws:// / wss:// address (the port box is used when the address has none).", &"Small", true)
	hint.custom_minimum_size = Vector2(520.0, 0.0)
	var form := UiKit.vbox(10, [row, hint])
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 24)
	margin.add_theme_constant_override(&"margin_top", 6)
	margin.add_theme_constant_override(&"margin_bottom", 14)
	margin.add_child(form)
	var wrap := UiKit.vbox(0, [margin])
	wrap.visible = false
	return wrap


func _player_name() -> String:
	var n := _name.text.strip_edges()
	n = " ".join(n.split(" ", false))
	if n == "":
		show_message("Enter your name first.")
		_name.grab_focus()
		return ""
	UiSettings.set_value("name", n)
	return n


func _on_host() -> void:
	var n := _player_name()
	if n == "":
		return
	if Sess.session() == null:
		show_message("Networking is not available in this build.")
		return
	if _web:
		show_message("Browsers can only join games.")
		return
	var port := Sess.default_port()
	UiSettings.set_value("host_port", port)
	show_message("Opening a game on port %d…" % port, false)
	var err: Variant = Sess.invoke(&"host_game", [n, port])
	if err is int and err != OK:
		show_message("Could not host on port %d (%s). Is another game already running?" % [port, error_string(err)])


func _toggle_join() -> void:
	_join_form.visible = not _join_form.visible
	if _join_form.visible:
		_address.grab_focus()


func _on_join() -> void:
	var n := _player_name()
	if n == "":
		return
	var addr := _address.text.strip_edges()
	if addr == "":
		show_message("Enter the host's address.")
		_address.grab_focus()
		return
	var port := int(_port.text) if _port.text.is_valid_int() else _default_join_port()
	if port < 1 or port > 65535:
		show_message("Port must be between 1 and 65535.")
		return
	UiSettings.set_value("join_address", addr)
	UiSettings.set_value("join_port", port)
	if Sess.session() == null:
		show_message("Networking is not available in this build.")
		return
	show_message("Connecting to %s…" % addr, false)
	var err: Variant = Sess.invoke(&"join_game", [n, addr, port])
	if err is int and err != OK:
		# Session has emitted the reason (bad address, unreachable) through `error`.
		if err != ERR_INVALID_PARAMETER and err != ERR_UNAVAILABLE:
			show_message("Could not connect to %s (%s)." % [addr, error_string(err)])
		return
	var target: String = Sess.val(&"server_address", "")
	if target != "":
		show_message("Connecting to %s…" % target, false)


## The port box default: ENet's on desktop/mobile, WebSocket's on the web.
func _default_join_port() -> int:
	return WEB_DEFAULT_PORT if _web else Sess.default_port()


func _toggle_solo() -> void:
	_solo_form.visible = not _solo_form.visible
	if _solo_form.visible:
		_solo_button(0).grab_focus()


## The solo modes (core/net/demo.gd): AI players on the text radio, or a free flight.
func _build_solo_form() -> VBoxContainer:
	var list := UiKit.vbox(6)
	for i in SOLO_MODES.size():
		var spec: Array = SOLO_MODES[i]
		var role := String(spec[0])
		var b := UiKit.button(String(spec[1]), &"", func() -> void: _on_solo(role))
		b.name = "SoloMode%d" % i
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(250.0, 0.0)
		var desc := String(spec[2])
		if not Edition.allows_role(role):
			b.disabled = true
			desc = "Full game. " + desc
		var note := UiKit.label(desc, &"Small", true)
		note.custom_minimum_size = Vector2(300.0, 0.0)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if b.disabled:
			note.modulate = Color(1, 1, 1, 0.6)
		list.add_child(UiKit.hbox(14, [b, note]))
	var hint := UiKit.label("No microphone needed: the AI players use the text radio, and so can you.", &"Small", true)
	hint.custom_minimum_size = Vector2(520.0, 0.0)
	list.add_child(hint)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 24)
	margin.add_theme_constant_override(&"margin_top", 6)
	margin.add_theme_constant_override(&"margin_bottom", 14)
	margin.add_child(list)
	var wrap := UiKit.vbox(0, [margin])
	wrap.visible = false
	return wrap


func _on_solo(role: String) -> void:
	var n := _name.text.strip_edges()
	if n != "":
		UiSettings.set_value("name", n)
	show_message("Starting solo practice…", false)
	Sess.invoke(&"start_demo", [role])


## Bottom right, over the backdrop: what the demo leaves out, and the way to the full game.
func _build_trial_panel() -> PanelContainer:
	var body := UiKit.vbox(14)
	body.add_child(UiKit.heading("Free demo"))
	body.add_child(UiKit.label("You can fly one of the four solo modes here. The full game adds:", &"", true))
	body.add_child(UiKit.bullets([
		"Online play for 4 to 8 people on one frequency: pilots, the real controller, and an impostor who wants them dead.",
		"Solo: spot the impostor, be the controller, and free flight.",
		"Apps for Windows, macOS, Linux and Android that can host a game.",
	]))
	if Edition.store_url() != "":
		var buy := UiKit.button("Get the full game", &"Primary", _on_store)
		buy.name = "GetFullGame"
		var where := UiKit.label(Edition.store_label(), &"MonoSmall")
		where.modulate = Color(1, 1, 1, 0.6)
		body.add_child(UiKit.spacer(2.0))
		body.add_child(UiKit.hbox(18, [buy, where]))
		where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p := UiKit.panel(&"Glass", body)
	p.name = "TrialPanel"
	p.custom_minimum_size = Vector2(620.0, 0.0)
	p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -60.0
	p.offset_bottom = -100.0
	return p


func _on_store() -> void:
	if Edition.open_store():
		show_message("The store page opened in a new tab: %s" % Edition.store_label(), false)
	else:
		show_message("Find the full game at %s" % Edition.store_label())


func _on_session_error(msg: String) -> void:
	if is_visible_in_tree():
		show_message(msg)
