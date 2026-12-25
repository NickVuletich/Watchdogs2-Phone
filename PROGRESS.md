# Progress

State on 25 December 2026, branch `build/halftone-0.3`, version 0.3. For test details see [TEST_RESULTS.md](TEST_RESULTS.md). For what comes next see [TODO.md](TODO.md).

**All 19 apps are built and work in the iPhone simulator. Nothing has run on a real iPhone yet.** Thirteen were agreed on 24 December 2026. Six more fill the categories that were left out before: see [docs/NEW_APPS.md](docs/NEW_APPS.md).

## App inventory

The states, from the project brief:

- **Implemented:** the features listed work in the code.
- **Tested:** automated tests use the app by touch and check the result.
- **Simulated:** the app is fiction, or partly fiction.
- **Blocked:** a part waits for something outside the code.
- **Functional on physical hardware:** seen working on an iPhone. No app has this state yet.

| App | In the original | What it does | State | Still to check on the iPhone |
| --- | --- | --- | --- | --- |
| Maps | Nudle Maps | Offline street map, 29 places, pins, routes, travel, simulated targets, your ride, an alert when you reach a place | Implemented, tested, partly simulated | Real position, map speed, the alert with a locked screen |
| Operations | DedSec App | 15 jobs, your own goals, 12 simulated targets, 24 circuits, 30 awards as stickers | Implemented, tested, partly simulated | |
| Research | ./Research | 27 abilities in six branches, and the simulated botnet with its pool, nodes and log | Implemented, tested, simulated | |
| Car Delivery | Car On Demand | 9 vehicles, garage, live delivery on real streets | Implemented, tested, simulated | |
| Driver | Driver SF | 12 passengers, pickup, three speeds, busy streets, a question on the way, fare, tip, stars, history | Implemented, tested, simulated | |
| App Shop | App Shop | Add, pause and remove apps | Implemented, tested, partly simulated | |
| Music | Media Player | Six original tracks, your own files, the phone's music library, playlists, lock screen controls | Implemented, tested. Plays in the background | Library, lock screen, calls |
| Song Finder, in Music | SongSneak | Names a song from the microphone. No icon was supplied, so it is not on the home screen | Implemented, tested with recordings. Commercial music is blocked: it needs your AudD key | Real microphone |
| Camera | Camera | Ten looks, three shapes, zoom, flash, focus, light, timer, grid | Implemented, tested with a fake camera | Real camera, live filter speed |
| Gallery | Gallery | Albums, favourites, an editor for crop, turn, light and filters that you can undo, picking several, import from the photo library, export, share | Implemented, tested | Import and export |
| Photo Scout | ScoutX | Places by distance, check-ins, photo challenges, city feed and followers | Implemented, tested, partly simulated | Check-in at a real place |
| Guide | Know-It-All | 4 lessons with questions, 23 help articles | Implemented, tested | |
| Contacts | Contacts | Pick people from the address book or write them down, pictures, call, message, write. Conversations with the crew | Implemented, tested. The crew is simulated | Address book, Call, Message and Write |
| Settings | Game Options | Look, alerts, weather with a sky of your own, privacy log, privacy check, sensors, home control, storage, backup, reset, search | Implemented, tested. Home control was tested against a fake server only | Every sensor, your own server |
| Clock | Alarm Clock | Alarms, several timers, stopwatch, other cities, six tones | Implemented, tested. A timer rang in the simulator, by notification | System alarms and their sound |
| Challenges | Challenges | Three a day and three a week, stamp card, reminder | Implemented, tested | |
| Director | Director's Cut | Photos become a video with movement, titles, filters and music | Implemented, tested. A finished video was checked in the simulator | Saving to Photos, speed |
| Rivals | Multiplayer, Leaderboard | Circuit duels on one phone, with a phone nearby or against the crew. Weekly boards | Implemented, tested. The crew and the other names on the boards are simulated | Two phones |
| Phantoms | NVZN | Catch creatures in the camera picture | Implemented, tested with a drawn room | Camera and motion |
| Street Run | Cash Run | Collect along real streets, on screen or on foot | Implemented, tested. On foot with made-up positions | A run on foot |

The home screen itself has pages, a dock, search, edit mode, alerts and a first-run introduction. Still to check on the iPhone: speed, Dynamic Island, vibration.

Rivals, Phantoms, Street Run, Car Delivery and Music come from App Shop. The others are there from the start.

## Done

- Shared world with stored events, replay at launch, backup and restore
- 15 jobs that lead through the other apps, and daily challenges across all of them
- Offline map with our own style and street routing
- Supplied background, a supplied icon for thirteen apps and an original one for six ([inventory](docs/ASSET_INVENTORY.md))
- Links and saved progress from every earlier version still work
- Original soundtrack and tones
- A design system with one look for each app ([how it works](ARCHITECTURE.md#the-design-system))
- Original artwork: 9 vehicles that turn, 24 portraits, 29 places, 15 job posters, 6 covers, 30 stickers, lesson diagrams
- Every drawn button can be used with a screen reader, which a test enforces
- Privacy: one place for network access, a request log, no analytics

## Pictures

From the iPhone simulator, version 0.3. All of them are in [docs/screenshots/v0.3](docs/screenshots/v0.3). For the change from 0.1 to 0.2 see [docs/BEFORE_AFTER.md](docs/BEFORE_AFTER.md).

| Home | Second page | Director |
| --- | --- | --- |
| ![Home](docs/screenshots/v0.3/home.jpg) | ![Second page](docs/screenshots/v0.3/home_2.jpg) | ![Director](docs/screenshots/v0.3/film_edit.jpg) |

| Rivals | Boards | Phantoms |
| --- | --- | --- |
| ![Rivals](docs/screenshots/v0.3/rivals_duel.jpg) | ![Boards](docs/screenshots/v0.3/rivals_boards.jpg) | ![Phantoms](docs/screenshots/v0.3/ghosts_hunt.jpg) |

| Street Run | Challenges | Clock |
| --- | --- | --- |
| ![Street Run](docs/screenshots/v0.3/dash_run.jpg) | ![Challenges](docs/screenshots/v0.3/tasks.jpg) | ![Clock](docs/screenshots/v0.3/clock.jpg) |

| Awards | Gallery | Music |
| --- | --- | --- |
| ![Awards](docs/screenshots/v0.3/awards.jpg) | ![Gallery](docs/screenshots/v0.3/roll.jpg) | ![Music](docs/screenshots/v0.3/deck.jpg) |

## Phase 0 questions still open

The offline map and the build are answered. Install on the iPhone, speed at 120 Hz, arrival with a locked screen, live camera filters and the Android home screen are not. See [docs/PHASE_0_RESULTS.md](docs/PHASE_0_RESULTS.md).
