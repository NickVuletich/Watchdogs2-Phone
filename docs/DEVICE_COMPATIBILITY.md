# Running on a repurposed phone

Researched 23 December 2026. Companion to [ARCHITECTURE_PLAN.md](ARCHITECTURE_PLAN.md).

> **This is for the later Android stage.** The project now starts on iPhone, and the Android launcher is phase 7 of the plan. Recheck phones, prices and support dates before buying. The performance goals were set for a fully native app, so phase 7 measures them again with Flutter.

**Assumption throughout: no root, no unlocked bootloader, no custom ROM.** Nothing has been tested on a phone yet. Items marked † are general Android knowledge that I have not confirmed in documentation; the start of phase 7 checks them.

---

## 1. Short answer

- **It works without root.** Android's own "device owner" setting, applied once over USB, gives our app control that normal apps lack.
- **Supported phones:** Android 11 or newer, 4 GB of RAM or more, 64-bit, with Google Play services optional. Android 11 and up covers about 88% of active phones ([October 2026 figures][dist]).
- **Best phone to buy:** Pixel 8a. **Best use of a phone already in a drawer:** any Pixel from the 3a onward, if its battery is healthy.
- **The battery matters more than the processor.** Old batteries swell, and three popular older Pixels have had official battery programmes.

---

## 2. Control levels

| | Companion | Home | **Dedicated** | Locked |
|---|---|---|---|---|
| Set up by | Installing | Choosing it as home app | One USB command on a phone with no accounts | Same, plus a list of allowed apps |
| Opens at power-on | No | Yes | Yes, and can't be switched away by accident | Yes |
| Turn Wi-Fi and Bluetooth on or off | Opens system panel | Opens system panel | **Directly** | Directly |
| Block the system notification shade | No | No | Yes, replaced by ours | Yes |
| Skip the lock screen | – | If you turn it off yourself | Yes, if no PIN is set | Yes |
| Other apps | All | All | All | Only the ones you list |
| Good for | Trying it | Your daily phone | **A repurposed phone** | A prop, exhibit or child's phone |

**Dedicated is the target.** Google recommends Locked over simply blocking the status bar, but Locked limits notification actions and only runs apps on a list, so it's a poor fit for a phone you actually use. If blocking the shade proves unreliable in testing, we leave the system shade on.

### What device owner does and doesn't give
- **Gives:** direct Wi-Fi and Bluetooth switching, which Android has removed for ordinary apps ([Wi-Fi][wifi], [Bluetooth][bt]); a fixed home app; location on/off; update timing; reboot.
- **Doesn't give:** silent access to camera, microphone, location or motion data. From Android 12 these are restricted even for device owners ([reference][dpm]), so the user approves them once.
- **Doesn't give:** a restyled lock screen, shade or recent-apps screen. We can block or replace some of these, not redesign them.

### Setup
1. Back up the phone, **remove its Google account**, then factory reset it. A reset isn't strictly required, but it's the cleanest way to have no accounts. Removing the account first avoids the anti-theft lock†.
2. Skip adding any account. Android refuses device owner if one exists.
3. Turn on USB debugging, install the app, and run one command from a computer.
4. Approve camera, location, nearby devices and notification access when asked.
5. Add accounts afterwards if you want them.

**Known trouble:** some Samsung phones report a hidden account even after a reset, and some Xiaomi phones need "MIUI optimization" turned off. Both come from user and vendor reports, not from Google.

### Getting out again
A home screen that crashes with the shade blocked could leave a phone unusable, so these are required from the first build:
- "Release this phone" in Settings undoes everything.
- After three crashes in five minutes, the app restores the shade and opens a plain, safe launcher.
- USB debugging stays available as a last resort. A factory reset always works.

---

## 3. Which phones

### Recommended

| Phone | Android | Updates end | RAM | For | Watch out for |
|---|---|---|---|---|---|
| **Pixel 8a** | 14 → 17 now | May 2031 | 8 GB | **Best to buy** | Costs the most here; seen at about $190–340 refurbished |
| **Pixel 7a** | 13 → 17 now | May 2028 | 8 GB | Best value | Some batteries swell. Google's free repair lasts 3 years from original purchase, so many have expired |
| **Galaxy XCover6 Pro** | 12 → 16, final | About August 2027 | 6 GB | **Best for heavy use**: removable battery, microSD, two programmable keys | Samsung gesture and background quirks; LCD, not OLED; large |

### Works, with limits

| Phone | Last Android | Patched? | RAM | Notes |
|---|---|---|---|---|
| Pixel 6a | 17 now | Until July 2027 | 6 GB | Some units got an update that reduces battery capacity to lower an overheating risk |
| Pixel 5a | 14 | No | 6 GB | Large battery, headphone jack |
| Pixel 4a | 13 | No | 6 GB | Small and light, headphone jack. Some units had battery capacity cut |
| **Pixel 3a** | 12L | No | 4 GB | **Our slowest supported phone.** If it's smooth here, it's smooth anywhere |
| Fairphone 4 / 5 | 15 | Check | 6–8 GB | Built to be repaired, microSD; mostly sold in Europe |
| Galaxy A54 | Check | Yes, as of December 2026 | – | Common and cheap; Samsung quirks apply |
| Motorola, Nokia, Sony | 11+ | Varies | 4 GB+ | Likely fine; test each |

