# Architecture and development plan

> The plan as approved. App names have changed since: see "Names, ids and pages" in [ARCHITECTURE.md](../ARCHITECTURE.md).

Draft 3 for review, 23 December 2026. Now **iPhone first, with a dedicated Android launcher later**. Evidence is in [PHONE_RESEARCH.md](PHONE_RESEARCH.md), [FRAMEWORK_EVALUATION.md](FRAMEWORK_EVALUATION.md) and, for the Android stage, [DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md). **Nothing here is built, and nothing starts until section 15 is agreed.**

"Halftone" is a working codename, and so are the app names. A real name needs a trademark search. Items marked † are general platform knowledge I haven't confirmed in documentation.

---

## 1. Recommendation

**Build one Flutter app, with small native parts in Swift and Kotlin. Run it on your iPhone first, then make it the home screen of a dedicated Android phone.**

- **On iPhone** it is a full-screen "phone inside your phone". iOS doesn't let any app replace the home screen.
- **On Android** the same apps sit behind a real home screen, with the deeper control described in [DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md).
- **It installs on your iPhone 15 Pro Max through Xcode with a free Apple account.** You reinstall it every 7 days.
- **Offline is the default.** The internet only adds fresh weather, new map regions and a few lookups.
- **Android stays alive from the start:** every milestone must also run in an Android emulator on your Mac.

The first version worth using is the home screen plus one complete loop: **track an operation → follow it on the map → check in with a photo → earn progress → unlock something.** That loop is what separates this from a theme, and all of it works on an iPhone.

---

## 2. Which form should it take?

| | iPhone app | Android launcher, dedicated phone | Custom Android OS | Dedicated hardware |
|---|---|---|---|---|
| Feels like *your phone* | Medium: a world you open | High | Highest | Highest |
| Real home screen | No | Yes | Yes | Yes |
| Shows other apps' alerts | No | Yes | Yes | Yes |
| Hardware you need to buy | None | An Android 11+ phone | One of a few models | Everything |
| Upkeep | Yearly iOS changes | Yearly Android changes | Monthly security updates, forever | All of that plus a supply chain |
| Buildable on this Mac | Yes | Yes | No: needs Linux, about 64 GB RAM and 400 GB disk | No |
| **Verdict** | **First** | **Second** | Ruled out: no root assumed | A repurposed phone *is* the hardware |

### What the iPhone version can't do
- Replace the home screen, start at power-on, or list and open every installed app. It can open apps that publish a link.
- Show other apps' notifications.
- Turn Wi-Fi or Bluetooth on and off, or list nearby Wi-Fi networks.
- With a free account: read NFC tags, receive server push, use iCloud, or show the current Wi-Fi network's name.

The full comparison is in [FRAMEWORK_EVALUATION.md](FRAMEWORK_EVALUATION.md), section 2.

### Making it feel like a phone anyway
- Full screen, with our rail in place of Apple's status bar and shaped around the Dynamic Island.
- **Guided Access**, built into iOS, keeps the phone inside the app†. Good for a prop or a demo.
- The **Action button** opens it directly through a shortcut†.
- A Lock Screen widget and Live Activity for the tracked operation, after version 1.0.

---

## 3. Product requirements

### Who it is for
1. You, on your iPhone now and on a dedicated Android phone later.
2. Fans of the genre who want an atmosphere, not a paint job.
3. People who enjoy turning real life into quests.

### Must have (version 1, on iPhone)
- **R1** Installs on your iPhone through Xcode with a free account, and runs without a cable.
- **R2** Live rail and progress area showing real time, battery, connection type and progress. iOS doesn't give apps the signal strength†.
- **R3** Real local weather.
- **R4** Two main pages, a dock, badges, and a drawer for everything else.
- **R5** Ops, Atlas, Scout, Scope, Research, Cam, Roll, Depot, Guide and Settings.
- **R6** One shared progress system that all of them feed.
- **R7** Everything in version 1 works in airplane mode once a region pack is loaded, including map search and place check-ins. The one exception is fresh weather; the last forecast stays visible with its age.
- **R8** No account needed. No data leaves the phone unless a feature plainly requires it.
- **R9** Camera, GPS, Bluetooth and motion sensors all work for real. Missing hardware or permission hides the feature instead of breaking it.
- **R10** Our own notification centre, holding this app's alerts.
- **R11** Every milestone also builds and runs in an Android emulator.

