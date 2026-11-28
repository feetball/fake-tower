# Fake Tower on itch.io

The [itch.io workflow](../.github/workflows/itch.yml) pushes the release builds (Windows, Linux, macOS, web, Android) to an itch.io game page with [butler](https://itch.io/docs/butler/). It does nothing until you set it up once, as below. iOS is not pushed (it is an Xcode project you sign yourself).

## One-time setup

1. **Create the game page** on itch.io (Dashboard > Create new project) with the settings below. Leave it as a draft: a draft page accepts butler pushes and nobody sees it until you publish. The page URL is `https://<user>.itch.io/<game>`.
2. **API key**: itch.io > Settings > API keys. Use the key whose source is `wharf` (created by `butler login`), or run `butler login` locally and copy the key from `~/.config/itch/butler_creds`. Treat it as a password.
3. **GitHub repository settings** > Secrets and variables > Actions:
   - secret `BUTLER_API_KEY` = the key,
   - variable `ITCH_TARGET` = `<user>/<game>`, lower-case, the two names from the page URL (for example `myname/fake-tower`).
4. **Push a release**: `git tag v0.1.0 && git push origin v0.1.0` (the **Release** workflow builds everything, then **itch.io** pushes it). To push an earlier Release run instead, use Actions > itch.io > Run workflow and give the run's ID (the number in its URL; its artifacts are kept 7 days).
5. **After the first push**, on the page's Edit game screen: tick **This file will be played in the browser** on the `web` upload, check the other uploads got their platform tags (`windows`, `linux`, `mac`, `android` are tagged from the channel name), and Save. Then publish the page when you are happy with it.

Each later tag pushes only what changed (butler uploads patches); players of the itch app get updates automatically.

## Page settings

| Setting | Value |
| --- | --- |
| Title | Fake Tower |
| Project URL | `fake-tower` |
| Short description | Two voices claim to be the tower. One is lying. |
| Kind of project | HTML (so the web build plays on the page; the other uploads stay downloads) |
| Pricing | Paid, minimum price $1.00 (gates the downloads only; browser play stays free) |
| Genre | Simulation |
| Tags | multiplayer, social-deduction, voice-chat, aviation, flight-simulator, atc, 3D, godot, party-game, co-op |
| Embed options | 1280 x 720, fullscreen button on, mobile friendly off (the phone touch UI works but the page is built for a desktop browser) |
| Multiplayer | Server-based networked multiplayer, 4 to 8 players |

## Page description (paste into the description box)

> **Two voices claim to be the tower. One is lying.**
>
> Fake Tower is a multiplayer social-deduction game for 4 to 8 players, played over one shared push-to-talk radio. Two players are air traffic controllers who both claim to be the tower. One is real; the other is an impostor trying to get the aircraft killed. Everyone else is a pilot flying an instrument approach in fog, and must work out from procedure knowledge alone which controller to obey.
>
> - 3D cockpit and radar room, in-game voice, realistic ILS approach phraseology
> - Solo practice with AI towers and AI pilots, so you can learn the procedures before you play with friends
> - Windows, Linux, macOS, Android and in the browser
>
> **Playing with others.** One player hosts from a desktop build (UDP port 27270; forward it on your router to play over the internet) and the others join by IP address. A browser cannot host, so web players join a host or a dedicated server over WebSocket (see SERVER.md in the download). Hold Space to talk and allow microphone access when asked.
>
> **Notes.** The builds are not code-signed. Windows SmartScreen: "More info" > "Run anyway". macOS: right-click the app > Open the first time. The Android APK is sideloaded.

## Things to check by hand

- **Browser voice on itch.** The web build needs the microphone; itch serves it inside a frame on its own domain, and I could not test that here. Open the page once and confirm push-to-talk works there before you rely on it. The page's "Open in new tab" / fullscreen button is the fallback.
- **Browser play is free at any price.** itch says so on the pricing form: a minimum price only restricts the downloadable files, and embedded (browser) content is freely available. At $1 minimum, the web build is a free demo of the game and the desktop and Android downloads are the paid part. If you want the browser version paid too, it cannot be done with the minimum price alone.
- **Before you publish:** itch requires a cover image (at least 315x250, 630x500 recommended) and asks for an AI-generation disclosure (Yes or No); both are on the Edit game screen.
- **Joining from the itch page.** The page is https, so web players can only join `wss://` servers, which means a dedicated server behind a TLS proxy (see [SERVER.md](SERVER.md)). Without one, the browser build is solo practice only.
