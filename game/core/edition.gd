class_name Edition
extends RefCounted
## Full game or the free browser demo (itch.io, game/ITCH.md).
## The demo is the "Web Demo" export preset (game/tools/export_build.sh web-demo): the web
## build plus the custom feature tag "trial". It offers one solo mode ("solo", fly with an AI
## tower) and no multiplayer, and points at the full game's store page.
## Session enforces this (start_demo, host_game, join_game, start_server); the menu and the
## end screen only show it.
## The user arg --trial also turns it on (tests, screenshots of the demo's menu from source).
## This is a gate, not copy protection: anyone can build the full game from the source.

const FEATURE := "trial"
## The solo modes (core/net/demo.gd roles) the demo can start.
const TRIAL_ROLES: Array[String] = ["solo"]
## Project setting with the full game's store page, written into the demo export by
## export_build.sh from the env var STORE_URL (the release workflow derives it from ITCH_TARGET).
const STORE_URL_SETTING := "fake_tower/store_url"
const LOCKED_MESSAGE := "That is in the full game. This free demo has one solo mode: fly with an AI tower."

## Tests: -1 = decide from the build, 0 = full game, 1 = demo.
static var forced := -1


static func is_trial() -> bool:
	if forced != -1:
		return forced == 1
	return OS.has_feature(FEATURE) or OS.get_cmdline_user_args().has("--trial")


static func allows_role(role: String) -> bool:
	return not is_trial() or TRIAL_ROLES.has(role)


static func allows_multiplayer() -> bool:
	return not is_trial()


## The store page, or "" when the build has none (only https:// URLs are accepted).
static func store_url() -> String:
	var u := str(ProjectSettings.get_setting(STORE_URL_SETTING, "")).strip_edges()
	return u if u.begins_with("https://") else ""


## The store page without the scheme, for showing next to the button.
static func store_label() -> String:
	return store_url().trim_prefix("https://").trim_suffix("/")


## Opens the store page (a new browser tab on the web). False when there is none.
static func open_store() -> bool:
	var u := store_url()
	if u == "":
		return false
	return OS.shell_open(u) == OK
