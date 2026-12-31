# Framework evaluation

Researched 23 December 2026. Companion to [ARCHITECTURE_PLAN.md](ARCHITECTURE_PLAN.md).

**Question:** what should this be built in, if it starts on your iPhone and may later become an Android phone's whole interface?

Items marked † are general platform knowledge that I haven't confirmed in documentation. No framework was installed or benchmarked here; phase 0 does that.

---

## 1. Answer

**Flutter for the interface and apps, with small native parts in Swift and Kotlin.**

- It draws every pixel itself, so a custom interface looks and moves the same on both systems.
- One set of visual effects should cover your iPhone and Android phones back to version 11.
- Its ready-made packages cover most of the hardware on both systems.

**The runner-up is close: Compose Multiplatform**, a form of native development that shares Kotlin code across both systems. If Android were first, I'd choose it. Section 6 says what would change my mind.

This reverses the plan's earlier rejection of Flutter. That draft was Android-only, where sharing code had little value.

---

## 2. What your iPhone allows

This matters more than the framework: **these limits are the same whichever one we pick.**

### Can we install it for free? Yes
| Rule for free Apple accounts | Effect |
|---|---|
| The install expires after **7 days** | Reconnect and reinstall weekly. Data should survive if we install over the top† |
| 3 of these apps per phone, 3 devices | Fine: we ship **one** app, not one per module |
| 10 app identifiers, each lasting 7 days | Pick one identifier and keep it. A widget uses a second |
| No TestFlight or App Store | Personal testing only |

Source: [Apple's membership comparison][memb]. The [paid programme][fee] is US$99 a year and lifts them.

### Do this first
**Your Mac needs Xcode 27.** It has Xcode 26.6, and your iPhone 15 Pro Max was on iOS 27.0.1 when it last connected in October. Apple's support engineers say Xcode [doesn't support running apps on a later major iOS version][xc26]. Your macOS (26.6.2) is new enough for [Xcode 27][xcode]. Free space is about 40 GB, so check the download size first.

Developer Mode is already on and the phone is already paired.

### What the app can use

| | On your iPhone, free account | On a dedicated Android phone |
|---|---|---|
| Camera, live filters | ✅ Plus LiDAR | ✅ |
| GPS, including in the background | ✅ | ✅ |
| Motion, compass, pressure | ✅ | ✅ Varies by phone |
| Light sensor | ❌ Not offered to apps† | ✅ |
| Bluetooth devices | ✅ | ✅ |
| Turn Wi-Fi or Bluetooth on and off | ❌ | ✅ Dedicated mode |
| List nearby Wi-Fi networks | ❌ [No API exists][wifi] | ✅ Limited rate |
| Current Wi-Fi network's name | ❌ Paid account | ✅ |
| Reach devices on your own network | ✅ After a prompt | ✅ After a prompt |
| Our own notifications | ✅ | ✅ |
| **Other apps' notifications** | ❌ † | ✅ |
| **Replace the home screen** | ❌ | ✅ |
| Start at power-on | ❌ | ✅ |
| Smart home | ✅ HomeKit | ✅ Home Assistant |
| Health and activity | ✅ HealthKit | ✅ Health Connect |
| Contacts | ✅ | ✅ |
| NFC tags | ❌ Paid account | ✅ |
| Push from a server, iCloud, Apple weather | ❌ Paid account | Not needed |
| Live Activity (Lock Screen, Dynamic Island) | ✅ Updated by the app itself | – |

