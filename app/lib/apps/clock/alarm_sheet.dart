import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/alerts.dart';
import '../../core/services/clockwork.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'clock.dart';

/// Opens the sheet for [a], or for a new alarm.
Future<void> editAlarm(BuildContext context, Alarm? a) async {
  final how = await showInkSheet<Waker>(context, (_) => _Sheet(a));
  if (how != null && context.mounted) sayHow(context, how);
}

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet(this.old);
  final Alarm? old;
  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  late Alarm _a = widget.old ?? Alarm(id: newUuid(), hour: 7, minute: 0);
  late final _label = TextEditingController(text: _a.label);
  late final Bell _bell;

  @override
  void initState() {
    super.initState();
    _bell = ref.read(bellProvider);
  }

  @override
  void dispose() {
    unawaited(_bell.stop());
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final nav = Navigator.of(context);
    ref.well();
    final how = await ref.read(clockworkProvider.notifier).save(_a.copy(label: _label.text.trim(), on: true));
    if (mounted) nav.pop(how);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), h24 = ref.watch(prefsProvider.select((p) => p.clock24));
    final now = ref.read(clockProvider)(), due = _a.after(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.old == null ? 'New alarm' : 'Change alarm', style: l.title(28))),
            Text(untilText(due.difference(now)), style: l.strong(15, l.mute)),
          ],
        ),
        const SizedBox(height: 8),
        _Wheels(
          hour: _a.hour,
          minute: _a.minute,
          h24: h24,
          onChanged: (h, m) => setState(() => _a = _a.copy(hour: h, minute: m)),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var d = 1; d <= 7; d++)
              Semantics(
                container: true,
                button: true,
                selected: _a.days.contains(d),
                label: weekdays[d - 1],
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    ref.tick();
                    final days = {..._a.days};
                    if (!days.remove(d)) days.add(d);
                    setState(() => _a = _a.copy(days: days));
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _a.days.contains(d) ? l.text : l.raised,
                    ),
                    child: Text(
                      weekdays[d - 1].substring(0, 1),
                      textScaler: TextScaler.noScaling,
                      style: l.strong(16, _a.days.contains(d) ? l.ground : l.text),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _label,
          maxLength: 30,
          style: l.body(17),
          textCapitalization: TextCapitalization.sentences,
          decoration: inkField(context, 'What for').copyWith(counterText: ''),
        ),
        const SizedBox(height: 16),
        Text('Tone', style: l.title(20)),
        const SizedBox(height: 8),
        TonePicker(_a.tone, onChanged: (t) => setState(() => _a = _a.copy(tone: t))),
        const SizedBox(height: 20),
        InkButton('Save', wide: true, onTap: _save),
        if (widget.old != null) ...[
          const SizedBox(height: 10),
          InkButton(
            'Delete alarm',
            quiet: true,
            wide: true,
            onTap: () async {
              final nav = Navigator.of(context);
              await ref.read(clockworkProvider.notifier).remove(_a.id);
              if (mounted) nav.pop();
            },
          ),
        ],
      ],
    );
  }
}

/// Every tone. A tap chooses it and plays it, another tap stops it.
class TonePicker extends ConsumerStatefulWidget {
  const TonePicker(this.value, {super.key, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;
  @override
  ConsumerState<TonePicker> createState() => _TonePickerState();
}

class _TonePickerState extends ConsumerState<TonePicker> {
  String? _plays;
  late final Bell _bell;

  @override
  void initState() {
    super.initState();
    _bell = ref.read(bellProvider);
  }

  @override
  void dispose() {
    if (_plays != null) unawaited(_bell.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: id, value: name) in Tones.all.entries)
          Semantics(
            container: true,
            button: true,
            selected: id == widget.value,
            child: GestureDetector(
              onTap: () {
                ref.tick();
                widget.onChanged(id);
                final stop = _plays == id;
                setState(() => _plays = stop ? null : id);
                unawaited(stop ? _bell.stop() : _bell.ring(id));
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.fromLTRB(12, 11, 16, 11),
                decoration: BoxDecoration(
                  color: id == widget.value ? l.text : l.raised,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _plays == id ? Icons.stop_sharp : Icons.play_arrow_sharp,
                      size: 20,
                      color: id == widget.value ? l.ground : l.text,
                    ),
                    const SizedBox(width: 6),
                    Text(name, style: l.strong(15, id == widget.value ? l.ground : l.text)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Hours and minutes on wheels.
class _Wheels extends StatefulWidget {
  const _Wheels({required this.hour, required this.minute, required this.h24, required this.onChanged});
  final int hour, minute;
  final bool h24;
  final void Function(int hour, int minute) onChanged;
  @override
  State<_Wheels> createState() => _WheelsState();
}

class _WheelsState extends State<_Wheels> {
  late final _h = FixedExtentScrollController(initialItem: widget.h24 ? widget.hour : widget.hour % 12);
  late final _m = FixedExtentScrollController(initialItem: widget.minute);
  late final _p = FixedExtentScrollController(initialItem: widget.hour ~/ 12);

  @override
  void dispose() {
    _h.dispose();
    _m.dispose();
    _p.dispose();
    super.dispose();
  }

  void _tell() {
    final h = _h.selectedItem % (widget.h24 ? 24 : 12);
    widget.onChanged(widget.h24 ? h : h + 12 * _p.selectedItem.clamp(0, 1), _m.selectedItem % 60);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    Widget wheel(FixedExtentScrollController c, List<String> items, String name, {bool loop = true}) {
      final kids = [
        for (final t in items)
          Center(
            child: Text(t, textScaler: TextScaler.noScaling, style: l.title(44)),
          ),
      ];
      final at = c.hasClients ? c.selectedItem % items.length : c.initialItem % items.length;
      return Expanded(
        child: Semantics(
          container: true,
          label: name,
          value: items[at],
          increasedValue: items[(at + 1) % items.length],
          decreasedValue: items[(at - 1) % items.length],
          onIncrease: () => c.jumpToItem(c.selectedItem + 1),
          onDecrease: () => c.jumpToItem(c.selectedItem - 1),
          excludeSemantics: true,
          child: ListWheelScrollView.useDelegate(
            controller: c,
            itemExtent: 54,
            diameterRatio: 1.7,
            squeeze: 1.02,
            overAndUnderCenterOpacity: .34,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: (_) => _tell(),
            childDelegate: loop
                ? ListWheelChildLoopingListDelegate(children: kids)
                : ListWheelChildListDelegate(children: kids),
          ),
        ),
      );
    }

    return SizedBox(
      height: 182,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 58,
            decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(18)),
          ),
          Row(
            children: [
              const SizedBox(width: 10),
              wheel(_h, [
                for (var i = 0; i < (widget.h24 ? 24 : 12); i++)
                  widget.h24 ? '$i'.padLeft(2, '0') : '${i == 0 ? 12 : i}',
              ], 'Hour'),
              Text(':', textScaler: TextScaler.noScaling, style: l.title(44)),
              wheel(_m, [for (var i = 0; i < 60; i++) '$i'.padLeft(2, '0')], 'Minute'),
              if (!widget.h24) wheel(_p, const ['AM', 'PM'], 'Half of the day', loop: false),
              const SizedBox(width: 10),
            ],
          ),
        ],
      ),
    );
  }
}
