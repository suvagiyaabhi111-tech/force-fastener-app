import 'package:flutter/material.dart';

import '../data/store.dart';
import '../l10n/app_localizations.dart';
import '../model/book.dart';
import '../platform/device.dart';
import '../pricelist/painter.dart' show headKey, paintSwatch, paintVariantMark;
import 'theme.dart';

// ---------------- app scope ----------------

/// Gives every screen the app's data ([AppStore]) and the phone ([Device]).
class AppScope extends InheritedNotifier<AppStore> {
  const AppScope({super.key, required AppStore store, required this.device, required super.child}) : super(notifier: store);

  final Device device;
}

extension AppContext on BuildContext {
  /// The data; the widget redraws when it changes. Use in build methods.
  AppStore get store => dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// The data without redrawing; use in button handlers.
  AppStore get storeNow => getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  Device get device => getInheritedWidgetOfExactType<AppScope>()!.device;

  L10n get t => L10n.of(this);

  bool get gu => L10n.of(this).localeName == 'gu';
}

// ---------------- toast ----------------

OverlayEntry? _toastEntry;

/// A short message over everything: at the bottom on the main screens, at the top over sheets.
void showToast(BuildContext context, String message, {bool error = false}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final top = !(ModalRoute.of(context)?.isFirst ?? true);
  final old = _toastEntry;
  if (old != null && old.mounted) old.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      error: error,
      top: top,
      onDone: () {
        if (entry.mounted) entry.remove();
        if (_toastEntry == entry) _toastEntry = null;
      },
    ),
  );
  _toastEntry = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({required this.message, required this.error, required this.top, required this.onDone});

  final String message;
  final bool error;
  final bool top;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final pad = MediaQuery.paddingOf(context);
    final text = Text(
      widget.message,
      textAlign: TextAlign.center,
      style: body(14, Palette.white, weight: FontWeight.w600, height: 1.35),
    );
    final box = Material(
      color: widget.error ? pal.danger : const Color(0xFF12233A),
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      elevation: 6,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11), child: text),
    );
    return Positioned(
      left: 16,
      right: 16,
      top: widget.top ? pad.top + 12 : null,
      bottom: widget.top ? null : pad.bottom + 62 + 14,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final v = _c.value;
            final o = v < 0.06 ? v / 0.06 : (v > 0.92 ? (1 - v) / 0.08 : 1.0);
            return Opacity(opacity: o.clamp(0.0, 1.0).toDouble(), child: child);
          },
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: box),
          ),
        ),
      ),
    );
  }
}

// ---------------- sheets and dialogs ----------------

/// Opens a sheet from the bottom, like the old app's sheets. It moves up above the keyboard.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) {
  final pal = context.pal;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: pal.surface,
    barrierColor: const Color(0x80060E1A),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    clipBehavior: Clip.antiAlias,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: builder(ctx),
    ),
  );
}

/// The inside of a sheet: grab bar, title with a close button, scrolling body, and an optional footer.
class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, required this.title, this.kicker, required this.children, this.footer});

  final String title;
  final String? kicker;
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final maxH = MediaQuery.sizeOf(context).height * 0.94;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Grab(),
            SheetHead(title: title, kicker: kicker),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
              ),
            ),
            if (footer != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: pal.surface,
                  border: Border(top: BorderSide(color: pal.lineSoft)),
                ),
                child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: footer),
              ),
          ],
        ),
      ),
    );
  }
}

class _Grab extends StatelessWidget {
  const _Grab();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(color: context.pal.line, borderRadius: BorderRadius.circular(2)),
    ),
  );
}

/// Title row of a sheet or full-screen editor: small gold kicker, title, close button.
class SheetHead extends StatelessWidget {
  const SheetHead({super.key, required this.title, this.kicker, this.onClose});

