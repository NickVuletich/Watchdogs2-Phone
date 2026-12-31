# Asset inventory

Checked 24 December 2026. Rule for this project: a supplied asset is used before anything is drawn. If one is missing, it is listed here. Since v0.2 the owner has asked for original artwork where nothing was supplied: vehicles, portraits, places, posters and covers. An app without an icon does not go on the home screen.

## Supplied files

| File in `references/` | Size | Transparent | Content | Used in the app |
|---|---|---|---|---|
| `main-assets/wd2_phone_back.png` | 941 x 1672 | no | Background: figure with teal beams on black | Yes, byte for byte, as `app/assets/backgrounds/home.png` |
| `main-assets/wd2_icons_ph.png` | 1448 x 1086 | no, flat dark grey behind | Sheet with 12 app icons | Yes, all 12 (below) |
| `in-game-references/wd2_icons.png` | 1103 x 1426 | no, near white behind | Sheet with a second drawing of most icons, plus Gallery and a skull tile | Gallery only, because the main sheet has none |
| `in-game-references/wd2 phone back.jpg` | 1080 x 2340 | no | Same background, compressed | No, the PNG is better |
| `in-game-references/home-screen-01.jpg` to `-03.jpg`, `image-1789052551782.jpg` | 1280 x 717, 984 x 554, 984 x 554, 900 x 1260 | no | Pictures of the original home screen | Direction only |
| `in-game-references/Screenshot … 11.38.24` to `11.39.19`, `3.58.16`, `3.58.21`, `4.00.07` to `4.00.21` | small | no | Close-ups of single icons | No, lower resolution than the sheets |
| `in-game-references/Screenshot … 4.20.39 PM.png` | 862 x 1470 | no | Earlier prototype with these assets | Direction: this is the layout the home screen follows |

The originals are unchanged. `app/tools/cut_icons.py` makes every icon file from them and can be run again.

## Icons and their apps

All 13 apps on the phone have a supplied icon, and no icon is used twice. The six apps that are [set aside](NEW_APPS.md) have one drawn here. The original names are confirmed by the labels in `home-screen-01.jpg` to `-03.jpg`.

| Icon | Original app | App here | File in `app/assets/icons/` |
|---|---|---|---|
| Street map with arrow | Nudle Maps | Maps | `map.png` |
| Eyeball | DedSec App | Operations | `eye.png` |
| Skull key | ./Research | Research | `key.png` |
| Segmented ring | Car On Demand | Car Delivery | `ring.png` |
| Navy diamond with a D | Driver SF | Driver | `arrow.png` |
| Phone on orange | App Shop | App Shop | `phone.png` |
| Music diamond | Media Player | Music | `notes.png` |
| Camera | Camera | Camera | `camera.png` |
| Stacked photos | Gallery | Gallery | `gallery.png` |
| Pin with X | ScoutX | Photo Scout | `pin.png` |
| Bulb | Know-It-All | Guide | `bulb.png` |
| Contact cards | Contacts, also Multiplayer | Contacts | `cards.png` |
| Gears | Game Options | Settings | `gears.png` |

### Six icons drawn for version 0.3

The apps below fill categories that were left out before. No icon was supplied for them, so `app/tools/make_new_icons.py` draws original ones in the style of the supplied sheet. A supplied icon with the same file name replaces them.

| Icon | Closest original category | App here | File in `app/assets/icons/` |
|---|---|---|---|
| Clapperboard | Director tools | Director | `film.png` |
| Red and blue corner with lightning | Multiplayer, leaderboards | Rivals | `rivals.png` |
| Green badge with a tick | Challenges | Challenges | `tasks.png` |
| Alarm clock | Alarm clock | Clock | `clock.png` |
| Creature with one eye | Augmented reality games | Phantoms | `ghosts.png` |
| Runner on a warning sign | Collection and traversal | Street Run | `dash.png` |

The skull tile on the second sheet is another icon of the DedSec App. It is not used, because the main sheet has the eyeball.

## What was done to the icons

- Cut out at their original size. Nothing was enlarged, stretched or recoloured.
- The sheets have no transparency, so the flat colour behind each icon was removed and the edges were made see-through.
- Each icon sits in the middle of a square canvas, so wide and tall shapes keep their proportions next to each other.
- The eyeball had a red "5" painted on its corner. The app shows a live number there, so the corner was rebuilt by mirroring the tile's own left corner. This is the only repaired spot.
- The skull key's outline was rough on the sheet and was smoothed.

## Artwork made for this project

All of it was made here on 24 December 2026, from 3D models written as code. No photographs, game pictures or work by other people went into it. The scripts are in `app/tools/render/`, the results in `app/assets/art/` (20 MB).

| Folder | Content | Made by |
|---|---|---|
| `cars/` | 9 fictional vehicles, 19 angles each, for turning them by hand. 11 MB | `cars.metal`, `cars.sh`, `finish.py` |
| `people/` | 24 portraits: crew, passengers, people in the feed, and you | `heads.metal`, `heads.sh`, `finish.py` |
| `places/` | 29 scenes: 24 landmarks and 5 story sites. Drawings, not photographs, and simplified | `places.metal`, `places.sh`, `finish.py` |
| `jobs/` | 15 posters for Operations, printed from the scenes above | `finish.py` |
| `covers/` | 6 covers for the bundled albums, artists and songs | `finish.py` |
| `guide/` | 5 covers for lessons and the first page | `finish.py` |
| `screens/` | 40 pictures of Halftone's own apps, for App Shop | `screens.py`. Make them again after changing an app |

`render.swift` runs the models on the Mac's graphics chip, and `trace.metal` holds the shared light and materials. The diagrams in Guide, the home plan and the instruments in Sensors are drawn in code.

Added for version 0.3, also made here: six tones for Clock in `app/assets/tones/`, the six icons above, and the stickers in Awards, 24 of them in use, which are drawn in code.

## Missing

| Missing | What the phone shows meanwhile |
|---|---|
| Icon for SongSneak, here Song Finder. No supplied file has one | Song Finder is not on the home screen. It opens from the top of Music |
| Weather pictures | Standard weather symbols, text and numbers |
| Covers for your own songs that have none | A cover made from the title. Covers inside your own files are shown |
| Portraits of your own contacts | Their initials on a pattern |
| Icon for the phone's own home screen (the app icon in iOS) | The earlier drawn icon with two dots. Not changed |
| A test picture for Camera where there is no camera, as in the simulator | A picture from `places/`, marked "Simulated camera". Never shown on a phone with a camera |
| A font | Archivo and Departure Mono, both free to use |

Small symbols such as arrows, the battery and the close button are standard interface symbols, not artwork.

## Rights

The file names and pictures come from Watch Dogs 2. The owner of this project says they are authorized to use them. Check that this covers publishing before the repository or the app is made public.
