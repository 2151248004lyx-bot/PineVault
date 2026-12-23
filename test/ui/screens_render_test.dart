import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pine_vault/ui/core/pine_appearance.dart';
import 'package:pine_vault/ui/core/pine_theme.dart';
import 'package:pine_vault/ui/features/appearance/appearance_screen.dart';

Widget _wrap(PineAppearance appearance, Brightness brightness, Widget home) {
  return PineAppearanceScope(
    appearance: appearance,
    child: MaterialApp(
      theme: buildPineTheme(
        primary: appearance.primary,
        brightness: brightness,
      ),
      home: home,
    ),
  );
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pinevault_ui_test');
  });

  tearDown(() async {
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  for (final brightness in [Brightness.dark, Brightness.light]) {
    testWidgets('外观与背景页在 ${brightness.name} 下无溢出/异常', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final appearance = PineAppearance(storageDirectoryOverride: tmp);
      await appearance.load();

      await tester.pumpWidget(
        _wrap(appearance, brightness, const AppearanceScreen()),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('外观与背景'), findsWidgets);
      // 向下滚到底，检查长页面底部组件也能正常构建
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
