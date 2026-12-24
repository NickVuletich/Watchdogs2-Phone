# Phase 0 results

Started 23 December 2026. Questions come from section 11 of [ARCHITECTURE_PLAN.md](ARCHITECTURE_PLAN.md). The test app is in `spikes/phase0` and is **thrown away** afterwards.

**So far: one question looks good on the Mac, one is half answered, four wait for the iPhone and one isn't started.** Nothing has run on the iPhone or in the simulator yet.

**Update, 24 December 2026:** the real app now exists in [app/](../app/), and the offline map works inside it on the Mac and in the iPhone simulator. The iPhone questions below are still open. [TODO.md](../TODO.md) has the order.

| # | Question | State | What we know |
|---|---|---|---|
| 1 | Free install that keeps its data | **Waiting for the iPhone** | The iPhone version builds without errors: 43 MB, 14 MB of it the map. Not signed or installed |
| 2 | Halftone at 120 frames a second | **Waiting for the iPhone** | The effect compiles and draws correctly on the Mac. Speed not measured |
| 3 | Offline map in our style | **Promising** | City and street views draw from one file on the Mac, labels included. The style contains no server address. Not yet seen on a phone |
| 4 | Noticing arrival with the screen locked | **Waiting for the iPhone** | The test is written. It needs a real walk |
| 5 | Region pack size and landmark coverage | **Size answered** | All of San Francisco at street detail is 14 MB and took 6 seconds to cut. Your area and landmark coverage aren't checked |
| 6 | Live camera filter at full speed | **Waiting for the iPhone** | The filter draws correctly on a moving test pattern. Not tried on a camera |
| 7 | Flutter as an Android home screen | **Not started** | Needs Android Studio and an emulator |

Also open from phase 0: the second visual direction to compare with the print shop, and a real name.

## Pictures

| Background halftone | Camera filter, on a test pattern |
|---|---|
| ![Orange and teal halftone dots](phase0/halftone.png) | ![Halftone filter over a gradient](phase0/lens.png) |

| City, from the file | Street, from the file |
|---|---|
| ![Dark map of San Francisco](phase0/map_city.png) | ![Dark street map](phase0/map_street.png) |

Map data © OpenStreetMap contributors, packaged by Protomaps.

## What we learned
- **The map package has no Intel version for the simulator.** Flutter builds for Intel and Apple chips by default, so the first build failed. Two lines in `ios/Flutter/*.xcconfig` fix it on Apple silicon Macs.
- **Flutter now keeps its standard widgets in a separate package,** `material_ui`. Older examples won't compile unchanged.
- **The map package's own offline switch exists,** so the real app can promise that maps never use the network.

## Installed on the Mac
- Flutter 3.50.4, through Homebrew, with its usage reporting turned off.
- `pmtiles` 1.31.2, through Homebrew, for cutting region files.

## Next: on your iPhone
1. Free some disk space. About 32 GB is left.
2. Install Xcode 27 from the App Store and open it once.
3. In Xcode, open Settings, then Accounts, and check that your Apple account is there.
4. Connect the iPhone by cable and unlock it.
5. Run this from the repository folder:

```bash
cd spikes/phase0 && flutter run --profile
```

The first time, iOS may ask you to trust the developer under Settings, General, VPN & Device Management.

**In the app:** open each test for about 10 seconds and note the bar at the bottom. For Arrival, press Start outdoors, lock the phone, walk more than 100 m away and come back. It records distances, times and battery level, never coordinates.