### Must have (Android launcher)
- **R12** Act as the default home screen, with every installed app reachable.
- **R13** The notification centre covers all apps: read, open, reply, dismiss.
- **R14** Direct Wi-Fi and Bluetooth switches in dedicated mode.
- **R15** "Release this phone" undoes dedicated mode, and a crash loop falls back to a safe home by itself.
- **R16** Usable on the slowest supported phone, a Pixel 3a.

### Should have (version 1.x)
Deck, Earshot, Lens, Breaker, Mirror, Relay, Wheels, Records.

### Later
Shared operations in Crew, direct phone-to-phone sync, iPhone widget and Live Activity, tablet and foldable layouts.

### Will not do
- Any function that attacks, disrupts, tracks or identifies other people or their devices.
- Replace the phone or SMS app.
- Book rides or process payments.
- Pretend simulated data is real. **Anything simulated carries a visible `SIM` tag.**

### Quality targets
These are goals to test against, not measurements.

| Area | iPhone 15 Pro Max | Android launcher |
|---|---|---|
| Scrolling and page swipes | 120 frames a second | 60 on a Pixel 3a |
| Opening | Usable in under 1.5 seconds from closed | Home button to home in under 400 ms on a Pixel 3a |
| Memory | Under 300 MB with the map open | Native home alone under 150 MB. Flutter's share gets measured, then a limit is set |
| Battery | Under 2% a day in the background | Same |
| Stability | Over 99.8% crash-free sessions | Same. A launcher that crashes makes the phone feel broken |
| Accessibility | Screen reader, 200% text and reduced motion all work | Same |

---

## 4. App specifications

### Home
| Zone | Contents |
|---|---|
| Rail | Latest alert on the left; time, connection, battery on the right |
| Progress | Level bar, points waiting to be spent, and one slot you choose: Scrip, steps or battery |
| Weather | Large temperature with animated sky; today and tomorrow |
| **Tracked operation** | New. Uses the extra height of modern screens to show the next step |
| Grid, pager, dock | 4 × 2 per page, 4 in the dock |
| Bottom rail | Contextual actions, such as Search and Edit |

The rail and level bar stay on screen in all our own apps. Other people's apps show the system's normal status bar.

**Notification centre:** pulls down on the home screen and groups alerts by app. On iPhone it holds our own alerts, with flashlight and brightness controls. On a dedicated Android phone it replaces the system shade and adds Wi-Fi and Bluetooth switches.

### The suite

| App | Main functions | On iPhone | Added on Android | Release |
|---|---|---|---|---|
| **Ops** | Track one operation; automatic and manual steps; story packs and your own goals | Full | – | 1.0 |
| **Atlas** | Offline map, pins, tracked target, hand off to navigation | Full | – | 1.0 |
| **Scout** | Landmarks by distance, arrival alerts, photo check-in | Full. iOS watches at most 20 places at once, so we rotate the nearest | – | 1.0 |
| **Scope** | Compass, pressure, motion, magnetic field, Bluetooth activity, hardware self-test | Most | Satellites, light, Wi-Fi strength | 1.0 |
| **Research** | Spend points, finish lessons, unlock features and themes | Full | – | 1.0 |
| **Cam / Roll** | Photos, basic edits, check-in shots | Full | – | 1.0 |
| **Depot** | Turn built-in modules on or off, themes, hold-to-install | Full | Other installed apps | 1.0 |
| **Guide** | Help and tips in context | Full | – | 1.0 |
| **Settings** | Theme, permission dashboard, backup | Full | Home and dedicated mode | 1.0 |
| **Lens** | Live halftone and film filters | Full, with LiDAR depth effects possible | – | 1.1 |
| **Deck** | Your audio files, radio, podcasts | Can't show or control every other player† | Control other players | 1.1 |
| **Earshot** | Identify a song, open it in your music app | Uses AudD; Apple's ShazamKit appears to need a paid account† | – | 1.1 |
| **Breaker** | Simulated hacking game, tied to Research | Full | – | 1.2 |
| **Mirror** | Leaked-password check, own-network view, privacy audit | No audit of other apps; network view finds only devices that announce themselves† | App permission audit | 1.2 |
| **Relay** | Control your own devices through Home Assistant | Full | – | 1.2 |
| **Wheels** | Parked location, trip log, open Uber with trip filled in | Parking is saved by you or by location | Automatic, from the car's Bluetooth | 1.3 |
| **Crew** | Contact view, call and message handoff | Full | – | 1.3 |
| **Records** | Local badges and weekly challenges | Full | – | 1.3 |

