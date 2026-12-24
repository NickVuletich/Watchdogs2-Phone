# Test results

24 December 2026, on a MacBook Pro with M3 Pro, macOS 26.6.2, Flutter 3.50.4, Xcode 26.6.

| Check | Command, from `app/` | Result |
| --- | --- | --- |
| Analysis | `flutter analyze` | No issues |
| Tests | `flutter test --enable-impeller` | 87 of 87 pass, about 20 seconds |
| Real app on the Mac | `flutter test integration_test/tour_test.dart -d macos` | Passes, about one minute after the build |
| Simulator | `flutter build ios --simulator --debug`, then used | All 13 apps of version 0.2 opened and used, see below |
| iPhone build, unsigned | `flutter build ios --release --no-codesign` | Builds, 84.6 MB. It was 63.8 MB before the new artwork |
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
- **The list of apps:** exactly the 13 agreed apps, each with its own supplied icon. Every old link opens the right page, and a save from the 21-app version opens with nothing lost.
- **Driver:** each kind of passenger gives five stars for the right driving and few for the wrong one. A ride survives closing the app and is paid once.
- **Contacts:** adding, checking what was typed, searching, editing, marking and deleting, by touch.
- **Layout:** 46 pages on a small phone with large text, a large phone and a tablet. Any overflow fails the test.
- **First evening:** the introduction, the first two jobs, a delivery and a restart, only by touch.
- **Camera with a fake device:** zoom, flash, switching, refusal, going to the background. It never opens twice.
- **Song recognition:** each of the six tracks is recognised from its compressed file with noise added. Noise, silence and unknown tunes are not.
- **Screen readers:** on every app's first page and the pages inside, each button has a role and an action, and nothing is read twice.
- **System alerts:** against a pretend iOS. An alert stays while the app is in the background, goes when you return, and opens its page.
- **Supplied pictures:** the background is byte for byte the supplied file, every icon is see-through around its outline, and the inventory lists the same icon for each app as the code.
- **Boundaries:** apps do not import each other, the simulated apps, including targets, botnet, feed and rides, cannot reach a network, and only one file opens connections.

## Version 0.2 in the simulator

iPhone 17 Pro Max, iOS 26.5, 24 December 2026. A separate test copy of the app with its own save was used, and has been removed again. Afterwards the Halftone app already on that simulator was updated from 0.1 to 0.2. All 51 saved events and every setting were still there; only the weather had refreshed.

- **Looked at:** all 13 apps and the pages Targets, Circuits, Awards, Botnet and City feed, 24 screens. See [docs/BEFORE_AFTER.md](docs/BEFORE_AFTER.md).
- **Used:** map zoom, drag and whole city. Tree zoom, drag and an unlock. A vehicle bought and sent. A ride from pickup to receipt. Photos with three filters, which finished two challenges. A lesson question. Both home pages.
- **How:** through commands from `app/tool/stage.dart`, which send touches to the app. Not by a finger.
- **Sizes:** only 440 x 956 in a real simulator. 375 x 667, 390 x 844 and 402 x 874 in the Mac preview. 320 x 568 with large text and a tablet in the tests. The iPhone 17 simulator was open for the first pictures, but later requests for it were not answered, so it was not used again.
- **Not seen:** the sensor dials with real sensors, and the real camera.

| Fault seen | Fix |
| --- | --- |
| Zoomed out, the city was a blurred box on an empty field, and could be pushed off the side | The sea goes on past the edge, and the zoom stops at the whole city |
| Long app names did not fit in the window at the top of App Shop | The text there shrinks and wraps |
| "Open" was dark on dark for Contacts in App Shop | Full contrast |
| Circuits was 23 identical padlocks | Each circuit shows its own board |

## In the simulator, after the change to 13 apps

iPhone 17 Pro Max, iOS 26.5, 24 December 2026, with the progress saved by the 21-app version.

- **Saved progress:** level, money, jobs, posts and vehicle were all there. The home screen had the new names and no letter tiles.
- **Driver:** one whole ride on the real map, from the offer to five stars and the pay.
- **Contacts:** added, edited and deleted a person. Call says that no app can do that, because the simulator has no phone app. Calling itself is untested.
- **Looked at:** Operations, Research and the botnet page, Maps with targets, Music and Song Finder, Settings, Home control, Sensors, Photo Scout and its feed.
- **Not opened again by hand:** Camera, Gallery, Car Delivery, Guide, App Shop, Circuits, Awards and Privacy check. The tests use them, and their pictures were made again.

| Fault seen | Fix |
| --- | --- |
| The map in Driver cut off the destination when the panel below grew | The map fits the rest of the way again |
| The botnet panel covered an ability in Research, and two labels nearly touched | The tree starts lower and a little smaller |

## In the simulator, the first build

The names in this section and in the older bug lists are the ones the apps had then.

iPhone 17 Pro Max, iOS 26.5, 24 December 2026, used by hand through touch.

- **All 21 apps** were opened and their main actions used. Among them: a job from start to finish, a delivery, a photo with a filter, a post, two abilities, a solved circuit.
- **Questions iOS asks:** Photos and alerts allowed, position and microphone refused. The app goes on in both cases.
- **Leaving and returning:** Deck keeps playing in the background. After a full close and restart, all progress is there, and a delivery that was due has arrived.
- **Backup:** saved to the Files app and restored from it.
- **System alerts:** one arrived with the app fully closed, and opening it led to Wheels. See also the last two rows of the table below.
- **Not possible there:** the camera shows a test scene, and there are no motion sensors. Recording in Earshot was left out, because the simulator would have used the Mac's own microphone.

### After the change to the supplied assets

Same simulator and day. Looked at in the running app: home (three pages, edit mode), alerts, a job, Atlas, Cam, Settings and Look. The other apps were looked at in the pictures the tests draw, not opened again by hand. Progress from before the change was still there.

| Fault seen | Fix |
| --- | --- |
| The clock sat behind the camera cutout | Both sides of the status bar have their own space |
| The number on the top row of icons was cut off | More room above the row |
| The map still had the old orange motorways | White, like the map icon |

## The tour of the real app

The tour starts the real app on macOS with a real database file, the real map engine, real audio output and the live weather service. It opens 11 of the 13 apps and eight of the pages inside them. Gallery, Guide and Song Finder are not in it. It checks that a track plays, that the position moves by itself and that the next track starts.

Frame times in that debug run, on the Mac: the typical frame takes 0.5 ms to build and 1.7 ms to draw. The slowest 5% take over 3.0 ms and 7.1 ms. A 120 Hz screen allows 8.3 ms. Release builds are faster than debug ones. An iPhone needs its own measurement.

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
