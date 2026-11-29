extends RefCounted
## The browser demo (core/edition.gd): what it allows, Session refusing the rest, and the
## menu and end screen showing it. Edition.forced stands in for the "trial" feature tag.

const T := preload("res://tests/lib/t.gd")
const ALL_ROLES: Array[String] = ["solo", "solo_impostor", "solo_controller", "pilot_far", "pilot", "controller"]


func _session() -> Node:
	var root := (Engine.get_main_loop() as SceneTree).root
	var s := root.get_node_or_null("Session")
	if s == null:
		s = load("res://core/session.gd").new()
		s.name = "Session"
		root.add_child(s)
	return s


## Runs `body` as the demo (or the full game) with `url` as the store page, then puts both back.
## The UI sees a bare stand-in Session (no signals, defaults for every value): the runner's
## root is not in the tree yet, so Sess cannot look up /root/Session without logging errors.
func _as(trial: bool, url: String, body: Callable) -> void:
	var had := ProjectSettings.has_setting(Edition.STORE_URL_SETTING)
	var old: Variant = ProjectSettings.get_setting(Edition.STORE_URL_SETTING, "")
	var old_session: Object = Sess.session_override
	Sess.session_override = RefCounted.new()
	Edition.forced = 1 if trial else 0
	ProjectSettings.set_setting(Edition.STORE_URL_SETTING, url)
	body.call()
	Edition.forced = -1
	ProjectSettings.set_setting(Edition.STORE_URL_SETTING, old if had else null)
	Sess.session_override = old_session


func test_full_game_by_default(t: T) -> void:
	t.eq(Edition.forced, -1, "no override")
	t.check(not Edition.is_trial(), "the test run is not the demo (no trial feature, no --trial)")
	for r in ALL_ROLES:
		t.check(Edition.allows_role(r), "full game allows " + r)
	t.check(Edition.allows_multiplayer(), "full game allows multiplayer")
	t.done()


func test_trial_allows_only_the_ai_tower(t: T) -> void:
	_as(true, "", func() -> void:
		t.check(Edition.is_trial(), "demo")
		t.check(Edition.allows_role("solo"), "fly with an AI tower")
		for r in ALL_ROLES:
			if r != "solo":
				t.check(not Edition.allows_role(r), "demo refuses " + r)
		t.check(not Edition.allows_role(""), "demo refuses an empty role")
		t.check(not Edition.allows_multiplayer(), "demo refuses multiplayer"))
	t.done()


func test_store_url_https_only(t: T) -> void:
	_as(true, "https://someone.itch.io/fake-tower/", func() -> void:
		t.eq(Edition.store_url(), "https://someone.itch.io/fake-tower/", "https kept")
		t.eq(Edition.store_label(), "someone.itch.io/fake-tower", "label without scheme or slash"))
	for bad in ["", "http://someone.itch.io/x", "javascript:alert(1)", "file:///etc/passwd"]:
		_as(true, bad, func() -> void:
			t.eq(Edition.store_url(), "", "refused: '%s'" % bad)
			t.check(not Edition.open_store(), "nothing to open: '%s'" % bad))
	t.done()


func test_session_refuses_full_game_features_in_the_demo(t: T) -> void:
	var s := _session()
	var errors: Array[String] = []
	var cb := func(msg: String) -> void: errors.append(msg)
	s.error.connect(cb)
	_as(true, "", func() -> void:
		s.leave()
		for r in ["solo_impostor", "solo_controller", "pilot_far", "pilot", "controller"]:
			s.start_demo(r)
			t.eq(s.phase, "menu", "demo does not start " + r)
		t.eq(s.host_game("Ann"), ERR_UNAVAILABLE, "no hosting")
		t.eq(s.join_game("Ann", "127.0.0.1"), ERR_UNAVAILABLE, "no joining")
		t.eq(s.join_game("Ann", "wss://tower.example.org"), ERR_UNAVAILABLE, "no joining over WebSocket")
		t.eq(s.start_server(), ERR_UNAVAILABLE, "no dedicated server")
		t.eq(s.phase, "menu", "still in the menu")
		t.eq(s.transport, "", "nothing opened")
		t.eq(errors.size(), 9, "every refusal is reported")
		t.check(errors.all(func(m: String) -> bool: return m == Edition.LOCKED_MESSAGE), "with the demo message")

		s.start_demo("solo")
		t.eq(s.phase, "playing", "the demo's mode starts")
		t.eq(s.my_role, "pilot", "you fly")
		var cs: String = s.my_callsign
		s.start_demo("solo_impostor")
		s.host_game("Ann")
		t.eq(s.phase, "playing", "a refused call leaves the round running")
		t.eq(s.my_callsign, cs, "same round")
		s.leave())
	s.error.disconnect(cb)
	t.eq(s.phase, "menu", "left")
	t.done()


func test_menu_in_the_demo(t: T) -> void:
	_as(true, "https://someone.itch.io/fake-tower", func() -> void:
		var m := MainMenuPanel.new()
		m._ready()
		t.eq(_item(m, "Host Game"), null, "Host Game not listed")
		t.eq(_item(m, "Join Game"), null, "Join Game not listed")
		m.open_join_form()
		t.check(not m._join_form.visible, "join form stays closed")
		t.eq(m._first_item().text, "Solo Practice", "first item")
		t.check(m._solo_form.visible, "solo list open")
		t.check(not m._solo_button(0).disabled, "fly with an AI tower enabled")
		for i in range(1, MainMenuPanel.SOLO_MODES.size()):
			t.check(m._solo_button(i).disabled, "%s locked" % MainMenuPanel.SOLO_MODES[i][1])
		t.eq(m._focus_target(), m._solo_button(0), "focus goes to the demo's mode")
		t.check(m.find_child("TrialPanel", true, false) != null, "the full-game panel")
		t.check(m.find_child("GetFullGame", true, false) != null, "with a store button")
		m.free())
	_as(true, "", func() -> void:
		var m := MainMenuPanel.new()
		m._ready()
		t.check(m.find_child("TrialPanel", true, false) != null, "panel without a store page")
		t.check(m.find_child("GetFullGame", true, false) == null, "but no button to nowhere")
		m.free())
	t.done()


func test_menu_in_the_full_game(t: T) -> void:
	_as(false, "https://someone.itch.io/fake-tower", func() -> void:
		var m := MainMenuPanel.new()
		m._ready()
		t.check(not _item(m, "Host Game").disabled, "Host Game enabled (desktop)")
		t.check(not _item(m, "Join Game").disabled, "Join Game enabled")
		t.check(not m._solo_form.visible, "solo list closed")
		for i in MainMenuPanel.SOLO_MODES.size():
			t.check(not m._solo_button(i).disabled, "%s enabled" % MainMenuPanel.SOLO_MODES[i][1])
		t.check(m.find_child("TrialPanel", true, false) == null, "no demo panel")
		m.free())
	t.done()


func test_end_screen_points_at_the_full_game(t: T) -> void:
	_as(true, "https://someone.itch.io/fake-tower", func() -> void:
		var e := EndScreen.new()
		e._ready()
		t.check(e.find_child("TrialRow", true, false) != null, "demo: full-game row")
		e.free())
	_as(false, "https://someone.itch.io/fake-tower", func() -> void:
		var e := EndScreen.new()
		e._ready()
		t.check(e.find_child("TrialRow", true, false) == null, "full game: none")
		e.free())
	t.done()


func _item(m: MainMenuPanel, text: String) -> Button:
	for b in m._items:
		if b.text == text:
			return b
	return null
