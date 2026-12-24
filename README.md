# Halftone

A phone inside your phone. Halftone is a Flutter app with its own home screen, status rail, alerts and 21 apps that share one fictional city. It is inspired by the smartphone in Watch Dogs 2 and uses none of that game's art, names, sound or text. "Halftone" is a working title.

Some of it is real: camera, photos, music, offline maps, position, sensors, song recognition, weather and home control. Some of it is a game: the city network, the swarm, vehicles, crew, social feed and money. Everything in the game half carries a SIM tag and has no access to the network, which a test enforces.

- [PROGRESS.md](PROGRESS.md): what exists, and the state of each app
- [TODO.md](TODO.md): what comes next, in order
- [ARCHITECTURE.md](ARCHITECTURE.md): how the code is built, and how to add an app
- [DECISIONS.md](DECISIONS.md): choices and the reasons for them
- [TEST_RESULTS.md](TEST_RESULTS.md): what was tested, how, and what was not
- [docs/](docs/): the research and the original plan

## What you need

- Flutter 3.50 or newer (`flutter --version`)
- Xcode 26 for the simulator. To run on an iPhone with iOS 27 you need Xcode 27.
- The code is in [app/](app/). Run every command below from there.

## Try it on the Mac

Simulator:

```bash
open -a Simulator
```

```bash
flutter run
```

As a Mac window in the shape of a phone:

```bash
flutter run -d macos
```

Neither has a camera, so Cam shows a drawn test scene and marks those photos. Neither has a compass or motion sensors, and Scope says so.

## Put it on your iPhone

A free Apple account is enough.

1. Update Xcode if your iPhone runs a newer iOS than Xcode knows.
2. On the iPhone, turn on Settings > Privacy & Security > Developer Mode, and let it restart.
3. Connect the iPhone by cable and choose Trust.
4. In Xcode, open Settings > Accounts and add your Apple account.
5. On this project's own Mac this step is done. On another Mac, create `app/ios/Flutter/Local.xcconfig` with one line, `DEVELOPMENT_TEAM=` followed by your team id. Git ignores this file. To find the id, open `ios/Runner.xcworkspace`, choose your team under Signing & Capabilities, and copy it from the build settings.
6. Install and start it:

```bash
flutter run --release
```

7. The first time, the iPhone refuses to open it. Allow it in Settings > General > VPN & Device Management.

With a free account the app stops opening after seven days. Run step 6 again: your progress stays, as long as you do not delete the app. Settings > Storage and backup saves a copy.

If Xcode says the bundle identifier is taken, change `PRODUCT_BUNDLE_IDENTIFIER` in `ios/Runner.xcodeproj` to something of your own.

## Check your changes

```bash
flutter analyze
```

```bash
flutter test --enable-impeller
```

The tour runs the real app on the Mac, with the real map, sound and database, and saves a picture of every screen:

```bash
flutter test integration_test/tour_test.dart -d macos
```

## Optional services

Nothing here needs an account. Two features take a key of your own, which is kept in the system keychain:

- Earshot names commercial music with an [AudD](https://audd.io) token. The bundled tracks are recognised without one, offline.
- Relay controls your own Home Assistant server with a long-lived access token.

## Credits

Map data © OpenStreetMap contributors (ODbL), tiles by Protomaps. Weather by Open-Meteo.com (CC BY 4.0). Leaked-password check by Have I Been Pwned. Typefaces Archivo and Departure Mono (SIL OFL). Music, art, icons and writing were made for this project; the scripts that generate the music are in [app/tools/](app/tools/).
