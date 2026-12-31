# Watch Dogs 2 phone: research

Researched 23 December 2026. Companion to [ARCHITECTURE_PLAN.md](ARCHITECTURE_PLAN.md), [FRAMEWORK_EVALUATION.md](FRAMEWORK_EVALUATION.md) and [DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md). No code has been written.

This replaces [RESEARCH.md](RESEARCH.md) and [WD2_UI_SPEC_CORRECTED.md](WD2_UI_SPEC_CORRECTED.md) wherever they disagree. Those two were written for a cosmetic fan prop. This one supports a working, original product.

**How sure each claim is**

- **Seen**: visible in an in-game still, either in `references/` or on the wiki.
- **Documented**: stated by a named source.
- **Inferred**: a conclusion drawn from the evidence, not stated anywhere.

---

## 1. What makes the phone work

The phone is memorable for its structure more than its art. These are the parts worth carrying into an original product:

1. **It is the game's only menu.** Map, missions, upgrades, music, shop and settings are all apps, so opening the phone feels like part of the world.
2. **Your progress never leaves the screen.** The white rail and the progress bar stay visible inside apps as well as on the home screen (Seen: operations board, ScoutX feed).
3. **Every app pays into one loop.** Photos, rides and missions all earn followers. Followers level you up, levels give research points, and research unlocks abilities (Documented).
4. **Every app looks like a different company made it.** Icons have different silhouettes and each app has its own brand, held together by a shared frame (Seen).
5. **It mixes clean and dirty.** Tidy sans-serif content sits on halftone and 1-bit artwork, with pixel type for system state (Seen).

A clone that copies the art but not points 2 and 3 would feel like a skin. An original design that keeps 2 and 3 would still feel right.

---

## 2. Visual design, measured from the stills

### Layout

| Zone, top to bottom | Share of height (approx.) | Contents |
|---|---|---|
| Top rail, near-white | 4% | Alert icon and "New content available" on the left; time, signal and battery on the right |
| Progress area | 6–7% | Follower count and bar, research points, cash |
| Weather | 28% | Large temperature over a sun, moon or cloud; city; condition; today and tomorrow |
| App grid | 33% | 4 columns × 2 rows, icon with label below |
| Pager | 4% | Two rings between shoulder-button hints. The current page's ring has a dot in it |
| Dock | 15% | 4 apps, no container behind them |
| Bottom rail, near-white | 4% | Select, maker's logo, Return or Close |

The panel is tilted in every still, so treat these as estimates.

### Two header layouts exist

| | Layout A (`home-screen-01.jpg`) | Layout B (`home-screen-02.jpg`, `home-screen-03.jpg`) |
|---|---|---|
| Progress | Green bar, "FOLLOWERS", three skulls | Magenta bar with a heart |
| Points and cash | Not shown | "+8" with a skull; wallet balance |
| Weather | Centred, with today and tomorrow on either side | Left-aligned, with today and tomorrow stacked on the right |
| Dock | Camera, Gallery, Contacts, Game Options | Camera, Know-It-All, Multiplayer, Game Options |

Layout A is at 5,987,580 of 6,000,000 followers, so it may be a late-game or updated version (Inferred). `home-screen-02.jpg` also shows a third state, with a "LEVEL 21" label and the cash moved to the right.

**The bar shows progress within the current level, not the ratio printed on it** (Inferred). In `home-screen-02.jpg` the count reads 4,608,800 / 5,130,000, about 90%, but the bar is almost empty.

### Colours sampled from the stills

These are JPEG and screenshot samples, not official values. They are recorded so the new palette can be deliberately different.

| Element | Sampled |
|---|---|
| Rails | `#F5F5F7` |
| Follower bar, magenta / green | `#E830F0` / `#0AF30B` |
| Notification badge | `#CE300B` |
| Shop orange / teal | `#FBA206` / `#2AB8C4` |
| Media Player | `#D62859` |
| Car On Demand navy / green | `#2D2F3C` / `#35CDA6` |

### Type

The type foundry Setup Type says Pexico Micro was the main monospace face in the game's menus and hacking interfaces (Documented, via the earlier research; not re-checked). It is a commercial font and will not be used.

### Inside the apps

- **Operations board** (Seen): banner art, then a two-column scrolling grid of cards. Each card has treated artwork, a category line (main, side or online operation), a title, a progress bar and a badge. Colour marks the category, and the focused card fills with it.
- **ScoutX** (Seen): logo, two circular counters (32/57 places, 5/7 rewards), then Home, News Feed and Rewards tabs. Feed posts show a photo, likes, followers earned, and comments from the crew.
- **App Shop** (Documented): tiles with a name, icon and price, or a check mark if owned. A detail page has a description and screenshots. Buying is press-and-hold, followed by a short simulated download bar.