Depot never downloads code. Every module ships inside the app, which also suits Apple's rules.

### Progress system

| Concept | Meaning | Earned by |
|---|---|---|
| **Signal** | Experience; fills the level bar | Operations, check-ins, lessons, new places |
| **Points** | Spent in Research | Each level |
| **Keys** | Unlock advanced nodes | Visiting certain places |
| **Scrip** | Spent on themes and extras | Breaker and challenges |

Rules: repeating the same action earns less each time, a place only pays once per cooldown, and **core phone functions are never locked behind progress.** None of these can be bought with real money.

---

## 5. UI/UX direction

**Principle: borrow the grammar, not the vocabulary.** The bright rails around a dark illustrated canvas, constant progress, mixed icon shapes and pixel-plus-clean type are general design ideas. The skull, logos, names, icons, wallpaper and colours belong to Ubisoft and are not used.

### Identity: a pirate print shop
Halftone dots, misregistered ink, photocopied texture and risograph overlaps. It has the same handmade defiance without the hacker-skull cliché, and much of it can be generated instead of drawn by hand. Flutter's shaders should run it live on your iPhone and on Android phones back to version 11. **It must still look finished without them**, because slow phones get pre-made textures.

### Colour

| Token | Value | Use | Contrast on Ink |
|---|---|---|---|
| Ink | `#0C0D10` | Background | – |
| Paper | `#F1EFE8` | Rails, main text | 16.9 |
| Flare | `#FF6A3D` | Primary accent, main operations | 6.8 |
| Tide | `#3FD9C4` | Places, success | 11.0 |
| Dusk | `#9B83FF` | Shared and online | 6.6 |
| Brass | `#E8C547` | Rewards | 11.6 |
| Alert | `#FF4D5E` | Badges, errors | 6.0 |
| Mute | `#9A9CA5` | Secondary text | 7.1 |

All pass the 4.5 threshold on Ink. **None of the accents pass on Paper**, so rail text is always Ink.

### Type
A pixel monospace for *system state* only: counts, coordinates, terminals. A clean grotesque for everything people read. Both must be under an open font licence, checked when added. Candidates: Departure Mono, Inter.

### Icons
Each app has its own silhouette and brand, drawn on a shared grid with equal visual weight. On Android, other people's apps get a halftone treatment so the grid still looks like one system.

### Motion

| Moment | Behaviour | Starting value |
|---|---|---|
| Open an app | Icon expands, dots resolve into the screen | 240 ms |
| Change page | Follows the finger, then settles | Spring |
| Hold to install | Ink fills the tile; release cancels | 900 ms |
| Level up | One misregistration jolt and a haptic | 400 ms |
| Alert | Rail text types in | 200 ms |

Glitch effects are punctuation, never decoration, and never flash more than three times a second. With reduced motion on, they become simple fades.

### Navigation
Swipe between pages, swipe up for all apps and search, swipe down for notifications, long-press to edit.

- **The vertical swipes start in the middle of the screen.** iOS owns the top and bottom edges.
- **Every screen has a visible way back.** iPhones have no Back button, so it can't be the only route.

---

## 6. Technology