The free and paid entries come from [Apple's capability table][caps].

### What this means
On iPhone the product is **a phone inside your phone**: a full-screen world you open, not one that replaces iOS. Two things make it feel closer to the real thing:
- **Guided Access**, built into iOS, locks the phone to one app. That gives you a convincing prop mode with no extra work†.
- The iPhone 15 Pro's **Action button** can open it through a shortcut†.

---

## 3. The candidates

| | Flutter | React Native | Native, twice | Native, shared (Compose Multiplatform) |
|---|---|---|---|---|
| Language | Dart | TypeScript | Swift and Kotlin | Kotlin |
| Draws its own interface | Yes | No, uses system views; Skia add-on for custom drawing | SwiftUI and Compose | Yes |
| Current state | 3.50, four stable releases in 2026 | 0.89, December 2026 | Current | Stable on iOS since May 2025 |

### Against your priorities

| Priority | Flutter | React Native | Native, twice | Compose Multiplatform |
|---|---|---|---|---|
| **Highly custom interface** | **Best.** Everything is drawn, nothing to fight | Good, but heavy custom work moves into the Skia add-on | Best | Very good |
| **Smooth animation** | **Very good** | Good with Reanimated | **Best** | Very good |
| **Same effects everywhere** | **Best.** One shader language; works through Metal, Vulkan and OpenGL | Good, through Skia | Written twice | Weaker: live shaders on Android need version 13 |
| **Modular apps** | Very good | Very good | Very good | **Best**, strict module rules |
| **Real device features** | Very good, plus our own Swift and Kotlin | Very good | **Best** | Good; more iOS code by hand |
| **Works on a free account** | Yes | Yes | Yes | Yes |
| **Becoming an Android launcher** | Good, needs a native shell | Weakest | **Best** | **Best** |
| **Light on old phones** | Medium | Weakest | **Best** | **Best** |
| **Effort for one person** | **Low** | Low | About double | Medium |

These ratings are my judgement from the evidence below, not measurements.

---

## 4. Evidence

- **Flutter graphics.** Its renderer is the only one on iOS and the default on Android 10 and newer, [falling back to OpenGL][imp] where needed. [Custom shaders][shad] work on both of its renderers, with one exception: effects applied to whole screens need the newer renderer.
- **Flutter on iOS 27.** Version 3.50 was the [first stable release after iOS 27][f350] and fixed launch problems on newly upgraded iPhones.
- **React Native start-up on older Android.** One team built the same app twice and [timed the first frame][swm]:

| | Compose Multiplatform | React Native |
|---|---|---|
| Pixel 7 | 158 ms | 410 ms |
| Huawei P40 Lite, a slower phone | 221 ms | 838 ms |
| iPhone 16 | about 820 ms | about 850 ms |

  A home screen can restart at any time, so the Android gap matters. The team specialises in React Native, so it had no reason to favour the other side.
- **Compose on Android versions.** Android's own live shaders [need Android 13][agsl], which leaves out the Pixel 3a.
- **Flutter as an Android launcher.** Several small open-source launchers exist, so it's possible. I found no solid data on memory use or on hosting other apps' widgets. **This is the biggest unknown.**
- **Flutter memory.** One small test put a Flutter app at about 120–130 MB on Android. Treat it as a hint only.

---

## 5. Why not the others

- **React Native:** excellent for apps made of standard screens. Ours has almost none, so most of it would live inside an add-on. It's also the slowest to start on old Android phones.
- **Native, twice:** the best result on each system, but every screen, animation and app gets built and maintained twice.
- **Compose Multiplatform:** the best route to an Android launcher. It loses because the first year of this project happens on an iPhone, where it has fewer ready-made packages and we'd write more Swift ourselves.

---

## 6. Risks, and what would change the answer

| Risk | Protection |
|---|---|
| Flutter is too heavy as a home screen on a 4 GB phone | On Android, a **small native Kotlin home** starts first and can run alone. Flutter loads behind it |
| Android quietly stops working while we focus on iPhone | Every milestone must also build and run in an Android emulator on your Mac |
| A package is abandoned or changes its licence | Each sits behind our own interface, so it can be swapped |
| Hosting other apps' widgets works badly | Widgets live only in the native Kotlin home, or are dropped |

**I'd switch to Compose Multiplatform if** the phase 0 test shows Flutter can't return home quickly in an emulator and on a borrowed or cheap Android phone, **or** if you decide the Android launcher matters more than the iPhone version. The time to switch is before phase 2. Artwork, rules, content and data formats would carry over; the screens wouldn't.

---

## 7. Chosen parts

All are open source under permissive licences and support both systems.

| Job | Package | Licence |
|---|---|---|
| Shared state | Riverpod | MIT |
| Database | Drift (SQLite) | MIT |
| Screens and links | go_router | BSD |
| Swift and Kotlin bridge | Pigeon | BSD |
| Offline maps | MapLibre for Flutter | BSD |
| Camera | camera | BSD |
| Location | geolocator | MIT |
| Motion sensors | sensors_plus | BSD |
| Bluetooth | universal_ble | BSD |
| Notifications | flutter_local_notifications | BSD |
| Secrets | flutter_secure_storage | BSD |
| Audio | just_audio | MIT and Apache |
| Health | health | MIT |
| Breaker game | Flame | MIT |

**Avoid `flutter_blue_plus`.** It's the best-known Bluetooth package, but for-profit use needs a paid licence.

**Maps need an early test.** The official MapLibre package lists support for the offline map format we want, but it was rebuilt recently and is still at version 0.5.

---

## 8. Practical notes for iPhone testing

- **Flutter's debug version won't open from the home screen.** It only starts from the Mac. For everyday use we install a *profile* or *release* version, which runs without a cable.
- Frame rates only mean something in those versions, on the real phone. The simulator is for layout.
- Your phone's screen runs at up to 120 Hz, so that's the target there and 60 on old Androids.
- Weekly reinstall: one script, phone connected by cable or on the same Wi-Fi.

[memb]: https://developer.apple.com/support/compare-memberships/
[fee]: https://developer.apple.com/support/enrollment/
[caps]: https://developer.apple.com/help/account/reference/supported-capabilities-ios/
[xcode]: https://developer.apple.com/support/xcode/
[xc26]: https://developer.apple.com/forums/thread/836048
[wifi]: https://developer.apple.com/documentation/technotes/tn3111-ios-wifi-api-overview
[imp]: https://docs.flutter.dev/perf/impeller
[shad]: https://docs.flutter.dev/ui/design/graphics/fragment-shaders
[f350]: https://flutter.dev/blog/whats-new-in-flutter-3-50
[swm]: https://swmansion.com/blog/we-built-the-same-app-in-kmp-and-react-native-here-s-what-we-found/
[agsl]: https://developer.android.com/develop/ui/views/graphics/agsl
