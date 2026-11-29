class_name VolumeButton
extends Control
## The VOL button: top right on every screen, with a small popover of the three volume sliders
## under it, so the volume can be set with the mouse without opening the Esc panel (in a browser
## Esc also leaves fullscreen). Not shown on touch layouts: their MENU button opens Settings,
## volume first. It does not pause or block anything: a click outside, Esc, or the button
## again closes the popover. Owned by main.gd (overlay layer, under the Settings panel).

signal closed

const WIDTH := 128.0
const HEIGHT := 40.0
const MARGIN := 18.0 ## from the right edge: the HUD strip's own side margin
const TOP := 9.0 ## centred in the HUD strip (RadioHud.STRIP_H 58)
## Width the HUD strip leaves free at its right end, so its last control clears this button.
const STRIP_ROOM := WIDTH

var _btn: Button
var _catcher: Control
var _pop: PanelContainer
var _controls: VolumeControls


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if TouchMode.active():
		visible = false
		return

	# Behind everything else here: a click outside the popover closes it.
	_catcher = Control.new()
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.visible = false
	_catcher.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			close())
	add_child(_catcher)

	var body := UiKit.vbox(14)
	body.custom_minimum_size = Vector2(500.0, 0.0)
	body.add_child(UiKit.heading("Volume"))
	_controls = VolumeControls.new()
	_controls.master.name = "VolMaster" # the browser tests look it up
	_controls.changed.connect(_update_label)
	body.add_child(_controls)
	body.add_child(UiKit.label("More in Settings (Esc). The game keeps running.", &"Small"))
	_pop = UiKit.panel(&"Glass", body)
	_pop.name = "VolumePopover"
	# Nearly opaque: it floats over busy screens (the radar, the cockpit) and must stay readable.
	_pop.add_theme_stylebox_override(&"panel", UiTheme.flat(Color(0.02, 0.025, 0.032, 0.98),
		Color(1, 1, 1, 0.14), 1, 3, 22, 18))
	_pop.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pop.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_pop.offset_right = -MARGIN
	_pop.offset_top = TOP + HEIGHT + 8.0
	_pop.visible = false
	add_child(_pop)

	_btn = Button.new()
	_btn.name = "VolButton"
	# No focus: Space is push-to-talk and must never "press" this button.
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.tooltip_text = "Volume"
	_btn.add_theme_font_override(&"font", UiTheme.mono(600))
	_btn.add_theme_font_size_override(&"font_size", 16)
	_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn.offset_left = -(MARGIN + WIDTH)
	_btn.offset_right = -MARGIN
	_btn.offset_top = TOP
	_btn.offset_bottom = TOP + HEIGHT
	_btn.pressed.connect(toggle)
	add_child(_btn)
	refresh()


func is_open() -> bool:
	return _pop != null and _pop.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	if _pop == null:
		return
	refresh()
	_catcher.visible = true
	_pop.visible = true
	if is_inside_tree():
		_controls.master.grab_focus()


func close() -> void:
	if not is_open():
		return
	_pop.visible = false
	_catcher.visible = false
	if is_inside_tree():
		get_viewport().gui_release_focus()
	closed.emit()


## Re-read the saved levels (after the Settings panel changed them).
func refresh() -> void:
	if _controls == null:
		return
	_controls.refresh()
	_update_label()


func _update_label() -> void:
	var v := UiSettings.volume()
	_btn.text = "VOL OFF" if v <= 0.001 else "VOL " + VolumeControls.pct(v)
