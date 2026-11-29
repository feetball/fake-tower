class_name VolumeControls
extends GridContainer
## The three volume sliders: Master, Ambient noise, Radio / ATC voice, as "name | slider | 80%"
## rows. Used by the Esc settings panel and by the VOL popover (ui/volume_button.gd). Both write
## straight to UiSettings, so they cannot disagree; refresh() re-reads the saved values.

## A slider moved (the VOL button's label follows).
signal changed

var master: HSlider
var ambient: HSlider
var radio: HSlider


func _init() -> void:
	columns = 3
	add_theme_constant_override(&"h_separation", 16)
	add_theme_constant_override(&"v_separation", 10)
	master = _slider_row("Master", "Everything the game plays.",
		func(v: float) -> void: UiSettings.apply_volume(v))
	ambient = _slider_row("Ambient noise",
		"Flight-deck sound: engines, slipstream, rain, gear and flaps. Warnings stay at full volume.",
		func(v: float) -> void: UiSettings.set_ambient_volume(v))
	radio = _slider_row("Radio / ATC voice",
		"Everything on the frequency: the voices, radio static, and the text radio read aloud.",
		func(v: float) -> void: UiSettings.apply_radio_volume(v))


## Show the saved levels (no signals: nothing is written back).
func refresh() -> void:
	_show(master, UiSettings.volume())
	_show(ambient, UiSettings.ambient_volume())
	_show(radio, UiSettings.radio_volume())


static func pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))


## One row; `apply` gets 0..1 as the slider moves.
func _slider_row(title: String, tip: String, apply: Callable) -> HSlider:
	var name_label := UiKit.label(title, &"")
	name_label.tooltip_text = tip
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.tooltip_text = tip
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(slider)
	var value := UiKit.label("", &"Mono")
	value.custom_minimum_size = Vector2(64.0, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(value)
	slider.set_meta(&"value_label", value)
	slider.value_changed.connect(func(v: float) -> void:
		value.text = pct(v)
		apply.call(v)
		changed.emit())
	return slider


func _show(slider: HSlider, v: float) -> void:
	slider.set_value_no_signal(v)
	(slider.get_meta(&"value_label") as Label).text = pct(v)
