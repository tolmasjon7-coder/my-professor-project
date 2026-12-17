import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';

/// App-wide zoom level (1.0 = 100%). Saved on the device.
class ZoomController extends ValueNotifier<double> {
  ZoomController([this._prefs, double initial = 1]) : super(initial);

  static const min = 0.8;
  static const max = 1.8;
  static const step = 0.1;

  final SharedPreferences? _prefs;

  static Future<ZoomController> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ZoomController(
        prefs, (prefs.getDouble('zoom') ?? 1).clamp(min, max).toDouble());
  }

  int get percent => (value * 100).round();

  /// Sets the zoom; [save] is false while a pinch is in progress.
  void set(double z, {bool save = true}) {
    value = (z.clamp(min, max) * 100).roundToDouble() / 100;
    if (save) _prefs?.setDouble('zoom', value);
  }

  void save() => _prefs?.setDouble('zoom', value);

  void zoomIn() => set(((value / step).round() + 1) * step);
  void zoomOut() => set(((value / step).round() - 1) * step);
  void reset() => set(1);
}

/// Scales the whole interface (text, icons, spacing) by the zoom level,
/// like zoom in a web browser. Supports two-finger pinch on touch screens,
/// trackpad pinch, and Ctrl + / Ctrl − / Ctrl 0 on a keyboard.
class AppZoom extends StatefulWidget {
  const AppZoom({super.key, required this.controller, required this.child});

  final ZoomController controller;
  final Widget child;

  static const minLayoutWidth = 340.0;

  @override
  State<AppZoom> createState() => _AppZoomState();
}

class _AppZoomState extends State<AppZoom> {
  final _pointers = <int, Offset>{};
  double? _startDistance;
  double _startZoom = 1;
  bool _pinching = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyUpEvent) return false;
    final kb = HardwareKeyboard.instance;
    if (!kb.isControlPressed && !kb.isMetaPressed) return false;
    final key = event.logicalKey;
    final c = widget.controller;
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      c.zoomIn();
      return true;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      c.zoomOut();
      return true;
    }
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      c.reset();
      return true;
    }
    return false;
  }

  double get _distance {
    final p = _pointers.values.take(2).toList();
    return (p[0] - p[1]).distance;
  }

  void _down(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.touch) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _startDistance = _distance;
      _startZoom = widget.controller.value;
      _pinching = false;
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    final start = _startDistance;
    if (_pointers.length != 2 || start == null || start < 1) return;
    final ratio = _distance / start;
    // Ignore small movements so two-finger scrolling does not zoom.
    if (!_pinching && (ratio - 1).abs() < 0.08) return;
    _pinching = true;
    widget.controller.set(_startZoom * ratio, save: false);
  }

  void _up(PointerEvent e) {
    if (_pointers.remove(e.pointer) == null) return;
    if (_pointers.length < 2) {
      if (_pinching) widget.controller.save();
      _startDistance = null;
      _pinching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      onPointerPanZoomStart: (_) => _startZoom = widget.controller.value,
      onPointerPanZoomUpdate: (e) {
        if ((e.scale - 1).abs() > 0.02) {
          widget.controller.set(_startZoom * e.scale, save: false);
        }
      },
      onPointerPanZoomEnd: (_) => widget.controller.save(),
      child: ValueListenableBuilder<double>(
        valueListenable: widget.controller,
        builder: (context, z, child) => LayoutBuilder(
          builder: (context, c) {
            final size = c.biggest;
            // Scale the whole layout while at least [minLayoutWidth] logical
            // pixels stay available; zoom beyond that enlarges text only,
            // so pages still fit on a phone.
            final ui = z <= 1
                ? z
                : z.clamp(1.0, (size.width / AppZoom.minLayoutWidth).clamp(1.0, z));
            final text = z / ui;
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(
                    mq.textScaler.scale(100) / 100 * text),
                size: size / ui,
                padding: mq.padding / ui,
                viewPadding: mq.viewPadding / ui,
                viewInsets: mq.viewInsets / ui,
                systemGestureInsets: mq.systemGestureInsets / ui,
                devicePixelRatio: mq.devicePixelRatio * ui,
              ),
              child: FittedBox(
                fit: BoxFit.fill,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: size.width / ui,
                  height: size.height / ui,
                  child: child,
                ),
              ),
            );
          },
        ),
        child: widget.child,
      ),
    );
  }
}

/// Round button that opens the zoom panel. Put it in app bars and headers.
class ZoomButton extends StatelessWidget {
  const ZoomButton({super.key});

  @override
  Widget build(BuildContext context) {
    final zoom = AppScope.of(context).zoom;
    return ValueListenableBuilder<double>(
      valueListenable: zoom,
      builder: (context, z, _) => IconButton(
        tooltip: 'Zoom (${zoom.percent}%)',
        onPressed: () => showZoomPanel(context),
        style: IconButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.surface,
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        icon: const Icon(Icons.zoom_in_rounded),
      ),
    );
  }
}

Future<void> showZoomPanel(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Zoom', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Make everything bigger or smaller. You can also pinch with '
              'two fingers, or press Ctrl + and Ctrl − on a keyboard.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            const ZoomControl(showSlider: true),
          ],
        ),
      ),
    ),
  );
}

/// − 100% + row, optionally with a slider and a reset button.
class ZoomControl extends StatelessWidget {
  const ZoomControl({super.key, this.showSlider = false});

  final bool showSlider;

  @override
  Widget build(BuildContext context) {
    final zoom = AppScope.of(context).zoom;
    final theme = Theme.of(context);
    return ValueListenableBuilder<double>(
      valueListenable: zoom,
      builder: (context, z, _) {
        final row = Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Zoom out',
              onPressed: z <= ZoomController.min + 0.001 ? null : zoom.zoomOut,
              icon: const Icon(Icons.remove_rounded),
            ),
            Expanded(
              child: Text('${zoom.percent}%',
                  textAlign: TextAlign.center,
                  style: (showSlider
                          ? theme.textTheme.headlineSmall
                          : theme.textTheme.titleMedium)
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            IconButton.filledTonal(
              tooltip: 'Zoom in',
              onPressed: z >= ZoomController.max - 0.001 ? null : zoom.zoomIn,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        );
        if (!showSlider) return row;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row,
            Slider(
              value: z,
              min: ZoomController.min,
              max: ZoomController.max,
              divisions: 10,
              label: '${zoom.percent}%',
              onChanged: (v) => zoom.set(v, save: false),
              onChangeEnd: (_) => zoom.save(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: z == 1 ? null : zoom.reset,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Reset to 100%'),
              ),
            ),
          ],
        );
      },
    );
  }
}
