import 'package:material_ui/material_ui.dart';

import '../../design/look.dart';

/// Rows that belong together, on one card.
class Group extends StatelessWidget {
  const Group(this.children, {super.key, this.title, this.note, this.inset = 0});
  final List<Widget> children;
  final String? title, note;

  /// Where the lines between the rows start.
  final double inset;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Semantics(header: true, child: Text(title!, style: l.title(19))),
            ),
          DecoratedBox(
            decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, c) in children.indexed) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, indent: inset, color: l.raised),
                    c,
                  ],
                ],
              ),
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(note!, style: l.small(13.5)),
            ),
        ],
      ),
    );
  }
}

/// A row that opens something. [value] is how it is set now.
class GroupRow extends StatelessWidget {
  const GroupRow(
    this.title, {
    super.key,
    this.icon,
    this.color,
    this.value,
    this.about,
    this.onTap,
    this.red = false,
  });
  final String title;
  final IconData? icon;
  final Color? color;
  final String? value, about;
  final VoidCallback? onTap;
  final bool red;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? .45 : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color ?? l.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 22, color: Look.on(color ?? l.accent)),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: l.strong(16.5, red ? const Color(0xFFC4202F) : null)),
                        if (about != null) Text(about!, style: l.small(13.5)),
                      ],
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: l.small(15),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_sharp, size: 22, color: l.mute),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
