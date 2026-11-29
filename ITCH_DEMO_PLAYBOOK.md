# Playbook: a free in-browser demo of a paid game or app on itch.io

This is a procedure for an agent (Claude Code or similar) to repeat, in another project, what was done for
**Fake Tower** (Godot 4.5, GDScript, itch page `feetballz/fake-tower`, paid at $1 minimum): a free demo that runs
in the browser on the same itch page as the paid downloads, with a "Get the full game" link back to the store page.

The Fake Tower specifics are Godot. Everything else is stack-agnostic. Where the target project is not Godot, keep
the idea and swap the mechanism (a build-time flag instead of a feature tag, and so on).

The reference implementation is in the Fake Tower repo (`feetball/fake-tower`): `game/core/edition.gd`,
`game/core/session.gd`, `game/scenes/menu/main_menu_panel.gd`, `game/scenes/end/end_screen.gd`,
`game/tools/export_build.sh`, `game/export_presets.cfg` (preset "Web Demo"), `game/tests/test_edition.gd`,
`game/tests/web/web_test.mjs` (`testTrial`), `.github/workflows/release.yml` (job `itch`) and `game/ITCH.md`.
It may not be pushed yet, so the key code is inlined below.

---

## 0. Ground rules

1. **Do not commit, push, tag or release** unless the user asks. Leave the work in the working tree and say so.
2. **`butler push` edits a live, public page.** Run it only when the user has explicitly asked you to upload.
3. **Never read or print butler's credentials** (`~/.config/itch/butler_creds`, `BUTLER_API_KEY`). butler uses its own
   saved login. Check it exists with `command -v butler` and `butler status <user>/<game>` (read-only). Do not put a key
   in a log, a file or a commit.
4. **Say what you verified and what you did not.** In the reference run CI could not run (no credits), so everything
   was verified locally; the final check inside itch's own frame was left to the user. Report it that way.
5. Tools that rewrite files (a different engine version re-importing assets) run in a **scratch copy** of the project,
   not in the repo. `cp -a <project> $SCRATCH/w` is enough (`rsync` and `zip` may not be installed).
6. Do not trust your own first guess about itch's UI. See [section 6](#6-pitfalls-we-hit).

## 1. End state

- An **edition gate**: one switch that makes a build "the demo", enforced in the core logic, not just hidden in the UI.
- A **demo web export** (separate export target) that allows one feature (Fake Tower: the solo "fly with an AI
  tower" mode) and refuses the rest, with a panel and an end-screen button linking to the store page.
- **Tests**: unit tests for the gate, and a real-browser test of the exported demo.
- A **zip with `index.html` at its root**, pushed to itch as the channel `web` (or uploaded by hand).
- Docs for the human steps butler cannot do. Optional: the same in the release workflow.

## 2. Discover first, before editing

Run these and record the answers.

| Question | How |
| --- | --- |
| Can the app run in a browser at all? Which export? | Read the project. For Godot: web export template, WebGL 2, Compatibility renderer. If not feasible, stop and tell the user. |
| What stack, which version is pinned vs installed? | Godot: `godot --version`, `.github/actions/setup-godot` (pin), `ls ~/.local/share/godot/export_templates/` |
| The itch page: URL, kind, price, files | `butler status <user>/<game>` (channels, builds). Fetch the public page and read: price, "Run game" button, file list. |
| Is butler installed and logged in? | `command -v butler`; `butler status` working means yes. |
| Is the repo public? Do releases attach full builds? | `gh repo view --json isPrivate`; read `release.yml`. A public repo with free full builds undercuts a paid page: tell the user (see section 6). |
| Is CI available? | Ask or infer. If not, plan to verify everything locally. |
| Browser test tooling | `ls ~/.cache/ms-playwright`; the Playwright version must match the cached Chromium revision (`node_modules/playwright-core/browsers.json`). |

Ask the user only what you cannot derive: **which feature is the demo**, and the **store page URL** if it is not the
itch page you found. Everything else has a default below.

## 3. Decisions and the answers we reached

| Decision | Answer |
| --- | --- |
| One itch page or two? | **One page**: paid downloads plus the demo as an upload on it. The user's other paid page (Sophie's Pug Parlor) already does this: $1 minimum with a **Run game** button. Fallback: a second, free HTML page (`ITCH_DEMO_TARGET`). |
| How is the demo built? | A **separate export target** (`web-demo`) with a build-time flag, not a runtime setting a player can change. |
| Where is the gate enforced? | In the core (session / game-state entry points). The UI only shows it. URL parameters such as `?demo=<locked mode>` or `?join=...` must not get past it: test that. |
| What does the demo show for locked features? | Listed but disabled, so people see what the full game has. Online/multiplayer entries can be dropped from the menu to save room. |
| Store link | Fixed **at export time** from an env var, https only, validated. Default derived from the itch target: `https://<user>.itch.io/<game>`. No link means no button (not a dead button). |
| Full web build on itch? | **Not pushed**: it would let anyone play the whole game in the browser for free. |
| Version label | Anything: `v0.1.0-demo`. CI later uses the release tag on the same `web` channel. |

