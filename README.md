# AIOStreams for iOS/iPadOS and Apple TV

An unofficial iPhone, iPad and Apple TV port of the [AIOStreams](https://github.com/Viren070/AIOStreams) app, playing through [AetherEngine](https://github.com/superuser404notfound/AetherEngine) ([mickey2266's fork](https://github.com/mickey2266/AetherEngine), with [HDR10+ additions](https://github.com/arenskrieger/AetherEngine)). The Apple TV app is [mickey2266's AIOStreamsTVOS](https://github.com/mickey2266/AIOStreamsTVOS), in `AIOStreamsTVOS/`.

Questions, help and release announcements: **[join the Discord](https://discord.gg/4VCWA3GnE)**.

### iPhone and iPad

<p>
  <img src="docs/screenshots/iphone-home.jpg" width="24%" alt="iPhone home">
  <img src="docs/screenshots/iphone-show.jpg" width="24%" alt="A show on iPhone">
  <img src="docs/screenshots/iphone-movie.jpg" width="24%" alt="A movie on iPhone">
  <img src="docs/screenshots/iphone-versions.jpg" width="24%" alt="Versions on iPhone">
</p>
<p>
  <img src="docs/screenshots/ipad-home.jpg" width="49%" alt="iPad home">
  <img src="docs/screenshots/ipad-show.jpg" width="49%" alt="A show on iPad">
</p>

The iPhone and iPad app resizes: Split View and Slide Over on iPad, and iPhone Duo's inner and outer displays and Split View. To use all of the Duo's inner display, it needs building with Xcode 27.1 or later: the workflow builds on GitHub's `xcode-27` runner image for that, and Run workflow can still choose `macos-26`.

The screenshots come from Apple's simulators connected to a demo server, `tools/demo-server`. Its catalogue is real films and shows that anyone may show: public domain classics and the Blender Foundation's Creative Commons open movies. Their artwork is credited in [`tools/demo-server/CREDITS.md`](tools/demo-server/CREDITS.md). To retake them, run the **Screenshots** workflow from the Actions tab, or `scripts/screenshots.sh` on a Mac.

It follows the design of the official Android and desktop apps, which are a web view over a native player. Their source is public under AGPL-3.0, so this port builds from that source rather than from the APK.

- The page is AIOStreams' own web app (`packages/web`, standalone build). It draws every screen and the player's controls.
- The page talks to the app through `window.aiostreamsApp`, the same bridge (protocol 2) the Android and desktop apps use. The page itself is almost unchanged: `web/ios-host.patch` adds one small host (`platform: 'ios'`) so the page knows it's on iOS.
- The video is drawn by AetherEngine beneath a transparent `WKWebView`. AetherEngine replaces mpv and ExoPlayer and brings FFmpeg demuxing, VideoToolbox and dav1d decoding, HDR10, HDR10+, Dolby Vision and HLG, and Atmos.
- Torrents and usenet releases stream through AIOStreams' own engine inside the app. iOS closes a suspended app's connections, so the engine stops 15 seconds after the app leaves the screen with nothing playing on, and starts again once it's back, with the video where it was.
- Finished downloads are in the Files app, under On My iPhone → AIOStreams, and in Finder: the app's Documents folder, which holds nothing else and is kept out of backups. Those from before are moved there the first time the app opens. One deleted or moved in Files shows as failed in the app, and Retry fetches it again, or finds it put back.
- Torrents and usenet releases download through the engine inside the app, so only while the app runs: on screen, or off it under iOS's progress card (iOS 26 and later). Otherwise they wait, and go on from where they were once the app is back. Stop on the card pauses one rather than cancelling it, as iOS doesn't tell Stop from its own ending of a card.
- A download that fails in a way that may pass, as a server's error or a dropped connection, is tried again by itself after 2, 5, 15, 30 and 60 seconds before it shows as failed.
- The engine leaves subtitle drawing to the app. A native layer between the video and the page draws them, in the style chosen in the page's subtitle settings.
- The player's top bar shows the logo of the film, show or channel in place of its title, which stays where there's no logo or it doesn't load.
- A problem report (Settings → iPhone app → **Report a problem**) has the video engine's own log too, as the Apple TV app's: its last lines on loading and sound, on upscaling and on subtitles (`VideoEngineLog.swift`, sorted for both apps by `Shared/EngineLines.swift`). Addresses in them are cut to their host and file name. A crash report has the last of those lines from before the crash, up to 80.
- Holding the app's icon offers **Search**, **Favorites**, **Downloads** and **Reload without custom CSS** (`IconShortcuts.swift`). The last starts the page again with every theme, community CSS item and the server's CSS off, for that visit, for a theme that leaves the page unusable; then it's **Reload with custom CSS**. A launch that ends before its page has run 20 seconds with custom CSS turns it off for the next ones, which the app says, until it's reloaded with (`Shared/CustomCSS.swift`, the Apple TV app's too); leaving the app in that time doesn't count.
- Siri, Spotlight, the Shortcuts app and the Action button have **Calendar**, **Favorites**, **Downloads**, **Continue Watching**, **Search** (it asks what for), **Live TV**, **Playlists**, **Activity** and **Reload without custom CSS** (`AppActions.swift`), as in "Continue watching in AIOStreams". On iOS 27 with Apple Intelligence, Siri can also take the title at once, as in "Search AIOStreams for Dune". On iOS 27.3, "Play Dune in AIOStreams" plays it (`Shared/SiriPlay.swift`, which the Apple TV app has too, built with Xcode 27.3 or later): a film from where it stopped, a show's next episode, or the season or episode asked for. A show watched to its end starts again from its first episode, but for one with an episode still to air, whose page opens. An episode can be asked for by number ("the fifth episode of Smallville", counted through the show where no season is said), by place ("the last episode", "the season 2 finale", "the series premiere", "the second to last episode of season 3"), by name ("the episode called Red from Smallville") or as "a random episode", which can be one "I haven't seen". Specials and what hasn't aired are left out of those. A name means what's called that in Continue Watching and Next Up, else in the downloads, Upcoming or the favorites, in that order, and the server is searched only where none has it (the page's `siri-titles`). "The Fargo movie" and "the Fargo show" tell two of a name apart, as a year does. "The original RoboCop movie" and "the RoboCop reboot" do too: the oldest show of a name is the original, a film only where it's also the first of a series or the only one, and those after the oldest are reboots. Those under a new name, as *The Amazing Spider-Man* and *Bel-Air*, are listed in `Shared/FilmSeries.swift` too. Where that leaves several, they're a choice. "The latest Scream" does without "movie", and "the newest *Doctor Who*" is the last episode of the show being watched, else of the newest of that name. "The first Scream movie", "the second" and "the latest" go by the films' names and years, as servers don't say which make a series. The series whose names don't tell, as *Aliens* and *Fast X* don't, are listed in `Shared/FilmSeries.swift`, a line each; a later film than a line's last is still found by a number or a subtitle. Of a film and a show of one name, the one that's clearly better known plays, as *Friends* does over a film of 1912 (`Shared/BetterKnown.swift`, which `scripts/better-known.py` writes from Wikidata; run it before a release); else they're a choice, as *Hannibal* is. Documentaries and films under 40 minutes aren't counted, unless most of the series are. The series' name alone is its first film: "Avengers" is 2012's, not 1998's or the show from 1961, which "the Avengers show" is, and "Harry Potter" is *The Philosopher's Stone*. Partway through a later one it's that one, but for "the first Rocky movie". Where several have the name, it's the server's first if that's from the last two years or no film has the name with a number: *Obsession* of 2026. Before that it's the one that's clearly the best known, in `Shared/BetterKnown.swift` too, unless the server's first is from the last two years: *Aladdin* of 1992, not 2019's. Shows of one name go by that list too, as *The Office* of 2005 does; else they're a choice. Of several films of just that name, where no sequels tell which begins a series, it's the server's first: *Wonder Woman* of 2017, not 2009's. A film's own full name comes before its series', and a subtitle is enough: "Age of Ultron". The server's guess with only half of what was said in its name isn't played: *Zodiac* isn't "Zodiac Killers". Live channels play by name or number: "play ABC", "play channel 7". Favorite channels are looked in first, where "ABC" is "ABC 7 New York" too. Search finds them by "channel 7" too, typed or said. "Play my Date Night playlist" does what the playlist's own Play does: its order, from the first title not watched, and "shuffle my Date Night playlist" shuffles it first. The word is needed: "Date Night" alone is the film. The app looks titles up itself, with the signed-in account the page gives it, kept in the keychain. They're App Intents, which need no entitlement.
- On Wi-Fi a video is read 10 minutes ahead, on disk, in up to 8 GB and at most a quarter of the free space, what's been watched included. On mobile data or a hotspot it's about 40 seconds, unless Settings → Player → **Mobile data saver** is off, and always in Low Data Mode or for a downloaded one (`PlayerChannel.swift`). It goes by the connection the video starts on.
- Spotlight finds what you're watching and your favorites, 200 of them at most, and opens their pages, and your playlists by name, each opening on its titles (`Spotlight.swift`). The index stays on the device and is emptied as you sign out. To leave it out, turn off the app's content in the iPhone's Settings, under Search.
- The playback statistics start below that logo or title, whatever its size, so it never covers them.
- A tap on that logo or title, or on the info button (not on a phone held upright, which has no room for it), shows what's playing as the pause screen does, over the video as it plays on. Another tap closes it.
- Behind live, the player's controls name the programme on screen, with its times, rather than the one on now, and **From the start** plays that one.
- Settings → Subtitles → **Font file** takes a .ttf or .otf from Files. The app keeps it in its own storage and registers it for itself alone, and subtitles draw in it, in Picture in Picture too. ASS subtitles keep their own fonts unless **Override styled** is on.
- The app plays haptic feedback for the page, through the system's own generators (`Haptics.swift`): a tick as a choice changes, a tap as a press lands, and success, warning or error for outcomes, where iOS's own apps give one. A script watches the page for them; Settings → Interface → **Haptic feedback** turns it off, and it follows System Haptics in the iPhone's settings.
- Live TV keeps a channel on disk from when it was tuned to, so it can be paused, rewound and fast forwarded, with a seek bar over what is kept and Go live to get back. Settings → Player → Live TV → **Rewind** sets how far back (Off to 2 hours, a half hour by default); the engine keeps it within a quarter of the free space. A long press on a programme in the guide, or on a channel in the channel list, offers **Details**, with what the programme is about. The strip over an iPad's guide says it too, in two lines above the buttons, beside a preview of half the width at most. A paused channel's pause screen shows the programme the picture is from, with its times and what it's about, also once it's over or after a rewind. A long press on a channel in the guide or the channel list offers **Watch live**, and **Play from the start** for a programme on now that its channel keeps as catch-up; one played from its start keeps playing behind the channel while it's still on air, asking the provider for what has been recorded since, and goes on to the live channel when it reaches now. A catch-up that breaks off is asked for again from where it was, skipping a minute past a stretch the provider can't send, and a seek lands on its second, the added subtitles and picks kept, as on the Apple TV.

```
┌──────────────────────────────┐
│ WKWebView (transparent)      │  aiostreams://localhost/  ← bundled web app
│   window.aiostreamsApp  ⇅    │  JSON messages: player-load, player-state, …
├──────────────────────────────┤
│ SubtitleOverlayView          │  engine.subtitleCues @ clock.sourceTime
├──────────────────────────────┤
│ AetherPlayerView             │  AetherEngine
└──────────────────────────────┘
```

## Getting an IPA

You need macOS to build it; this repository has no prebuilt binary. Either:

**GitHub Actions (no Mac needed).** Push this repository to GitHub. The `Build IPA` workflow runs on a `macos-26` runner and uploads `AIOStreams.ipa` and the Apple TV app's `AIOStreams-tvOS.ipa` as workflow artifacts. Pushing a `v*` tag also attaches them to a release.

**Locally on a Mac** with Xcode 27 (26.3 is AetherEngine's best-effort floor), Node 24, pnpm 11 and XcodeGen:

```bash
brew install xcodegen
```

```bash
scripts/make-ipa.sh
```

The app's version comes from the release tags: a build of the commit tagged `v0.2.8` is 0.2.8, and the build number is the commit count. Set `APP_VERSION` or `BUILD_NUMBER` to override them. The script needs the full history and tags (not a shallow clone).

**AltStore and SideStore.** Add this source to get the iPhone and iPad app and its updates in the app:

```
https://raw.githubusercontent.com/wizaarddlabs/aiostreams-applebuilds/altstore/altstore.json
```

It's kept on the `altstore` branch, updated once each release's IPAs are attached (each release also attaches it), listing every release from v0.2.10 on. Apple TV isn't in it: neither installs on tvOS.

**Apple TV sideloaders (ATVLoadly, FlareStore).** Add this source for the Apple TV app, in the same format, listing the latest release's tvOS IPA:

```
https://raw.githubusercontent.com/wizaarddlabs/aiostreams-applebuilds/altstore/altstore-tvos.json
```

The IPA is unsigned. Sign it when you install it with AltStore, SideStore, Sideloadly, or your own developer certificate. With a free Apple ID, apps expire after 7 days and must be refreshed.

To run it from Xcode instead, run `scripts/build-web.sh`, then `xcodegen generate`, open `AIOStreams.xcodeproj`, choose your team under Signing, and run it on a device.

## What maps to what

| Page message | iOS app |
| --- | --- |
| `player-load` (url, headers, start, languages) | `engine.load(url:startPosition:options:)` with `httpHeaders`, `isLive`, preferred languages |
| `player-set` (paused, volume, speed, audio, subtitle, delay) | `play`/`pause`, `volume`, `setRate`, `selectAudioTrack`, `selectSubtitleTrack`/`clearSubtitle`, overlay delay |
| `player-seek` | `engine.seek(to:exact:)` |
| `player-subtitle-add`, `subtitle-file` | `addExternalSubtitleTrack` |
| `player-style` (fit, subtitle look) | `videoGravity`, the overlay's style |
| `subtitle-font` (name, base64 data, or none) | `SubtitleFont` keeps and registers it, answered with `subtitle-font` or `error` |
| `player-thumbnail` | `scrubThumbnail(atSeconds:)`, served at `/thumbnail/…` |
| `now-playing`, `media-key` | Now Playing info and lock screen controls |
| `fullscreen` | landscape, no status bar or home indicator |
| `player-state` / `player-tracks` / `player-chapters` / `player-event` / `player-ended` | the engine's published state |
| `window.aiostreamsApp.hours24` | the clock's 12- or 24-hour choice, read as each page loads (the bridge's script is built afresh then), for the page's Time format on Automatic |

## Apple TV

The Apple TV app is mickey2266's [AIOStreamsTVOS](https://github.com/mickey2266/AIOStreamsTVOS), in `AIOStreamsTVOS/`: the AIOStreams web app on tvOS, with its own patches (`AIOStreamsTVOS/patches/web`), and AetherEngine. Its README explains how it works. `Shared/` holds the Swift files both apps are built with; anything put there goes into both. `native/engine` is the torrent and usenet engine of both, built for each by `scripts/build-engine.sh`. The `Build IPA` workflow builds it as `AIOStreams-tvOS.ipa`, as the same version as the iPhone app, under this repository's bundle identifier (`io.github.aiostreams-ios.tv`), so the earlier Apple TV app updates in place to it.

## Not done yet

- **Desktop-only settings.** Cards such as mpv config, video output and audio devices may still show; the app answers each with an empty list.

## Updating

`pins.env` pins the web app, the torrent and usenet engine, AetherEngine and the renderer, once for the iPhone and iPad app and the Apple TV app. After changing a pin, run `python3 scripts/pins.py`, which writes it into the files that can't read `pins.env` (the Swift packages and the licence links), and commit those too. The build fails while one of them disagrees. What else goes with each:

| Pin | Also |
| --- | --- |
| `WEB_COMMIT` | Check that `web/ios-host.patch` and every patch in `AIOStreamsTVOS/patches/web` still apply with `git apply`; redo those that don't. |
| `ENGINE_TAG`, `ENGINE_COMMIT` | Any patch in `native/engine/patches` has to apply (there are none now). `native/engine/Cargo.lock` holds the engine's version too, so a build stops at it once `scripts/build-engine.sh` has checked the new release out: run `cargo update -p host` in `native/engine`, then `python3 scripts/engine-licences.py` for the licence list, and commit both. |
| `AETHER_COMMIT` | Note what it brings in `AIOStreamsTVOS/Packages/AetherHost/Package.swift`. |
| `RENDERER_REPO`, `RENDERER_RELEASE`, `RENDERER_SHA256` | The hash is `renderer-apple.zip`'s in the release's `SHA256SUMS`. |

## Optional AetherEngine components

AetherEngine compiles some components only when a build asks for them, and XcodeGen can't set that itself, so the apps build the engine through a small local package. There are two, with the same module name, so the app code is the same either way:

| Package | Components | Used by |
| --- | --- | --- |
| `Packages/AetherEngineHeights` | Dolby Vision Profile 7 FEL by curve fold (`DolbyVisionFelCurves`), Dolby Vision profile 5 pictures (`DolbyVisionStillReshaping`), and TrueHD Atmos and DTS:X height channels (`TrueHDObjectAudio`, `DTSXObjectAudio`) | Every build and release unless told otherwise |
| `Packages/AetherEngineFeatures` | The FEL curve fold and profile 5 pictures alone | Builds made with `HEIGHT_CHANNELS=off` |

- **FEL by curve fold:** the enhancement layer is folded into the Profile 8.1 picture on Apple's own video path, which applies it with its licensed decoder. The engine's software dual-layer composer (`DualLayerDolbyVision`), whose steps are covered by Dolby patents, is left off in both. On iPhone and iPad it follows Settings → Player → Video: **Dolby Vision profile 7 FEL**, off by default and shown under **Dolby Vision**, which it needs. With **Dolby Vision** off, Dolby Vision videos play as their HDR10 or HLG picture; profile 5, which has none, stays Dolby Vision.
- **Profile 5 pictures:** the seek bar and chapter pictures of Dolby Vision profile 5 videos, which have no HDR10 picture to make them from. The engine converts those stills itself; without this they have none. Playback isn't affected. The Apple TV app builds it in too.
- **Height channels:** TrueHD Atmos and DTS:X are rendered with their heights. iPhone and iPad play them as Spatial Audio. Needs iOS 26. Without them, these tracks play as their 7.1 channels. On iPhone and iPad they follow **TrueHD Atmos and DTS:X heights** (Settings → Audio → Output, shown with **Channels** on Automatic), on by default. The Apple TV app builds them in too, behind its own Object audio switch.

To build without height channels:

- **Locally:** run `HEIGHT_CHANNELS=off scripts/make-ipa.sh`.
- **On GitHub:** open Actions → Build IPA → Run workflow and untick **Height channels**. The IPA is attached to that run, not to a release.

AetherEngine notes that these components may be subject to third-party patent licensing, which is the responsibility of whoever builds and distributes the app with them.

## Licence

AGPL-3.0, like AIOStreams (`LICENSE`). AetherEngine is LGPL-3.0 with an App Store exception, and is linked statically from mickey2266's fork. FFmpeg is LGPL-2.1+ and is embedded as dynamic frameworks. The engine also compiles in libdovi and Anime4K's line-art kernels, both MIT. The apps' licence screens list them all.

This is an unofficial port, not affiliated with AIOStreams or AetherEngine.
