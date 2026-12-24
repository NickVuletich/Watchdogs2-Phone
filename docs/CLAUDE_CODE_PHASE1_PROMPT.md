# Claude Code Prompt — Phase 1: High-Fidelity WD2 Home Screen

You are implementing phase 1 of a high-fidelity, non-commercial fan recreation of the Watch Dogs 2 smartphone UI.

Read these files before making changes:

- `docs/RESEARCH.md`
- `docs/UI_SPEC_CORRECTED.md`
- every image in `references/`

`docs/UI_SPEC_CORRECTED.md` overrides uncertain or conflicting statements in the original research document.

## Mission
Build ONLY the Watch Dogs 2 phone shell/home screen and interaction foundation. Do not build the full apps yet.

The result must look like Watch Dogs 2 specifically, not a generic cyberpunk or Android UI.

## Stack
Use:
- React
- TypeScript
- Vite
- plain CSS/CSS modules

Avoid UI frameworks and unnecessary dependencies.

## First action: inspect references
Before coding, inspect all screenshots in `references/` and identify one clear home-screen screenshot as the primary visual target.

Create `docs/REFERENCE_TARGET.md` containing:
- filename of the primary reference
- target screen ratio
- observed vertical zones
- visible apps in order
- visible dock apps
- visible header/status values
- uncertainties

Do not code until this short reference note exists.

## Core architecture
Keep the UI data-driven and lightweight. Suggested components:

- `PhoneScreen`
- `WallpaperLayer`
- `SystemRail`
- `ProgressHeader`
- `WeatherHero`
- `HomeScreen`
- `AppGrid`
- `AppIcon`
- `PageNavigation`
- `Dock`
- `BottomCommandRail`
- `AppWindow`

Names may change if a simpler structure is better.

Do not bake a decorative physical phone bezel into the core screen layout. If desired, make a separate desktop-only `DevicePreview` wrapper.

## Accuracy corrections from research
Observe these carefully:

1. The top of the WD2 phone includes a bright/white system rail with time and battery/signal-style graphics. It is not simply a dark Android status bar.

2. Money is confirmed as part of the phone information display. Include mock cash state along with follower and Research Point state.

3. The weather section is a large hero area with a large current temperature/weather graphic and smaller Today/Tomorrow values. Do not make it a tiny widget strip.

4. Use a wallpaper layer. Do not make the whole home area a plain near-black panel.

5. DO NOT force every app into a uniform rounded-square/squircle container. WD2 apps have individually designed icon silhouettes and branding. Build individual SVG/CSS icon components/placeholders based on the references.

6. App installation/progression can change the home layout. Render from an `installedApps` array and create one reference-accurate preset matching the selected screenshot.

7. Reproduce the small page-navigation region between the grid and dock. Do not blindly replace it with modern Material dots.

8. Reproduce the bright bottom command rail seen in desktop/console captures. Add a `propMode` flag that can later hide platform-specific input labels without changing the rest of the geometry.

## Canvas
Start with a logical 640×1136 portrait canvas.

Desktop behavior:
- center the UI
- preserve aspect ratio
- scale down to fit viewport
- neutral surrounding background
- no distortion

Mobile behavior:
- fill as much of the viewport as possible while preserving design geometry
- support tall-phone adaptation through CSS variables/configuration rather than stretching

## State
Use React state/context unless a stronger need appears. Do not add Zustand just for phase 1.

Mock state should include:
- current page
- active app
- installed apps
- notification counts
- followers current/target
- research points
- cash
- weather current/today/tomorrow
- wallpaper
- prop mode

Use actual local device time for the clock.

## Interaction
Implement:
- tap/click app
- app-open placeholder animation
- back/home to close placeholder
- swipe left/right between pages
- mouse drag paging
- arrow-key paging
- responsive touch targets

Keep interactions local and deterministic.

## Assets
Do not rip game assets.

For phase 1:
- create original approximation SVGs from visual references
- use CSS for simple geometry
- use an original/fan-made wallpaper placeholder if no reference-safe image exists
- keep every icon in a dedicated file/component so it can be replaced independently during visual polish

## Styling discipline
Create centralized CSS variables for:
- logical dimensions
- rail heights
- major gaps
- icon sizing
- text scale
- accent colors
- animation durations

Do not prematurely invent a large design system.

## Visual verification loop
After the first working implementation:

1. run the app
2. run TypeScript/build checks
3. capture/render the home screen at the target viewport
4. compare against the primary reference image
5. make at least one deliberate visual-correction pass

Specifically compare:
- top rail height
- follower/status region height
- weather hero position/scale
- icon grid vertical position
- icon size
- app-label spacing
- dock position
- page-navigation region
- bottom command rail
- wallpaper contrast

Do not stop at "looks close enough" if major geometry visibly differs.

## Do not implement yet
Do NOT implement:
- functional Nudle Maps
- Research tree
- App Shop internals
- DedSec missions
- ScoutX feed
- car ordering
- real camera
- music library
- backend
- auth
- APIs
- networking/hacking functionality

App clicks should open a simple branded placeholder panel so navigation architecture can be verified.

## Completion report
Before stopping, report:
1. files created/changed
2. run command
3. build/typecheck result
4. primary screenshot used as the target
5. remaining visual discrepancies
6. which icon assets are still approximations
7. recommended next visual-polish task

Do not claim verification you did not actually perform.
