# Fake Tower on itch.io

The [itch.io workflow](../.github/workflows/itch.yml) pushes a release to an itch.io game page with
[butler](https://itch.io/docs/butler/), itch's upload tool: the desktop and Android builds (Windows, Linux, macOS,
Android) and a free **browser demo**. It does nothing until you set it up once, as below. iOS is not pushed (it is an
Xcode project you sign yourself). Every release is then `git tag v0.1.0 && git push origin v0.1.0`: the **Release**
workflow builds everything, and **itch.io** pushes it after it succeeds.


## The browser demo

`game/tools/export_build.sh web-demo` exports the preset **Web Demo**: the web build plus the feature tag
`trial` ([core/edition.gd](core/edition.gd)).

| | Demo | Full game |
| --- | --- | --- |
| Solo: Fly with an AI tower | yes | yes |
| Solo: Spot the impostor, Be the controller, Free flight | listed, locked | yes |
| Host or join online games | not in the menu; the full-game panel lists it | yes (a browser can only join) |
| "Get the full game" panel in the menu and on the end screen | yes | no |

The Session refuses locked modes itself, so `?demo=solo_controller` or `?join=...` in the page URL does not get
past the menu. This is a gate, not copy protection: the repository is public, and anyone can build the full game
from it (see [The free builds on GitHub](#the-free-builds-on-github)).

"Get the full game" opens the store page in a new tab. Its URL is fixed at export time: the variable
`STORE_URL`, or by default `https://<user>.itch.io/<game>` from `ITCH_TARGET`. Without either, the demo has no
button (as in CI builds of forks), and the itch.io workflow refuses to push it to itch.

Try it locally:

```
STORE_URL=https://<you>.itch.io/fake-tower game/tools/export_build.sh web-demo
cd build/dist/fake-tower-web-demo && python3 -m http.server     # http://localhost:8000/
godot --path game -- --trial                                    # or from source (no store button)
```


## One-time setup

### 1. The page

One page holds everything: the paid downloads and the free browser demo. `feetballz.itch.io/fake-tower` is that
page, and `ITCH_TARGET` = `<you>/fake-tower`. It keeps its price: the demo is one more upload on it, marked as
played in the browser (step 4), the same way as on Sophie's Pug Parlor, which is paid with a **Run game** button.
That needs the page's **Kind of project** set to **HTML** (step 4); the downloads stay downloads.

butler cannot create a project: a new page has to exist before the first push. On itch.io: **Dashboard > Create
new project**, fill it in from [Page copy](#page-copy) below, and save it as a **Draft**. Release status: see
[Status](#status-be-straight-about-it).

*If switching the page to HTML changes its price* (step 4: HTML pages are documented as donation-only), switch it back
and use a second, free **HTML** page for the demo: set `ITCH_DEMO_TARGET` to it and
the demo goes there instead (link the two pages to each other). itch's HTML5 docs say HTML games only take
donations and that selling needs the Downloadable kind ([itch.io/docs/creators/html5](https://itch.io/docs/creators/html5)),
which is why this is the fallback.

### 2. Give GitHub the key and the targets

1. Get a butler API key: install butler, run `butler login`, then read the key from `~/.config/itch/butler_creds`
   (Mac: `~/Library/Application Support/itch/butler_creds`, Windows: `%USERPROFILE%\.config\itch\butler_creds`).
   It is also listed at <https://itch.io/user/settings/api-keys> with its source set to `wharf`.
2. Store it and the target in the repository (or use **Settings > Secrets and variables > Actions**):

   ```
   gh secret set BUTLER_API_KEY                           # paste the key when prompted
   gh variable set ITCH_TARGET --body "<you>/fake-tower"  # the page
   ```

   `ITCH_TARGET` is `user/game`, lower-case, exactly as in the page URL. The key is a secret: if it ever shows up
   in a build log, revoke it on the API keys page. Optional: `STORE_URL` points the demo's button somewhere other
   than `https://<you>.itch.io/fake-tower`; `ITCH_DEMO_TARGET` is the second-page fallback from step 1.

### 3. Put the demo on the page

**By hand** (no CI needed): build the demo, zip its contents so that `index.html` is at the root of the zip (itch
needs that), and upload the zip on the page's **Edit** screen:

```
STORE_URL=https://<you>.itch.io/fake-tower game/tools/export_build.sh web-demo
cd build/dist/fake-tower-web-demo && zip -r ../fake-tower-web-demo-itch.zip .
```

Then continue with step 4. If you later switch to CI (below), delete this upload first: the CI pushes its own
`web` upload, and the page would otherwise have two demos.

**With CI:** tag a release (or **Actions > Release > Run workflow** with a tag name). When the Release workflow
succeeds, the **itch.io** workflow (`itch.yml`) downloads its zips, unpacks them and pushes five channels. If the
Release ran before the secret existed, run it by hand: **Actions > itch.io > Run workflow** with that run's ID (the
number in its URL; its artifacts are kept 7 days):

| Channel | Contents | itch tags it as |
| --- | --- | --- |
| `windows` | `FakeTower.exe` | Windows |
| `linux` | `FakeTower.x86_64` + `FakeTower.pck` | Linux |
| `mac` | `Fake Tower.app` | macOS |
| `android` | `FakeTower.apk` | Android |
| `web` | the browser demo: `index.html` and its `.js`, `.wasm` and `.pck` files, at the root | nothing yet: see step 4 |

All to `ITCH_TARGET`, except that `web` goes to `ITCH_DEMO_TARGET` when that is set. The full web build is not
pushed to itch: it would let anyone play the whole game in the browser for free. It stays on the GitHub Release
(and on Pages, if you turned that on).

Builds are versioned with the tag (`--userversion v0.1.0`). Pushing an unchanged build again does nothing
(`--if-changed`). itch processes each build for a few minutes before it is live.

### 4. After the first push: mark the web build as playable

butler cannot set this part (butler docs). Once the upload is processed, open the page's **Edit** screen:

1. Set **Kind of project** (top of the page) to **HTML** and save. The browser option below only exists on HTML pages:
   on a Downloadable page an upload has just a type dropdown ("Executable") and platform checkboxes. The existing
   Windows, Linux, macOS and Android uploads must stay downloads: after the switch, make sure *played in the
   browser* is ticked on the `web` upload **only** (see the first row of Troubleshooting).
2. Check **Pricing** still shows your minimum price, and that the downloads still need it.
3. Find the demo's upload (`web` from CI, or your zip) under **Uploads** and tick the option that marks it as played in the browser (labelled along the
lines of *This file will be played in the browser*). An **Embed options** section then appears:

- **Embed in page**, viewport **1920 x 1080** (the game's design size, so it is 1:1; it adapts to any size, so use the largest the field allows if it refuses that, and drop to 1280 x 720 if players on small screens report stutter), and enable
  **Fullscreen button**. **Click to launch in fullscreen** also works; either way, try Esc (Settings) in
  fullscreen, because browsers use Esc to leave fullscreen.
- **Mobile friendly** is optional. CI only tests phone emulation in headless Chromium, so try it on a real phone first.
- No special setting is needed for threading: the web export is the single-threaded template and needs no special
  headers.

Then **Save** and play it from the page: only "Fly with an AI tower" starts, and **Get the full game** opens
the page itself in a new tab. The **Buy Now** button and the downloads stay on the page as before.

The demo is about 104 MB unpacked (a 58 MB zip), inside itch's limits for HTML5 uploads (500 MB extracted, 200 MB per file,
1,000 files, per the itch HTML5 docs).


## Page settings

| Setting | Value |
| --- | --- |
| Title | Fake Tower |
| Project URL | `fake-tower` |
| Short description | Two voices claim to be the tower. One is lying. |
| Kind of project | **HTML**: the "played in the browser" option, which the demo needs, only exists on HTML pages (step 4). The downloads stay downloads. itch's docs say HTML games take donations only; with this page set to HTML the public page still showed **Buy Now** at $1.00, but check it after any change (step 4). Fallback if that changes: Downloadable here, and a second free HTML page for the demo (step 1) |
| Pricing | Paid, minimum price $1.00 |
| Genre | Simulation |
| Tags | multiplayer, social-deduction, voice-chat, aviation, flight-simulator, air-traffic-control, 3D, godot, party-game, co-op |
| Input methods | Keyboard, Mouse, Touchscreen, Microphone |
| Multiplayer | Server-based and ad-hoc networked, 4 to 8 players |
| Engine | Godot 4 |

## What the browser demo can and cannot do

- **Plays:** one solo mode, Fly with an AI tower, as often as people like. No microphone needed.
- **Does not:** the other solo modes (listed, locked) or online play (the menu's "Free demo" panel lists it among
  what the full game adds).
- Visuals are simpler than on desktop (Compatibility renderer, 1k textures).

The full web build (on the GitHub Release and Pages) can still join a PC host or a dedicated server over
WebSocket; on an `https` page that needs `wss://` with a TLS proxy in front of the server: [SERVER.md](SERVER.md).


## Page description (paste into the description box)

> **Two voices claim to be the tower. One is lying.**
>
> Fake Tower is a multiplayer social-deduction game for 4 to 8 players, played over one shared push-to-talk radio. Two players are air traffic controllers who both claim to be the tower. One is real; the other is an impostor trying to get the aircraft killed. Everyone else is a pilot flying an instrument approach in fog, and must work out from procedure knowledge alone which controller to obey.
>
> - 3D cockpit and radar room, in-game voice, ILS approach phraseology
> - Solo practice with AI towers and AI pilots, so you can learn the procedures before you play with friends
> - A free demo runs right here in your browser (**Run game**): one solo mode, flying with an AI tower
> - Windows, Linux, macOS and Android
>
> **Playing with others.** One player hosts from a desktop build (UDP port 27270; forward it on your router to play over the internet) and the others join by IP address. Hold Space to talk and allow microphone access when asked.
>
> **Notes.** The builds are not code-signed, so Windows and macOS will warn the first time; the instructions shown when you download explain how to open them. The Android APK is sideloaded.

The "Download & install instructions" box on the Edit game screen holds the per-platform steps (SmartScreen, `chmod +x`, the macOS Open / `xattr` step, hosting and joining); they come from the README.txt that `game/tools/export_build.sh` puts in each build.

### The demo page (only for the second-page fallback)

**Short description / tagline:**

> Free demo: an AI tower talks you down through the fog.

**Genre:** Simulation. **Tags:** the game page's, plus `demo`.

**Description:**

````markdown
**Free browser demo of [Fake Tower](https://<you>.itch.io/fake-tower).**

Night, fog, an instrument approach into Fallow Ridge Regional (KFTW). An AI approach controller talks you down by
text, with two AI aircraft on frequency. Fly heading, altitude and speed, intercept the ILS 27, and land.
No microphone needed.

**In the full game** two voices claim to be the tower, and one of them is lying. 4 to 8 people play on one
push-to-talk frequency: pilots who cannot see the traffic, the real controller, and an impostor who wants them
dead. It also has three more solo modes (spot the impostor, be the controller, free flight) and apps for Windows,
macOS, Linux and Android.

**[Get Fake Tower](https://<you>.itch.io/fake-tower)**
````


## Things to check by hand

- **Before you publish:** itch requires a cover image (at least 315x250, 630x500 recommended) and asks for an AI-generation disclosure (Yes or No); both are on the Edit game screen.
- **Browser version.** If you want one, it has to be free: put it on GitHub Pages (see `pages.yml`) and link it from the description. Players there can only join `wss://` servers, so it needs a dedicated server behind a TLS proxy (see [SERVER.md](SERVER.md)) to be more than solo practice.

### Licence and AI disclosure

The repo has no `LICENSE` file for the game's code. Decide how you want to license it (or leave all rights
reserved) before making the repository link public. The assets under `game/assets` are CC0 (and the fonts OFL), see
[assets/LICENSES.md](assets/LICENSES.md).

itch's page editor asks about generative AI use. This project's code was written with Claude, so answer that
question accordingly.

### The free builds on GitHub

This repository is public, and the Release workflow attaches the full Windows, Linux, macOS, web and Android builds
to a public GitHub Release on every tag. Pages, when it is on, serves the full web build. Anyone who finds them can
play the full game for free, which works against a paid itch page. Decide before you set a price:

- **Keep them.** Plenty of open-source games are sold on itch this way: people pay for convenience, updates
  through the itch app, or to support you.
- **Stop attaching the full builds** to the GitHub Release (change the `publish` job in
  `.github/workflows/release.yml`) and leave Pages off.
- **Make the repository private.**

The workflows don't decide this for you.

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| The **itch.io** workflow is skipped | `ITCH_TARGET` is not set as a repository **variable** (not a secret), or the Release run did not succeed. |
| Fails on "Check configuration" | `ITCH_TARGET` is not lower-case `user/game`, or the secret `BUTLER_API_KEY` is missing. |
| butler says the project does not exist | The page was never created, or `ITCH_TARGET` has a typo. Create the page first (step 1). |
| The web upload shows as a download, not a game | The page kind is not **HTML**, or the web upload is not marked as played in the browser (step 4). |
| The page shows *There was a problem loading your project: Zip contains file that is too large (FakeTower.exe: 237.12 MB, max 200.00 MB)*. Logged-out visitors see "The developer has not uploaded a game yet", no **Run game**, and the Windows zip missing from the files list while `web` is listed as a plain download | itch is trying to run a desktop zip as the browser game: *played in the browser* is ticked on the Windows upload (or another one that is not `web`). Untick it on every upload except `web` and save. HTML5 zips are limited to 200 MB per file, and the Windows exe is 237 MB. If it persists, set **Kind of project** back to Downloadable (the page works again) and use the second-page fallback (step 1). |
| No "played in the browser" tick box for the demo upload | The page's **Kind of project** is Downloadable: set it to **HTML** (step 4). |
| The page has two demo uploads | A hand-uploaded zip and the CI's `web` channel. Delete the one you do not want. |
| "the web demo was built without a store link" | The build job had neither `STORE_URL` nor `ITCH_TARGET`. Both are repository **variables**. |
| The menu has no **Get the full game** button | The demo was exported without a store page (`STORE_URL` unset): CI builds of forks, or a local export. |
| **Get the full game** does nothing | The browser blocked the new tab. The menu also shows the address, and the end screen does after a click. |
| Black screen or no microphone prompt in the browser | Open the browser console on the game's frame; the web export needs WebGL 2 and, for voice, a secure context (itch pages are `https`). |
| Another platform's file is wrong or missing | Channel names set the platform tag; fix the checkboxes on the edit page, or push to a differently named channel. |