  final String title;
  final String? kicker;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final k = kicker;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: pal.lineSoft)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (k != null && k.isNotEmpty)
                    Text(
                      caps(k, context.gu),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: eyebrow(pal.goldInk, gu: context.gu, size: 10.5),
                    ),
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(17, FontWeight.w800, pal.text, height: 1.25)),
                ],
              ),
            ),
            IconButton(
              onPressed: onClose ?? () => Navigator.of(context).maybePop(),
              tooltip: context.t.close,
              icon: Icon(Icons.close_rounded, color: pal.muted, size: 24),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks a yes/no question in a small sheet. True when the person taps [ok].
Future<bool> confirmBox(BuildContext context, {required String text, required String ok, String? cancel, bool danger = false}) async {
  final r = await showSheet<bool>(context, (ctx) {
    final pal = ctx.pal;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Grab(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                Text(text, style: display(16.5, FontWeight.w700, pal.text, height: 1.45)),
                BtnRow(
                  children: [
                    AppButton(label: cancel ?? ctx.t.cancel, onPressed: () => Navigator.of(ctx).pop(false)),
                    AppButton(label: ok, kind: danger ? BtnKind.danger : BtnKind.primary, onPressed: () => Navigator.of(ctx).pop(true)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  });
  return r ?? false;
}

// ---------------- buttons ----------------

enum BtnKind { normal, primary, wa, danger, ghost }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.icon,
    this.leading,
    this.onPressed,
    this.kind = BtnKind.normal,
    this.small = false,
  });

  final String label;
  final IconData? icon;

  /// Drawn before the label instead of an icon.
  final Widget? leading;
  final VoidCallback? onPressed;
  final BtnKind kind;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final Color bg;
    final Color fg;
    final Color border;
    switch (kind) {
      case BtnKind.primary:
        bg = pal.accent;
        fg = pal.onAccent;
        border = pal.accent;
      case BtnKind.wa:
        bg = pal.wa;
        fg = Palette.white;
        border = pal.wa;
      case BtnKind.danger:
        bg = pal.surface;
        fg = pal.danger;
        border = Color.lerp(pal.line, pal.danger, 0.35)!;
      case BtnKind.ghost:
        bg = const Color(0x00000000);
        fg = pal.accent;
        border = const Color(0x00000000);
      case BtnKind.normal:
        bg = pal.surface;
        fg = pal.text;
        border = pal.line;
    }
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(small ? 9 : 11);
    final lead = leading ?? (icon == null ? null : Icon(icon, size: small ? 17 : 19, color: fg));
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: small ? 36 : 44),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: kind == BtnKind.ghost ? 10 : (small ? 12 : 16), vertical: 6),
              // One Text with the icon inside, so the button works in any row, wraps to a
              // second line when narrow, and never needs flexible space.
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (lead != null)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(padding: const EdgeInsets.only(right: 8), child: lead),
                        ),
                      TextSpan(text: label),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: body(small ? 13.5 : 14.5, fg, weight: FontWeight.w600, height: 1.15),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Buttons side by side when there is room (each at least 140 wide), else one under the other.
class BtnRow extends StatelessWidget {
  const BtnRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final n = children.length;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (c.maxWidth >= n * 140 * scale + (n - 1) * 10) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [for (final w in children) Expanded(child: w)],
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: children);
      },
    );
  }
}

// ---------------- segmented control and chips ----------------

/// A row of choices where one is picked, like Regular / Bill.
class Seg<T> extends StatelessWidget {
  const Seg({super.key, required this.options, required this.value, required this.onChanged, this.full = false, this.compact = false});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// Fills the width, each choice the same size.
  final bool full;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final buttons = [
      for (final (v, label) in options) _SegButton(label: label, selected: v == value, compact: compact, onTap: () => onChanged(v)),
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: pal.surface2,
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
        spacing: 2,
        children: [for (final b in buttons) full ? Expanded(child: b) : b],
      ),
    );
  }
}

