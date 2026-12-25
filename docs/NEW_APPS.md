# Apps that are not on the phone

**Set aside on 25 December 2026.** Six apps were built for version 0.3 and then taken off the phone at the owner's request: they pulled the project towards a collection of small games. They stay in the code behind a build switch, and none returns without the owner's approval.

## Before any new app

A proposal comes first, as a page in `docs/`, and code only after it is approved. It says:

1. **Purpose.** What a person does with it, and when they would open it.
2. **Reference research.** What the original phone or a real phone does, with sources.
3. **Interface.** The screens, drawn or described, and what is real and what is simulated.
4. **What it adds to the phone.** Which of the 13 apps it works with, and why it cannot be a part of one of them.

## What the six are

The original phone has entries that version 0.2 left out: Director's Cut, Multiplayer, Leaderboard, Challenges, Alarm Clock, the augmented reality game NVZN and the collecting game Cash Run. The owner asked for original equivalents where they are feasible. This page says what the originals did, what was built instead, and what is not proven yet.

Nothing was copied: no names, art, sounds, texts or level layouts. The icons were drawn for this project by `app/tools/make_new_icons.py`.

| Original | What it did | Here | How ours differs |
| --- | --- | --- | --- |
| Director's Cut | Records and edits gameplay clips ([Prima](https://primagames.com/eguides/watch-dogs-2-eguide/training/part-1-navigation-and-driving/smartphone)) | **Director** | Works with your own photos and writes a real video |
| Multiplayer | Finds other players online ([wiki](https://watchdogs.fandom.com/wiki/Smartphone)) | **Rivals**, Duel | Two people on one phone, or two phones next to each other. No server, no account |
| Leaderboard | Ranks players | **Rivals**, Boards | Your score is real. The others are fictional and marked Simulated, because there is no server |
| Challenges | Small tasks for rewards | **Challenges** | Three a day, three a week, from things the other apps already do |
| Alarm Clock | Skips time in the game | **Clock** | A real clock. Skipping time makes no sense on a real phone |
| NVZN | Shoot aliens that appear in the street ([Prima](https://primagames.com/eguides/watch-dogs-eguide/city-games/nvzn), [SegmentNext](https://segmentnext.com/2014/05/29/watch_dogs-play-nvzn)). It is from the first game; the second dropped it ([Gameranx](https://gameranx.com/updates/id/63749/article/watch-dogs-2-to-nix-ar-mini-games)) | **Phantoms** | Catching instead of shooting, own creatures |
| Cash Run | Collect coins along a route against the clock ([Prima](https://primagames.com/eguides/watch-dogs-eguide/city-games/cash-run), [Gamepressure](https://www.gamepressure.com/watchdogs/nvzn-challenges-and-cash-run/z063e2)) | **Street Run** | On the real street map of San Francisco, or outside on your own feet |

## What each one does

**Director.** Pick photos, choose one of five styles, or set every shot yourself: length, movement, caption. Four ways to join shots, all camera filters, a title and an end card, and the bundled music. It writes a full HD video with sound, tall, square or wide, which you save or share. iPhone and iOS simulator only.

**Rivals.** Both sides get the same circuit. Turn the tiles until every one has current. A quarter of the board earns a surge that turns two tiles on the other side. Best of three. Against a friend on the same phone, a friend's phone nearby, or four crew members of different strength.

**Challenges.** Fills a stamp card for the week. All three of a day make a row, and rows raise the pay. An optional reminder.

**Clock.** Alarms with repeats, snooze and six tones made for this project, several timers at once, a stopwatch with laps, and other cities. On iOS 26 and newer it uses the system's own alarms through [AlarmKit](https://developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit.md), which also ring when the phone is silent. Older systems get notifications.

**Phantoms.** Creatures stand around you in the camera picture and come closer in waves. Turn, find and catch them. Without a camera or motion sensors you get a drawn city and turn it with a finger. It knows which way the phone points, not where it is, so creatures do not stay in place when you walk.

**Street Run.** 75 seconds through one of six real neighbourhoods. Or outside: it places things to collect on the streets around you and follows your position while the app is open.

## Not proven

These need real iPhones and have not run on one: a duel between two phones, following the phone's movement in Phantoms, a run on foot, and the sound of a system alarm.

## Looking at them

```bash
flutter run --dart-define=ASIDE=true
```

Their tests are in `app/test_aside/`, pictures of them in [docs/screenshots/aside](screenshots/aside).
