import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws the blue ring on the real screen while the flow runs, so a person
/// watching the phone or emulator sees where each tap lands.
///
/// Turned off with "show_taps": false in the flow, or --dart-define=FLOWCHECK_SHOW_TAPS=false.
class TapOverlay {
  TapOverlay(this.tester, {this.enabled = true});

  final WidgetTester tester;
  final bool enabled;
  OverlayEntry? _entry;
  OverlayState? _state;
  final ValueNotifier<Offset?> _at = ValueNotifier(null);

  static const bool _define = bool.fromEnvironment('FLOWCHECK_SHOW_TAPS', defaultValue: true);

  bool get on => enabled && _define;

  /// Shows the ring at [p]; it fades out by itself.
  void show(Offset p) {
    if (!on) return;
    _ensure();
    // Apps that scale their whole UI (responsive_zoom, FittedBox, a Transform at the
    // root) put the overlay in a scaled space: draw at the overlay's own coordinates.
    final box = _state?.context.findRenderObject();
    final local = box is RenderBox && box.hasSize ? box.globalToLocal(p) : p;
    _at.value = null;
    _at.value = local;
  }

  void _ensure() {
    if (_entry != null && _entry!.mounted) return;
    final overlays = find.byType(Overlay, skipOffstage: false).evaluate().toList();
    if (overlays.isEmpty) return;
    // The root overlay (the first one) sits above every page, dialog and sheet.
    final state = (overlays.first as StatefulElement).state as OverlayState;
    _state = state;
    _entry = OverlayEntry(builder: (_) => IgnorePointer(child: _Ring(at: _at)));
    state.insert(_entry!);
  }

  void dispose() {
    if (_entry?.mounted ?? false) _entry!.remove();
    _entry = null;
    _state = null;
  }
}

class _Ring extends StatefulWidget {
  const _Ring({required this.at});
  final ValueNotifier<Offset?> at;
  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Offset? _p;

  @override
  void initState() {
    super.initState();
    widget.at.addListener(_moved);
  }

  void _moved() {
    final p = widget.at.value;
    if (p == null) return;
    setState(() => _p = p);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    widget.at.removeListener(_moved);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value;
        if (t >= 1) return const SizedBox.shrink();
        final r = 22 + 10 * t;
        // The overlay entry already fills the screen; no Positioned here (it would
        // sit under IgnorePointer, not directly in the overlay's Stack).
        return SizedBox.expand(child: CustomPaint(painter: _RingPainter(p, r, 1 - t)));
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.c, this.r, this.opacity);
  final Offset c;
  final double r;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF2979FF).withValues(alpha: 0.30 * opacity));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFF2979FF).withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.c != c || o.r != r || o.opacity != opacity;
}
