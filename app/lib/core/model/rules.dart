import '../content/operations.dart';
import '../content/people.dart';
import '../content/places.dart';
import '../content/records.dart';
import 'events.dart';
import 'modifiers.dart';
import 'world.dart';

/// Things that follow from an event. Every draft has a fixed id, so running
/// this again after a crash can never pay twice.
List<Draft> consequences(World w, GameEvent e) {
  final out = <Draft>[];

  for (final o in operations) {
    if (w.opAvailable(o) && w.stepOf(o) >= o.steps.length) {
      final m = w.mods;
      out.add(
        Draft(Ev.opDone, {
          'op': o.id,
          'reward': o.reward.scale(scrip: 1 + m[Mod.scripBonus], reach: 1 + m[Mod.reachBonus]).toJson(),
        }, 'opDone:${o.id}'),
      );
    }
  }

  if (e.type == Ev.photoTaken) {
    for (final c in challenges) {
      if (!w.challengesDone.contains(c.id) && photoFits(c, e)) {
        out.add(
          Draft(Ev.challengeDone, {
            'challenge': c.id,
            'reward': Reward(
              signal: c.signal,
              scrip: c.scrip,
            ).scale(signal: 1 + w.mods[Mod.fieldBonus]).toJson(),
          }, 'challenge:${c.id}'),
        );
      }
    }
  }

  if (w.level > w.announcedLevel) {
    final l = w.announcedLevel + 1;
    out.add(Draft(Ev.levelUp, {'level': l}, 'level:$l'));
  }

  for (final r in records) {
    if (!w.earned.contains(r.id) && r.progress(w) >= r.goal) {
      out.add(
        Draft(Ev.recordEarned, {
          'record': r.id,
          'name': r.name,
          'reward': Reward(scrip: r.scrip).toJson(),
        }, 'record:${r.id}'),
      );
    }
  }
  return out;
}

bool photoFits(Challenge c, GameEvent photo) {
  if (c.filter != null && photo.data['filter'] != c.filter) return false;
  if (c.kind != null && placeById[photo.data['place']]?.kind != c.kind) return false;
  if (c.hours case (final from, final to)) {
    final h = photo.at.toLocal().hour;
    final inside = from < to ? h >= from && h < to : h >= from || h < to;
    if (!inside) return false;
  }
  return true;
}

/// Messages a person has sent so far.
List<Message> arrivedMessages(World w, String person) => [
  for (final m in threads[person] ?? const <Message>[])
    if (m.after == null || w.opsDone.containsKey(m.after)) m,
];

int unreadMessages(World w) => threads.keys.fold(
  0,
  (n, p) => n + arrivedMessages(w, p).where((m) => !w.readMessages.contains(m.id)).length,
);
