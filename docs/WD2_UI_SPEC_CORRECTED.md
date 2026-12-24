# Watch Dogs 2 Smartphone Prop — Corrected UI Specification

## Goal
Build a high-fidelity, non-commercial fan recreation of the Watch Dogs 2 smartphone UI as a self-contained prop. All hacking/ctOS behavior is cosmetic and simulated. The first target is a desktop browser prototype; later it can be wrapped with Capacitor for a real Android phone.

## Reference priority
When references disagree, use this order:
1. Clear gameplay screenshots/video from the final game.
2. Official/authorized game guides and Ubisoft UI-artist portfolios.
3. Wiki documentation.
4. Inference only when nothing else is available.

Do not invent details simply to make the UI look more cyberpunk.

## Corrected home-screen anatomy

### 1. Top system rail
The phone UI has a bright/white top rail rather than a purely dark Android-style status bar.

Visible elements in gameplay references include:
- left-side "New content available" notification state when applicable
- current time on the right
- signal/battery-style glyphs on the right

Treat these as part of the WD2 visual identity.

### 2. Progress / economy area
Immediately below the top rail, the phone surfaces gameplay state. Official guide references confirm the phone exposes:
- follower progress / follower milestone
- Research Point reward/state
- wallet / cash value

Do NOT treat money as unconfirmed.

The exact arrangement varies across progression/reference screenshots, so model the values as separate components whose visibility/layout can be tuned after screenshot comparison.

### 3. Weather hero
Weather is a major visual block, not a tiny ordinary phone widget.

Observed traits:
- large central current temperature
- large sun/weather graphic behind or around current temperature
- current location / condition text beneath
- smaller "Today" forecast on the left
- smaller "Tomorrow" forecast on the right

This block occupies a large fraction of the upper half of the home screen.

### 4. Wallpaper
The home area uses configurable wallpaper. References show strong black-and-white / DedSec illustration-style backgrounds as well as other wallpapers.

Do not default the entire home screen to a flat near-black fill. Use a real wallpaper layer with UI drawn over it.

### 5. App grid
The phone supports two pages, with up to 8 apps per page and a persistent dock capacity of 4 apps.

Important correction: app icons are NOT a uniform grid of generic rounded-square/squircle tiles.

WD2 gives apps distinct branded shapes. Examples visible in gameplay include:
- Nudle Maps: white map-like tile
- DedSec App: skull artwork
- ./Research: dark key/button-like icon with skull
- Car on Demand: circular/segmented mark
- App Shop: orange geometric icon
- Media Player: magenta diamond geometry
- Driver SF: orange outlined diamond/road motif
- ScoutX: bright yellow/green circular mark

Implement each icon as its own SVG/component. Labels sit beneath icons in small light text.

Installed applications may reflow as apps are acquired; early-game and later-game screenshots show different populations/positions. Therefore the home screen should render from an installed-app array rather than hard-coding a single immutable layout.

For a polished prop preset, create a "late-game / fully equipped" layout based on a chosen reference screenshot and retain the data-driven layout underneath.

### 6. Page navigation
Gameplay references show a compact page-switch/navigation indicator between the app grid and dock, with controller shoulder-button hints in console captures.

For the prop:
- support swipe left/right
- support mouse drag
- support keyboard arrows during desktop development
- preserve a small centered visual page indicator inspired by the original
- controller glyphs can be hidden in a dedicated `propMode` if desired

Do not assume the original indicator is simply two modern Material dots unless verified from the chosen reference frame.

### 7. Dock
A lower persistent app row supports up to four apps. Common visible apps include Camera, Gallery, Contacts, Game Options; other screenshots show a different subset depending on progression/install state.

The dock should be visually separated from the main grid by spacing/navigation chrome, not redesigned as a modern translucent iOS dock.

### 8. Bottom command rail
Console/PC gameplay captures include a bright bottom control strip with actions such as Select and Return/Close and a centered Blume mark/button indicator.

For a faithful desktop recreation, implement this strip.

For the final physical phone prop, expose a mode where input-label text can be simplified or hidden while keeping the visual structure.

## Logical canvas and responsiveness
Use a 640×1136 logical design canvas (16:9 portrait) as a starting point because the physical device is described as iPhone-5/5S/SE-like.

Implementation rules:
- scale the canvas proportionally on desktop
- no layout distortion
- on tall modern Android screens, use a fit/cover strategy selected by configuration rather than stretching the original geometry
- keep the UI itself separate from any decorative physical-phone bezel

Desktop development should show the UI screen centered against a neutral background. A physical bezel mockup can be an optional debug/display wrapper, not part of the core app layout.

## Typography
Confirmed/informed direction:
- pixel/monospace hacker flavor for WD2 interface elements
- clean sans-serif for supporting text

Use legal substitutes rather than bundling proprietary font files.

Suggested implementation substitutes:
- mono: Space Mono, JetBrains Mono, or another small-grid/pixel-like open font
- sans: Inter / Arial / system sans

Do not overuse monospace. The interface combines graphic branding with clean readable text.

## Color direction
Exact production hex values should be sampled from selected references before final polish.

Provisional tokens:
```css
--wd2-black: #0b0b0d;
--wd2-white: #f5f5f2;
--wd2-pink: #ef007f;
--wd2-green: #2bf04f;
--wd2-yellow: #e7f315;
--wd2-muted: #a5a5a5;
```

Use them as placeholders only. Do not treat them as official Ubisoft values.

## State model
Suggested local state:
- `currentPage`
- `activeApp`
- `installedApps`
- `notifications`
- `followersCurrent`
- `followersTarget`
- `researchPoints`
- `money`
- `weather`
- `wallpaperId`
- `propMode`

Current time may use the real device clock. Everything else should be local mock data by default.

## Phase 1 scope
Build only:
- responsive phone canvas
- wallpaper
- top system rail
- follower / research / cash area
- weather hero
- main app grid
- per-app custom icon assets/placeholders
- dock
- page navigation
- bottom command rail
- two-page switching
- basic app-open placeholder animation

Do NOT implement full applications in phase 1.

## Phase 2+ implementation order
1. App Shop
2. DedSec App
3. ./Research
4. Nudle Maps
5. ScoutX
6. Car on Demand
7. Driver SF
8. Media Player / SongSneak
9. Camera / Gallery
10. Settings / wallpaper picker
11. lower-priority apps

## Visual validation requirement
For every phase:
1. run the app
2. capture a screenshot at the target logical aspect ratio
3. compare side-by-side with the chosen WD2 reference
4. correct geometry before adding more features

Prioritize:
- major vertical proportions
- weather placement
- icon size/shape
- header rail heights
- text baseline/spacing
- wallpaper treatment
- dock position

Do not proceed to app implementation while the home screen still looks merely "Watch Dogs inspired."

## Safety / prop boundary
All ctOS/hacking screens are fictional animations only. No real network scanning, credential collection, device discovery, exploitation, Bluetooth/Wi-Fi attack behavior, or external system access is required for this prop.
