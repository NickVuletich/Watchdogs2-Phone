# Test results

24 December 2026, on a MacBook Pro with M3 Pro, macOS 26.6.2, Flutter 3.50.4, Xcode 26.6.

| Check | Command, from `app/` | Result |
| --- | --- | --- |
| Analysis | `flutter analyze` | No issues |
| Tests | `flutter test --enable-impeller` | 62 of 62 pass, about 15 seconds |
| Real app on the Mac | `flutter test integration_test/tour_test.dart -d macos` | Passes, about one minute after the build |
| Simulator build | `flutter build ios --simulator --debug` | Builds |
| iPhone build, unsigned | `flutter build ios --release --no-codesign` | Builds, 59.5 MB |
| Android build | | Not tried. Android Studio is not installed |

## Not tested

- **Running on an iPhone.** Xcode 26.6 cannot install on iOS 27.
- **Running in the simulator.** The app builds for it, but opening it needed an approval on the Mac that nobody was there to give.
- **Real hardware:** camera, microphone, position, compass, motion, vibration, system alerts, playing with the screen off, the keychain on iOS.
- **Real services with an account:** AudD and Home Assistant were tested against stand-ins only.
- **Speed on a phone.** Only the Mac was measured.
- **VoiceOver.** Labels are in place, but nobody has listened to them.

## What the tests cover

- **The simulation:** all 15 jobs can be finished with what the game pays. The same event never counts twice. Deliveries arrive while the app is closed.
- **Storage:** progress in a real database file survives closing and killing the app. A damaged file is reported and left alone. A backup restores everything, and a bad backup changes nothing.
- **Every app by touch:** the main actions of each app, in its real interface.
- **Layout:** 39 screens on a small phone with large text, a large phone and a tablet. Any overflow fails the test.
- **First evening:** the introduction, the first two jobs, a delivery and a restart, only by touch.
- **Camera with a fake device:** zoom, flash, switching, refusal, going to the background. It never opens twice.
- **Song recognition:** each of the six tracks is recognised from its compressed file with noise added. Noise, silence and unknown tunes are not.
- **Boundaries:** apps do not import each other, simulated apps cannot reach a network, and only one file opens connections.

## The tour of the real app

The tour starts the real app on macOS with a real database file, the real map engine, real audio output and the live weather service. It visits 18 of the 21 apps. Earshot, Roll and Guide are not in it. It checks that a track plays, that the position moves by itself and that the next track starts. Its pictures were then looked at by eye.

Frame times in that debug run, on the Mac: the typical frame takes 1 ms to build and 4.3 ms to draw. The slowest 5% take over 6.9 ms and 8.4 ms. A 120 Hz screen allows 8.3 ms, so there is little to spare, and release builds are faster than debug ones. An iPhone needs its own measurement.

Replaying 10,000 saved events at launch takes about 50 ms.

## Bugs the last round found

| Bug | How it showed | Fix |
| --- | --- | --- |
| Map labels could not be loaded in a built app | Tour | The font folder had a space in its name, which the build escapes |
| The camera could open twice around the permission question | Reading the code, then a test that fails without the fix | One attempt at a time |
| Music could stay in recording mode after Earshot | Reading the code. Needs a phone to confirm | The mode is set each time a track starts |
| A long row of level alerts hid the progress bar for about half a minute | Tour | Levels are merged, and at most four alerts wait |
| Scope failed on computers without sensors | Tour | It says that there is no sensor |
