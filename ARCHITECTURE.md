# Architecture

The app is one Flutter package in [app/](app/). It targets iPhone first. macOS is a preview, and Android builds from the same code later.

## Layers

| Folder | What it holds | May import |
| --- | --- | --- |
| `lib/core/content` | The fiction and the catalogue: jobs, abilities, people, places, vehicles, lessons | core |
| `lib/core/model` | Events, the world, and the rules. No clock, disk or network | core |
| `lib/core/data` | The SQLite database (drift) | core |
| `lib/core/services` | Everything that touches the outside: position, audio, photos, network, alerts | core, design |
| `lib/design` | The design system: type, colours, one look for each app, widgets, pictures, photo filters, the city map | core, design |
| `lib/apps/<id>` | One folder for each app | core, design, itself |
| `lib/shell` | Home screen, drawer, rails, alerts, router, introduction | everything |

`test/boundaries_test.dart` reads the source and fails when an app imports another app, when core imports an app, or when a simulated app touches anything that can open a connection.

## How the simulation works

Nothing changes the simulated world directly. Everything that happens is an event.

1. An app calls an action in `core/services/actions.dart`, such as `game.trace(entity, 'link')`. The action checks the rules and returns a reason when it is refused.
2. It creates a `Draft` with what happened, what it cost and what it pays.
3. `Game.perform` saves the event, then `World.apply` changes the numbers in memory.
4. `consequences()` looks at the new world and returns what follows: a finished job, a level, an award. These drafts have fixed ids, so nothing is ever paid twice, even after a crash.

At launch the world is rebuilt by replaying every event. Rewards are stored inside the events, so changing the balance later does not change the past.

Time-based values (cycles, heat, deliveries, likes, comments) are calculated from the clock and the last event. They stay right while the app is closed and need no background work.

Things that are not events, such as photos, pins, playlists and preferences, are documents: `ref.watch(docsProvider('pins'))`.

## How apps connect

Apps never call each other. They have three ways:

- **The world.** Operations links a node, Research shows more botnet capacity, and Maps marks the target as linked. None of them knows the others.
- **Links.** `context.push('/app/roll/<photo>')`. An app that is missing or paused opens its page in App Shop.
- **Shared documents and services**, such as the passenger ride that Driver runs and Maps shows.

Examples of the loops:

- A job pays research points, research opens an action on targets, and the next job asks for it.
- A photo near a landmark with a filter finishes a challenge in Photo Scout, which pays signal and scrip.
- A delivery bought in Car Delivery drives along real streets in Maps and raises an alert on arrival. Your vehicle then decides how fast you travel.
- The vehicle you ride is the one Driver uses, if it has a second seat.
- Posts bring reach. Fictional people comment on them, and post about what you did elsewhere.

## The network

`core/services/net.dart` is the only file that opens connections. It holds the list of allowed services, refuses everything else, and logs every request for Settings > Privacy. A Home Assistant server is added to the list when the user types its address.

## The design system

Each app is its own brand inside one frame. The shell never changes: rails, back, home, alerts, search.

- **`look.dart`** holds one `Look` for each app: ground, surfaces, line, text, accent, width and weight of the type, corner radius, slant, and the style of its tabs. Widgets read it with `Look.of(context)`, so the same `InkButton` is a rounded pill in Music and a slanted plate in Car Delivery.
- **Type** is Archivo in all its widths, and Departure Mono for system numbers. Sizes come from `title`, `body`, `strong` and `small` of the look.
- **`pictures.dart`** finds the artwork: `Art.car`, `Art.person`, `Art.place`, `Art.job`, `Art.cover`, `Art.guide`, `Art.screen`. `Portrait` draws a face, or initials on a pattern when there is none.
- **`widgets.dart`** holds the shared controls: `Press` for anything drawn that can be pressed, hold to confirm, tabs, switch, sheet, facts, empty states.
- **What only one app needs stays in that app**, such as the turntable in Car Delivery, sleeves in Music and lesson diagrams in Guide.

`tool/stage.dart` opens the real app on a test save of its own and follows commands from a file, for looking at screens in a simulator. It is not part of the released app.

## The map

`design/city_map.dart` draws `assets/map/sf.pmtiles` with MapLibre in our own style, fully offline. It does not zoom out further than the whole city, and past the edge of the file the sea goes on. Every route is fitted into the part of the screen that no panel covers. `core/services/routes.dart` finds routes on `roads.bin`, a street graph built by `tools/make_roads.py`. `CityMap.plain` switches to a map drawn in Dart from the same graph. Tests use it, and the app falls back to it when the map file cannot be opened.

## Parts written for iOS

Swift code in `app/ios/Runner/`, each behind one Dart service, so an Android version can take its place:

| Swift | Dart, in `core/services/` | Does |
| --- | --- | --- |
| `Clock.swift` | `clockwork.dart` | Set aside: system alarms, or notifications |
| `Film.swift` | `filmmaker.dart` | Set aside: writes frames to a video and adds the music |
| `Nearby.swift` | `nearby.dart` | Set aside: finds and joins a second phone |
| `People.swift` | `contacts.dart` | The system's contact picker and message sheet |
| `Sound.swift` | `lockscreen.dart`, `shelf.dart` | Lock screen controls, the phone's music library |

Where a part is missing, as on the Mac, its page says so and offers what does work.

## Names, ids and pages

An app's id is stored in saved events and never changes, so some ids are older than the names: `atlas` is Maps, `ops` Operations, `wheels` Car Delivery, `depot` App Shop, `deck` Music, `cam` Camera, `roll` Gallery, `scout` Photo Scout and `crew` Contacts. Six more are set aside: `clock`, `tasks` (Challenges), `film` (Director), `rivals`, `ghosts` (Phantoms) and `dash` (Street Run). `asideApps` in `core/content/catalogue.dart` lists them, and `--dart-define=ASIDE=true` switches them on. Without it their pages are not compiled in.

Eight apps of the first build are pages now. `movedApps` in `core/content/catalogue.dart` lists them, sends old links to the new page, and lets old saves open.

| Page | Link |
| --- | --- |
| Targets, Circuits, Awards | `/app/ops/targets`, `/app/ops/circuits`, `/app/ops/awards` |
| Botnet | `/app/research/botnet` |
| City feed | `/app/scout/feed` |
| Song Finder | `/app/deck/find` |
| Privacy check, Sensors, Home control | `/app/settings/check`, `/app/settings/sensors`, `/app/settings/home` |

## Add an app

The list of apps is agreed with the owner, and `test/inventory_test.dart` holds it. Ask before adding one.

1. Add an `AppManifest` to `core/content/catalogue.dart`. Be honest in `reality`.
2. Create `lib/apps/<id>/<id>.dart`. Start with `AppPage`.
3. Add it to the switch in `lib/apps/registry.dart`.
4. Give it a `Look` in `design/look.dart`. Do not copy another app's.
5. Put its icon in `app/assets/icons/` and name it in `design/icons.dart`. Add it to `docs/ASSET_INVENTORY.md`. An app without a supplied icon does not go on the home screen: make it a page of another app, as Song Finder is in Music. Never draw a stand-in.
6. Add its routes to `test/screens_test.dart`, which checks them on a small phone, a large phone and a tablet.

It then appears in App Shop, on the home screen once installed, and in search.

## Towards the Android launcher

The shell never assumes that it is an app inside another system. What remains is Android work: a HOME intent filter, a list of installed Android apps next to our own, and lock-task mode. [docs/ARCHITECTURE_PLAN.md](docs/ARCHITECTURE_PLAN.md) section 7 has the details.
