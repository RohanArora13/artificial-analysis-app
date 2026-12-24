import 'dart:io';

import 'package:artificial_analysis/src/app.dart';
import 'package:artificial_analysis/src/appearance.dart';
import 'package:artificial_analysis/src/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  setUpAll(loadFonts);

  File newFile() => File('${Directory.systemTemp.createTempSync('aa_theme').path}/appearance.txt');

  test('light and dark have three themes each', () {
    expect(AppTheme.of(Brightness.light), hasLength(3));
    expect(AppTheme.of(Brightness.dark), hasLength(3));
    for (final theme in AppTheme.values) {
      expect(theme.colors.brightness, theme.brightness);
      expect(theme.colors.banner, hasLength(4));
    }
  });

  for (final theme in AppTheme.values) {
    test('${theme.label} is readable', () {
      final c = theme.colors;
      void check(String what, Color text, Color background, [double least = 4.5]) =>
          expect(AppColors.contrast(text, background), greaterThanOrEqualTo(least), reason: what);
      for (final (name, background) in [
        ('paper', c.paper),
        ('surface', c.surface),
        ('control', c.control),
      ]) {
        check('ink on $name', c.ink, background);
        // The official grey on its grey pill is the site's own.
        check('muted on $name', c.muted, background, theme == AppTheme.official ? 4.2 : 4.5);
      }
      check('selected tab', c.onSelected, c.selected);
      check('text button', c.selected, c.paper);
      check('banner', c.onBanner, c.banner[1]);
      check('banner', c.onBanner, c.banner[2]);
    });
  }

  test('dark themes keep black brands visible, and light ones keep them as they are', () {
    for (final theme in AppTheme.values) {
      for (final brand in [Colors.black, const Color(0xFF1F1F1F), const Color(0xFF0000AA)]) {
        final shown = theme.colors.readable(brand);
        if (theme.brightness == Brightness.light) {
          expect(shown, brand);
        } else {
          expect(AppColors.contrast(shown, theme.colors.paper), greaterThanOrEqualTo(3));
        }
      }
    }
  });

  test('starts with the official theme and remembers changes', () {
    final file = newFile();
    final first = Appearance(file);
    expect((first.mode, first.light), (ThemeMode.system, AppTheme.official));
    first
      ..choose(AppTheme.latte)
      ..choose(AppTheme.nord);
    expect(first.mode, ThemeMode.system);
    first.mode = ThemeMode.light;

    final next = Appearance(file);
    expect((next.mode, next.light, next.dark), (ThemeMode.light, AppTheme.latte, AppTheme.nord));
    // A theme of the other kind shows at once.
    next.choose(AppTheme.gruvbox);
    expect(next.mode, ThemeMode.dark);
  });

  test('ignores a damaged settings file', () {
    final file = newFile()..writeAsStringSync('sepia\n\nnord\n');
    final appearance = Appearance(file);
    expect((appearance.mode, appearance.dark), (ThemeMode.system, AppTheme.nord));
  });

  testWidgets('themes can be picked, and the app follows the phone', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final repository = repositoryWith(backend());
    await tester.runAsync(repository.models.load);
    await tester.pumpWidget(App(repository: repository));

    Future<void> tap(Finder finder) async {
      await tester.tap(finder.hitTestable().last);
      await tester.pumpAndSettle();
    }

    AppColors colors() => tester.element(find.byType(Scaffold).last).colors;
    expect(colors().paper, AppColors.official.paper);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(colors().paper, AppColors.dracula.paper);

    await tap(find.text('More'));
    expect(find.text('System · Official / Dracula'), findsOneWidget);
    await tap(find.text('Appearance'));
    await tap(find.text('Nord'));
    expect(colors().paper, AppColors.nord.paper);
    await tap(find.text('Light'));
    expect(colors().paper, AppColors.official.paper);
    await tap(find.text('Solarized Light'));
    expect(colors().paper, AppColors.solarized.paper);
    await tap(find.text('Gruvbox Dark'));
    expect(colors().paper, AppColors.gruvbox.paper);
    await tap(find.byTooltip('Back'));
    expect(find.text('Dark · Gruvbox Dark'), findsOneWidget);
  });

  testWidgets('the picker fits with large text on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(App(repository: repositoryWith(backend())));
    await tester.tap(find.text('More').hitTestable().last);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Appearance'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
    await tester.pump();
    expect(find.text('Gruvbox Dark'), findsOneWidget);
  });
}
