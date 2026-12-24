import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/content/catalogue.dart';
import '../core/content/lessons.dart';
import '../core/content/operations.dart';
import '../core/content/places.dart';
import '../core/content/research.dart';
import '../core/content/vehicles.dart';
import '../core/services/game.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

typedef Hit = ({String title, String kind, String app, String route});

/// Everything on the phone that can be found by name.
List<Hit> searchAll(String q, bool Function(String app) canOpen, bool Function(String app) installed) {
  final s = q.trim().toLowerCase();
  if (s.isEmpty) return const [];
  final all = <Hit>[
    for (final a in catalogue)
      (title: a.name, kind: installed(a.id) ? a.category : 'In Depot', app: a.id, route: '/app/${a.id}'),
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
    shape: const RoundedRectangleBorder(),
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
    final hits = searchAll(_q, w.canOpen, w.isInstalled);
    return FractionallySizedBox(
      heightFactor: .94,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Hue.paper, width: 5)),
        ),
        padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            TextField(
              autofocus: false,
              style: Type.body(17),
              cursorColor: Hue.flare,
              textInputAction: TextInputAction.search,
              decoration: inkField(
                'Apps, places, jobs, abilities',
                suffix: const Icon(Icons.search_sharp, color: Hue.mute),
              ),
              onChanged: (v) => setState(() => _q = v),
              onSubmitted: (_) {
                if (hits.isNotEmpty) widget.onOpen(hits.first.route);
              },
            ),
            const SizedBox(height: 14),
            Expanded(
              child: _q.trim().isEmpty
                  ? GridView.builder(
                      padding: const EdgeInsets.only(bottom: 30),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 104,
                        mainAxisExtent: 104,
                      ),
                      itemCount: apps.length,
                      itemBuilder: (_, i) => Semantics(
                        container: true,
                        button: true,
                        label: apps[i].name,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onOpen('/app/${apps[i].id}'),
                          child: ExcludeSemantics(
                            child: Column(
                              children: [
                                AppIcon(apps[i].id, size: 58, dim: !w.canOpen(apps[i].id)),
                                const SizedBox(height: 7),
                                Text(apps[i].name, style: Type.body(13)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : hits.isEmpty
                  ? const Empty('Nothing by that name', 'Try part of a word.')
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 30),
                      itemCount: hits.length,
                      itemBuilder: (_, i) => Panel(
                        color: Hue.ink,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        onTap: () => widget.onOpen(hits[i].route),
                        child: Row(
                          children: [
                            AppIcon(hits[i].app, size: 36),
                            const SizedBox(width: 14),
                            Expanded(child: Text(hits[i].title, style: Type.strong(16))),
                            Text(hits[i].kind, style: Type.body(13, Hue.mute)),
                          ],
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