## 4. Steps

### 4.1 The edition gate

Godot: one small class, `core/edition.gd`. Copy the shape, adapt the names:

```gdscript
class_name Edition
extends RefCounted
const FEATURE := "trial"                       # custom feature tag of the demo export preset
const TRIAL_ROLES: Array[String] = ["solo"]    # what the demo may start
const STORE_URL_SETTING := "<project>/store_url"
const LOCKED_MESSAGE := "That is in the full game. This free demo has one mode: ..."
static var forced := -1                        # tests only: -1 = build decides, 0 = full, 1 = demo

static func is_trial() -> bool:
	if forced != -1:
		return forced == 1
	return OS.has_feature(FEATURE) or OS.get_cmdline_user_args().has("--trial")
static func allows_role(role: String) -> bool:
	return not is_trial() or TRIAL_ROLES.has(role)
static func store_url() -> String:             # https only, else "" (no button)
	var u := str(ProjectSettings.get_setting(STORE_URL_SETTING, "")).strip_edges()
	return u if u.begins_with("https://") else ""
static func open_store() -> bool:
	var u := store_url()
	return u != "" and OS.shell_open(u) == OK  # a new tab on the web
```

Enforce it at **every entry point** that starts gated content, at the top of the function, so a refused call changes
no state:

```gdscript
func start_demo(role: String) -> void:
	if not Edition.allows_role(role):
		_locked(); return
	...
func _locked() -> Error:
	error.emit(Edition.LOCKED_MESSAGE)   # the menu shows it
	return ERR_UNAVAILABLE
```

Apply the same guard to host / join / dedicated-server (or whatever the full-game-only features are).

### 4.2 The UI

- Main menu: locked entries disabled, with a muted "Full game." prefix on their description. Open the list that holds
  the demo's one mode and put focus on it.
- A "Free demo" panel (bottom right is free in Fake Tower): one line, three bullets of what the full game adds, and a
  **Get the full game** button plus the address in small text. Build the button only if `Edition.store_url() != ""`.
- End screen: a row "That was the free demo" with the same button; show the address after a click, in case the
  browser blocks the new tab.
- **Volume without Esc.** Every game that ships to the browser needs a visible volume control that works with the
  mouse alone: **Esc leaves browser fullscreen**, so a volume setting that lives behind Esc (a pause or settings
  menu) is out of reach there. Check the project: if volume is only in a menu opened by Esc, add an always-visible
  button (Fake Tower: "VOL 80%", top right, on every screen) that opens a small popover of the volume sliders. Rules:
  it never takes keyboard focus (Space is often push-to-talk or "jump"); Esc, a click outside and the button itself
  close it; it does not pause; the pause menu and the popover share one slider component, so they cannot disagree;
  touch layouts may keep their own MENU button instead. In a HUD that has a top strip, reserve room at the strip's end
  for the button. Reference: `ui/volume_controls.gd`, `ui/volume_button.gd`, `tests/test_volume.gd`, `testVolume` in
  `tests/web/web_test.mjs`.
- Touch layouts: reuse the existing target sizes.
- Check it fits a **1280 x 720** page. Fake Tower's menu overflowed with Host and Join listed; dropping them fixed it.

### 4.3 The export target

Godot: copy the Web preset in `export_presets.cfg` to a new preset (next free index), then change:

- `name="Web Demo"`, `custom_features="trial"`, `export_path="../build/web-demo/index.html"`
- add dev-only folders to `exclude_filter` (editor/demo scripts that are loaded by path at runtime).

Add a `web-demo` target to the export script. Store URL handling (all of it matters):

```bash
apply_store_url() {                      # runs for web-demo only
  if [ -z "${STORE_URL:-}" ] && [ -n "${ITCH_TARGET:-}" ]; then
    [[ "$ITCH_TARGET" =~ ^[a-z0-9_-]+/[a-z0-9_-]+$ ]] || die "ITCH_TARGET must look like user/game"
    STORE_URL="https://${ITCH_TARGET%%/*}.itch.io/${ITCH_TARGET#*/}"
  fi
  [ -n "${STORE_URL:-}" ] || { echo "no STORE_URL: the demo will have no store button" >&2; return 0; }
  [[ "$STORE_URL" =~ ^https://[A-Za-z0-9.-]+(/[A-Za-z0-9._~/%-]*)?$ ]] || die "STORE_URL must be a plain https URL"
  PROJECT_BACKUP="$(mktemp "$GAME/.project.XXXXXX")"; cp project.godot "$PROJECT_BACKUP"
  printf '\n[<project>]\n\nstore_url="%s"\n' "$STORE_URL" >>project.godot   # restored by the EXIT trap
}
```

