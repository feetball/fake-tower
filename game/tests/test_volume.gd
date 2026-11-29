extends RefCounted
## The VOL button (ui/volume_button.gd): volume without the Esc panel. It opens a popover of the
## same three sliders (ui/volume_controls.gd) the Settings panel uses; both write to UiSettings.
## UiSettings writes user://settings.cfg, so every test swaps in a scratch ConfigFile.

const T := preload("res://tests/lib/t.gd")


class FakeVoice:
	extends RefCounted
	var volume := -1.0

	func set_volume(v: float) -> void:
		volume = v


## `body` runs against an empty settings file, a fake Voice and the real Master bus (all put back),
## on desktop layout. It takes the FakeVoice.
func _isolated(body: Callable) -> void:
	var had_file := FileAccess.file_exists(UiSettings.PATH)
	var real_cfg: ConfigFile = UiSettings._file()
	var real_voice: Object = Sess.voice_override
	var master := AudioServer.get_bus_index(&"Master")
	var master_db := AudioServer.get_bus_volume_db(master)
	var master_mute := AudioServer.is_bus_mute(master)
	var fake := FakeVoice.new()
	UiSettings._cfg = ConfigFile.new()
	Sess.voice_override = fake
	TouchMode.force(0)
	body.call(fake)
	TouchMode.force(-1)
	UiSettings._cfg = real_cfg
	if had_file:
		real_cfg.save(UiSettings.PATH)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(UiSettings.PATH))
	Sess.voice_override = real_voice
	AudioServer.set_bus_volume_db(master, master_db)
	AudioServer.set_bus_mute(master, master_mute)


## A VolumeButton, built detached (the runner's root is not in the tree yet).
func _button() -> VolumeButton:
	var v := VolumeButton.new()
	v._ready()
	return v


func _sliders(node: Node, out: Array[HSlider]) -> void:
	if node is HSlider:
		out.append(node)
	for c in node.get_children():
		_sliders(c, out)


## A Range only emits value_changed inside the tree, and these are detached.
func _move(slider: HSlider, v: float) -> void:
	slider.set_value_no_signal(v)
	slider.value_changed.emit(v)


func test_button_shows_the_level_and_never_takes_focus(t: T) -> void:
	_isolated(func(_fake: FakeVoice) -> void:
		var v := _button()
		t.check(v._btn != null, "a button on desktop")
		t.eq(v._btn.text, "VOL 80%", "shows the default master level")
		t.eq(v._btn.focus_mode, Control.FOCUS_NONE, "no focus: Space is push-to-talk and must not press it")
		t.check(not v.is_open(), "popover closed at first")
		UiSettings.apply_volume(0.35)
		v.refresh()
		t.eq(v._btn.text, "VOL 35%", "refresh() follows the saved level")
		UiSettings.apply_volume(0.0)
		v.refresh()
		t.eq(v._btn.text, "VOL OFF", "off at zero")
		v.free())
	t.done()


func test_popover_opens_closes_and_signals_once(t: T) -> void:
	_isolated(func(_fake: FakeVoice) -> void:
		var v := _button()
		var closes: Array[int] = [0]
		v.closed.connect(func() -> void: closes[0] += 1)
		v.toggle()
		t.check(v.is_open(), "toggle opens")
		t.check(v._catcher.visible, "the click-outside catcher is up while it is open")
		v.toggle()
		t.check(not v.is_open(), "toggle closes")
		t.check(not v._catcher.visible, "catcher down again")
		t.eq(closes[0], 1, "closed emitted once")
		v.close()
		t.eq(closes[0], 1, "closing a closed popover emits nothing")
		v.open()
		v.close()
		t.eq(closes[0], 2, "and again after reopening")
		v.free())
	t.done()


func test_popover_sliders_drive_each_volume(t: T) -> void:
	_isolated(func(fake: FakeVoice) -> void:
		UiSettings.apply_volume(0.6)
		UiSettings.set_ambient_volume(0.25)
		UiSettings.apply_radio_volume(0.75)
		var v := _button()
		v.open()
		var sliders: Array[HSlider] = []
		_sliders(v._pop, sliders)
		t.eq(sliders.size(), 3, "master, ambient, radio")
		if sliders.size() == 3:
			t.eq(String(sliders[0].name), "VolMaster", "the master slider is findable by name")
			t.near(sliders[0].value, 0.6, 0.0001, "shows the saved master")
			t.near(sliders[1].value, 0.25, 0.0001, "shows the saved ambient")
			t.near(sliders[2].value, 0.75, 0.0001, "shows the saved radio")
			_move(sliders[0], 0.3)
			t.near(UiSettings.volume(), 0.3, 0.0001, "master slider sets the master volume")
			t.eq(v._btn.text, "VOL 30%", "the button label follows")
			_move(sliders[1], 0.5)
			t.near(UiSettings.ambient_volume(), 0.5, 0.0001, "ambient slider sets ambient")
			t.near(UiSettings.volume(), 0.3, 0.0001, "and leaves master alone")
			_move(sliders[2], 0.1)
			t.near(UiSettings.radio_volume(), 0.1, 0.0001, "radio slider sets radio")
			t.near(fake.volume, 0.1, 0.0001, "and reaches the voice buses")
			var master := AudioServer.get_bus_index(&"Master")
			t.near(db_to_linear(AudioServer.get_bus_volume_db(master)), 0.3, 0.001, "the Master bus follows")
		v.free())
	t.done()


func test_popover_and_settings_panel_share_the_levels(t: T) -> void:
	_isolated(func(_fake: FakeVoice) -> void:
		var v := _button()
		var panel := SettingsPanel.new()
		panel._ready()
		v.open()
		_move(v._controls.master, 0.4)
		panel.open(false)
		t.near(panel._vol.master.value, 0.4, 0.0001, "the panel shows what the popover set")
		_move(panel._vol.master, 0.9)
		v.refresh()
		t.near(v._controls.master.value, 0.9, 0.0001, "the popover shows what the panel set")
		t.eq(v._btn.text, "VOL 90%", "and so does the button")
		var opened: Array[int] = [0]
		panel.opened.connect(func() -> void: opened[0] += 1)
		panel.open(true)
		t.eq(opened[0], 1, "the panel announces that it opened (main.gd closes the popover then)")
		panel.free()
		v.free())
	t.done()


func test_no_button_on_touch_layouts(t: T) -> void:
	_isolated(func(_fake: FakeVoice) -> void:
		TouchMode.force(1)
		var v := _button()
		t.check(not v.visible, "touch has the MENU button instead")
		t.check(not v.is_open(), "never open")
		v.open()
		v.toggle()
		v.close()
		t.check(not v.is_open(), "and open()/toggle() are harmless there")
		v.refresh()
		v.free())
	t.done()