class _SegButton extends StatelessWidget {
  const _SegButton({required this.label, required this.selected, required this.compact, required this.onTap});

  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? pal.surface : const Color(0x00000000),
        elevation: selected ? 1 : 0,
        shadowColor: const Color(0x4011233A),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: 7),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: body(compact ? 12.5 : 13, selected ? pal.text : pal.muted, weight: FontWeight.w600, height: 1.1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A category chip on the Rates tab.
class CatChip extends StatelessWidget {
  const CatChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final fg = selected ? Palette.white : pal.text;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? pal.bar : pal.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? pal.bar : pal.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (icon != null) Icon(icon, size: 16, color: fg),
                  Text(label, maxLines: 1, style: body(13, fg, weight: FontWeight.w600, height: 1.1)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chip that is on (✓) or off, for choosing types and sizes.
class ToggleChip extends StatelessWidget {
  const ToggleChip({super.key, required this.label, required this.on, required this.onTap, this.leading});

  final String label;
  final bool on;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Semantics(
      checked: on,
      child: Material(
        color: on ? pal.mix(pal.accent, 0.10) : pal.surface,
        shape: StadiumBorder(side: BorderSide(color: on ? pal.accent : pal.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (on) Text('✓', style: body(13, pal.accent, weight: FontWeight.w800, height: 1.1)),
                  ?leading,
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: body(13, on ? pal.text : pal.muted, weight: FontWeight.w600, height: 1.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum TagKind { plain, gold, up, blue }

class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.kind = TagKind.plain});

  final String label;
  final TagKind kind;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final (Color fg, Color bg, Color border) = switch (kind) {
      TagKind.gold => (pal.goldInk, pal.mix(Palette.gold, 0.10), Color.lerp(pal.line, Palette.gold, 0.45)!),
      TagKind.up => (pal.ok, pal.mix(pal.ok, 0.09), Color.lerp(pal.line, pal.ok, 0.35)!),
      TagKind.blue => (pal.accent, pal.mix(pal.accent, 0.08), Color.lerp(pal.line, pal.accent, 0.35)!),
      TagKind.plain => (pal.muted, pal.surface2, pal.line),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: body(11.5, fg, weight: FontWeight.w600, height: 1.1),
      ),
    );
  }
}

// ---------------- boxes and lists ----------------

/// A white card with an optional heading.
class CardBox extends StatelessWidget {
  const CardBox({super.key, this.title, required this.children, this.gap = 14});

  final String? title;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final heading = title;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [
          if (heading != null) Text(heading, style: display(15, FontWeight.w800, pal.text, height: 1.25)),
          ...children,
        ],
      ),
    );
  }
}

/// Rows in a white box with lines between them.
class ListBox extends StatelessWidget {
  const ListBox({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) Divider(height: 1, thickness: 1, color: pal.lineSoft), children[i]],
        ],
      ),
    );
  }
}

/// One row of a list: a name with a line under it, and something at the end.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.name, this.sub, this.tags, this.trailing, this.onTap, this.current = false});

  final String name;
  final String? sub;
  final List<Widget>? tags;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final s = sub;
    final tg = tags;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(15.5, FontWeight.w700, pal.text, height: 1.25)),
                  if (s != null && s.isNotEmpty)
                    Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: body(12.5, pal.muted, height: 1.3)),
                  if (tg != null && tg.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: tg),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
    return Material(
      color: current ? pal.mix(Palette.gold, 0.09) : pal.surface,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
    child: Text(caps(text, context.gu), style: eyebrow(context.pal.muted, gu: context.gu)),
  );
}

/// A note with an optional button, in blue (info) or amber.
class NoteBanner extends StatelessWidget {
  const NoteBanner({super.key, required this.text, this.action, this.onAction, this.info = true});

  final String text;
  final String? action;
  final VoidCallback? onAction;
  final bool info;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final a = action;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: info ? pal.mix(pal.accent, 0.08) : pal.warnBg,
        border: Border.all(color: Color.lerp(info ? pal.accent : pal.warn, pal.surface, 0.72)!),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text(text, style: body(14, pal.text, height: 1.4)),
          if (a != null) AppButton(label: a, small: true, onPressed: onAction),
        ],
      ),
    );
  }
}

/// An empty state: a dashed-looking box with a line of text and maybe a button.
class EmptyBox extends StatelessWidget {
  const EmptyBox({super.key, required this.text, this.button});

  final String text;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(text, style: body(14.5, pal.muted)),
          ?button,
        ],
      ),
    );
  }
}

/// A section that opens and closes, like the old app's "+ / −" rows.
class Disclose extends StatefulWidget {
  const Disclose({super.key, required this.title, required this.child, this.open = false, this.onToggle});

  final String title;
  final Widget child;
  final bool open;
  final ValueChanged<bool>? onToggle;

  @override
  State<Disclose> createState() => _DiscloseState();
}

class _DiscloseState extends State<Disclose> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: pal.lineSoft)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              setState(() => _open = !_open);
              widget.onToggle?.call(_open);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(child: Text(widget.title, style: display(14, FontWeight.w700, pal.text, height: 1.25))),
                  Text(_open ? '−' : '+', style: body(20, pal.muted, height: 1)),
                ],
              ),
            ),
          ),
          if (_open) Padding(padding: const EdgeInsets.only(bottom: 6), child: widget.child),
        ],
      ),
    );
  }
}

// ---------------- inputs ----------------

/// A label over a field.
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.help, this.error});

  final String label;
  final Widget child;
  final String? help;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final h = help;
    final e = error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(label, style: body(13, pal.muted, weight: FontWeight.w600, height: 1.2)),
        child,
        if (h != null && h.isNotEmpty) Text(h, style: body(12.5, pal.muted)),
        if (e != null && e.isNotEmpty) Text(e, style: body(13, pal.danger)),
      ],
    );
  }
}