The regex matters because the value is written between quotes into a config file. Restore the file in the `EXIT`
trap so a failed export cannot leave it modified. Write a short demo `README.txt` for the build folder.

Then build and check the pack:

```
STORE_URL=https://<user>.itch.io/<game> tools/export_build.sh web-demo --out $SCRATCH/dist
grep -ac "<user>.itch.io/<game>" $SCRATCH/dist/<...>/index.pck      # 1 = the URL is in the build
grep -ac "<dev folder>/ui_demo" $SCRATCH/dist/<...>/index.pck       # 0 = dev scripts left out
```

If the pinned engine version is not installed, an installed newer one works, but say so in the report (reference run:
built with 4.7.2 while the repo pinned 4.5.1; unit tests and the browser test passed on 4.7.2).

### 4.4 Tests

**Unit tests** for the gate (reference: `tests/test_edition.gd`, 7 tests):

- the full game allows everything; the demo allows only `TRIAL_ROLES`;
- `store_url()` accepts https and rejects `http://`, `javascript:` and `file://`;
- the session refuses each locked entry point, emits the demo message once per refusal, and a refused call leaves a
  running round alone;
- menu and end screen: locked entries disabled, panel present, button present only when a store URL exists.

Gotchas: UI built detached in a headless test runner logs errors if it looks up `/root/...`; give it a stand-in
(`Sess.session_override = RefCounted.new()`) and put it back. Use the `forced` override and restore it. Register the
suite in the runner. New scripts need their `.uid` files copied into the repo (Godot 4.4+ creates them on import).

**Browser test** against the **exported demo** (reference: `testTrial` in `tests/web/web_test.mjs`), run on its own:

1. Open `?demo=<locked mode>&debug-state=1`: after a few seconds the state must still be the menu (the gate held).
2. Read the store button's rect from the debug-state hook, click it, and expect a new tab at exactly the store URL.
   Stub every non-local URL with `ctx.route(...)` so nothing is fetched.
3. **Close that page**, then open `?demo=<allowed mode>`: the round must start and `trial` must be true.

Gotchas: software WebGL is slow, and **two game pages open at once made the second time out on load**, so close the
first. Run the test against the **unpacked zip** you will upload, not the build folder. Playwright and Chromium
versions must match (reference: Playwright 1.48.2 with the cached `chromium-1140`).

Run the project's existing suite and linter too (reference: 110/110 unit tests, `gdlint` clean) to prove nothing else
moved. Compare with a baseline run taken **before** your first change.

### 4.5 Package

itch needs **`index.html` at the root of the zip**. Release zips that wrap everything in a folder will not do.
`zip` may be missing; Python works:

```python
import zipfile, os
src, out = "<dist>/<demo-folder>", "build/dist/<name>-web-demo-itch.zip"
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for n in sorted(os.listdir(src)):
        z.write(os.path.join(src, n), n)
```

Reference sizes: 104 MB unpacked, 58 MB zipped. itch's HTML5 limits: 500 MB extracted, 200 MB per file, 1000 files.
Put the zip somewhere durable and git-ignored (`build/dist/`), not only in the scratchpad.

### 4.6 CI and release (optional, add it even if CI cannot run now)

- CI: export `web` and `web-demo`; run the normal browser tests on `web`, and `--only trial` on `web-demo`; upload the
  demo as its own artifact.
- Release: build `web-demo` and zip it; an `itch` job, off until the repository variable `ITCH_TARGET` is set, that
  downloads the release artifact, unpacks, and runs `butler push` per channel. Pin butler by version and SHA-256, check
  the config first (lower-case `user/game`), give `BUTLER_API_KEY` only to the steps that need it. The demo goes to
  the channel **`web`**, the desktop and Android builds to `windows`, `linux`, `mac`, `android`. Fail the job if the demo
  was built without a store link.
- Optional `ITCH_DEMO_TARGET` sends `web` to a second page (the fallback).

### 4.7 Upload

Only when the user has asked for it:

```
butler status <user>/<game>                     # read-only: channels, builds
butler push <folder-with-index.html-at-root> <user>/<game>:web --userversion v0.1.0-demo
butler status <user>/<game>                     # the web channel shows a build once itch has processed it
```

Use the channel name `web`, so a later CI release updates the same upload instead of adding a second one. If the user
uploaded a zip by hand, tell them to delete that upload before using CI.

### 4.8 What only the human can do (butler cannot, and you cannot click in their dashboard)

