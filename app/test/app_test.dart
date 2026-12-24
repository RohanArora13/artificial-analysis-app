import 'dart:io';

import 'package:artificial_analysis/src/app.dart';
import 'package:artificial_analysis/src/data/repository.dart';
import 'package:artificial_analysis/src/screens/model_sheet.dart';
import 'package:artificial_analysis/src/widgets/charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures.dart';

void main() {
  setUpAll(loadFonts);

  /// Starts the app with its data loaded. File access needs real time, so datasets
  /// are loaded outside the test clock.
  Future<Repository> start(
    WidgetTester tester, {
    http.Client? client,
    Size size = const Size(393, 852),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final repository = repositoryWith(client ?? backend());
    await tester.runAsync(() async {
      await Future.wait([
        repository.models.load(),
        repository.providers.load(),
        for (final id in _mediaIds) repository.media(id).load(),
      ]);
    });
    await tester.pumpWidget(App(repository: repository));
    await tester.pump(const Duration(seconds: 1));
    return repository;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).hitTestable().first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('home shows the headline charts with attribution', (tester) async {
    await start(tester);
    expect(find.text('Independent analysis of AI'), findsOneWidget);
    expect(find.byType(ColumnChart), findsWidgets);
    expect(find.text('Artificial Analysis'), findsWidgets);
    await tapText(tester, 'Image');
    expect(find.text('Text to Image'), findsOneWidget);
  });

  testWidgets('long charts scroll sideways and the last bar can be tapped', (tester) async {
    await start(
      tester,
      client: backend({
        'models': () => ok([for (var i = 0; i < 40; i++) model('Aurora $i', intelligence: 90 - i)]),
      }),
    );
    final chart = find.byType(ColumnChart).first;
    await tester.ensureVisible(chart);
    await tester.pump();
    await tester.drag(chart, const Offset(-3000, 0));
    await tester.pump(const Duration(seconds: 1));
    final last = tester.getTopRight(chart) + const Offset(-12, 150);
    await tester.tapAt(last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tap for details'), findsOneWidget);
    await tester.tapAt(last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // The 30th best of 40.
    expect(find.text('Aurora 29'), findsWidgets);
    expect(find.byType(ModelSheet), findsOneWidget);
  });

  testWidgets('sliding over a scatter chart shows each model, and its card opens it', (
    tester,
  ) async {
    await start(tester);
    final chart = find.byType(ScatterChart).first;
    await tester.ensureVisible(chart);
    await tester.pump();
    final area = tester.getRect(chart);
    String shown() => tester
        .widgetList<Text>(
          find.descendant(of: find.byType(ScatterChart).first, matching: find.byType(Text)),
        )
        .map((t) => t.data)
        .join('|');

    final finger = await tester.startGesture(area.centerLeft + const Offset(40, 0));
    await finger.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(shown(), contains('Basalt 4'));
    await finger.moveTo(area.centerRight - const Offset(10, 0));
    await tester.pump();
    expect(shown(), allOf(contains(r'$11.56'), contains('65'), isNot(contains('Basalt 4'))));
    await finger.up();
    await tester.pump();

    // The card does not get in the way of the next slide.
    final again = await tester.startGesture(tester.getCenter(find.text('Tap for details')));
    await again.moveBy(const Offset(-30, 0));
    await again.moveTo(area.centerLeft + const Offset(60, 0));
    await tester.pump();
    expect(shown(), contains('Basalt 4'));
    await again.up();
    await tester.pump();

    await tapText(tester, 'Tap for details');
    expect(find.byType(ModelSheet), findsOneWidget);
    expect(find.text('Tap for details'), findsNothing);
  });

  testWidgets('pressing a bar chart and sliding moves along the bars', (tester) async {
    await start(tester);
    final chart = find.byType(ColumnChart).first;
    await tester.ensureVisible(chart);
    await tester.pump();
    final area = tester.getRect(chart);
    final finger = await tester.startGesture(area.topLeft + const Offset(60, 100));
    await tester.pump(const Duration(milliseconds: 300));
    final card = find.descendant(of: chart, matching: find.text('Aurora 5 (Max)'));
    expect(card, findsOneWidget);
    await finger.moveTo(area.topRight + const Offset(-20, 100));
    await tester.pump();
    expect(card, findsNothing);
    await finger.up();
    // Touching anything else puts the chart back.
    await tester.tapAt(area.bottomCenter + const Offset(0, 12));
    await tester.pump();
    expect(find.text('Tap for details'), findsNothing);
  });

  testWidgets('home has every chart the data allows, and switches inside cards', (tester) async {
    await start(tester);
    for (final title in [
      'Intelligence Index', 'Intelligence vs. Cost', 'Cost by Effort Level', //
      'Intelligence Over Time', 'Capabilities', 'Cost per Task', 'Pricing',
      'Output Speed', 'Latency', 'Intelligence vs. Speed',
    ]) {
      expect(find.text(title), findsWidgets, reason: title);
    }
    // Only the legal index is measured in the test data.
    await tester.ensureVisible(find.text('Finance'));
    await tester.pump();
    await tapText(tester, 'Finance');
    expect(find.text('No scores yet'), findsOneWidget);
    await tapText(tester, 'Legal');
    expect(find.text('No scores yet'), findsNothing);
    expect(find.textContaining('Artificial Analysis Legal Index'), findsOneWidget);
  });

  testWidgets('a model opens over most of the screen, fills it, and closes', (tester) async {
    await start(tester);
    await tapText(tester, 'Models');
    await tapText(tester, 'Aurora 5 (Max)');
    double top() => tester.getTopLeft(find.byType(CustomScrollView).last).dy;
    expect(top(), closeTo(852 * 0.2, 1));

    // Another effort level replaces this one in the same sheet.
    await tester.drag(find.text('Capability Indexes'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(top(), closeTo(0, 1));
    await tester.scrollUntilVisible(
      find.text('Other effort levels'),
      300,
      scrollable: find
          .descendant(of: find.byType(ModelSheet), matching: find.byType(Scrollable))
          .first,
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Aurora 5 (Low)');
    expect(find.byType(ModelSheet), findsOneWidget);
    expect(
      find.descendant(of: find.byType(ModelSheet), matching: find.text('Aurora 5 (Max)')),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ModelSheet), findsNothing);

    await tapText(tester, 'Aurora 5 (Max)');
    await tester.fling(find.text('Capability Indexes'), const Offset(0, 500), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(ModelSheet), findsNothing);
  });

  testWidgets('models can be added to and removed from the charts', (tester) async {
    final repository = await start(
      tester,
      client: backend({
        'models': () => ok([for (var i = 0; i < 40; i++) model('Aurora $i', intelligence: 90 - i)]),
      }),
    );
    List<String> bars() => [
      for (final item in tester.widget<ColumnChart>(find.byType(ColumnChart).first).items)
        item.label,
    ];
    expect(bars(), hasLength(30));
    await tester.ensureVisible(find.text('Edit').first);
    await tapText(tester, 'Edit');
    expect(find.text('30 selected'), findsOneWidget);

    await tapText(tester, 'Aurora 0');
    await tester.enterText(find.byType(TextField), 'aurora 35');
    await tester.pump();
    await tapText(tester, 'Aurora 35');
    expect(find.text('30 selected'), findsOneWidget);
    expect(bars(), allOf(isNot(contains('Aurora 0')), contains('Aurora 35')));

    // Kept for the next launch.
    final saved = ChartModels(File('${repository.directory.path}/chart_models.txt'));
    expect(saved.isChanged, isTrue);

    await tapText(tester, 'Reset');
    expect(bars(), allOf(contains('Aurora 0'), isNot(contains('Aurora 35'))));
  });

  testWidgets('removing every model leaves a way back', (tester) async {
    final repository = await start(tester);
    for (final m in repository.models.data!) {
      repository.chartModels.setShown(m.id, shown: false, isDefault: true);
    }
    await tester.pump();
    expect(find.byType(ColumnChart), findsNothing);
    await tester.ensureVisible(find.text('Choose models'));
    await tapText(tester, 'Choose models');
    await tapText(tester, 'Reset');
    expect(find.byType(ColumnChart), findsWidgets);
  });

  testWidgets('home tabs fit common phones, and long rows follow the selection', (tester) async {
    for (final width in [375.0, 393.0, 430.0]) {
      await start(tester, size: Size(width, 852));
      expect(tester.getTopRight(find.text('Music')).dx, lessThan(width - 20));
      await tester.pumpWidget(const SizedBox());
    }
    await start(tester);
    await tapText(tester, 'Models');
    expect(tester.getTopRight(find.text('Output price')).dx, greaterThan(393));
    await tapText(tester, 'Cost per Task');
    // The slide starts on the frame after the tap.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getCenter(find.text('Cost per Task')).dx, closeTo(393 / 2, 2));
  });

  testWidgets('models can be sorted, searched and opened', (tester) async {
    await start(tester);
    await tapText(tester, 'Models');
    expect(find.text('Aurora 5 (Max)'), findsOneWidget);
    expect(find.text('Aurora 5 (Low)'), findsNothing);
    await tapText(tester, 'All variants');
    expect(find.text('Aurora 5 (Low)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'halcyon');
    await tester.pump();
    expect(find.text('Aurora 5 (Max)'), findsNothing);
    // The rank is the position in the full list, not in the search result.
    expect(find.text('2'), findsOneWidget);

    await tapText(tester, 'Basalt 4');
    expect(find.text('Capability Indexes'), findsOneWidget);
    expect(find.text('#2 of 3'), findsOneWidget);
  });

  testWidgets('a model can be added to the comparison', (tester) async {
    final repository = await start(tester);
    await tapText(tester, 'Models');
    await tapText(tester, 'Basalt 4');
    await tester.tap(find.byTooltip('Add to comparison'));
    await tester.pump();
    expect(repository.comparison.ids, ['Basalt 4']);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tapText(tester, 'Compare');
    expect(find.text('Basalt 4'), findsWidgets);
  });

  testWidgets('media rankings leave out models without a score', (tester) async {
    await start(tester);
    await tapText(tester, 'Media');
    expect(find.text('Prism 9'), findsOneWidget);
    expect(find.text('Prism 7'), findsNothing);
    await tapText(tester, 'Speech');
    await tapText(tester, 'Speech to Text');
    expect(find.text('Prism 7'), findsOneWidget);
    expect(find.text('4.5%'), findsOneWidget);
  });

  testWidgets('providers appear only when the data plan has them', (tester) async {
    await start(tester);
    await tapText(tester, 'More');
    expect(find.text('Methodology'), findsOneWidget);
    expect(find.text('API Providers'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await start(
      tester,
      client: backend({
        'providers': () => ok([
          {
            'id': 'p',
            'name': 'Cirrus',
            'models': [
              {'id': 'm', 'name': 'Aurora 5'},
            ],
          },
        ]),
      }),
    );
    await tapText(tester, 'More');
    await tapText(tester, 'API Providers');
    expect(find.text('Cirrus'), findsOneWidget);
  });

  testWidgets('More says when the server last checked, and keeps it current', (tester) async {
    var minutes = 7;
    var asked = 0;
    await start(
      tester,
      client: backend({
        'status': () {
          asked++;
          final time = DateTime.now().toUtc().subtract(Duration(minutes: minutes));
          return http.Response('{"checkedAt":"${time.toIso8601String()}"}', 200);
        },
      }),
    );
    await tapText(tester, 'More');
    expect(find.text('Last checked for new models\n7 min ago'), findsOneWidget);
    minutes = 1;
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(find.text('Last checked for new models\n1 min ago'), findsOneWidget);

    // Other sections do not keep asking.
    await tapText(tester, 'Home');
    final before = asked;
    await tester.pump(const Duration(minutes: 5));
    expect(asked, before);
  });

  testWidgets('More leaves the last check out when the server cannot say', (tester) async {
    await start(tester);
    await tapText(tester, 'More');
    expect(find.textContaining('Last checked'), findsNothing);
  });

  testWidgets('a failed first load can be retried', (tester) async {
    var fail = true;
    final repository = await start(
      tester,
      client: backend({
        'models': () => fail ? throw const SocketException('offline') : ok(sampleModels),
      }),
    );
    // Opening the screen asks again. Let that attempt fail too.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text(LoadError.offline.title), findsOneWidget);
    fail = false;
    await tester.runAsync(() => repository.models.load(force: true));
    await tester.pump();
    expect(find.text('Intelligence'), findsOneWidget);
  });

  // A RenderFlex overflow fails the test, so this checks every section's layout.
  for (final (label, size, scale) in [
    ('a small phone', const Size(320, 568), 1.0),
    ('large text', const Size(393, 852), 2.0),
    ('a tablet', const Size(1024, 1366), 1.0),
  ]) {
    testWidgets('every section fits on $label', (tester) async {
      final repository = await start(tester, size: size, textScale: scale);
      ['Aurora 5 (Max)', 'Basalt 4', 'Cinder 1'].forEach(repository.comparison.toggle);
      for (final tab in ['Home', 'Models', 'Compare', 'Media', 'More']) {
        await tapText(tester, tab);
        final scrollable = find.byType(CustomScrollView).hitTestable().first;
        for (var i = 0; i < 6; i++) {
          await tester.drag(scrollable, const Offset(0, -500), warnIfMissed: false);
          await tester.pump();
        }
      }
    });
  }
}

const _mediaIds = [
  'text-to-image', 'image-editing', 'text-to-video', 'image-to-video', //
  'text-to-video-audio', 'image-to-video-audio', 'text-to-speech', 'speech-to-speech',
  'speech-to-text', 'music-instrumental', 'music-with-vocals',
];