| Area | Choice | Why |
|---|---|---|
| Interface and apps | **Flutter** (Dart) | Best fit for a fully custom look on both systems. Full reasoning in [FRAMEWORK_EVALUATION.md](FRAMEWORK_EVALUATION.md) |
| Native parts | Swift and Kotlin, connected with Pigeon | Anything a package does badly, and all Android launcher features |
| iPhone versions | Minimum iOS 17 | Lowest version Xcode 27 can test on a real device. Your phone runs iOS 27 |
| Android versions | Minimum 11 (API 30), target 16 (API 36) | Covers about 88% of active phones and the good older ones |
| State and screens | Riverpod, go_router | Well maintained, permissive licences |
| Storage | Drift (SQLite) | Structured data with tested migrations |
| Secrets | flutter_secure_storage | Uses the Keychain on iPhone and the Keystore on Android |
| Maps | MapLibre with region files stored on the phone | Offline, open source, restyleable, no API key. **Its Flutter package is young, so phase 0 tests it** |
| Places | Wikidata, OpenStreetMap | Open data, packaged by region |
| Weather | National Weather Service in the US, Open-Meteo elsewhere | Both are keyless. **Open-Meteo's free tier is non-commercial only** |
| Camera and effects | camera package, Flutter shaders | Live filters may need a native part to reach full speed |
| Bluetooth | universal_ble | The better-known `flutter_blue_plus` needs a paid licence for commercial use |
| Audio | just_audio | Background playback |
| Song recognition | AudD, behind an interface | ShazamKit can replace it with a paid Apple account |
| Smart home | Home Assistant WebSocket API | Local, documented, the same on both systems |
| Breaker | Flame | Small open-source game engine for Flutter |

### Not chosen
- **React Native, fully native twice, and Compose Multiplatform.** Compared in the evaluation. Compose Multiplatform is the fallback if Flutter fails as a launcher.
- **React with Capacitor**, as the earlier notes suggest. It runs in a web view, which suits a prop more than a phone.
- **Forking an existing Android launcher.** Large codebases shaped around a different home screen. Good to study.

---

## 7. System architecture

```
┌──────────────────────── shared Flutter code ───────────────────────┐
│  SHELL      Home · Rail · Notification centre · All apps · Search  │
├────────────────────────────────────────────────────────────────────┤
│  APPS       Ops  Atlas  Scout  Scope  Research  Cam  Depot  …      │
│             each has:  api (public contract)  +  impl (private)    │
├────────────────────────────────────────────────────────────────────┤
│  SHARED     Event log  →  Progress engine  →  Unlocks              │
│  RULES      Operations engine  ·  Region packs                     │
├────────────────────────────────────────────────────────────────────┤
│  BASE       Design system · Database · Secrets · Net gate          │
├────────────────────────────────────────────────────────────────────┤
│  PLATFORM   Hardware · Notifications · Device control · App list   │
│  CONTRACTS  each reports what this phone can do                    │
└───────────────┬────────────────────────────────┬───────────────────┘
        ┌───────┴────────┐              ┌────────┴─────────┐
        │  iPhone (Swift)│              │ Android (Kotlin) │
        │  sensors       │              │ sensors          │
        │  own alerts    │              │ all alerts       │
        │  Live Activity │              │ native home      │
        │                │              │ dedicated mode   │
        └────────────────┘              └──────────────────┘
```

**Rules**
1. Apps depend on each other's `api`, never `impl`. Each is its own Dart package, and an automatic check rejects forbidden imports, because Dart alone only warns.
2. The shell knows apps only through a manifest: id, icon, badge, entry route, required permissions, exposed actions, supported systems.
3. All network traffic passes through one gate with a list of allowed hosts and a visible log.
4. Breaker gets no access to the network gate. It cannot touch a real system even by mistake.
5. The home screen must still work if every app module fails.
6. **Apps never ask "is this an iPhone?"** They ask the platform layer what's possible. It answers ready, needs permission, switched off, or not on this phone.
7. **No Swift or Kotlin outside the platform layer.** That is what keeps the Android launcher possible.
8. Every feature states what it does offline before it is built. Requests that need the internet go in a queue.

### How it becomes a launcher
Android's home button opens a **small native Kotlin home** first. It holds a plain, reliable app grid and can run alone. Flutter loads behind it and takes over when ready.

If Flutter turns out too heavy on older phones, the native home grows into the full home screen and Flutter only runs our apps. Apps, rules, data and artwork stay as they are.

---

## 8. Data and app communication

### Three ways apps talk

