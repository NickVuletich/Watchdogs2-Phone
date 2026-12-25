# Test results

25 December 2026, on a MacBook Pro with M3 Pro, macOS 26.6.2, Flutter 3.50.4, Xcode 26.6.

| Check | Command, from `app/` | Result |
| --- | --- | --- |
| Analysis | `flutter analyze` | No issues |
| Tests | `flutter test --enable-impeller` | 102 of 102 pass, about 30 seconds |
| Tests of the six apps set aside | `flutter test --enable-impeller --dart-define=ASIDE=true test_aside` | 22 of 22 pass |
| Real app on the Mac | `flutter test integration_test/tour_test.dart -d macos` | Passes, 82 seconds |
| Simulator | `flutter build ios --simulator --debug`, then used | See below |
| iPhone build, unsigned | `flutter build ios --release --no-codesign` | Builds, 87.8 MB |
| Android build | | Not tried. Android Studio is not installed |

## Not tested

- **Running on an iPhone.** Xcode 26.6 cannot install on iOS 27.
- **Real hardware:** camera, microphone, position, compass, motion, steps, vibration, playing with the screen off, the keychain.
- **Lenses and position on a phone.** The wide lens, being off the map and an approximate position were tested with a pretend camera and pretend positions.
- **Music with sound, in this round.** The Mac's sound device did not answer the simulator, which waits 15 seconds for it and then plays without sound or a moving clock. The song itself was ready after 0.1 seconds. Going on after a restart was seen there: closed at 0:11, waiting at 0:11.
- **Real services with an account:** AudD and Home Assistant were tested against stand-ins only.
- **Speed on a phone.** Only the Mac was measured.
- **VoiceOver.** Labels and actions are checked by a test, but nobody has listened to them.

## Back to 13 apps: what the audit of them found

25 December 2026. Mac preview in profile mode, and a test copy in the iPhone 17 Pro Max simulator.

| Fault | How it showed | Fix |
| --- | --- | --- |
| Opening Maps could stop the whole app | A crash on the Mac. The map engine writes to the error output and gives up when nobody reads it. Repeated on purpose, it happened every time | Release builds close that output. The same test passes now |
| Map names with a curly apostrophe or quote were missing, 178 names in all | An error in the engine's output | The missing characters were added to the map's font |
| Music forgot everything when the app closed | Reading the code | The queue, the song and the place in it are kept |
| Play showed nothing until the sound began, and a second tap loaded the song again | A slow start in the simulator | The button answers at once, and the last choice wins |
| With a real position outside San Francisco, Maps moved to empty water | Reading the code | It says so and offers two ways on |
| On phones with several lenses, Camera opened whichever came first and never the wide one | Reading the code | It opens the main lens, and .5x takes the wide one |
| Being offline was shown as an airplane | Reading the code | A crossed-out cloud |
| Charging showed up to 30 seconds late | Reading the code | At once |
| The player was an empty black page before the first song | Looking at it | Three records to start with |
| Gallery read photos at full camera size, about 48 MB each | Reading the code | Limited to 2400 pixels, still sharp when zoomed in |

**Speed on the Mac, profile build.** Frames in milliseconds, typical / slowest tenth / slowest one. A 120 Hz screen allows 8.3.

| Page | Prepare | Draw |
| --- | --- | --- |
| Home, swiping | 0.3 / 0.4 / 3.0 | 1.6 / 2.1 / 5.0 |
| Maps, dragging | 2.4 / 3.2 / 4.4 | 1.3 / 1.7 / 7.0 |
| Research, dragging | 0.2 / 2.0 / 2.5 | 1.5 / 1.8 / 10.6 |
| Car Delivery | 0.3 / 0.4 / 2.2 | 1.4 / 1.9 / 3.8 |
| Photo Scout | 0.4 / 0.5 / 0.7 | 2.0 / 2.5 / 5.7 |
| App Shop | 0.2 / 0.4 / 2.7 | 1.2 / 1.5 / 7.8 |
| Gallery | 0.3 / 0.5 / 1.0 | 1.1 / 1.4 / 1.7 |

