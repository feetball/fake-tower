# Fake Tower on itch.io

The [itch.io workflow](../.github/workflows/itch.yml) pushes the release builds (Windows, Linux, macOS, Android) to an itch.io game page with [butler](https://itch.io/docs/butler/), itch's upload tool. It does nothing until you set it up once, as below. iOS is not pushed (it is an Xcode project you sign yourself).

The page is **$1 for everything**, so the web build is not on it. itch only takes donations for browser (HTML5) games, and the only way to sell a game is to make its kind "Downloadable". A free web build can still be served from GitHub Pages (`.github/workflows/pages.yml`).

## One-time setup

1. **Create the game page** on itch.io (Dashboard > Create new project) with the settings below. Leave it as a draft: a draft page accepts butler pushes and nobody sees it until you publish. The page URL is `https://<user>.itch.io/<game>`.
2. **Get an API key from itch.io** (it is an itch.io credential, not a GitHub one): itch.io > Settings > API keys > generate a new key. Treat it as a password. Alternatively run `butler login` locally and copy the key from `~/.config/itch/butler_creds`.
3. **Tell GitHub about it** (repository Settings > Secrets and variables > Actions, or the commands below):
   - secret `BUTLER_API_KEY` = the key from step 2: `gh secret set BUTLER_API_KEY --repo <owner>/<repo>` (it prompts for the value),
   - variable `ITCH_TARGET` = `<user>/<game>`, lower-case, the two names from the page URL (for example `myname/fake-tower`).
4. **Push a release**: `git tag v0.1.0 && git push origin v0.1.0` (the **Release** workflow builds everything, then **itch.io** pushes it). If the Release already ran before the secret existed, use Actions > itch.io > Run workflow and give that run's ID (the number in its URL; its artifacts are kept 7 days).
5. **After the first push**, check on the page's Edit game screen that the uploads got their platform tags (`windows`, `linux`, `mac`, `android` are tagged from the channel name). Then publish the page when you are happy with it.

Each later tag pushes only what changed (butler uploads patches); players of the itch app get updates automatically.

## Page settings

| Setting | Value |
| --- | --- |
| Title | Fake Tower |
| Project URL | `fake-tower` |
| Short description | Two voices claim to be the tower. One is lying. |
| Kind of project | Downloadable (HTML would make the browser version free; itch only takes donations for HTML5 games) |
| Pricing | Paid, minimum price $1.00 |
| Genre | Simulation |
| Tags | multiplayer, social-deduction, voice-chat, aviation, flight-simulator, air-traffic-control, 3D, godot, party-game, co-op |
| Input methods | Keyboard, Mouse, Touchscreen, Microphone |
| Multiplayer | Server-based and ad-hoc networked, 4 to 8 players |
| Engine | Godot 4 |

## Page description (paste into the description box)

> **Two voices claim to be the tower. One is lying.**
>
> Fake Tower is a multiplayer social-deduction game for 4 to 8 players, played over one shared push-to-talk radio. Two players are air traffic controllers who both claim to be the tower. One is real; the other is an impostor trying to get the aircraft killed. Everyone else is a pilot flying an instrument approach in fog, and must work out from procedure knowledge alone which controller to obey.
>
> - 3D cockpit and radar room, in-game voice, ILS approach phraseology
> - Solo practice with AI towers and AI pilots, so you can learn the procedures before you play with friends
> - Windows, Linux, macOS and Android
>
> **Playing with others.** One player hosts from a desktop build (UDP port 27270; forward it on your router to play over the internet) and the others join by IP address. Hold Space to talk and allow microphone access when asked.
>
> **Notes.** The builds are not code-signed, so Windows and macOS will warn the first time; the instructions shown when you download explain how to open them. The Android APK is sideloaded.

The "Download & install instructions" box on the Edit game screen holds the per-platform steps (SmartScreen, `chmod +x`, the macOS Open / `xattr` step, hosting and joining); they come from the README.txt that `game/tools/export_build.sh` puts in each build.

## Things to check by hand

- **Before you publish:** itch requires a cover image (at least 315x250, 630x500 recommended) and asks for an AI-generation disclosure (Yes or No); both are on the Edit game screen.
- **Browser version.** If you want one, it has to be free: put it on GitHub Pages (see `pages.yml`) and link it from the description. Players there can only join `wss://` servers, so it needs a dedicated server behind a TLS proxy (see [SERVER.md](SERVER.md)) to be more than solo practice.