---

## 3. Navigation, motion and notifications

| Behaviour | Evidence |
|---|---|
| One button raises the phone; the bottom rail always shows the way back | Seen |
| Two pages of up to 8 apps, switched with the shoulder buttons | Documented and Seen |
| Red numbered badges on icons, and again on cards inside the app | Seen |
| Apps you buy appear on the home screen, so the grid fills up over time | Seen |
| ScoutX buzzes the phone and marks the minimap when a landmark is near | Documented |
| Wallpaper is changeable in settings | Documented |
| Raising the phone removes any active Director's Cut tint | Documented |
| PC version gives every phone app its own hotkey | Documented (publisher interview) |
| Animation curves and durations | **Not established.** Needs frame-by-frame video |

The earlier notes list timings such as 250–300 ms. They were guesses, so the new product should set its own.

---

## 4. The apps

Each entry covers the game, a practical real-world version, and what it needs. "Working name" is a placeholder for the original product.

### 4.1 Core loop

**DedSec App (free): missions**
- *In game:* lists operations, shows their description and follower reward, and lets you track one. Tracking drives the map.
- *Real version:* **Ops**, a goal and quest tracker. An operation has steps, some checked automatically: arrive somewhere, take a photo, finish a lab, walk a distance.
- *Needs:* Room database, geofencing, WorkManager; Health Connect for activity goals; optional calendar import.
- *Feeds:* Maps, progress, notifications. **Fully buildable.**

**./Research (free): skill tree**
- *In game:* seven branches (City Disruption, Marksmanship, Remote CTRL, Social Engineering, Tinkering, Vehicle Hacking, Botnets). Costs research points, and advanced skills also need Key Data found at a location.
- *Real version:* **Research**, a learning tree. Nodes open by finishing lessons and simulated labs, and unlock real features, themes or simulator tools. Key Data becomes a physical place to visit.
- *Needs:* bundled content packs, a graph renderer, a rules engine. **Fully buildable; writing the content is the real work.**

**Nudle Maps (free): map**
- *In game:* waypoints, points of interest, collectibles, fast travel.
- *Real version:* **Atlas**, a custom-styled real map with places, tracked operations and your own pins. "Fast travel" becomes a handoff to a ride or navigation app.
- *Needs:* MapLibre Native, OpenStreetMap-based tiles, location permission. Turn-by-turn navigation is handed to an existing app.
- **Buildable, except in-house navigation, which is not worth attempting.**

**ScoutX ($6): photo check-in**
- *In game:* finds landmarks by distance, buzzes nearby, checks the framing of your shot, then posts to a feed with comments.
- *Real version:* **Scout**. Real landmarks from open data, a nearby alert, a photo check-in and a private feed.
- *Needs:* Wikidata and OpenStreetMap, geofencing, CameraX, optional on-device landmark matching.
- **Buildable.** Checking *framing* reliably is hard; use location plus compass heading first.

### 4.2 Utilities

**App Shop (free): installing apps**
- *Real version:* **Depot**, which adds and removes the suite's own modules and lists the phone's other apps.
- *Limits:* a normal app cannot silently install others, and Google Play does not let apps download executable code from elsewhere. Third-party apps open their Play listing.
- **Buildable for our own modules.**

**Car On Demand ($5) and Driver SF ($3): vehicles and rideshare**
- *In game:* Car On Demand delivers vehicles you own. Driver SF has *you* driving passengers on 18 set missions, rated up to 5 stars, with followers based on the rating.
- *Real version:* one app, **Wheels**: where you parked, your vehicle's status, a trip log with a smooth-driving rating, and "get a ride".
- *Needs:* Bluetooth connection events for parking, location, an optional OBD-II adapter, or a paid connected-car service. Uber's ride-request API needs Uber's approval, but its deep links do not.
- **Partly buildable.** We can open Uber with the trip filled in. We cannot book it ourselves.

**Contacts and Multiplayer (free): people**
- *Real version:* **Crew**, a contacts view over the phone's address book with a call and message handoff. Shared operations come later.
- *Needs:* contacts permission. Direct calling and texting features would mean becoming the default phone or SMS app, which Play restricts tightly.
- **Buildable as a handoff.**

**Know-It-All (free): tutorials** → **Guide**: searchable help and first-run tips. **Fully buildable.**

**Game Options: settings and wallpaper** → **Settings**: theme, wallpaper, permissions, privacy, backup. **Fully buildable.**

### 4.3 Media

