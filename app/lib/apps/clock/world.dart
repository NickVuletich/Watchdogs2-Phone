import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/services/alerts.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/dial.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';

/// Zones by the city people look for.
const worldCities = {
  'San Francisco': 'America/Los_Angeles', 'Los Angeles': 'America/Los_Angeles', //
  'Vancouver': 'America/Vancouver', 'Denver': 'America/Denver', 'Phoenix': 'America/Phoenix',
  'Chicago': 'America/Chicago', 'Mexico City': 'America/Mexico_City', 'New York': 'America/New_York',
  'Toronto': 'America/Toronto', 'Miami': 'America/New_York', 'Bogotá': 'America/Bogota',
  'Lima': 'America/Lima', 'Santiago': 'America/Santiago', 'Buenos Aires': 'America/Argentina/Buenos_Aires',
  'São Paulo': 'America/Sao_Paulo', 'Reykjavík': 'Atlantic/Reykjavik', 'London': 'Europe/London',
  'Dublin': 'Europe/Dublin', 'Lisbon': 'Europe/Lisbon', 'Madrid': 'Europe/Madrid', 'Paris': 'Europe/Paris',
  'Amsterdam': 'Europe/Amsterdam', 'Berlin': 'Europe/Berlin', 'Zurich': 'Europe/Zurich',
  'Vienna': 'Europe/Vienna', 'Rome': 'Europe/Rome', 'Zagreb': 'Europe/Zagreb', 'Belgrade': 'Europe/Belgrade',
  'Prague': 'Europe/Prague', 'Stockholm': 'Europe/Stockholm', 'Warsaw': 'Europe/Warsaw',
  'Athens': 'Europe/Athens', 'Helsinki': 'Europe/Helsinki', 'Kyiv': 'Europe/Kyiv',
  'Istanbul': 'Europe/Istanbul',
  'Cairo': 'Africa/Cairo',
  'Lagos': 'Africa/Lagos',
  'Nairobi': 'Africa/Nairobi',
  'Johannesburg': 'Africa/Johannesburg', 'Dubai': 'Asia/Dubai', 'Karachi': 'Asia/Karachi',
  'Mumbai': 'Asia/Kolkata', 'Kathmandu': 'Asia/Kathmandu', 'Dhaka': 'Asia/Dhaka', 'Bangkok': 'Asia/Bangkok',
  'Jakarta': 'Asia/Jakarta', 'Singapore': 'Asia/Singapore', 'Hong Kong': 'Asia/Hong_Kong',
  'Shanghai': 'Asia/Shanghai', 'Manila': 'Asia/Manila', 'Perth': 'Australia/Perth', 'Seoul': 'Asia/Seoul',
  'Tokyo': 'Asia/Tokyo', 'Adelaide': 'Australia/Adelaide', 'Sydney': 'Australia/Sydney',
  'Auckland': 'Pacific/Auckland', 'Honolulu': 'Pacific/Honolulu', 'Anchorage': 'America/Anchorage',
};

final _zonesProvider = FutureProvider<void>((_) => loadZones());

/// The time in [city]. Its own fields read as the wall clock there.
DateTime? _there(String city, DateTime now) {
  try {
    final t = tz.TZDateTime.from(now, tz.getLocation(worldCities[city]!));
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  } on Object {
    return null;
  }
}

String _distance(DateTime there, DateTime now) {
  final m = there
      .difference(DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second))
      .inMinutes;
  final day = DateTime(there.year, there.month, there.day).difference(DateTime(now.year, now.month, now.day));
  final when = day.inHours > 12 ? 'Tomorrow' : (day.inHours < -12 ? 'Yesterday' : 'Today');
  if (m == 0) return '$when, same time as here';
  final h = m.abs() ~/ 60, rest = m.abs() % 60;
  return '$when, ${[if (h > 0) '$h h', if (rest > 0) '$rest min'].join(' ')} ${m > 0 ? 'ahead' : 'behind'}';
}

class WorldPage extends ConsumerWidget {
  const WorldPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(_zonesProvider).hasValue) return const SizedBox();
    final l = Look.of(context), now = ref.watch(tickProvider);
    final h24 = ref.watch(prefsProvider.select((p) => p.clock24));
    final own =
        (ref.watch(docsProvider('clock'))['cities']?['list'] as List? ??
                const ['San Francisco', 'New York', 'London', 'Tokyo'])
            .cast<String>()
            .where(worldCities.containsKey)
            .toList();
    void save(List<String> list) => ref.read(docsProvider('clock').notifier).put('cities', {'list': list});
    return ReorderableListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      proxyDecorator: (child, _, _) => Themed(
        look: l,
        child: Material(color: l.raised, borderRadius: BorderRadius.circular(22), child: child),
      ),
      onReorderItem: (a, b) {
        final list = [...own];
        save(list..insert(b, list.removeAt(a)));
      },
      footer: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: InkButton(
          'Add a city',
          icon: Icons.add_sharp,
          wide: true,
          quiet: true,
          onTap: () async {
            final c = await showInkSheet<String>(context, (_) => _Search(own));
            if (c != null) save([...own, c]);
          },
        ),
      ),
      children: [
        for (final c in own)
          if (_there(c, now) case final t?)
            Padding(
              key: ValueKey(c),
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(22)),
                child: Row(
                  children: [
                    // A dark face where it is night.
                    if (t.hour >= 6 && t.hour < 19)
                      ClockDial(t, size: 56, seconds: false)
                    else
                      ClockDial(
                        t,
                        size: 56,
                        seconds: false,
                        face: const Color(0xFF1F3042),
                        ink: const Color(0xFFFFFFFF),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(child: Text(c, style: l.title(23))),
                              const SizedBox(width: 6),
                              Text.rich(
                                TextSpan(
                                  text: clockText(t, h24: h24),
                                  style: l.title(28),
                                  children: [
                                    if (!h24)
                                      TextSpan(text: t.hour < 12 ? ' AM' : ' PM', style: l.title(14, l.mute)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Text(_distance(t, now), style: l.small(13.5)),
                        ],
                      ),
                    ),
                    IconTap(
                      Icons.close_sharp,
                      'Remove $c',
                      size: 20,
                      color: l.mute,
                      onTap: () => save([...own]..remove(c)),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _Search extends StatefulWidget {
  const _Search(this.own);
  final List<String> own;
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), q = _q.trim().toLowerCase();
    final hits = [
      for (final c in worldCities.keys.toList()..sort())
        if (!widget.own.contains(c) && c.toLowerCase().contains(q)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add a city', style: l.title(28)),
        const SizedBox(height: 14),
        TextField(
          autofocus: true,
          autocorrect: false,
          style: l.body(17),
          decoration: inkField(context, 'City', prefix: Icon(Icons.search_sharp, color: l.mute)),
          onChanged: (v) => setState(() => _q = v),
        ),
        const SizedBox(height: 8),
        if (hits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text('Not in the list. Try a large city in the same zone.', style: l.body(15, l.mute)),
          ),
        for (final c in hits.take(12))
          Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: () => Navigator.pop(context, c),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
                child: Text(c, style: l.title(20)),
              ),
            ),
          ),
      ],
    );
  }
}
