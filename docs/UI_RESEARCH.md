# Interface research and audit, v0.2

Written 24 December 2026. It covers the 13 apps and the home screen: what the reference phone really looks like, what is wrong with ours, and what we change. The last section says what became of it. It adds to [PHONE_RESEARCH.md](PHONE_RESEARCH.md), which covers how the phone works.

## How to read the evidence

| Mark | Meaning |
|---|---|
| **Seen** | I looked at the picture or video frame. The source is given |
| **Documented** | A named source says it in words. I have not seen it |
| **Not found** | I looked and found nothing. Whatever we do there is our own design |
| **Ours** | A design decision for this project. Not a claim about the game |

Reference pictures were viewed in a browser. None were downloaded, and none are in the app. The only game artwork in the app is the 13 icons and the background you supplied.

### Sources

| Key | Source |
|---|---|
| S1 | [Watch Dogs 2, Graphic Direction](https://www.behance.net/gallery/45126777/Watch-Dogs-2-Graphic-Direction), Alexander Karpazis, presentation director. Includes the style guide |
| S2 | [Watch Dogs 2 portfolio](https://noreenrana.myportfolio.com/watchdogs2), Noreen Rana, interface artist. App Shop, Research tree, icons |
| S3 | [Car on Demand](https://albu_ancanicoleta.artstation.com/projects/1JdWe), Anca Albu, interface artist |
| S4 | [ScoutX](https://albu_ancanicoleta.artstation.com/projects/Q169E), Anca Albu |
| S5 | [Driver SF clip](https://www.youtube.com/watch?v=TWg2w4jCkDQ), PC gameplay. Home screen at 32 s, Driver SF at 36 to 46 s, map at 18 s |
| S6 | [Passenger's Seat walkthrough](https://www.youtube.com/watch?v=cg_MJ0K6gfA), console gameplay. Map at 12 s, ride display at 234 s |
| S7 | Prima guide: [map](https://primagames.com/eguides/watch-dogs-2-eguide/training/part-5-world-and-activities/nudle-maps-and-gps), [smartphone](https://primagames.com/eguides/watch-dogs-2-eguide/training/part-1-navigation-and-driving/smartphone), [operations app](https://primagames.com/eguides/watch-dogs-2-eguide/training/part-4-mission-and-progression/dedsec-app), [vehicles](https://primagames.com/eguides/watch-dogs-2-eguide/training/part-11-car-on-demand-and-vehicles/overview) |
| S8 | [Smartphone, Watch Dogs Wiki](https://watchdogs.fandom.com/wiki/Smartphone) |
| S9 | The stills you supplied in `references/` |

---

## What holds the reference together

**Type (Seen, S1).** The style guide names three faces: Helvetica Neue Bold for headers, Helvetica Neue Medium for body, Pexico Micro Mono for hacking. Two weights and one pixel face carry the whole game. Headlines are not much larger than body text. Weight and colour do the work.

**Core colours (Seen, S1, values printed in the guide).** 245 245 245, black, 6 171 240 blue, 130 48 164 purple, 247 104 2 orange, 248 42 0 red. App brands sit outside this set on purpose.

**Two moods (Seen, S1).** The guide says the interface was made brighter to match San Francisco, while hacker screens stayed dark. So App Shop, Driver SF and the map are light. Operations and Research are dark.

**Every app is a different company (Seen, S2 to S5).** This is the most important finding. Compare them with the titles covered:

| App | Ground | Signature shape | Selected state |
|---|---|---|---|
| App Shop | Blue-violet gradient with facets, white header | Square glass tile | Turns solid white and grows |
| Car on Demand | Near-black navy | Interlocking triangles | Gains colour, name turns mint |
| Driver SF | White with pale triangles | Diamond portrait, slanted ribbon | Whole row becomes an amber plate and lifts. The others turn grey |
| ScoutX | A photograph | Scribbled strokes | Lime stroke, white card |
| Research | Blue dithered gradient | Circles on straight lines | White, larger circle |
| Operations | Black | Poster cards | Card fills with its category colour |

**What we take from it:** the rule, not the artwork. Same frame, type and behaviour everywhere. Ground, shape and selection belong to the app.

---

## What is wrong with v0.1 as a whole

I opened all 13 apps on an iPhone 17 simulator, 22 screens.

1. **One template.** Eleven of thirteen apps are the same page: icon and title, underlined tabs, dark rows on black. Seven of them add a coloured stripe down the left of every row.
2. **No pictures.** Apart from the icons, the home background and Camera's test scene, there is hardly an image in the app. Vehicles are polygons, people are letters, songs are the app icon.
3. **Pink buttons everywhere.** The main button is pink in App Shop, Gallery and Contacts, whatever the app's own colour is.
4. **Repeated labels.** `SIM` appears on ten screens, next to titles that already say it.
5. **Pixel type used for sentences.** App Shop sets whole paragraphs in it, right-aligned.
6. **The same tile for everything locked.** Circuits shows 23 identical padlocks.
7. **White block at the bottom.** The bottom rail is 67 points tall, and 8% of the screen is empty white.

### Scores

Out of 10, on what is on the screen. Not on whether it works.

| App | Score | Worst problem | Order |
|---|---|---|---|
| Car Delivery | 2 | Polygon vehicles, plain list | 1 |
| App Shop | 2 | A settings list, not a shop | 2 |
| Contacts | 3 | Letters for people, empty threads | 3 |
| Photo Scout | 3 | 24 identical pins, no photographs | 4 |
| Guide | 3 | A list of links | 5 |
| Music | 3 | The app icon as every cover | 6 |
| Operations | 3 | Grey cards, grey bars | 7 |
| Driver | 4 | Clear, but the same dark cards | 8 |
| Maps | 4 | Controls cover the map, no framing | 9 |
| Gallery | 4 | Fine once filled, bare when empty | 10 |
| Settings | 4 | Eight squares in random colours | 11 |
| Research | 5 | Good structure, tiny grey text, panel over the tree | 12 |
| Camera | 5 | Picture box floats, filters are words | 13 |
| Home screen | 7 | Labels fight the background | 14 |

---

## 1. Maps

**Reference.** Seen (S5, S6, S7): light map. Grey blocks with slightly darker buildings, white streets, yellow motorways, mint parks, flat sky-blue water. District names in spaced capitals at a distance, street names close up. Two marker shapes: round pins for activities, diamonds for operations. Purple is online, green is activity, orange is current, black is done. Small dots for shops. The chosen marker gets a ring and a two-line label with its action. The map has an end, and there the land and water **fade into pale grey**, with no hard edge. Bottom rail: Navigate, Zoom, Add waypoint, Open filters, Close. Documented (S7): filters for operations, online, activities, locations and items; the current objective sits top left.

**Ours, seen in the simulator.** Six solid coloured chips lie over the top of the map and the last is cut off. Three black buttons cover street names. Markers all have the same weight, so nothing leads. At rest the map opens on wherever the player stands, cutting Japantown in half. Opening a place covers half of the map. The edge of the offline file is a sudden blank.

**Change.** Light daytime map as the default, with a night version. Search field and one filter button instead of six chips. Two marker shapes, small when far away, with labels when close. Opens on the whole useful area. Buttons for north, my position and everything in view. A route is always framed in the space that is left. The city fades out at its edge, with a way back.

## 2. Operations

**Reference.** Seen (S2, S7, S9): black ground, a wide pixel-art banner, then two columns of posters. Each poster is a black-and-white treated photograph with one or two loud colours on it, the category in small capitals, the title, and a thin bar. Orange is main, purple is online, green is side. A finished poster loses its colour and gets a green spray-paint tick. Documented (S7): main, side and online groups, with a red number for new ones.

**Ours.** Grey boxes with a title and an empty bar. A story job and an errand look the same. Targets, Circuits and Awards are three more grey boxes.

**Change.** A poster for each of the 15 jobs, printed in halftone from our own 3D scenes. A big poster for the tracked job. Steps drawn as a route from one to the next, not as a bar. Finished jobs are stamped.

## 3. Research

**Reference.** Seen (S2): a bright blue dithered gradient, light at the top left and dark at the bottom right. Round nodes: black is locked, white is available, lime is bought, and the chosen one is larger with a ring. Lines are white where the way is open and black where it is not. A third of the screen is the tree, the middle holds the text and the right side a small film of the ability. A full-width pale blue bar says "Ready to research". Points needed read "43/4". Seen (S1, S5): the botnet meter is a ring of small segments around a lightning bolt.

**Ours.** The best structure of all the apps, but labels are 9 points high on an iPhone 17 and locked ones are dark grey on black. The botnet panel lies over the top of the tree. Branch names crowd the middle. Nothing brings the whole tree back.

**Change.** Blue dithered ground. White, ringed and filled nodes instead of greys. Names appear when they can be read. Fit-to-tree button, and the first tap on a branch flies to it. The current runs along the line when an ability opens. Segmented ring for the botnet.

## 4. Car Delivery

**Reference.** Seen (S3): near-black navy with large faint facets and mint as the only accent. The category page is a mosaic of interlocking triangles, two columns wide, each with a darkened grey vehicle photograph. The first, "Recent orders", is solid mint. Models are a two-column grid of grey three-quarter views without boxes, only a small corner mark. The chosen one gains colour. Details show a turntable with lines out to speed, acceleration, handling and durability. A status bar at the bottom says ready in mint or unavailable in red. Loading is a full mint screen.

**Ours.** A list of toy cars drawn with a few straight lines. This is the weakest app in the phone.

**Change.** Nine new vehicles, modelled and rendered for this project, each turnable by dragging. Categories as slanted panels. Grey until chosen. A proper order: vehicle, place, price, hold to order. Tracking with the map, the vehicle and the time left.

## 5. Driver

**Reference.** Seen (S5): white ground with pale mint, yellow and grey triangles. Logo at top left, a slanted orange "Choose mission" ribbon at top right. Tabs: Available, History, Rewards. Each offer has a **diamond portrait**, a title in dark text, two lines from the passenger, then a slanted strip with distance, followers and money, and a style tag such as "Smooth ride" or "Speed". The chosen offer turns into an amber plate that lifts off the page, the others lose their colour, and the bottom rail changes to Start ride and Cancel. Seen (S6): five stars and a bar at the top left during a ride. Documented (S7, S8): 1 to 5 stars, ranks from total stars.

**Ours.** Clear information in the same dark boxes. Letters instead of faces. No map until the ride starts.

**Change.** Light, navy and amber, built on the diamond of the icon. Portraits for all 12 passengers. The route is visible before you accept. A ride screen that is mostly map, with speed, stars and time in one instrument. A receipt at the end.

## 6. App Shop

**Reference.** Seen (S2): white header with wide, spaced capitals and a tilted phone, wallet under it. Then a teal-to-violet gradient with diamond facets. Three-column glass tiles with the icon at the top and name and price at the bottom right. Owned has a gold tick, new has a red plus. The chosen tile turns white and grows. A detail page has a poster carousel. Buying is press and hold. SongSneak is a purple circle with a white S. Prices seen: 3 to 6 dollars.

**Ours.** A list with cut-off sentences and green ticks. The detail page is a table in pixel type.

**Change.** A shop front. A poster for each app made from its real screens, shelves, a buy button that shows the price, a progress ring on the icon while installing, and a separate page to manage what is installed.

## 7. Music and Song Finder

**Reference.** Seen, small, inside App Shop pictures (S2): crimson `#D0285A` panels cut at a slant, white line logo, white slanted bar with repeat, back, stop, next and shuffle, times in crimson. Its poster reads "Play songs by styles or make a personalized PLAYLIST". Seen (S5): SongSneak reports "New song detected nearby" as a small card on the map. **Not found:** the full Media Player and SongSneak screens.

**Ours.** The app icon is the cover of every song. Now Playing has a grey box and an empty lower half.

**Change.** Original covers for the three albums and six songs, and a cover made from the title for songs you import without one. The page takes its colour from the cover. The waveform is the seek bar. Albums, songs and playlists.

## 8. Camera

**Reference.** Seen (S9): only the icon. Documented (S7): photographs and selfies, used by ScoutX and some operations. Director's Cut has three colour filters. **Not found:** the viewfinder.

**Ours.** The picture floats between black bars. Filters are words. Icons have no order.

**Change (Ours).** Full-height viewfinder with rounded frame, a filter wheel with live previews, one row of controls, shutter animation into the thumbnail.

## 9. Gallery

**Reference.** Seen (S9): only the icon. **Not found:** the app.

**Ours.** Plain grid. Editing is a strip of words.

**Change (Ours).** Photographs by day in mixed sizes, a dark viewer with swipe and pinch, filters shown on the photograph itself, a hold to compare.

## 10. Photo Scout

**Reference.** Seen (S4): white, lime, orange and near-black. The name with a pin as its O, white and lime, on top of a landmark photograph that fills the top half. Two thin counting rings: places 3/57 and rewards 1/7. Tabs look like strokes of a marker pen, lime when selected. Two columns of photo cards with an orange distance. A place shows "Not Scouted" in lime with a line across the page, then the photograph with a white frame. Rewards mix photographs and text tiles.

**Ours.** 24 rows with the same faded pin. A photography app without one photograph.

**Change.** A picture for every landmark, rendered for this project, that is replaced by your own photograph once you have been there. Nearest place on top, large. Contact-sheet cards.

## 11. Guide

**Reference.** Seen (S5, S9): only the icon. Documented (S7, S8): tutorials and tips for everything. **Not found:** the app.

**Ours.** Two lists. Nothing is explained with a picture.

**Change (Ours).** A yellow pocket handbook. Four illustrated lesson covers, numbered chapters, diagrams, large text.

## 12. Contacts

**Reference.** Seen (S9): only the icon, index cards in orange and navy. Seen (S1): the profiler shows a round portrait with name and one bold fact, and message bubbles with a pointed corner on dark glass under a blue title bar. **Not found:** the Contacts app.

**Ours.** Letters on coloured squares, large empty areas, answers as two big pink buttons.

**Change.** Portraits for the crew. A card index like the icon. Conversations with grouped bubbles, times and quick answers. Your own contacts get a photo-style monogram in a pattern of their own.

## 13. Settings

**Reference.** Seen (S9): only the icon, "Game Options". Documented (S8): the wallpaper can be changed there. **Not found:** the app.

**Ours.** Eight rows, eight colours without a meaning.

**Change (Ours).** Light and calm, in the blue and green of its icon. Grouped lists, current values visible without opening a page, one style of switch and one of picker, a real profile card.

## Home screen

**Reference.** Seen (S5, S9): two layouts. Rail, progress bar, level, wallet, weather or a news banner with page dots, four columns of apps, two pages, dock of four, rail with one hint on each side. Nothing has a box around it.

**Ours.** The best screen. Labels and the date cross the bright beams of the background and lose contrast. The tracked-job panel cuts the picture in half. The bottom rail wastes space.

**Change.** Keep the background, the icons and the order. Darken only where text sits. Better sizes and spacing, a slimmer rail, a tracked job with its poster.

---

## Design rules that follow

1. **One frame, thirteen brands.** Rails, back, home, type and touch behaviour never change. Ground, accent, shape and selection belong to the app.
2. **Two faces.** Archivo in all its widths, from narrow to wide, and Departure Mono for system numbers only. Both are free to use (OFL). Helvetica Neue and Pexico Micro are commercial and are not used.
3. **Pictures first.** Every list of things shows the things.
4. **Colour means something.** One accent for each app. Status colours are the same everywhere.
5. **Simulated is said once** for each app, not on every row.
6. **All new artwork is made here,** by scripts in `app/tools/render/`, and listed in [ASSET_INVENTORY.md](ASSET_INVENTORY.md).

---

## What became of it

State at the end of 24 December 2026. Pictures of each app before and after: [BEFORE_AFTER.md](BEFORE_AFTER.md). The scores use the same scale as above, and they are my own judgement of my own work, so check them against the pictures.

| App | Before | After | What changed most | Still weak |
|---|---|---|---|---|
| Maps | 4 | 8 | The whole city fits, the sea goes on past the edge, markers grow with the zoom, a card with a picture for each place | One-way streets are unknown. The south edge fades in the middle of land |
| Operations | 3 | 8 | A poster for each job, steps as a route, a stamp for finished jobs, targets as a network | Awards are the plainest page |
| Research | 5 | 8 | Blue ground, three clear node states, fit-to-tree, current along the line on unlock, segmented ring | Node names are hidden when the whole tree is in view |
| Car Delivery | 2 | 9 | Nine rendered vehicles that turn by hand, order sheet with the route, live delivery | Vehicles have no interior |
| Driver | 4 | 8 | Light brand of its own, 12 faces, route before accepting, trip instrument, receipt | |
| App Shop | 2 | 8 | A feature window, shelves, real screens of each app, install ring | The app screens are fixed pictures and must be made again by hand |
| Music and Song Finder | 3 | 8 | Six covers, page colour from the cover, waveform to seek, artists | Song Finder has no icon |
| Camera | 5 | 7 | Rounded viewfinder, filters with previews, one row of controls | Never seen with a real camera |
| Gallery | 4 | 7 | Days with place names, dark viewer, hold to compare | Few photographs to judge it by |
| Photo Scout | 3 | 8 | 24 pictures of places, your own photograph replaces the drawing, challenge prints, feed with pictures | The drawings are simplified, not likenesses |
| Guide | 3 | 8 | Yellow handbook, moving diagrams on all lesson pages, large questions | Help articles are still mostly text |
| Contacts | 3 | 7 | Faces, grouped messages, quick answers in their own panel | Your own contacts have initials only |
| Settings | 4 | 7 | Groups, values in the row, profile card, instrument dials, furnished home plan | Dials never seen with real sensors |
| Home screen | 7 | 8 | Shade only behind text, tracked job with its poster, newest photo and next place in the empty rows, slimmer rail | |

Two proposals were changed on the way. Vehicles keep their colour in the showroom, because grey ones looked unavailable, so grey now means locked. Music has a rounded shape of its own instead of the slanted panels of the original.