**Media Player ($3)**
- *Real version:* **Deck**. Plays local audio, internet radio and podcasts, and controls whatever else is playing.
- *Needs:* Media3. Controlling other apps needs notification access.
- Spotify's Web API now limits small developers to a few authorised users, so it can't be a foundation. **Buildable without Spotify's API.**

**SongSneak ($4)**
- *In game:* picks up music playing nearby and adds it to your library.
- *Real version:* **Earshot**. Identifies a song and saves it to a list, with a link to open it in your music app.
- *Needs:* microphone, plus a recognition service: ShazamKit (has an Android SDK, tied to an Apple developer account) or AudD (paid per use). **Buildable.** It saves the song's identity, never a copy.

**Camera and Gallery (free)** → **Cam** and **Roll**
- *Needs:* CameraX and MediaStore. Showing only our own photos avoids broad photo permissions. **Fully buildable.**

**Director's Cut ($4)**
- *In game:* three tints (Black and White, Hollywood Classic, California Vibe) that recolour the world and hide the HUD.
- *Real version:* **Lens**. Live camera and photo filters in our halftone style.
- *Needs:* GPU shaders. Tinting *other* apps isn't realistic for a normal app. **Fully buildable for the camera.**

### 4.4 Status and social

**Leaderboard, Ubisoft Club, Ubisoft Challenges** → **Records**: local achievements and weekly challenges. Online ranking needs a server and invites cheating, so it is deferred.

### 4.5 Hacking

In the game, hacking is mostly outside the phone's app grid: you target something and choose an action, which costs botnet resources. The Profiler shows strangers' personal details.

Most of this is illegal against real systems, and Android's sandbox blocks much of it anyway. What the fantasy offers is *the city responds to me* and *I can see what's hidden*. Both have honest versions:

| Game | Honest version | Works on |
|---|---|---|
| City Disruption, Vehicle Hacking | **Breaker**: a simulated city to hack, with puzzles and a mock terminal | Fictional systems only |
| Remote CTRL | **Relay**: lights, plugs, locks and scenes through Home Assistant | Devices you own and have linked |
| Profiler | **Mirror**: a profile of *yourself*. Which apps can see your location, microphone and contacts; whether a password has leaked | Your own phone and data |
| NetHack vision | **Mirror → Network**: what is on your own Wi-Fi | A network you confirm is yours |
| Botnets | A resource inside Breaker | Fictional only |

**Relay is the most convincing "real hack" in the product**: pressing a button and watching your own room go dark.

### 4.6 How the apps connect in the game

```
Operations ──track──▶ Map ──arrive──▶ mission or landmark
ScoutX ──photo──┐                       │
Driver SF ─ride─┼──▶ Followers ──level──▶ Research points ──▶ Research ──▶ abilities
Missions ───────┘                                                ▲
Map ──────────── Key Data location ──────────────────────────────┘
SongSneak ──▶ Media Player     Camera ◀──▶ Director's Cut ──▶ Gallery
App Shop ──installs──▶ home screen
```

---

## 5. Corrections to the earlier notes

| Earlier claim | Finding |
|---|---|
| Design on a 640×1136 canvas (16:9) | The panel in the stills is about **1.4–1.45 : 1**, much squatter. A modern phone is about 2.2 : 1, so there is roughly half again as much height to design for |
| Money in the header is unconfirmed | Confirmed in the stills, in layout B |
| Icons are uniform rounded squares | They are not; silhouettes vary by app |
| Pager style unknown | Two rings; the current one has a centre dot |
| NVZN and Cash Run are apps on this phone | The wiki lists both only for the *first* game |
| Strangers' phones show the same home screen | The wiki says they show the home screen from the *first* game |
| Header shown on the home screen | It also stays on screen inside apps |

**About the files in `references/`:** `Screenshot … 3.58.16 PM.png` and `Screenshot … 4.20.39 PM.png` are captures of an earlier web prototype, not the game, so they should not be used as design evidence. That prototype's source is not in this repository. `wd2 phone back.jpg` is a themed home screen on a real Android phone. It uses the heart bar for battery level, which is a good idea.

---

## 6. Platform facts that shape the plan