### Avoid

| Phone | Why |
|---|---|
| Xiaomi, Redmi, Poco | Can block gestures for other launchers, and stop background apps by default |
| Android Go or under 4 GB RAM | On Android 10 and older, low-memory phones can't use notification access at all; later ones will struggle |
| Android 10 or older | Below our minimum |
| Phones locked to a carrier or an employer | Setup may be blocked |
| Anything with a bulging back or lifting screen | **Fire risk. Don't charge it** |

Prices are from single search results and change quickly. Specs are from Wikipedia; Pixel dates combine Google's update policy with each phone's release date.

### Check before you commit
1. Battery: flat back, no lifting screen, holds a charge.
2. Settings → About: Android 11 or newer.
3. Settings → Accounts: every account can be removed.
4. GPS gets a fix outdoors; both cameras focus; Bluetooth pairs.
5. If you want calls: enter the IMEI in your carrier's checker. Carriers block some older or imported phones from calling, and AT&T is reported to be the strictest.

---

## 4. Hardware access

"Dedicated" means device owner mode.

| Hardware | What works | Used by | Limits |
|---|---|---|---|
| **Camera** | Full preview, photo, video, flash, live filters | Cam, Lens, Scout | Only while the app is open. Extra lenses vary by phone |
| **GPS** | Position with no internet; satellite view; heading | Atlas, Scout, Wheels, Scope | First fix is slow offline. Indoors is poor. Background use needs a separate approval |
| **Bluetooth** | Scan, connect to low-energy devices, know when your car or headphones connect. **Dedicated:** on/off | Relay, Wheels, Scope | On Android 11, scanning also needs location permission. Android 12+ has a separate "nearby devices" permission |
| **Wi-Fi** | List networks, show signal strength, reach devices on your own network. **Dedicated:** on/off, add networks | Scope, Mirror, Relay | 4 scans every 2 minutes. No monitor mode or raw packets without root |
| **Motion and environment** | Accelerometer, gyroscope, compass, light, proximity; steps and pressure on many phones | Scope, Atlas, Wheels, Research puzzles | Sensors differ by phone. Compass needs calibration |
| **Notifications** | Read, dismiss, open and reply. **Dedicated:** our centre replaces the shade | Rail, notification centre, Deck | User turns it on once. Contents need careful handling (plan, section 10) |
| **NFC** | Read and write tags | Keys, Relay scenes | Not on every phone |
| **Vibration, flash, speaker** | Yes | Everywhere | Vibration quality varies |
| **Calls and texts** | Through the phone's own apps | Crew | No replacement phone app |

Every feature checks its hardware at first start. If something is missing, the feature hides or offers an alternative, and Depot explains why.

### New app: Scope
Your request for working sensors deserves its own app rather than being spread around. **Scope** is a live instrument panel: compass, satellites, pressure, motion, light, magnetic field, Wi-Fi strength and Bluetooth activity. It is fully offline, looks the part, and doubles as our hardware test tool.

**Limit:** it shows *how much* Bluetooth activity is nearby and names only your own paired devices. It doesn't log other people's devices, since that would be tracking.

---

## 5. Offline behaviour

**Rule: the phone is offline by default, and the internet is a bonus.**

| Feature | Offline | Needs internet for |
|---|---|---|
| Home, Ops, Research, Breaker, Guide, Depot | Fully | – |
| Scope, Cam, Roll, Lens | Fully | – |
| Atlas | Downloaded region: map, search, pins, distance and direction | Downloading a region |
| Scout | Downloaded landmarks, check-ins, feed | New regions |
| Turn-by-turn directions | Handed to an offline map app such as Organic Maps or OsmAnd† | – |
| Weather | Last forecast with its age shown, plus pressure trend where there's a sensor | A new forecast |
| Deck | Local music and podcasts | Radio |
| Earshot | Records a short clip, identifies it later, then deletes it | Identification |
| Relay | Works on home Wi-Fi with no internet | – |
| Mirror | Permission audit | Leaked-password check |

### Region packs
One file per region, holding map tiles, landmarks and a search index. [MapLibre reads PMTiles files from phone storage][pmtiles], and tools exist to cut a region out of the world map. Packs can be copied over USB, so a phone that never goes online still works. **File size is unknown until we cut your area in phase 0.** Each extra level of map detail roughly doubles it.

### Place alerts without a network
Android's place alerts need Google Play services, work best at 100–150 metres or more, and are weaker without Wi-Fi ([docs][geo]). They also need setting up again after a reboot. So while an operation is tracked, **we watch GPS ourselves** with a visible notification, and use Android's alerts only as a battery-saving extra.

