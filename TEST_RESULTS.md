# Test results

24 December 2026, on a MacBook Pro with M3 Pro, macOS 26.6.2, Flutter 3.50.4, Xcode 26.6.

| Check | Command, from `app/` | Result |
| --- | --- | --- |
| Analysis | `flutter analyze` | No issues |
| Tests | `flutter test --enable-impeller` | 74 of 74 pass, about 20 seconds |
| Real app on the Mac | `flutter test integration_test/tour_test.dart -d macos` | Passes, about one minute after the build |
| Simulator | `flutter build ios --simulator --debug`, then used by touch | All 21 apps opened and used, see below |
| iPhone build, unsigned | `flutter build ios --release --no-codesign` | Builds, 59.5 MB |
| Android build | | Not tried. Android Studio is not installed |

## Not tested

- **Running on an iPhone.** Xcode 26.6 cannot install on iOS 27.
- **Real hardware:** camera, microphone, position, compass, motion, vibration, playing with the screen off, the keychain.
- **Real services with an account:** AudD and Home Assistant were tested against stand-ins only.
- **Speed on a phone.** Only the Mac was measured.
- **VoiceOver.** The labels were read as text in the simulator and are checked by a test, but nobody has listened to them.

## What the tests cover

- **The simulation:** all 15 jobs can be finished with what the game pays. The same event never counts twice. Deliveries arrive while the app is closed.
- **Storage:** progress in a real database file survives closing and killing the app. A damaged file is reported and left alone. A backup restores everything, and a bad backup changes nothing.
- **Every app by touch:** the main actions of each app, in its real interface.
- **Layout:** 39 screens on a small phone with large text, a large phone and a tablet. Any overflow fails the test.
- **First evening:** the introduction, the first two jobs, a delivery and a restart, only by touch.
- **Camera with a fake device:** zoom, flash, switching, refusal, going to the background. It never opens twice.
- **Song recognition:** each of the six tracks is recognised from its compressed file with noise added. Noise, silence and unknown tunes are not.
- **Screen readers:** on every app's first page, each button has a role and an action, and nothing is read twice.
- **System alerts:** against a pretend iOS. An alert stays while the app is in the background, goes when you return, and opens its page.
- **Boundaries:** apps do not import each other, simulated apps cannot reach a network, and only one file opens connections.

## In the simulator

iPhone 17 Pro Max, iOS 26.5, 24 December 2026, used by hand through touch.

- **All 21 apps** were opened and their main actions used. Among them: a job from start to finish, a delivery, a photo with a filter, a post, two abilities, a solved circuit.
- **Questions iOS asks:** Photos and alerts allowed, position and microphone refused. The app goes on in both cases.
- **Leaving and returning:** Deck keeps playing in the background. After a full close and restart, all progress is there, and a delivery that was due has arrived.
- **Backup:** saved to the Files app and restored from it.
- **System alerts:** one arrived with the app fully closed, and opening it led to Wheels. See also the last two rows of the table below.
- **Not possible there:** the camera shows a test scene, and there are no motion sensors. Recording in Earshot was left out, because the simulator would have used the Mac's own microphone.

## The tour of the real app

The tour starts the real app on macOS with a real database file, the real map engine, real audio output and the live weather service. It visits 18 of the 21 apps. Earshot, Roll and Guide are not in it. It checks that a track plays, that the position moves by itself and that the next track starts. Its pictures were then looked at by eye.

Frame times in that debug run, on the Mac: the typical frame takes 1 ms to build and 4.3 ms to draw. The slowest 5% take over 6.9 ms and 8.4 ms. A 120 Hz screen allows 8.3 ms, so there is little to spare, and release builds are faster than debug ones. An iPhone needs its own measurement.

Replaying 10,000 saved events at launch takes about 50 ms.

## Bugs the simulator found

| Bug | Fix |
| --- | --- |
| Switching the moving wallpaper off and on left a dark, empty screen | The animation clock can start again |
| Forms were hidden behind the keyboard, among them the one that connects Relay | The keyboard's height was counted twice |
| The bottom bar sat on top of the keyboard | It hides while you type |
| An alert tapped at the wrong moment did nothing | It no longer depends on a part of the screen that may be gone |
| In Trace, buttons moved after a scan, so a second tap hit the wrong one | Finished actions stay in place with a tick |
| Screen readers heard some pages as one long button | Each button stands alone |
| A delivery's system alert disappeared at once if the app was still running in the background | It stays until you return |
| Tapping a system alert opened the app, but not the page it was about | The app now registers for these taps with iOS |

## Bugs the round before found

| Bug | How it showed | Fix |
| --- | --- | --- |
| Map labels could not be loaded in a built app | Tour | The font folder had a space in its name, which the build escapes |
| The camera could open twice around the permission question | Reading the code, then a test that fails without the fix | One attempt at a time |
| Music could stay in recording mode after Earshot | Reading the code. Needs a phone to confirm | The mode is set each time a track starts |
| A long row of level alerts hid the progress bar for about half a minute | Tour | Levels are merged, and at most four alerts wait |
| Scope failed on computers without sensors | Tour | It says that there is no sensor |