| Need | Mechanism | Example |
|---|---|---|
| Something happened | Event, saved to a log | `PlaceCheckedIn`, `LessonCompleted` |
| What is true now | Observable state from an `api` | Atlas watches the tracked operation |
| Take me there | Internal link | `halftone://scout/place/123` |

### The main loop

```
Ops: user tracks "Night Shift"
  └▶ tracked operation changes ─▶ Atlas pins it, Home shows step 1
       └▶ user arrives ─▶ Scout alert ─▶ Cam opens ─▶ photo taken
            └▶ PlaceCheckedIn event saved
                 ├▶ Ops marks the step done
                 ├▶ Progress adds Signal ─▶ level up ─▶ +Points
                 ├▶ Scout adds a feed post
                 └▶ Rail shows the alert
```

Events are saved before anything reacts to them, and each has a unique id. A crash halfway through can't lose or double a reward, and progress can be rebuilt by replaying the log.

### Storage

| Data | Where | In backup? |
|---|---|---|
| Events, operations, places, trips, layout | Database | Yes, in an encrypted export |
| Settings and theme | Database | Yes |
| Photos | Phone's photo library | No; already the user's |
| Home Assistant token and other secrets | iPhone Keychain or Android Keystore | Never |
| Other apps' notification contents (Android) | Memory only | Never |
| Content packs | Signed files in the app | No |
| Region packs | Phone storage; microSD on some Android phones | No; can be loaded again |
| Requests waiting for internet | Database | No |

**The backup format is the same on both systems**, so progress moves from your iPhone to an Android phone. It also protects you if a weekly reinstall goes wrong.

---

## 9. Hardware and operating system

### Now: your iPhone and Mac
| | Found | Needed |
|---|---|---|
| iPhone 15 Pro Max | iOS 27.0.1 when last connected in October; paired; Developer Mode on | Nothing |
| Mac | macOS 26.6.2, 18 GB of memory | Nothing |
| Xcode | 26.6 | **Xcode 27.** Apple doesn't support running apps on iOS 27 from Xcode 26 |
| Flutter | Not installed | Flutter 3.50 or newer |
| Android tools | None; Java 8 only | Android Studio, for the emulator. It can wait until phase 0's Android test |
| Disk | About 40 GB free | Tight for all three. Check download sizes and clear space first |

### Free account routine
1. One app, one permanent identifier. A widget would use a second. The limits are 10 identifiers and 3 installed apps.
2. A script rebuilds and reinstalls it each week, over cable or Wi-Fi.
3. Installing over the top should keep your data†. Phase 0 confirms it, and the app reminds you to back up.
4. Everyday installs use Flutter's release or profile version. The debug version only starts from the Mac.

### Later: the Android phone
Best to buy is a Pixel 8a; the slowest supported is a Pixel 3a. **Don't buy one yet.** Prices and support dates will have changed by then. Details are in [DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md).

---

## 10. Security and privacy

| Risk | Response |
|---|---|
| **Android: as the default launcher on version 15+, we can receive one-time codes that Android hides from other apps** | Notification access is explained first and turned on by the user. The centre has to show contents to be useful, so contents stay in memory only. Messages that look like codes are hidden until tapped. Nothing is stored, logged or sent |
| **Android: with no lock screen, anyone holding the phone can use it** | An optional app PIN covers Relay, location history, notification contents, backup and settings. Dedicated mode never turns off an existing PIN without asking |
| **Android: older phones no longer get security updates** | Setup warns about it and advises against banking or main accounts. Smart locks are blocked in Relay on those phones |
| Android: dedicated mode is powerful control | Set only by the owner over USB. No remote control of any kind, and a full undo |
| Location history reveals home and work | Precise history stays on the phone, auto-deletes on a user-set schedule, and hides near places marked private |
| A stolen Home Assistant token controls a house | Kept in the Keychain or Keystore, never exported, Face ID or fingerprint check for locks and alarms |
| A leaked-password check exposes the password | Only a short prefix of its hash is sent; matching happens on the phone |
| A harmful content pack | Packs are data only, signed, and size-limited. No code |
| Service keys pulled from the app | Free keyless services first. Paid keys sit behind a small relay server if released publicly |
| Check-ins expose bystanders | The feed is private; location data is removed when sharing; no face recognition |

