import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'look.dart';

/// Shows [child] through a filter, at any size.
class Filtered extends StatelessWidget {
  const Filtered(this.lens, this.inks, {super.key, required this.child, this.coarse = 1});
  final Lens lens;
  final Inks inks;
  final Widget child;

  /// Larger dots, for small previews.
  final double coarse;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final s = lens.shader(inks, box.maxWidth * MediaQuery.devicePixelRatioOf(context) * coarse);
      return s == null ? child : ImageFiltered(imageFilter: ui.ImageFilter.shader(s), child: child);
    },
  );
}

/// The filters, each shown on the picture itself.
class LensStrip extends StatefulWidget {
  const LensStrip({
    super.key,
    required this.value,
    required this.onPick,
    required this.sample,
    required this.inks,
    this.busy = false,
  });
  final Lens value;
  final ValueChanged<Lens> onPick;

  /// The picture under every filter: a photo, or what the camera sees.
  final WidgetBuilder sample;
  final Inks inks;
  final bool busy;
  @override
  State<LensStrip> createState() => _LensStripState();
}

class _LensStripState extends State<LensStrip> {
  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    _show(Duration.zero);
  }

  @override
  void didUpdateWidget(LensStrip old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _show(const Duration(milliseconds: 220));
  }

  /// Brings the chosen filter into view.
  void _show(Duration time) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final c = _chosen.currentContext;
    if (c != null) Scrollable.ensureVisible(c, alignment: .5, duration: time, curve: Curves.easeOutCubic);
  });

  @override
  Widget build(BuildContext context) {
    final k = Look.of(context);
    return SizedBox(
      height: 82,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            for (final l in Lens.values)
              Semantics(
                key: l == widget.value ? _chosen : null,
                container: true,
                button: true,
                selected: l == widget.value,
                label: l.label,
                onTap: () => widget.onPick(l),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onPick(l),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          width: 58,
                          height: 56,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: l == widget.value ? k.accent : const Color(0x00000000),
                              width: 2.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Filtered(l, widget.inks, coarse: 3.2, child: widget.sample(context)),
                                if (widget.busy && l == widget.value)
                                  Padding(
                                    padding: const EdgeInsets.all(13),
                                    child: CircularProgressIndicator(strokeWidth: 3, color: k.text),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.label,
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                          style: k.small(12, l == widget.value ? k.text : k.mute),
                        ),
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
