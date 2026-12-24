# Progress

State on 24 December 2026, branch `build/halftone-0.1`, version 0.2. For test details see [TEST_RESULTS.md](TEST_RESULTS.md). For what comes next see [TODO.md](TODO.md).

**All 13 agreed apps are built and work in the iPhone simulator. Nothing has run on a real iPhone yet.** The list, names and icons were agreed with the owner on 24 December 2026. Before that there were 21 apps; the eight without an icon are pages of these 13 now.

Version 0.2 is the new look. Every app has its own visual identity, made after the research and audit in [docs/UI_RESEARCH.md](docs/UI_RESEARCH.md). No app and no major feature was added, and saved progress was not touched.

## App inventory

The states, from the project brief:

- **Implemented:** the features listed work in the code.
- **Tested:** automated tests use the app by touch and check the result.
- **Simulated:** the app is fiction, or partly fiction.
- **Blocked:** a part waits for something outside the code.
- **Functional on physical hardware:** seen working on an iPhone. No app has this state yet.

| App | In the original | What it does | State | Still to check on the iPhone |
| --- | --- | --- | --- | --- |
| Maps | Nudle Maps | Offline street map, 29 places, pins, routes, travel, simulated targets, your ride | Implemented, tested, partly simulated | Real position, map speed |
| Operations | DedSec App | 15 jobs, your own goals, 12 simulated targets, 24 circuits, 24 awards | Implemented, tested, partly simulated | |
| Research | ./Research | 27 abilities in six branches, and the simulated botnet with its pool, nodes and log | Implemented, tested, simulated | |
| Car Delivery | Car On Demand | 9 vehicles, garage, live delivery on real streets | Implemented, tested, simulated | |
| Driver | Driver SF | 12 passengers, pickup, three speeds, busy streets, a question on the way, fare, tip, stars, history | Implemented, tested, simulated | |
| App Shop | App Shop | Add, pause and remove apps | Implemented, tested, partly simulated | |
| Music | Media Player | Six original tracks, your own files, playlists | Implemented, tested. Plays in the background | Playing with the screen off, calls |
| Song Finder, in Music | SongSneak | Names a song from the microphone. No icon was supplied, so it is not on the home screen | Implemented, tested with recordings. Commercial music is blocked: it needs your AudD key | Real microphone |
| Camera | Camera | Five filters, zoom, flash, focus, timer, grid | Implemented, tested with a fake camera | Real camera, live filter speed |
| Gallery | Gallery | Photos, filters you can undo, wallpaper, export, share | Implemented, tested | |
| Photo Scout | ScoutX | Places by distance, check-ins, photo challenges, city feed and followers | Implemented, tested, partly simulated | Check-in at a real place |
| Guide | Know-It-All | 4 lessons with questions, 17 help articles | Implemented, tested | |
| Contacts | Contacts | Add, edit, search, mark and delete people. Call, message, write. Conversations with the crew | Implemented, tested. The crew is simulated | Call, Message and Write |
| Settings | Game Options | Look, alerts, privacy log, privacy check, sensors, home control, storage, backup, reset | Implemented, tested. Home control was tested against a fake server only | Every sensor, your own server |

The home screen itself has pages, a dock, search, edit mode, alerts and a first-run introduction. Still to check on the iPhone: speed, Dynamic Island, vibration.

Not built, and not planned without approval: the other entries of the original phone, which are Director's Cut, Multiplayer, Leaderboard, Challenges, Alarm Clock, NVZN and Cash Run.

## Done

- Shared world with stored events, replay at launch, backup and restore
- 15 jobs that lead through the other apps
- Offline map with our own style and street routing
- Supplied background, and a supplied icon for every app ([inventory](docs/ASSET_INVENTORY.md))
- Links and saved progress from the 21-app version still work
- Original soundtrack
- A design system with one look for each app ([how it works](ARCHITECTURE.md#the-design-system))
- Original artwork: 9 vehicles that turn, 24 portraits, 29 places, 15 job posters, 6 covers, lesson diagrams
- Maps shows the whole city, never less than its edges, and keeps routes in view. Research can be zoomed, moved and fitted
- Privacy: one place for network access, a request log, no analytics

## Pictures

From the iPhone simulator. All 13 apps next to their old look: [docs/BEFORE_AFTER.md](docs/BEFORE_AFTER.md). Pictures of version 0.1 are kept in [docs/screenshots/v0.1](docs/screenshots/v0.1).

| Home | Maps | Driver |
| --- | --- | --- |
| ![Home](docs/screenshots/v0.2/home.jpg) | ![Maps](docs/screenshots/v0.2/atlas.jpg) | ![Driver](docs/screenshots/v0.2/driver_ride.jpg) |

| Operations | Car Delivery | Research |
| --- | --- | --- |
| ![Operations](docs/screenshots/v0.2/ops.jpg) | ![Car Delivery](docs/screenshots/v0.2/wheels.jpg) | ![Research](docs/screenshots/v0.2/research.jpg) |

| Guide | Photo Scout | Music |
| --- | --- | --- |
| ![Guide](docs/screenshots/v0.2/guide.jpg) | ![Photo Scout](docs/screenshots/v0.2/scout.jpg) | ![Music](docs/screenshots/v0.2/deck_now.jpg) |

## Phase 0 questions still open

The offline map and the build are answered. Install on the iPhone, speed at 120 Hz, arrival with a locked screen, live camera filters and the Android home screen are not. See [docs/PHASE_0_RESULTS.md](docs/PHASE_0_RESULTS.md).