| Fact | Consequence |
|---|---|
| Any app with a home-screen activity can ask to be the default launcher ([Android roles][roles]) | A launcher needs no root and no custom OS |
| Gestures and recent apps stay under the preinstalled launcher's control. Pixel, Nothing and AOSP-based systems behave best; Samsung, Xiaomi and OnePlus/Oppo may have major issues ([Lawnchair][lawn], [Niagara][niagara]) | Transitions will be imperfect. Test on the real target phone first |
| On Android 15+, the default launcher is granted `RECEIVE_SENSITIVE_NOTIFICATIONS` ([AOSP role definition][rolesxml]) | With notification access we could see one-time codes that other apps can't. Needs strict handling |
| Play restricts `QUERY_ALL_PACKAGES`, and its listed permitted uses don't include launchers ([policy][qap]) | List launchable apps through the launcher API and a narrow query instead |
| SMS and call-log permissions are limited to default SMS, phone or assistant apps ([policy][sms]) | Hand calls and texts to the user's existing apps |
| Apps targeting Android 17 need a runtime permission for local network access ([Android 17][b17]) | Relay and network view need a clear prompt |
| Android 17 tightens background audio ([Android 17][b17]) | Deck must run playback in a proper foreground service |
| New Play apps must target Android 16, API 36 ([requirement][target]) | Target 36, prepare for 37 |
| Developer verification began 30 September 2026 in four countries and goes global in 2027. Free limited accounts cover up to 50 devices; ADB installs are unaffected ([verification][dv]) | Personal use stays free. Public release needs a verified account |
| AOSP needs about 400 GB of disk, 64 GB of RAM and Linux; macOS isn't supported ([requirements][aosp]) | A custom OS cannot be built on this Mac (18 GB RAM, about 41 GB free) |
| Samsung removed bootloader unlocking with One UI 8 ([Android Authority][samsung]) | A custom OS would realistically mean a Pixel |

---

## 7. Still unknown

1. **Animation timing.** Needs gameplay video, stepped frame by frame.
2. **Full internal screens** for Car On Demand, Driver SF, Media Player, SongSneak and the Research tree. I found descriptions but no clear stills. The Prima guide has them behind a sign-in, and the Game UI Database blocked access.
3. **Designer portfolios** cited in the earlier notes (Karpazis, Albu). I could not find or confirm them by search.
4. **Lyft's current API terms** and **ACRCloud pricing**.

None of these block the plan, because the product uses its own designs.

---

## Sources

**Game:** Watch Dogs Wiki: [Smartphone](https://watchdogs.fandom.com/wiki/Smartphone), [App Shop](https://watchdogs.fandom.com/wiki/App_Shop), [DedSec App](https://watchdogs.fandom.com/wiki/DedSec_App), [ScoutX](https://watchdogs.fandom.com/wiki/ScoutX), [Driver SF](https://watchdogs.fandom.com/wiki/Driver_SF), [Car On Demand](https://watchdogs.fandom.com/wiki/Car_On_Demand), [SongSneak](https://watchdogs.fandom.com/wiki/SongSneak), [Director's Cut](https://watchdogs.fandom.com/wiki/Director%27s_Cut), [Skills Tree](https://watchdogs.fandom.com/wiki/Skills_Tree), [Followers](https://watchdogs.fandom.com/wiki/Followers), [Profiler](https://watchdogs.fandom.com/wiki/Profiler). Also [Gamesplanet interview](https://medium.com/@cvandebroek/gamesplanet-interview-ubisoft-montreal-answers-questions-about-watch-dogs-2s-pc-version-and-story-66d0c39e60cb). The wiki is community-written and marks most of these pages as stubs.

**Services:** [Uber Riders introduction](https://developer.uber.com/docs/riders/introduction), [Spotify developer access](https://developer.spotify.com/blog/2026-02-06-update-on-developer-access-and-platform-security), [ShazamKit for Android](https://developer.apple.com/shazamkit/android/), [Open-Meteo terms](https://open-meteo.com/en/terms), [US National Weather Service API](https://www.weather.gov/documentation/services-web-api), [OpenFreeMap](https://openfreemap.org/), [Home Assistant API](https://developers.home-assistant.io/docs/auth_api)

[roles]: https://source.android.com/docs/core/permissions/android-roles
[rolesxml]: https://android.googlesource.com/platform/packages/modules/Permission/+/refs/heads/main/PermissionController/res/xml/roles.xml
[lawn]: https://docs.lawnchair.app/troubleshooting/gesture-navigation-issues
[niagara]: https://help.niagaralauncher.app/article/114-recent-apps-screen-issues
[qap]: https://support.google.com/googleplay/android-developer/answer/10158779
[sms]: https://support.google.com/googleplay/android-developer/answer/10208820
[b17]: https://developer.android.com/about/versions/17/behavior-changes-17
[target]: https://developer.android.com/google/play/requirements/target-sdk
[dv]: https://developer.android.com/developer-verification/guides
[aosp]: https://source.android.com/docs/setup/start/requirements
[samsung]: https://www.androidauthority.com/samsung-bootloader-unlocking-disabled-on-all-phones-3581366/
