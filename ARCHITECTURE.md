# Architecture

The app is one Flutter package in [app/](app/). It targets iPhone first. macOS is a preview, and Android builds from the same code later.

## Layers

| Folder | What it holds | May import |
| --- | --- | --- |
| `lib/core/content` | The fiction and the catalogue: jobs, abilities, people, places, vehicles, lessons | core |
| `lib/core/model` | Events, the world, and the rules. No clock, disk or network | core |
| `lib/core/data` | The SQLite database (drift) | core |
| `lib/core/services` | Everything that touches the outside: position, audio, photos, network, alerts | core, design |
| `lib/design` | Colours, type, widgets, shaders, icons, the city map | core, design |
| `lib/apps/<id>` | One folder for each app | core, design, itself |
| `lib/shell` | Home screen, drawer, rails, alerts, router, introduction | everything |

`test/boundaries_test.dart` reads the source and fails when an app imports another app, when core imports an app, or when a simulated app touches anything that can open a connection.

## How the simulation works

Nothing changes the simulated world directly. Everything that happens is an event.

1. An app calls an action in `core/services/actions.dart`, such as `game.trace(entity, 'link')`. The action checks the rules and returns a reason when it is refused.
2. It creates a `Draft` with what happened, what it cost and what it pays.
3. `Game.perform` saves the event, then `World.apply` changes the numbers in memory.
4. `consequences()` looks at the new world and returns what follows: a finished job, a level, a record. These drafts have fixed ids, so nothing is ever paid twice, even after a crash.

At launch the world is rebuilt by replaying every event. Rewards are stored inside the events, so changing the balance later does not change the past.

Time-based values (cycles, heat, deliveries, likes, comments) are calculated from the clock and the last event. They stay right while the app is closed and need no background work.

Things that are not events, such as photos, pins, playlists and preferences, are documents: `ref.watch(docsProvider('pins'))`.

## How apps connect

Apps never call each other. They have three ways:

- **The world.** Trace links a node, Swarm shows more capacity, and Ops finishes a step. None of them knows the others.
- **Links.** `context.push('/app/roll/<photo>')`. An app that is missing or paused opens its page in Depot.
- **Shared documents and services**, such as the player that Deck and Earshot both use.

Examples of the loops:

- A job pays research points, research opens a Trace action, and the next job asks for it.
- A photo near a landmark with a filter finishes a challenge in Scout, which pays signal and scrip.
- A delivery bought in Wheels drives along real streets in Atlas and raises an alert on arrival. Your vehicle then decides how fast you travel.
- Posts bring reach. Fictional people comment on them, and post about what you did elsewhere.

## The network

`core/services/net.dart` is the only file that opens connections. It holds the list of allowed services, refuses everything else, and logs every request for Settings > Privacy. A Home Assistant server is added to the list when the user types its address.

## The map

`design/city_map.dart` draws `assets/map/sf.pmtiles` with MapLibre in our own style, fully offline. `core/services/routes.dart` finds routes on `roads.bin`, a street graph built by `tools/make_roads.py`. `CityMap.plain` switches to a map drawn in Dart from the same graph. Tests use it, and the app falls back to it when the map file cannot be opened.

## Add an app

1. Add an `AppManifest` to `core/content/catalogue.dart`. Be honest in `reality`.
2. Create `lib/apps/<id>/<id>.dart`. Start with `AppPage`.
3. Add it to the switch in `lib/apps/registry.dart`.
4. Draw its icon in `design/icons.dart`.
5. Add its routes to `test/screens_test.dart`, which checks them on a small phone, a large phone and a tablet.

It then appears in Depot, on the home screen once installed, and in search.

## Towards the Android launcher

The shell never assumes that it is an app inside another system. What remains is Android work: a HOME intent filter, a list of installed Android apps next to our own, and lock-task mode. [docs/ARCHITECTURE_PLAN.md](docs/ARCHITECTURE_PLAN.md) section 7 has the details.
