# To do

In order. Items marked **you** need a person, a device or a decision.

## 1. First run on the iPhone

1. **You:** install Xcode 27, because Xcode 26.6 does not support iOS 27. Then follow [README.md](README.md#put-it-on-your-iphone).
2. **You:** go through the iPhone column in [PROGRESS.md](PROGRESS.md#app-inventory).
3. Fix what that finds. The likeliest places: Cam (orientation, filter speed), the space around the Dynamic Island, Deck with the screen off, and the microphone level in Earshot.
4. Measure frame times with `flutter run --profile`. The live wallpaper and the camera filters are the heaviest.

## 2. Decisions

1. **You:** the name. "Halftone" is a working title.
2. **You:** the look. The plan promised a second visual direction to compare with the print shop, and it has not been drawn.
3. **You:** a map of your own area. Settings > Storage can load one, but routing and landmarks cover San Francisco only.

## 3. Next features

1. Lock-screen controls and artwork for Deck.
2. Routing for an imported map, by building `roads.bin` for it.
3. An alert when you arrive at a real place with the screen locked. This needs background position, so phase 0 test 4 comes first.
4. More story: a second chapter after the current 15 jobs.
5. Video in Cam.
6. VoiceOver pass on a real phone. Labels exist, the reading order is untested. Moving home screen icons needs a drag, so it needs another way for VoiceOver users.
7. Full use of the width on tablets. Pages fit but do not use the space well.

## 4. Android launcher

1. **You:** Android Studio and an emulator, then the old phone.
2. HOME intent filter, the list of installed apps, notification access, lock-task mode. See [docs/ARCHITECTURE_PLAN.md](docs/ARCHITECTURE_PLAN.md) section 7.
3. Speed on older hardware. The shaders have a calm mode that stops the animation.

## Known small problems

- The map of San Francisco ends at the edge of its file. Beyond that there is only water colour.
- One-way streets are ignored, so routes suit walking better than driving.
- The Mac preview has no camera, compass or motion sensors.
