import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/main.dart' show ResponsiveWrapper;

// Max-width values that ResponsiveWrapper injects at each breakpoint.
const _clampMin        = 480.0; // formula lower bound
const _tabletMaxWidth  = 520.0; // 800 * 0.65
const _desktopMaxWidth = 720.0;
const _bgColor         = Color(0xFFEEF0F3);

bool _hasMaxWidth(ConstrainedBox b, double w) => b.constraints.maxWidth == w;
bool _hasBgColor(ColoredBox b) => b.color == _bgColor;

/// Sets the simulated screen to [width] logical pixels and resets on teardown.
void _setScreenWidth(WidgetTester t, double width) {
  t.view.physicalSize = Size(width, 900);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

void main() {
  // ── isWeb = true, tablet window (480 < width ≤ 900) ─────────────────────
  group('ResponsiveWrapper – web layout (tablet window)', () {
    testWidgets('constrains content to 520 px at 800 px screen', (t) async {
      _setScreenWidth(t, 800);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final boxes = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _tabletMaxWidth))
          .toList();
      expect(boxes.length, 1);
    });

    testWidgets('centres content with a Center widget', (t) async {
      _setScreenWidth(t, 800);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));
      expect(find.byType(Center), findsWidgets);
    });

    testWidgets('wraps content in the correct background ColoredBox', (t) async {
      _setScreenWidth(t, 800);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final boxes = t
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where(_hasBgColor)
          .toList();
      expect(boxes.length, 1);
    });
  });

  // ── isWeb = true, desktop window (> 900 px) ──────────────────────────────
  group('ResponsiveWrapper – web layout (desktop window)', () {
    testWidgets('constrains content to 720 px on wide screens', (t) async {
      _setScreenWidth(t, 1200);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final boxes = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _desktopMaxWidth))
          .toList();
      expect(boxes.length, 1);
    });

    testWidgets('does NOT apply the tablet constraint on desktop', (t) async {
      _setScreenWidth(t, 1200);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final mobile = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _tabletMaxWidth))
          .toList();
      expect(mobile, isEmpty);
    });

    testWidgets('wraps content in the background ColoredBox on desktop', (t) async {
      _setScreenWidth(t, 1200);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final boxes = t
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where(_hasBgColor)
          .toList();
      expect(boxes.length, 1);
    });
  });

  // ── isWeb = true, narrow window (≤ 480 px) ───────────────────────────────
  group('ResponsiveWrapper – web layout (narrow window)', () {
    testWidgets('fills the screen when window width equals mobile max', (t) async {
      _setScreenWidth(t, 480);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final injected = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _clampMin))
          .toList();
      expect(injected, isEmpty);
    });

    testWidgets('fills the screen when window is narrower than mobile max', (t) async {
      _setScreenWidth(t, 360);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final injected = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _clampMin))
          .toList();
      expect(injected, isEmpty);
    });

    testWidgets('does not inject background ColoredBox on narrow window', (t) async {
      _setScreenWidth(t, 360);
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: true, child: const SizedBox.expand()),
      ));

      final injected = t
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where(_hasBgColor)
          .toList();
      expect(injected, isEmpty);
    });
  });

  // ── isWeb = false (mobile / native) ──────────────────────────────────────
  group('ResponsiveWrapper – mobile layout', () {
    testWidgets('does not inject any responsive ConstrainedBox', (t) async {
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: false, child: const SizedBox.expand()),
      ));

      final mobile = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _clampMin))
          .toList();
      final desktop = t
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((b) => _hasMaxWidth(b, _desktopMaxWidth))
          .toList();
      expect(mobile, isEmpty);
      expect(desktop, isEmpty);
    });

    testWidgets('does not inject the background ColoredBox', (t) async {
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(isWeb: false, child: const SizedBox.expand()),
      ));

      final injected = t
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where(_hasBgColor)
          .toList();
      expect(injected, isEmpty);
    });

    testWidgets('child occupies full available width (wider than mobile max)', (t) async {
      const childKey = Key('inner');
      await t.pumpWidget(MaterialApp(
        home: ResponsiveWrapper(
          isWeb: false,
          child: const SizedBox.expand(key: childKey),
        ),
      ));
      expect(t.getSize(find.byKey(childKey)).width, greaterThan(_clampMin));
    });
  });
}