On the page's **Edit** screen:

1. Set **Kind of project** to **HTML** and save. The "played in the browser" option exists **only** on HTML pages. On a
   Downloadable page an upload shows just a type dropdown ("Executable") and platform checkboxes.
2. Check **Pricing** still shows the minimum price, and that the downloads still need it. itch's
   [HTML5 docs](https://itch.io/docs/creators/html5) say HTML games take donations only, but the user's Sophie's Pug
   Parlor page shows a $1 minimum with a Run game button, so it evidently works. If the price changes, switch the kind
   back and use the second-page fallback.
3. On the `web` upload, tick *This file will be played in the browser*. Embed: viewport at the project's design resolution (Fake Tower: 1920 x 1080), fullscreen button on.
   Make sure it is ticked on **no other upload**: after the switch to HTML, itch treats a flagged desktop zip as the
   browser game and the whole page shows *There was a problem loading your project: Zip contains file that is too
   large (...exe: 237.12 MB, max 200.00 MB)* (HTML5 zips: 200 MB per file). Check the live page right after saving.
4. *This file is a demo and can be downloaded for free* may be ticked on the upload; harmless (the zip becomes a free
   download), untick it to keep the demo playable only.
5. Save, play it on the page, and click **Get the full game** inside itch's frame (new-tab behaviour could not be tested
   from outside).

Give the user this list in the final message.

### 4.9 Docs

Write `ITCH.md` next to the project: the gate and what the demo allows, local build commands, one-time setup, the CI
variables and secret, the human steps above, page copy for the store (add "Try the free demo: Run game"), and
troubleshooting. Mention the repo-visibility issue in section 6.

## 5. Verification checklist (report each as run / not run)

- [ ] baseline test suite before changes, and the same suite after
- [ ] linter on the whole project
- [ ] unit tests for the gate (locked modes refused, state unchanged)
- [ ] real export of the demo target; the pack has the store URL, not the dev scripts
- [ ] browser test on the unpacked zip: locked URL refused, store button opens the right URL, allowed mode starts
- [ ] a screenshot of the menu at 1280 x 720, looked at, not just taken
- [ ] volume reachable with the mouse alone, without Esc, on every screen (menu, in play, end screen); browser test
  clicks it and moves a slider
- [ ] zip has `index.html` at its root
- [ ] `butler status` after the push
- [ ] **not run**: CI, itch's own frame, a real phone. Say so.

## 6. Pitfalls we hit

- **The tick box was not there.** The first instruction, "tick *This file will be played in the browser*", was wrong
  for a Downloadable page. The user sent a screenshot showing no such option. Set the page kind to HTML first. When
  unsure about an itch UI detail, say so, and ask for a screenshot.
- **Switching the page to HTML broke the live page.** After the user switched Fake Tower to HTML, the page showed
  *There was a problem loading your project: Zip contains file that is too large (FakeTower.exe: 237.12 MB, max
  200.00 MB)*: a desktop zip was being loaded as the browser game. We had told the user the other uploads "stay
  downloads"; that was an unverified claim from forum posts. The fix is to untick the browser flag on every upload but
  `web`; the way back is Kind = Downloadable. Tell the user to open the public page, logged out, right after saving.
- **itch's docs and the user's page disagree** (HTML = donations only, vs a paid page with Run game). Trust the
  observed page, tell the user to re-check pricing after switching the kind, and keep the two-page fallback ready.
- **A paid page and a public repo.** If the release workflow attaches full builds to a public GitHub Release, anyone can
  play the game for free. Flag it; do not change it unprompted. Options: stop attaching full builds, keep Pages off, or
  make the repo private.
- **Wrong engine version.** The installed engine differed from the pinned one. Work in a scratch copy (re-import can
  rewrite files), and report the version used.
- **Software-rendered screenshots of a 3D scene took more than 5 minutes** and were abandoned. Use the Playwright
  screenshot from the browser test instead.
- **`UiKit`-style detached UI in tests** logged "can't use get_node() with absolute paths" until a stand-in session was
  injected.
- Pre-existing noise to ignore: "1 ObjectDB instance was leaked at exit" (present before the change).
- `npx eslint` without installed dependencies fetched an unpinned, incompatible version; run `npm ci` first, then lint.
- A path such as `rsync`, `zip` or `yaml` may be missing. Use `cp -a`, Python `zipfile`, and `pip install --target
  $SCRATCH/pylib` for tools you need once.
- A gate that exists only in the UI is not a gate: URL parameters started locked modes until the session refused them.

## 7. Final message to the user

Start with what is now live (or ready), then the human steps from 4.8, then an honest split of verified vs not run,
the engine version used, whether anything is committed (nothing, unless asked), and any decision that is theirs (public
repo, CI pin, page copy).
