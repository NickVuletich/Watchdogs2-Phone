import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/content/catalogue.dart';
import '../core/content/lessons.dart';
import '../core/content/operations.dart';
import '../core/content/places.dart';
import '../core/content/research.dart';
import '../core/content/vehicles.dart';
import '../core/services/contacts.dart';
import '../core/services/game.dart';
import '../design/icons.dart';
import '../design/look.dart';
import '../design/pictures.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

typedef Hit = ({String title, String kind, String app, String route});

/// Pages inside apps that are worth a way of their own.
const _pages = [
  ('Targets', '/app/ops/targets'),
  ('Circuits', '/app/ops/circuits'),
  ('Awards', '/app/ops/awards'),
  ('Botnet', '/app/research/botnet'),
  ('City feed', '/app/scout/feed'),
  ('Song Finder', '/app/deck/find'),
  ('Sensors', '/app/settings/sensors'),
  ('Privacy check', '/app/settings/check'),
  ('Home control', '/app/settings/home'),
];

/// Everything on the phone that can be found by name.
List<Hit> searchAll(
  String q,
  bool Function(String app) canOpen,
  bool Function(String app) installed, [
  List<Contact> contacts = const [],
]) {
  final s = q.trim().toLowerCase();
  if (s.isEmpty) return const [];
  final all = <Hit>[
    for (final c in contacts) (title: c.name, kind: 'Contact', app: 'crew', route: '/app/crew/${c.id}'),
    for (final a in catalogue)
      (title: a.name, kind: installed(a.id) ? a.category : 'In App Shop', app: a.id, route: '/app/${a.id}'),
    for (final (name, route) in _pages)
      (title: name, kind: appById[route.split('/')[2]]!.name, app: route.split('/')[2], route: route),
    for (final o in operations) (title: o.name, kind: o.kind.label, app: 'ops', route: '/app/ops/${o.id}'),
    for (final p in places) (title: p.name, kind: p.kind, app: 'atlas', route: '/app/atlas?place=${p.id}'),
    for (final a in abilities)
      (title: a.name, kind: 'Ability', app: 'research', route: '/app/research/${a.id}'),
    for (final v in vehicles) (title: v.name, kind: 'Vehicle', app: 'wheels', route: '/app/wheels/${v.id}'),
    for (final a in articles) (title: a.title, kind: 'Help', app: 'guide', route: '/app/guide/${a.id}'),
    for (final l in lessons) (title: l.title, kind: 'Lesson', app: 'guide', route: '/app/guide/${l.id}'),
  ];
  final hits = [
    for (final h in all)
      if (h.title.toLowerCase().contains(s) && (canOpen(h.app) || h.route == '/app/${h.app}')) h,
  ];
  int rank(Hit h) => h.title.toLowerCase().startsWith(s) ? 0 : 1;
  hits.sort((a, b) => rank(a).compareTo(rank(b)));
  return hits.take(30).toList();
}

Future<void> showDrawerSheet(BuildContext context) {
  // The rail that opened this goes away with the keyboard up, so its context
  // cannot be used later.
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Hue.ink,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => _Drawer(
      onOpen: (r) {
        Navigator.pop(c);
        router.push(r);
      },
    ),
  );
}

class _Drawer extends ConsumerStatefulWidget {
  const _Drawer({required this.onOpen});
  final void Function(String) onOpen;
  @override
  ConsumerState<_Drawer> createState() => _DrawerState();
}

class _DrawerState extends ConsumerState<_Drawer> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider);
    final apps = [
      for (final a in catalogue)
        if (w.isInstalled(a.id)) a,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final hits = searchAll(_q, w.canOpen, w.isInstalled, ref.watch(contactsProvider));
    const l = Look.shell;
    return FractionallySizedBox(
      heightFactor: .94,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: Hue.line, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 14),
            TextField(
              autofocus: false,
              style: l.body(18),
              cursorColor: Hue.flare,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Apps, people, places, jobs',
                hintStyle: l.body(18, Hue.mute),
                prefixIcon: const Icon(Icons.search_sharp, color: Hue.paper, size: 26),
                filled: true,
                fillColor: Hue.ink3,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Hue.flare, width: 2),
                ),
              ),
              onChanged: (v) => setState(() => _q = v),
              onSubmitted: (_) {
                if (hits.isNotEmpty) widget.onOpen(hits.first.route);
              },
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _q.trim().isEmpty
                  ? ListView(
                      padding: const EdgeInsets.only(bottom: 30),
                      children: [
                        LayoutBuilder(
                          builder: (_, box) => Wrap(
                            runSpacing: 14,
                            children: [
                              for (final a in apps)
                                SizedBox(
                                  width: box.maxWidth / (box.maxWidth ~/ 88),
                                  child: Semantics(
                                    container: true,
                                    button: true,
                                    label: a.name,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => widget.onOpen('/app/${a.id}'),
                                      child: ExcludeSemantics(
                                        child: Column(
                                          children: [
                                            AppIcon(a.id, size: 64, dim: !w.canOpen(a.id)),
                                            const SizedBox(height: 5),
                                            Text(
                                              a.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Type.body(13.5, Hue.paper, 560),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Heading('Straight to', top: 26),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (name, route) in _pages)
                              if (w.canOpen(route.split('/')[2]))
                                Semantics(
                                  container: true,
                                  button: true,
                                  child: GestureDetector(
                                    onTap: () => widget.onOpen(route),
                                    child: Container(
                                      padding: const EdgeInsets.fromLTRB(9, 8, 15, 8),
                                      constraints: const BoxConstraints(minHeight: 46),
                                      decoration: BoxDecoration(
                                        color: Hue.ink3,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AppIcon(route.split('/')[2], size: 28),
                                          const SizedBox(width: 9),
                                          Flexible(child: Text(name, style: l.strong(15))),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ],
                    )
                  : hits.isEmpty
                  ? const Empty('Nothing by that name', 'Try part of a word.')
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 30),
                      itemCount: hits.length,
                      itemBuilder: (_, i) => Semantics(
                        container: true,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onOpen(hits[i].route),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                _Thumb(hits[i]),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(hits[i].title, style: l.strong(16.5)),
                                      Text(hits[i].kind, style: l.small(13.5)),
                                    ],
                                  ),
                                ),
                                if (_picture(hits[i]) != null) AppIcon(hits[i].app, size: 28),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a result looks like, where there is a picture of it.
AssetImage? _picture(Hit h) {
  final id = h.route.split(RegExp('[/=]')).last;
  if (operationById.containsKey(id) && h.app == 'ops') return Art.job(id);
  if (placeById.containsKey(id) && h.app == 'atlas') return Art.place(id);
  if (vehicleById.containsKey(id) && h.app == 'wheels') return Art.car(id);
  if (h.app == 'guide' && lessonById.containsKey(id)) return Art.guide(id);
  return null;
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.h);
  final Hit h;
  @override
  Widget build(BuildContext context) {
    final picture = _picture(h);
    if (h.kind == 'Contact') {
      return Portrait(h.title, Hue.dusk, id: h.route.split('/').last, size: 52);
    }
    if (picture == null) {
      return SizedBox(width: 52, height: 52, child: Center(child: AppIcon(h.app, size: 46)));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 52,
        height: 52,
        color: Hue.ink3,
        child: Pic(
          picture,
          align: const Alignment(0, -.3),
          fit: h.app == 'wheels' ? BoxFit.contain : BoxFit.cover,
        ),
      ),
    );
  }
}