**Start:** the first picture after 0.25 seconds. **Memory** after opening all 13 apps: 399 MB, before 551 MB. The highest value on the way: 463 MB, before 566 MB. One run each. A phone needs its own measurement.

## Version 0.3 in the simulator, with 19 apps

This section is from before the six apps were set aside.

iPhone 17 Pro Max, iOS 26.5, 24 and 25 December 2026. A separate test copy with its own save was used, and has been removed again.

- **Looked at:** all 19 apps. Pictures are in [docs/screenshots/v0.3](docs/screenshots/v0.3) and [docs/screenshots/aside](docs/screenshots/aside).
- **Sizes:** 375 x 667, 402 x 874, 420 x 912 and 440 x 956, set inside that one simulator. Access to a smaller simulator was asked for and not answered. 320 x 568 with large text and a tablet are in the tests.
- **Director:** a four-shot film was written to the end. The file is 6.8 seconds, 1080 x 1920, H.264 with AAC sound, 10.9 MB. After "100%" the simulator needed about 16 more seconds for the sound. A copy of that step takes 0.2 seconds on the Mac itself, so this is probably the simulator.
- **Clock:** a one-minute timer ended on time with the app in the background, as a notification, and the ringing page opened with the app.
- **Weather:** a live forecast from Open-Meteo.
- **How:** through commands from `app/tool/stage.dart`, which send touches to the app. Not by a finger.
- **Your own save:** the Halftone app already on that simulator was updated from 0.2 to 0.3. All 51 events and 5 documents were identical afterwards.

| Fault seen | Fix |
| --- | --- |
| Seven buttons in the new apps could be heard but not pressed with a screen reader | One shared control, and a test that forbids the pattern |
| The timer's "60" stood on a line of its own on an iPhone 17 | All seven share the width |
| Names of cities broke in the world clock | The time stands next to the name, the difference below |
| A duel board was wider than a very tall window | The width decides |
| "10" touched the name on the boards, and names without a face were out of line | Room for two digits, initials for everyone |
| Awards was a page of grey medals | Stickers that fill with colour |
| Adding music encoded the whole film again | Only the sound is encoded |
| The end card turned grey under some filters | It stays black |
| The list of permissions left out the music library | Added, and every permission text names all apps that use it |

## What the tests cover

- **The simulation:** all 15 jobs can be finished with what the game pays. The same event never counts twice. Deliveries arrive while the app is closed.
- **Storage:** progress in a real database file survives closing and killing the app. A damaged file is reported and left alone. A backup restores everything, and a bad backup changes nothing.
- **Every app by touch:** the main actions of each app, in its real interface.
- **The list of apps:** exactly the 13 agreed apps, each with its own icon. No page names an app that is set aside, and a save that used one opens with nothing lost. Every old link opens the right page, and a save from the 21-app version opens with nothing lost.
- **The apps set aside,** in `test_aside/`: alarms and timers against a pretend iOS, a film from picking to saving with a pretend video writer, a duel lost, won and broken off, a hunt, a run on the street map and one on foot, and challenges paid once.
- **Driver:** each kind of passenger gives five stars for the right driving and few for the wrong one. A ride survives closing the app and is paid once.
- **Contacts:** adding, checking what was typed, searching, editing, marking and deleting, by touch.
- **Layout:** every page on a small phone with large text, a large phone and a tablet. Any overflow fails the test.
- **First evening:** the introduction, the first two jobs, a delivery and a restart, only by touch.
- **Music:** going on after a restart, a slow song, and choosing another one meanwhile.
- **Camera with a fake device:** two lenses on the back, zoom, flash, switching, refusal, going to the background. It never opens twice.
- **Song recognition:** each of the six tracks is recognised from its compressed file with noise added. Noise, silence and unknown tunes are not.
- **Screen readers:** each button has a role and an action, and nothing is read twice.
- **System alerts:** against a pretend iOS. An alert stays while the app is in the background, goes when you return, and opens its page.
- **Supplied pictures:** the background is byte for byte the supplied file, every icon is see-through around its outline, and the inventory lists the same icon for each app as the code.
- **Boundaries:** apps do not import each other, the simulated apps cannot reach a network, and only one file opens connections.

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