### Boundary for "hacking" features
- **Breaker:** fictional systems only, no network access.
- **Relay:** only devices the user has linked through their own server.
- **Mirror network view:** the user confirms the network is theirs. It lists device names and types. **No port scanning, login attempts, traffic capture or disruption.**
- **Scope:** shows how much Bluetooth and Wi-Fi activity is nearby and names only devices you've added. No log of anyone else's.
- **Never:** Wi-Fi disconnection attacks, spoofing, credential capture, tracking people, or profiling anyone other than the user.

### Names, art and the repository
- Ship nothing from the game: no logos, names, icons, wallpapers or fonts, including close redraws.
- **The files in `references/main-assets/` are close redraws of the game's icons and wallpaper.** Keep them for study only.
- **The repository's MIT licence appears to cover everything in it, including game screenshots you can't license.** Add an exception for `references/`, or move it out, especially if the repository is public.
- Avoid "Watch Dogs" in the product name, package id and store listing. Before a public release, get advice from an IP lawyer; this plan is not legal advice.

---

## 11. Phases and milestones

Sizes are relative effort. I haven't given dates because they depend on how much time you have and how the review goes.

| Phase | Size | Delivers | Done when |
|---|---|---|---|
| **0. Prove the risky parts** | S | Tools installed, a throwaway test app on your iPhone, first visual direction | The seven questions below are answered |
| **1. First build** → 0.1 | L | Home, rail, notification centre, drawer, design system, weather, Scope, Settings | **It installs on your iPhone with a free account**, runs a week of daily use, and the same code opens in an Android emulator |
| **2. The loop** → 0.5 | L | Region packs, event log, progress, Ops, Atlas, Scout, Cam, Roll | A real outing completes an operation from tracking to level-up **in airplane mode** |
| **3. Depth** → 1.0 | M | Research with one full branch, Depot, Guide, backup | A new user finishes a first operation without help; a backup restores after a clean install |
| **4. Media** → 1.1 | M | Deck, Lens, Earshot | Playback survives a day of normal use |
| **5. Hacking** → 1.2 | L | Breaker, Mirror, Relay | Relay controls a real light; tests prove Breaker makes no network calls |
| **6. Out and about** → 1.3 | M | Wheels, Crew, Records | Parking location is right 9 times out of 10 |
| **7. Android launcher** → 2.0 | L | Native home, all-app notifications, dedicated mode with a safe way out | A dedicated phone boots straight into it and runs 7 days without falling back |
| **8. Release** (optional) | M | App Store, Google Play or both | Crash and battery targets met on outside testers' phones |

**Phase 7 can move up to any point after phase 3.** It needs an Android phone; nothing before it does.

**Phase 0 questions**
1. Does a free-account build install, open without a cable, and keep its data after a reinstall?
2. Does the halftone effect hold 120 frames a second on your iPhone?
3. Does the MapLibre package show a region file with no internet, in our style?
4. Does the app notice arriving somewhere with the screen locked, and what does it cost in battery?
5. How big is a region pack for your area, and is its landmark coverage good?
6. Can the camera preview run through a live filter at full speed?
7. Can a Flutter app act as the home screen in an Android emulator, behind a native Kotlin home?

- **If 3 fails,** we use the older, more established `maplibre_gl` package.
- **If 7 fails,** we reconsider Compose Multiplatform before phase 2, while switching is still cheap.
- **The emulator can't prove speed.** That needs a real Android phone. Borrowing one for an afternoon before phase 2 would settle it; otherwise the native home in section 7 is the safety net.

---

## 12. Limitations and challenges

**On iPhone:** see section 2. No framework or paid account gets around the home screen and notification limits.

**On Android, without root or a custom OS**
- Restyle the lock screen, quick settings or recent-apps screen. We can skip or block some of them.
- Use Wi-Fi monitor mode or raw packets.
- Keep our rail visible inside other apps.
- Fully control the go-home animation.

**Hardest problems**