/// The app's text box.
class AppInput extends StatelessWidget {
  const AppInput({
    super.key,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.bad = false,
    this.money = false,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
    this.dirty = false,
    this.numeric = false,
    this.semanticLabel,
  });

  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;

  /// Shows a red border.
  final bool bad;

  /// Shows ₹ in front.
  final bool money;
  final bool autofocus;
  final TextAlign textAlign;

  /// Changed but not saved yet (gold).
  final bool dirty;

  /// Montserrat figures, for prices in the price editor.
  final bool numeric;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(numeric ? 9 : 11),
      borderSide: BorderSide(color: c, width: w),
    );
    final idle = bad ? pal.danger : (dirty ? Palette.gold : pal.line);
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboardType,
      textAlign: textAlign,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: numeric ? display(15.5, FontWeight.w600, pal.text, height: 1.2) : body(16, pal.text, height: 1.3),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: numeric ? display(15.5, FontWeight.w500, pal.muted, height: 1.2) : body(16, pal.muted, height: 1.3),
        isDense: true,
        filled: true,
        fillColor: dirty ? pal.dirty : pal.surface,
        prefixText: money ? '₹ ' : null,
        prefixStyle: body(16, pal.muted, weight: FontWeight.w600),
        contentPadding: numeric
            ? const EdgeInsets.symmetric(horizontal: 4, vertical: 12)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        border: border(idle),
        enabledBorder: border(idle),
        focusedBorder: border(bad ? pal.danger : pal.accent, 2),
      ),
    );
    final label = semanticLabel;
    return label == null ? field : Semantics(label: label, child: field);
  }
}

/// Search box with a clear button.
class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.controller, required this.hint, required this.onChanged, this.clearLabel});

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final String? clearLabel;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.search,
      style: body(16, pal.text, height: 1.3),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: body(16, pal.muted, height: 1.3),
        isDense: true,
        filled: true,
        fillColor: pal.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        prefixIcon: Icon(Icons.search_rounded, color: pal.muted, size: 21),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: clearLabel,
                icon: Icon(Icons.close_rounded, color: pal.muted, size: 20),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        border: border(pal.line),
        enabledBorder: border(pal.line),
        focusedBorder: border(pal.accent, 2),
      ),
    );
  }
}

/// A checkbox with its label; the whole row is tappable.
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.label, required this.value, required this.onChanged, this.bold = false});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          spacing: 6,
          children: [
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            Expanded(
              child: Text(label, style: bold ? display(14.5, FontWeight.w700, pal.text, height: 1.25) : body(14.5, pal.text, height: 1.35)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- marks ----------------

/// The swatch of a finish, or the screw head of a CSK / PAN column.
class VariantMark extends StatelessWidget {
  const VariantMark(this.variant, {super.key, this.size = 15});

  final Variant variant;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return CustomPaint(size: Size.square(size), painter: _MarkPainter(variant, pal.muted, pal.swatchRing));
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.variant, this.color, this.ring);

  final Variant variant;
  final Color color;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (headKey(variant) != null) {
      paintVariantMark(canvas, variant, c, size.width / 2.3 * 1.15, color);
    } else {
      paintSwatch(canvas, variant, c, size.width * 0.37, ring: const Color(0x40000000));
      if (ring.a > 0) {
        canvas.drawCircle(
          c,
          size.width * 0.37 + 0.8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = ring,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.variant.id != variant.id || old.variant.name != variant.name || old.color != color;
}

/// Two fields side by side on wider phones, one under the other on narrow ones.
class Grid2 extends StatelessWidget {
  const Grid2({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 348 * MediaQuery.textScalerOf(context).scale(1)) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: children);
        }
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += 2) {
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Expanded(child: children[i]),
                Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
              ],
            ),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: rows);
      },
    );
  }
}

/// A drop-down list for picking one of a few things.
class AppDropdown extends StatelessWidget {
  const AppDropdown({super.key, required this.value, required this.items, required this.onChanged});

  final String value;
  final List<(String, String)> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return DropdownButtonFormField<String>(
      key: ValueKey(value),
      initialValue: items.any((e) => e.$1 == value) ? value : null,
      isExpanded: true,
      style: body(16, pal.text, height: 1.3),
      dropdownColor: pal.surface,
      items: [
        for (final (v, label) in items)
          DropdownMenuItem(
            value: v,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
