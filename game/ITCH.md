# Publishing Fake Tower on itch.io

Once this is set up, every release is `git tag v0.1.0 && git push origin v0.1.0`: the **Release** workflow
builds Windows, Linux, macOS, web, the free **browser demo** and Android, attaches them to a GitHub Release, and
(when configured below) pushes them to itch.io with [butler](https://itch.io/docs/butler/): the desktop and
Android builds to the game's page, the demo as the build people play in the browser. Nothing is pushed until
you opt in, so merging the workflow changes nothing by itself.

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
button (as in CI builds of forks), and the release workflow refuses to push it to itch.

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

**With CI:** tag a release (or **Actions > Release > Run workflow** with a tag name). The **Push to itch.io** job
unpacks the release zips and pushes five channels:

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

## What the browser demo can and cannot do

- **Plays:** one solo mode, Fly with an AI tower, as often as people like. No microphone needed.
- **Does not:** the other solo modes (listed, locked) or online play (the menu's "Free demo" panel lists it among
  what the full game adds).
- Visuals are simpler than on desktop (Compatibility renderer, 1k textures).

The full web build (on the GitHub Release and Pages) can still join a PC host or a dedicated server over
WebSocket; on an `https` page that needs `wss://` with a TLS proxy in front of the server: [SERVER.md](SERVER.md).

## Page copy

Paste into the itch editor. It is Markdown. Replace `<you>` with your itch user name.

### The game page

**Short description / tagline** (shown in browse lists):

> Two voices claim to be the tower. One is lying.

**Genre:** Simulation. **Tags** (itch allows 10): `social-deduction`, `multiplayer`, `air-traffic-control`,
`flight`, `voice-chat`, `3D`, `atmospheric`, `online-multiplayer`, `asymmetric`, `godot`.

**Description:**

````markdown
**Two voices claim to be the tower. One is lying.**

It is night at Fallow Ridge Regional (KFTW). The airport is in fog, and you are flying an instrument approach you
cannot see. Two controllers are on the radio, and both say they are the tower. One is real. The other wants your
aircraft dead.

Fake Tower is a social-deduction game for **4 to 8 players** on one shared push-to-talk radio frequency.

### Who you can be

- **Pilot (2 to 6)** - fly one aircraft on instruments: heading, altitude, speed, flaps, gear, ILS 27. You can't
  see other traffic. Work out which controller to obey from procedure alone: does that clearance make sense?
- **Real controller (1)** - you have the radar scope. Talk the pilots down the approach and keep them apart and
  clear of terrain.
- **Impostor controller (1)** - you see the same scope. Sound legitimate, and get aircraft killed.

Everyone knows who the two controllers are. Only the controllers know which of them is the impostor.

**Winning:** the round ends when no aircraft is still flying. The tower side (real controller and pilots) wins if
strictly more than half of the aircraft landed. Otherwise the impostor wins.

### The radio

- Hold `Space` to talk. One transmitter is heard through a radio filter; two at once block the frequency.
- **No microphone? No problem.** Everything can be sent as text on the same frequency: wilco, unable, standby,
  say again, and controller shorthand. Voice and text players can share a game.
- The text radio can be read aloud with your system's voices.

### Playing

- **Solo Practice** against AI players: fly with an AI tower, spot the impostor, be the controller of four AI
  pilots, or a free flight.
- **Online:** one player hosts (UDP 27270 for the desktop and Android apps, WebSocket TCP 27271 for browsers) and
  the others join by address. A dedicated server is supported.
- **Try it first:** a free demo runs in your browser right on this page (**Run game**), with one solo mode (fly
  with an AI tower).
- A full manual with every key is in the download (`HOW_TO_PLAY.md`) and in the game.

### Status

This is an early build. Direct IP only (no lobby browser or NAT traversal), one airport, one approach. Voice has not
been tried across many real networks yet. Windows and macOS builds are unsigned (SmartScreen: "More info" > "Run
anyway"; macOS: right-click > Open). The Android build is debug-signed and has not been tried on many devices.
Bug reports are very welcome.

### Credits

Made with Godot 4.5. Textures, models and the sky are CC0 from [Poly Haven](https://polyhaven.com); fonts are Inter
and JetBrains Mono (SIL OFL 1.1).
````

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

### Metadata

Labels on the edit page may differ a little:

- **Multiplayer:** networked, 4 to 8 players (player-hosted or dedicated server).
- **Inputs:** keyboard, mouse, touchscreen (and a microphone for voice, if listed).
- **Languages:** English.
- **Accessibility:** the whole radio works as text, with no microphone required (and can be read aloud).
- **Links:** the GitHub repository, if you want it public.

**Images:** itch wants a cover image (recommended 630 x 500) and screenshots; the repo has none. `game/icon.png` is a
1024 x 1024 app icon, not a cover. Take real screenshots on a GPU machine (cockpit in fog, the radar room, the end
screen). `game/tools/shot.sh` can capture them with software rendering, which looks rougher than a real GPU.

## Before you publish

### Status: be straight about it

The README lists what is not verified yet: Windows, macOS and Android builds have not been played on real hardware,
and voice has not been tested across real networks. The copy above says so. Pick **In development** (or
**Prototype**) rather than **Released**.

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

### Pricing

Your call: free, pay-what-you-want or paid. The page is paid with a $1 minimum, and plays the demo in the browser,
like Sophie's Pug Parlor (step 1 has the fallback if itch ever stops allowing that). itch also has a per-upload checkbox, *This file is a demo and can be downloaded for free*
([itch.io/docs/creators/getting-started](https://itch.io/docs/creators/getting-started)), for a downloadable
demo on the paid page. This repo doesn't build one.

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| The **Push to itch.io** job is skipped | `ITCH_TARGET` is not set as a repository **variable** (not a secret). |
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
