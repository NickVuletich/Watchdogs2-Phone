# To do

In order. Items marked **you** need a person, a device or a decision.

## 1. First run on the iPhone

1. **You:** install Xcode 27, because Xcode 26.6 does not support iOS 27. Then follow [README.md](README.md#put-it-on-your-iphone).
2. **You:** go through the iPhone column in [PROGRESS.md](PROGRESS.md#app-inventory).
3. Fix what that finds. The likeliest places: Camera (orientation, filter speed), the space around the Dynamic Island, Music with the screen off, changing lenses, the microphone level in Song Finder, and Call and Message in Contacts.
4. Measure frame times with `flutter run --profile`. The map and the camera filters are the heaviest.

## 2. Decisions

1. **You:** the name. "Halftone" is a working title.
2. **You:** the missing pictures in [docs/ASSET_INVENTORY.md](docs/ASSET_INVENTORY.md): the SongSneak icon and the app icon for iOS. If you have better pictures than the ones made for this project, they can replace them one by one. With its icon, Song Finder can go on the home screen.
3. **You:** a map of your own area. Settings > Storage can load one, but routing and landmarks cover San Francisco only.

## 3. The 13 apps

No new apps and no new game mechanics. An idea for one starts as a proposal: see [docs/NEW_APPS.md](docs/NEW_APPS.md#before-any-new-app).

1. Routing for an imported map, by building `roads.bin` for it.
2. More alphabets for imported maps. The bundled font files cover western European names, curly quotes and dashes. Other names stay off the map.
3. Protected songs from the phone's music library stop after the current one while the app is in the background. iOS plays these itself and wants the whole queue at once. Needs an iPhone with such songs to test.
4. VoiceOver pass on a real phone. Labels and actions exist and are tested, the reading order is not. Moving home screen icons needs a drag, so it needs another way for VoiceOver users.
5. Full use of the width on tablets. Pages fit but do not use the space well.
6. Blocked by an account: ShazamKit for Song Finder needs a [service switched on for the App ID](https://developer.apple.com/help/account/configure-app-services/shazamkit), which probably means the paid Apple program.

## 4. Android launcher

1. **You:** Android Studio and an emulator, then the old phone.
2. HOME intent filter, the list of installed apps, notification access, lock-task mode. See [docs/ARCHITECTURE_PLAN.md](docs/ARCHITECTURE_PLAN.md) section 7.
3. Speed on older hardware. Only the camera filters use a shader.

## Known small problems

- The map of San Francisco ends at the edge of its file. Beyond that there is only water colour. In the south that hides real land.
- The app pictures in App Shop are fixed files. After changing an app, make them again with `app/tools/render/screens.py`.
- Only an iPhone 17 Pro Max simulator was used. The other sizes were set inside it.
- Awards that are not earned yet are shown in grey, so a new phone has a mostly grey page.
- The six apps that are set aside add about 2 MB of tones and pictures to the download.
- One-way streets are ignored, so routes suit walking better than driving. Rides in Driver take the same routes.
- The Mac preview has no camera, compass or motion sensors.
