# Progress

State on 24 December 2026, branch `build/halftone-0.1`, version 0.1. For test details see [TEST_RESULTS.md](TEST_RESULTS.md). For what comes next see [TODO.md](TODO.md).

**All 21 apps are built and have been used by touch in the iPhone simulator. Nothing has run on a real iPhone yet.**

## App inventory

The states, from the project brief:

- **Implemented:** the features listed work in the code.
- **Tested:** automated tests use the app by touch and check the result. Each app was also used by hand in the simulator.
- **Simulated:** the app is fiction, or partly fiction.
- **Blocked:** a part waits for something outside the code.
- **Functional on physical hardware:** seen working on an iPhone. No app has this state yet.

| App | What it does | State | Still to check on the iPhone |
| --- | --- | --- | --- |
| Home screen | Pages, dock, search, edit mode, live wallpaper, alerts, first-run introduction | Implemented, tested | Speed, Dynamic Island, vibration |
| Ops | 15 jobs with steps in other apps, and your own goals | Implemented, tested, partly simulated | |
| Atlas | Offline street map, 30 places, pins, routes, travel | Implemented, tested, partly simulated | Real position, map speed |
| Research | 28 abilities in six branches | Implemented, tested, simulated | |
| Trace | A fictional network of 13 devices to scan and link | Implemented, tested, simulated | |
| Swarm | Capacity, heat and nodes of the fictional network | Implemented, tested, simulated | |
| Crew | Conversations with choices | Implemented, tested, simulated | |
| Chorus | City feed, profiles, posts with your photos | Implemented, tested, simulated | |
| Cam | Five filters, zoom, flash, focus, timer, grid | Implemented, tested with a fake camera | Real camera, live filter speed |
| Roll | Photos, filters you can undo, wallpaper, export, share | Implemented, tested | |
| Wheels | 10 vehicles, garage, live delivery on real streets | Implemented, tested, simulated | |
| Scout | Places by distance, check-ins, 10 photo challenges | Implemented, tested, partly simulated | Check-in at a real place |
| Breaker | 24 timed circuits | Implemented, tested, simulated | |
| Deck | Six original tracks, your own files, playlists | Implemented, tested. Plays in the background | Playing with the screen off, calls |
| Earshot | Names a song from the microphone | Implemented, tested with recordings. Commercial music is blocked: it needs your AudD key | Real microphone |
| Scope | Compass, level, motion, air pressure, phone, network | Implemented, tested with fake sensors | Every sensor |
| Mirror | What apps can see, leaked-password check, habits | Implemented, tested with a fake server | |
| Relay | Home Assistant control, and a demo flat | Implemented, tested with a fake server. Real use is blocked: it needs your server | Your own server |
| Records | 22 records and numbers about your play | Implemented, tested, simulated | |
| Guide | 5 lessons with questions, and help articles | Implemented, tested | |
| Depot | Add, pause and remove apps | Implemented, tested, partly simulated | |
| Settings | Look, alerts, privacy log, storage, backup, reset | Implemented, tested | Backup through Files |

## Done

- Shared world with stored events, replay at launch, backup and restore
- 15 jobs that lead through the other apps
- Offline map with our own style and street routing
- Original soundtrack, art, icons, wallpapers, vehicles and app icon
- Privacy: one place for network access, a request log, no analytics

## Pictures

Drawn by the tests, except the three marked "real app", which come from the app running on the Mac.

| Home (real app) | Atlas (real app) | Delivery (real app) |
| --- | --- | --- |
| ![Home](docs/screenshots/real_home.jpg) | ![Atlas](docs/screenshots/real_map.jpg) | ![Wheels](docs/screenshots/real_delivery.jpg) |

| Research | Trace | Breaker |
| --- | --- | --- |
| ![Research](docs/screenshots/research_pick.jpg) | ![Trace](docs/screenshots/trace.jpg) | ![Breaker](docs/screenshots/breaker_play.jpg) |

| Deck | Chorus | Crew |
| --- | --- | --- |
| ![Deck](docs/screenshots/deck_now.jpg) | ![Chorus](docs/screenshots/chorus.jpg) | ![Crew](docs/screenshots/crew_pica.jpg) |

More are in [docs/screenshots](docs/screenshots).

## Phase 0 questions still open

The offline map and the build are answered. Install on the iPhone, speed at 120 Hz, arrival with a locked screen, live camera filters and the Android home screen are not. See [docs/PHASE_0_RESULTS.md](docs/PHASE_0_RESULTS.md).
