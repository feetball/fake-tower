class_name SettingsPanel
extends Control
## Esc panel: volume (master, ambient noise, radio / ATC voice), fullscreen,
## reading the text radio aloud, leave game, quit. Owned by main.gd and also
## opened from the main menu's Settings item. Does not pause the tree (the round
## is networked and keeps running), so the sliders take effect as they move.
## The volume sliders are also on the always-visible VOL button (ui/volume_button.gd).

signal opened
signal closed
signal leave_requested

var _vol: VolumeControls
var _fullscreen: CheckButton
var _read_aloud: CheckButton
var _leave: Button
var _title: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			close())
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var body := UiKit.vbox(18)
	body.custom_minimum_size = Vector2(520.0, 0.0)
	center.add_child(UiKit.panel(&"Glass", body))

	_title = UiKit.label("Settings", &"Big")
	body.add_child(_title)
	body.add_child(UiKit.hsep())

	body.add_child(UiKit.heading("Volume"))
	_vol = VolumeControls.new()
	body.add_child(_vol)

	_fullscreen = CheckButton.new()
	_fullscreen.text = "Fullscreen"
	_fullscreen.toggled.connect(func(on: bool) -> void: UiSettings.apply_fullscreen(on))
	body.add_child(_fullscreen)
	_read_aloud = CheckButton.new()
	_read_aloud.text = "Read text-radio messages aloud"
	_read_aloud.toggled.connect(func(on: bool) -> void:
		UiSettings.set_read_aloud(on)
		if not on:
			ReadAloud.stop())
	body.add_child(_read_aloud)
	if not ReadAloud.available():
		_read_aloud.disabled = true
		_read_aloud.tooltip_text = "No text-to-speech on this system."
	var ptt_help := "Push-to-talk: hold Space, or hold the PTT button in the radio strip."
	if TouchMode.active():
		ptt_help = "Push-to-talk: hold the PTT button at the bottom right of the screen."
	ptt_help += " No microphone? Use the text radio: pilots reply with W / U / S / R, controllers type or click instructions beside the scope."
	body.add_child(UiKit.label(ptt_help, &"Small", true))

	body.add_child(UiKit.hsep())
	_leave = UiKit.button("Leave game", &"Danger", func() -> void:
		close()
		leave_requested.emit())
	var quit := UiKit.button("Quit to desktop", &"Danger", func() -> void: get_tree().quit())
	var resume := UiKit.button("Resume", &"Primary", close)
	var row := UiKit.hbox(12, [_leave, quit, UiKit.spacer(0.0, true), resume])
	body.add_child(row)
	visible = false


func open(in_game: bool) -> void:
	_title.text = "Paused" if in_game else "Settings"
	_leave.visible = in_game
	_vol.refresh()
	_fullscreen.set_pressed_no_signal(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		or UiSettings.fullscreen())
	_read_aloud.set_pressed_no_signal(UiSettings.read_aloud() and ReadAloud.available())
	visible = true
	opened.emit()
	if is_inside_tree():
		_vol.master.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