| Challenge | Approach |
|---|---|
| Android support quietly rotting while we focus on iPhone | An emulator run is part of finishing every milestone |
| Flutter may be too heavy for a home screen on a 4 GB phone | A native Kotlin home that works alone |
| Weekly reinstalls get tiresome | One script, or US$99 a year for the paid programme when it's worth it |
| Being reliable enough to be someone's home screen | Shell isolated from apps, crash-loop fallback to a plain grid, daily use on iPhone first |
| A failed update could lock you out of a dedicated phone | Safe launcher after three crashes, USB access kept on, every update tested on a spare first |
| Old batteries are a safety risk | Battery check before setup, 80% charge limit where offered, warnings on heat |
| Older phones are slow and short of memory | Three visual levels, one app in memory at a time, speed tested on every build |
| Different phone makers kill background work | Few background jobs, a status page showing what the phone blocked |
| Background place alerts are slow: about 2–3 minutes on Android by [Google's own figures](https://developer.android.com/develop/sensors-and-location/location/geofencing), and [20 places at most](https://developer.apple.com/documentation/corelocation/monitoring-the-user-s-proximity-to-geographic-regions) on iPhone | Do our own GPS tracking while an operation is active; system alerts are only an extra |
| Enough content to stay interesting | User-made operations and open landmark data, so it isn't only hand-written |
| Too many apps for a small team | 18 modules is a lot. Version 1.0 has nine, and each later release stands alone |
| Looking derivative | A separate visual identity, reviewed before phase 1 |
| Outside services change terms | Every service sits behind an interface with a fallback |

---

## 13. Testing

- **Rules** (progress, operations, unlocks): unit tests, including replayed and duplicated events.
- **Screens:** screenshot tests across sizes, languages and 200% text.
- **Both systems:** every milestone runs its main test on the iPhone, the iOS simulator and an Android emulator.
- **Platform layer:** the same set of tests runs against the iPhone version, the Android version and a fake one.
- **Database:** a migration test for every version.
- **Speed:** measured on your real iPhone in profile mode. Simulator numbers don't count. A Pixel 3a joins in phase 7.
- **Offline:** the version 1 test run is repeated in airplane mode after a restart.
- **Hardware:** each part tested as present, missing, switched off and denied.
- **Weekly reinstall:** data survives, and a backup restores onto a clean install.
- **Privacy:** tests that fail if private content reaches logs, or if a host outside the allowed list is contacted.
- **Field:** a scripted walk with real landmarks before each release.
- **Dedicated Android phone (phase 7):** forced crash loops, a dead battery mid-write, and a full undo.

---

## 14. Running costs

| Item | Personal use | Public release |
|---|---|---|
| Apple account | Free, with weekly reinstalls | US$99 a year |
| Android phone | Nothing until phase 7, then a drawer phone or roughly US$140–340 refurbished | – |
| Android distribution | Free over USB | US$25 one-time developer registration |
| Tools and packages | Free | Free |
| Maps and weather | Free; region packs are cut on your Mac | Host region packs; Open-Meteo needs a paid plan if commercial |
| Song recognition | A small AudD plan, from version 1.1 | Grows with use |
| Server | None | Small relay for service keys |

---

## 15. Decisions needed before work starts

| # | Decision | My recommendation | Why it matters |
|---|---|---|---|
| 1 | Flutter, with native Swift and Kotlin parts? | **Yes** | Everything else is built on it. Changing after phase 2 means rewriting the screens |
| 2 | Drop the exact-replica goal in the earlier notes? | **Yes** | They ask for a faithful copy; your brief asks for an original product. The two can't share assets |
| 3 | Can I install Flutter, and will you install Xcode 27? | **Yes** | Phase 0 can't start without them. Android Studio follows for the emulator |
| 4 | Is 0.1 the home screen, Scope and weather, then the loop? | **Yes** | It proves the look, the hardware and the free install before adding breadth |
| 5 | Is the hacking boundary in section 10 right? | **Yes** | Fixes what Breaker, Mirror and Relay may do |
| 6 | Is the print-shop identity the right direction? | **Explore it against one alternative in phase 0** | Hard to change after phase 1 |
| 7 | When does the Android launcher happen? | **After 1.0, unless you get a phone sooner** | Decides how early we need Android hardware |
| 8 | Personal project or public release? | **Build for yourself first, but keep it release-clean** | Sets how strict we are on names, services and store rules |