---

## 6. Performance on older hardware

**Test phone: Pixel 3a (Snapdragon 670, 4 GB, 2019).** These are goals, not measurements.

| | Pixel 3a goal | Pixel 7a or 8a goal |
|---|---|---|
| Return to home, already loaded | 400 ms | 200 ms |
| Home ready after a restart of the app | 1.5 s | 0.8 s |
| Scrolling | 60 frames a second | 90 where the screen allows |
| Memory used by Home | Under 150 MB | Under 200 MB |
| Background battery use | Under 2% a day | Under 2% a day |
| Install size, no region packs | Under 60 MB | Same |

### Three visual levels, chosen automatically

| Level | When | Halftone and glitch effects |
|---|---|---|
| **Full** | Any supported version with a fast enough GPU | Live shaders, drawn by Flutter |
| **Standard** | A mid-range GPU | Pre-made textures and simple blends |
| **Lite** | Slow, hot or low battery | Still artwork, short fades |

The design has to look finished at Standard. Full is an extra.

### Rules
- Nothing animates while the screen is idle. On OLED screens, the dark design also saves power.
- Only the open app is kept in memory; the others release theirs.
- Maps use the OpenGL version on older phones. MapLibre's own release notes list several Vulkan workarounds, including for the Adreno 600 series that these phones use.
- Drop a visual level when the phone reports it's getting hot.
- A small native Kotlin home starts first. If Flutter can't hit the home screen goal on the Pixel 3a, the native home becomes the full home screen.

---

## 7. Living with an old phone

**Battery.** Cap charging at 80% where the phone supports it; Google offers this on the [Pixel 6a and later][bat]. On older phones, use a timer or smart plug, and never leave an old phone charging unattended all day. Replace a tired battery before starting.

**Security.** The Pixel 3a, 4a and 5a no longer get security updates. That's fine for an offline gadget. Don't use one for banking or your main accounts, and don't store smart-lock access on it.

**Background limits.** [Don't Kill My App][dkma] finds Pixels least likely to interfere with background apps, and ranks Xiaomi second worst and Samsung fourth worst. A status page in Settings shows what the phone has blocked and how to fix it.

**Updates.** Over USB, or from a file. A USB install isn't affected by Google's new developer verification.

---

## 8. Suggested test set

| Role | Phone | Proves |
|---|---|---|
| Main | Whatever you'll really use, ideally Pixel 7a or 8a | Daily life |
| Slowest | Pixel 3a or 4a | Speed, Android 12–13, Standard visuals |
| Difficult | Any recent Samsung | Setup, gestures, background limits |

One phone is enough to start. The other two matter before calling it "compatible" with anything else.

---

## Sources

[Android version shares][dist] · [Wi-Fi control][wifi] · [Bluetooth control][bt] · [Device owner reference][dpm] · [Locked mode](https://developer.android.com/work/dpc/dedicated-devices/lock-task-mode) · [Setup command](https://developer.android.com/work/dpc/dedicated-devices/cookbook) · [Wi-Fi scan limits](https://developer.android.com/develop/connectivity/wifi/wifi-scan) · [Bluetooth permissions](https://developer.android.com/develop/connectivity/bluetooth/bt-permissions) · [Notification access](https://developer.android.com/reference/android/service/notification/NotificationListenerService) · [Shader support](https://developer.android.com/develop/ui/views/graphics/agsl) · [Place alerts][geo] · [Offline maps][pmtiles] · [Pixel update policy](https://support.google.com/pixelphone/answer/4457705) · [Pixel 4a battery programme](https://support.google.com/pixelphone/answer/15701861) · [Pixel 6a battery programme](https://support.google.com/pixelphone/answer/16340779) · [Pixel 7a repair programme](https://support.google.com/pixelphone/answer/16043453) · [XCover6 Pro updates](https://www.sammobile.com/?p=16671597) · [XCover6 Pro launch](https://news.samsung.com/global/secure-durable-and-built-for-the-modern-enterprise-meet-the-new-galaxy-xcover6-pro) · [Pixel 8a price](https://www.androidauthority.com/refurbished-pixel-8a-only-cheap-pixel-id-buy-2026-3654569/)

[dist]: https://androidauthority.com/android-distribution-numbers-october-2026-3729798
[wifi]: https://developer.android.com/reference/android/net/wifi/WifiManager
[bt]: https://developer.android.com/reference/android/bluetooth/BluetoothAdapter
[dpm]: https://developer.android.com/reference/android/app/admin/DevicePolicyManager
[pmtiles]: https://maplibre.org/maplibre-native/android/examples/data/PMTiles/
[geo]: https://developer.android.com/develop/sensors-and-location/location/geofencing
[bat]: https://support.google.com/pixelphone/answer/6090612
[dkma]: https://dontkillmyapp.com/
