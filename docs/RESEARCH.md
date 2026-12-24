# Watch Dogs 2 Smartphone UI — Fan-Prop Implementation Specification

*Non-commercial fan recreation. All "hacking" is cosmetic/simulated. This document describes the original game's UI in original words so you can build fan-made equivalents — do not extract proprietary Ubisoft assets.*

## TL;DR

- **The Watch Dogs 2 phone is a dark, flat, Android "Material Design"-styled fictional OS with two swipeable app pages (8 apps each), a persistent 4-app dock, and a status header that shows in-game time, follower level, today's weather, and tomorrow's weather** — this structure is directly confirmed by the Watch Dogs Fandom wiki and is the backbone of the spec.
- Its identity = **near-black background + a vivid DedSec magenta-pink accent + monospace "hacker" type (Pexico Micro) + clean sans-serif body text**; the app set is a suite of real-brand parodies (Nudle Maps/Google, Driver SF/Uber, ScoutX, Car on Demand). Primary sources include two Ubisoft UI staffers' portfolios (graphic director Alexander Karpazis; UI artist Anca Albu).
- **Strongest confidence:** overall grid/dock/header structure, app inventory, hardware (iPhone-5-class body with a Blume-logo home button), and the monospace font. **Weakest / must-verify from gameplay stills:** exact hex values, precise pixel margins/gutters, page-indicator styling, and whether a money counter sits in the header.

---

## 1. EXECUTIVE SUMMARY

The Watch Dogs 2 in-game phone is a dark-theme, flat smartphone OS. Per the Watch Dogs Fandom wiki (Smartphone), "The smartphone's user interface is styled after Android's 'Material Design style', with two pages of apps that can be switched between by pressing controller buttons." The Game UI Database classifies its visual style as "Flat 2.0."

Defining characteristics:

1. **Two-page app grid** with **8 apps per page** and a **4-app dock** (wiki, verbatim: "Each page has the capacity of 8 apps, with the dock holding 4 apps.").
2. **A live status header** — wiki, verbatim: "the UI now functions similarly in most aspects to a real smartphone and now shows the in-game time, the player's follower level, the current weather, and tomorrow's weather."
3. **A dark UI with a neon DedSec magenta-pink accent** — DedSec's whole aesthetic is a black base with bright pink/magenta highlights (consistently attested across DedSec art references).
4. **Brand-parody apps** — Nudle Maps (Google Maps), Driver SF (Uber; also a nod to Ubisoft's 2011 *Driver: San Francisco*), ScoutX (photo check-in), Car on Demand (car delivery).
5. **Monospace hacker typography** — Setup Type foundry, verbatim: "Watch Dogs 2 by Ubisoft uses my font Pexico Micro as main monospace typeface in game menu and in-game hacking interfaces."

The eventual prop should feel like a living fictional OS (animated transitions, fake counters, scrollable feeds), not a static screenshot.

---

## 2. HOME SCREEN SPECIFICATION

**Directly observed (wiki + gameplay references):** two app pages switchable by button; up to 8 apps per page; a 4-app dock; a header showing time, follower level, current weather, and tomorrow's weather. NPC phones display the same home screen.

Express dimensions as relative units (screenshots do not permit exact pixel measurement):

- **Aspect ratio:** portrait \~9:16, modeled on iPhone 5/5S/SE. Target a design canvas around 640×1136 logical units and scale responsively.
- **Vertical zones (top→bottom):** 
  - Status header ≈ 8–10% of height (time + follower level).
  - Weather strip ≈ 8–12% (today + tomorrow). *(May be combined with the header; verify from stills.)*
  - App grid ≈ 55–65% (4 columns × 2 rows).
  - Page indicator ≈ 3–5% (inferred).
  - Dock ≈ 12–14% (4 apps).
- **Grid system:** 4 columns × 2 rows = 8 icons/page; 2 pages total. The 4-wide arrangement is confirmed by the 8-count plus 4-dock; the exact 4×2 split is a strong inference.
- **Margins/gutters (inferred):** side margins ≈ 5–7% of width; inter-icon gutters ≈ half an icon width. Measure precisely from gameplay stills before finalizing.
- **Icon treatment:** rounded-square/"squircle" tiles, each ≈ 16–18% of screen width (inferred from a 4-up grid; Android-era rounded tiles).
- **Page indicator:** two dots, active dot in the accent color (inferred — not stated in text sources).
- **Wallpaper behavior:** user-changeable in-game via Settings → wallpaper tab; documented options include San Francisco/Golden Gate photos and abstract designs. Wallpaper sits behind semi-transparent header/dock (transparency degree to be verified from stills).
- **Selection/highlight:** focused icon/tile gets a magenta highlight/outline (consistent with the DedSec accent).

---

## 3. DESIGN TOKENS (approximate, CSS-ready)

**Colors** — *no official Ubisoft hex is published; these are best-estimate values, color-pick from gameplay stills to finalize:*

```
--bg:            #0A0A0C;   /* near-black home background */
--surface:       #141418;   /* cards / app surfaces */
--accent-pink:   #E6007E;   /* DedSec magenta-pink (alt: #FF0080) */
--accent-cyan:   #16E0E0;   /* secondary neon highlight */
--text-primary:  #FFFFFF;
--text-muted:    #9AA0A6;
--divider:       rgba(255,255,255,0.12);

```

**Typography:**

- **Monospace (primary UI/hacker flavor):** Pexico Micro — confirmed by its foundry (Setup Type / Ondrej Jób) as WD2's "main monospace typeface in game menu and in-game hacking interfaces." Pexico Micro is a 5×7-grid pixel typeface. For a fan build, substitute a free pixel/mono face (e.g., JetBrains Mono, Space Mono, or a pixel font) and label it a substitute.
- **Sans-serif (branding/body):** Helvetica was used for ctOS branding/cinematic type; substitute Helvetica Neue/Arial/Inter.
- **Type relationships (inferred):** header time large/bold; follower + weather medium; labels small caps or all-caps mono; body regular. Establish a modular scale (e.g., 12 / 14 / 18 / 24 / 32). **Geometry/spacing (inferred):** 8px base spacing grid; icon corner radius ≈ 18–22% of icon size; flat design with minimal or no drop shadows (soft elevation at most). **Animation timings (inferred):** page swipe \~250–300ms ease-out; app open/close \~200–300ms scale + fade; download/progress bars \~1–2s linear.

---

## 4. COMPLETE APP INVENTORY

Reference quality: **Good** = confirmed by wiki + multiple refs; **Portfolio** = confirmed to exist via a named Ubisoft designer's portfolio but internal layout not fully readable; **Fair/Low** = function known, visuals sparse.

| App Purpose Icon description Known screens Ref quality Priority  |                                           |                                     |                                                                                             |                  |        |
| ---------------------------------------------------------------- | ----------------------------------------- | ----------------------------------- | ------------------------------------------------------------------------------------------- | ---------------- | ------ |
| Nudle Maps                                                       | Map / fast travel (Google Maps parody)    | Nudle brand mark                    | Full-screen Bay Area map                                                                    | Good             | High   |
| DedSec App                                                       | Operations/missions hub; follower count   | DedSec skull                        | Operation list, mission detail (desc + follower bonus)                                      | Good             | High   |
| \_/Research                                                      | Skill tree; spend Research Points         | Keyboard key with small white skull | 7-branch skill tree                                                                         | Good             | High   |
| App Shop                                                         | Buy/install apps                          | Store/bag glyph                     | Tile grid; app detail w/ description + scrollable screenshots + press-and-hold download bar | Good             | High   |
| Car on Demand                                                    | Order/deliver vehicles                    | Car glyph                           | Category list, vehicle detail, recent orders, paint jobs                                    | Portfolio (Albu) | High   |
| Driver SF                                                        | Rideshare jobs (Uber parody)              | Driver glyph                        | Job/map/pickup screen                                                                       | Portfolio (Albu) | Medium |
| ScoutX                                                           | Photo check-in for followers              | Camera/location glyph               | Photo/check-in feed                                                                         | Portfolio (Albu) | Medium |
| Media Player                                                     | Play unlocked music/radio                 | Music note                          | Playlist, now-playing                                                                       | Fair             | Medium |
| SongSneak                                                        | Detect/steal nearby songs                 | Sound-wave glyph                    | Detect screen                                                                               | Fair             | Low    |
| Director's Cut                                                   | World photo filters                       | Film/lens glyph                     | Filter/lens selector                                                                        | Portfolio (Albu) | Low    |
| Camera                                                           | Photos/selfies                            | Camera                              | Viewfinder                                                                                  | Fair             | Medium |
| Gallery                                                          | View captured photos                      | Photo stack                         | Grid                                                                                        | Fair             | Low    |
| Contacts                                                         | Call characters/friends                   | Person                              | Contact list                                                                                | Fair             | Low    |
| Game Options                                                     | Settings incl. wallpaper                  | Gear                                | Settings menus                                                                              | Good             | Medium |
| Leaderboard                                                      | Compare stats online                      | Chart/podium                        | List                                                                                        | Fair             | Low    |
| Ubisoft Club / Challenges                                        | DLC / challenges                          | Ubisoft logo                        | Menu                                                                                        | Fair             | Low    |
| Alarm Clock                                                      | Alarm                                     | Clock                               | Clock face                                                                                  | Portfolio (Albu) | Low    |
| NVZN                                                             | AR 8-bit shooter minigame                 | Pixel alien                         | Game screen                                                                                 | Fair             | Low    |
| Cash Run                                                         | Coin-collect minigame                     | Coin                                | Game screen                                                                                 | Low              | Low    |
| Know-It-All                                                      | Tutorial ("DedSec Field Guide" successor) | Info/? glyph                        | Tip screens                                                                                 | Fair             | Low    |

DLC note: the **No Compromise** DLC ("Moscow Gambit") adds content surfaced through the existing DedSec App / Car on Demand / wardrobe rather than a wholly new home-screen app; NVZN and Cash Run originate as Watch Dogs minigame apps.

---

## 5. APP-BY-APP DESIGN SPECIFICATIONS

- **Nudle Maps** — Full-screen stylized map of the San Francisco Bay Area (Google Maps parody). Used for waypoints, mission tracking, and fast travel. On PC the opening view is "Vert-" (letterboxed). For the prop: a pannable/zoomable faux map with pin markers and a bottom info sheet.
- **DedSec App** — Operations hub. Player selects an operation to "track"; each entry shows a mission description and a follower bonus; completed missions remain listed, and the app surfaces DedSec's growing follower total. Build as a scrollable list of mission **cards** with the magenta accent, a detail view, and a "TRACK" button.
- **\_/Research** — Node-based skill tree spanning seven branches (e.g., hacking, gadgets, driving, combat play-styles). Nodes gate on prerequisite nodes and on found "Key Data." Currency = Research Points. Icon is a keyboard key bearing a small white skull. Build as a zoom/pan tree of connected nodes with lock/unlock states and an RP counter.
- **App Shop** — Grid of tiles, each showing an app's name and icon with its price, replaced by a checkmark when owned. Each app opens a detail page with a description and a horizontally scrollable set of screenshots. Wiki, verbatim: "Buying an app is just pressing and holding a button and then a short simulated download bar will activate." Recreate the press-and-hold → progress-bar interaction as a self-contained animation.
- **Car on Demand** — Choose a vehicle by category (Heavy, Muscle, Sports, Off-road, Performance, Motorcycle, Standard). Shows recent orders and paint-job selection; some vehicles carry a one-time unlock fee. UI/branding/animations credited to Anca Albu. Build as category tabs → vehicle cards → detail with color/paint picker and an "ORDER" CTA that plays a delivery animation.
- **Driver SF** — Rideshare-style job app (Uber parody; name also references *Driver: San Francisco*): accept a pedestrian pickup and drive to a destination for cash. UI/animations by Anca Albu. Build as a map/job card with fare and destination.
- **ScoutX** — Photo check-in app (successor to Watch Dogs' City Hotspots): photograph landmarks/selfies at locations to complete objectives and gain followers. UI/animations by Anca Albu. Build as a photo-feed / check-in flow with a capture button and follower reward toast.
- **Media Player + SongSneak** — SongSneak detects nearby music and adds tracks to the Media Player library; Media Player organizes tracks and plays playlists/radio. Build a now-playing view (album art, transport controls, animated scrubber/EQ bars) plus a playlist list.
- **Director's Cut** — Applies photographic filter "lenses" to the world (cosmetic tint). UI/animations by Anca Albu. Build as a filter carousel with live-preview thumbnails.
- **Settings/Game Options** — Includes the wallpaper switcher (SF photos + abstract patterns). Build a settings list with a wallpaper gallery grid.

---

## 6. INTERACTION MODEL

- **Open/close phone:** a single button/gesture toggles the phone overlay (in-game it is a controller button / PC key). For the prop, tapping outside or a home/back control closes it.
- **Page switching:** swipe left/right (or arrow/D-pad) between the two app pages; the page indicator updates; \~250–300ms eased slide.
- **Open app:** tap an icon → app screen animates in (scale/fade from the icon, inferred). **Close app:** back/home returns to the grid.
- **Scrolling:** vertical scroll in lists (App Shop grid, Research tree, DedSec ops, feeds); horizontal scroll for App-Shop detail screenshots and filter carousels.
- **Selection/highlight:** focused element carries a magenta highlight/border.
- **Notifications:** fake unread **badges** on icons (e.g., DedSec, App Shop). Purely decorative counters.
- **Simulated systems (all cosmetic, no real network):** fake ctOS "connecting" screens, faux hacking progress animations, fake follower/money tickers, changeable weather, fake DedSec mission tracking, fake research unlocks, fake Car-on-Demand delivery, fake Driver SF jobs, ScoutX capture, media-player EQ animation, camera viewfinder.

---

## 7. PHYSICAL PHONE REFERENCE (for later prop construction)

Per the Watch Dogs Fandom wiki, Marcus's phone is "a sleek, modern smartphone with a wide screen, probably modeled after an iPhone 5/5S/SE," and "The home button on the bottom has the Blume Corporation logo, which reflects that Blume produced the phone." A cosplay reference (Carbon Costume) likewise notes the phone "is based on an iPhone 5." Body is black with a glossy front dominated by the screen and a single physical home button.

Narrative color: the wiki notes Marcus's original phone was destroyed — "after Dusan Nemec secretly hacked his phone, Marcus (albeit drunk at the time) threw it into the ocean, and was subsequently left with a new phone by Sitara in the morning."

**Prop guidance:** a black, iPhone-5-era flat-slab silhouette (squared edges, \~4-inch screen proportions) with a single round home button. Place a **fan-made Blume-style mark** on the home button (recreate; do not copy the game asset). Speaker/camera placement is not clearly documented — approximate with a standard top earpiece + rear camera if replicating hardware. Hardware replication is optional; the software spec above stands on its own.

---

## 8. ASSET MANIFEST

Legend: **A** = HTML/CSS, **B** = SVG, **C** = raster/reference image, **D** = approximate (original unobtainable).

App icons (all **B**, fan-recreated from visual reference):

```
assets/icons/nudle-maps.svg
assets/icons/dedsec.svg          # skull motif
assets/icons/research.svg        # keyboard key + white skull
assets/icons/app-shop.svg
assets/icons/car-on-demand.svg
assets/icons/driver-sf.svg
assets/icons/scoutx.svg
assets/icons/media-player.svg
assets/icons/songsneak.svg
assets/icons/directors-cut.svg
assets/icons/camera.svg
assets/icons/gallery.svg
assets/icons/contacts.svg
assets/icons/settings.svg
assets/icons/leaderboard.svg
assets/icons/nvzn.svg

```

Branding & motifs:

```
assets/brand/blume-logo.svg      # B/D — fan-made equivalent mark
assets/brand/dedsec-skull.svg    # B — fan-made skull

```

Wallpapers (**C**, use fan-made or CC-licensed SF/abstract art — not game rips):

```
assets/wallpapers/wallpaper-01.webp   # Golden Gate / SF skyline style
assets/wallpapers/wallpaper-02.webp   # abstract DedSec pattern
assets/wallpapers/wallpaper-03.webp

```

Weather glyphs (**B**): `assets/weather/sun.svg`, `cloud.svg`, `rain.svg`, `fog.svg`, `partly.svg`
Map & UI textures:

```
assets/map/bay-area-map.webp     # C/D — stylized fan map, original artwork
assets/ui/scanline.svg           # B — optional CRT/hacker overlay
assets/ui/progress-bar.svg       # B

```

Fonts (substitutes, self-hosted): `assets/fonts/` — a pixel/mono face (Pexico Micro substitute) + a neutral sans (Helvetica substitute).

**Custom-recreation priorities:** DedSec skull, Blume mark, the app-icon set, the map graphic, and the App-Shop download animation are the highest-value bespoke assets. Recreate everything from visual references in original form.

---

## 9. REFERENCE LIBRARY (strongest sources)

- **Watch Dogs Fandom — Smartphone** (grid/dock/header, hardware, Material Design, wallpaper): https\://watchdogs.fandom.com/wiki/Smartphone and https\://watchdogs2.fandom.com/wiki/Smartphone
- **Watch Dogs Fandom — App Shop** (tile grid, price/checkmark, press-and-hold download bar): https\://watchdogs.fandom.com/wiki/App\_Shop
- **DedSec App** (operations/tracking, follower count): https\://watchdogs.fandom.com/wiki/DedSec\_App
- **\_/Research** (skill tree, keyboard-key-with-skull icon): https\://watchdogs.fandom.com/wiki/Research
- **Car On Demand** (categories, paint jobs, unlock fees): https\://watchdogs.fandom.com/wiki/Car\_On\_Demand
- **Nudle Maps** (map/fast travel): https\://watchdogs.fandom.com/wiki/Nudle\_Maps
- **Alexander Karpazis — "Watch Dogs 2 | Graphic Direction"** (Behance; UI/branding direction, \~2.5 yrs): https\://www\.behance.net/gallery/45126777/Watch-Dogs-2-Graphic-Direction
- **Anca Albu — ArtStation portfolio** (per-app UI/branding/animation): https\://albu\_ancanicoleta.artstation.com/ — ScoutX https\://www\.artstation.com/artwork/Q169E · Driver SF https\://www\.artstation.com/artwork/grZqL · Car on Demand https\://www\.artstation.com/artwork/1JdWe · Director's Cut https\://www\.artstation.com/artwork/PPzBy · Alarm Clock https\://www\.artstation.com/artwork/nm1ZK
- **Game UI Database — Watchdogs 2** (menu-flow screenshots, "Flat 2.0" style): https\://www\.gameuidatabase.com/gameData.php?id=47
- **Interface In Game — Watch Dogs 2** (HUD/menu/map/skill-tree stills): https\://interfaceingame.com/games/watch-dogs-2/
- **Pexico Micro font confirmation** (Setup Type): https\://m.facebook.com/setuptype/photos/watch-dogs-2-by-ubisoft-uses-my-font-pexico-micro-as-main-monospace-typeface-in-/10154087130238302/
- **ScoutX cover art (color-pick reference):** https\://cdnb.artstation.com/p/assets/covers/images/011/724/193/large/anca-albu-scoutx-02.jpg
- **Driver SF cover art (color-pick reference):** https\://cdna.artstation.com/p/assets/covers/images/011/202/774/large/anca-albu-driversf-05.jpg

*Recommended next step for exact values:* open the ArtStation cover images above and 2–3 YouTube "WD2 phone menu" gameplay clips, then color-pick the accent and measure margins/gutters from paused frames.

---

## 10. UNCERTAINTIES (no reliable reference located)

1. **Exact accent hex** — not officially published; estimated #E6007E / #FF0080. Color-pick from stills.
2. **Money ($) in the header** — the wiki lists only time + follower level + today/tomorrow weather; a persistent money counter on the home screen is **unconfirmed**. Money/prices clearly appear inside App Shop, Car on Demand, and Ubisoft Club.
3. **Page indicator styling** — inferred (two dots); not stated in text.
4. **App-icon shape** — rounded-square/squircle is a strong inference from the Android/Material basis, not a textual confirmation.
5. **Per-app internal layout/exact colors** from the Karpazis/Albu portfolios — could not be fully read (Behance blocks automated access; ArtStation returned metadata only). Their existence and authorship are confirmed; visual detail should be lifted from the linked cover images and gameplay footage.
6. **Precise margins, gutters, and font sizes** — require pixel measurement from gameplay stills.
7. **Exact transition curves/durations** — inferred; capture from video for fidelity.

---

## 11. IMPLEMENTATION BLUEPRINT (React + TypeScript + Vite)

Keep it lightweight — no heavy framework needed. Responsive CSS so the canvas scales from a centered desktop "phone" to a full mobile screen (later Capacitor-wrappable).

```
<PhoneShell>                 // aspect-locked frame, bezel, home button, wallpaper layer
  <StatusHeader />           // time + follower level
  <WeatherWidget />          // today + tomorrow
  <HomeScreen>
    <AppGrid>                // paged, 4 cols × 2 rows
      <AppIcon>              // rounded tile + label
        <NotificationBadge />
      </AppIcon>
    </AppGrid>
    <PageIndicator />        // dots, active = accent
  </HomeScreen>
  <Dock>                     // 4 × <AppIcon>
  <AppWindow>                // mounts the active app; handles open/close transition
    // app modules:
    <NudleMaps/> <DedSecApp/> <ResearchTree/> <AppShop/>
    <CarOnDemand/> <DriverSF/> <ScoutX/> <MediaPlayer/>
    <DirectorsCut/> <Camera/> <Gallery/> <Settings/>
  </AppWindow>
</PhoneShell>

```

**State (Zustand or React Context — keep small):** `currentPage`, `openAppId`, `wallpaperId`, `followers`, `money`, `researchPoints`, `weatherToday`, `weatherTomorrow`, `installedApps[]`, `notifications{}`. Drive fake counters with simple timers/mock data. Put design tokens in a single CSS variables file (`tokens.css`).

**Shared primitives:** `Card`, `ListRow`, `TabBar`, `ProgressBar` (for App-Shop download), `Toast` (follower/reward), `Scanline` overlay (optional hacker flavor).

---

## 12. CLAUDE CODE HANDOFF

Build in this order; each step is independently testable.

1. **Foundation** — Vite + React + TS project. Create `tokens.css` (colors, type, spacing) and `PhoneShell` with an aspect-locked responsive frame, bezel, home button (fan-made Blume-style mark), and a wallpaper background layer. Verify it centers on desktop and fills a phone viewport.
2. **Chrome** — `StatusHeader` (time + follower level) and `WeatherWidget` (today + tomorrow icons/temps). Pull values from state; make time tick.
3. **Home navigation** — `AppGrid` (4×2), `AppIcon` (+ `NotificationBadge`), `Dock` (4 icons), and `PageIndicator`, with swipe/drag + keyboard paging between the two pages (\~250–300ms eased).
4. **App container** — `AppWindow` with open (scale/fade from icon) and close (back/home) transitions.
5. **Core apps first** (highest reference quality): `DedSecApp` (mission cards + track), `NudleMaps` (pannable faux map), `ResearchTree` (node tree + RP), `AppShop` (tile grid + detail + press-and-hold download bar).
6. **Secondary apps:** `CarOnDemand` (categories → vehicle → paint/order), `DriverSF` (job card), `ScoutX` (capture feed), `MediaPlayer` (now-playing + EQ animation), `DirectorsCut` (filter carousel).
7. **Settings & counters:** `Settings` with a wallpaper switcher (gallery grid) and toggles; wire fake follower/money/RP tickers and notification badges.
8. **Polish:** simulated ctOS "connecting"/hacking animations, optional scanline overlay, sound-free micro-interactions. Confirm all "hacking" is purely cosmetic and never touches real networks or devices.

**Asset rules for the agent:** author every icon/logo as original SVG from the linked visual references; use fan-made or CC-licensed WebP wallpapers; self-host a free pixel/mono font as the Pexico Micro substitute and a neutral sans as the Helvetica substitute. Do not import or rip game files.