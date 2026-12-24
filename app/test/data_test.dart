import 'dart:io';

import 'package:artificial_analysis/src/data/metrics.dart';
import 'package:artificial_analysis/src/data/models.dart';
import 'package:artificial_analysis/src/data/repository.dart';
import 'package:artificial_analysis/src/format.dart';
import 'package:artificial_analysis/src/screens/model_sheet.dart';
import 'package:artificial_analysis/src/screens/search.dart';
import 'package:artificial_analysis/src/widgets/brand.dart';
import 'package:artificial_analysis/src/widgets/charts.dart';
import 'package:artificial_analysis/src/widgets/svg_styles.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures.dart';

void main() {
  final models = sampleModels.map(LanguageModel.fromJson).toList();
  List<String> names(Iterable<LanguageModel> list) => list.map((m) => m.name).toList();

  group('models', () {
    test('reads the API shape', () {
      final m = models.first;
      expect(m.intelligence, 65);
      expect(m.costPerTask, 11.56);
      expect(m.speed, 80);
      expect(m.cacheHitPrice, isNull);
      expect(m.releaseDate, DateTime(2026, 11, 3));
      expect(m.creator.color, const Color(0xFFCC785C));
      expect(m.baseName, 'Aurora 5');
      expect(m.benchmarks, {'hle': 0.423});
    });

    test('survives missing and wrongly typed fields', () {
      final m = LanguageModel.fromJson({
        'id': 1,
        'name': 'X',
        'pricing': 'n/a',
        'evaluations': null,
      });
      expect(
        [m.intelligence, m.inputPrice, m.speed, m.creator.name],
        [null, null, null, 'Unknown'],
      );
      expect(Provider.fromJson({'id': 'a'}).endpoints, isEmpty);
      expect(parseColor('red'), isNull);
    });
  });

  group('ranking', () {
    test('puts the best first and unmeasured models last, in both directions', () {
      expect(names(intelligence.rank(models)).first, 'Aurora 5 (Max)');
      expect(names(intelligence.rank(models)).last, 'Cinder 1');
      expect(names(speed.rank(models)).last, 'Cinder 1');
      expect(costPerTask.rank(models).first.costPerTask, 2);
    });

    test('finds the models that led when they came out', () {
      LanguageModel at(String name, String date, num? score) =>
          LanguageModel.fromJson({...model(name, intelligence: score), 'release_date': date});
      final all = [
        at('Later but worse', '2026-06-01', 40),
        at('Second leader', '2026-05-01', 50),
        at('First', '2026-01-01', 30),
        at('Same day, worse', '2026-05-01', 45),
        at('Unmeasured', '2026-07-01', null),
      ];
      expect(names(recordHolders(all)), ['First', 'Second leader']);
    });

    test('shortens names for charts but keeps the effort level', () {
      final m = LanguageModel.fromJson({'id': 1, 'name': 'Aurora 5 (Max, Default Fallback)'});
      expect([m.shortName, m.baseName], ['Aurora 5 (Max)', 'Aurora 5']);
    });

    test('keeps the smartest variant of each model', () {
      expect(names(highestEffort(models)), ['Aurora 5 (Max)', 'Basalt 4', 'Cinder 1']);
    });

    test('limits how many models one lab gets in the frontier', () {
      final many = [
        for (var i = 0; i < 5; i++)
          LanguageModel.fromJson(model('Aurora $i', intelligence: 60 + i)),
        ...models,
      ];
      expect(names(frontier(many)), ['Aurora 5 (Max)', 'Aurora 4', 'Basalt 4']);
    });
  });

  test('formats numbers for people', () {
    expect(formatNumber(1234567), '1,234,567');
    expect(formatPrice(0.26), r'$0.26');
    expect(formatPrice(0.00154846), r'$0.0015');
    expect(formatPrice(0), r'$0');
    expect(formatPrice(null), missing);
    expect(formatSeconds(3919.21), '65.3 min');
    expect(formatSeconds(0.8), '0.80 s');
    expect(formatPercent(0.045), '4.5%');
    expect(formatCompact(1000000), '1M');
    expect(formatCompact(128000), '128k');
    expect(formatAge(DateTime(2026, 1, 1, 10), DateTime(2026, 1, 1, 12)), '2 h ago');
    expect(benchmarkName('terminalbench_v4_1'), 'Terminalbench v4.1');
    expect(formatBenchmark('hle', 0.423), '42.3%');
    expect(formatBenchmark('gdpval_aa_elo', 1658), '1,658');
  });

  test('chart axes end on tidy numbers', () {
    expect([niceCeiling(65), niceCeiling(210), niceCeiling(0.9), niceCeiling(0)], [100, 250, 1, 1]);
  });

  test('search matches words in any order', () {
    expect(matchesQuery(models.first, 'max northwind'), isTrue);
    expect(matchesQuery(models.first, 'halcyon'), isFalse);
    expect(matchesQuery(models.first, ''), isTrue);
  });

  test('finds logos however the name is written', () {
    expect(logoUri('Z.ai').toString(), 'https://artificialanalysis.ai/img/logos/zai.svg');
    expect(logoUri('Northwind'), isNull);
  });

  test('copies SVG class styles onto elements', () {
    const svg =
        '<svg><style>.a, .b { stroke-width: 0 } .a { fill: #fff; }</style>'
        '<path class="a" d="M0 0"/><path class="b x"/><path class="c"/></svg>';
    expect(
      inlineSvgStyles(svg),
      '<svg><path style="stroke-width: 0;fill: #fff;" d="M0 0"/><path style="stroke-width: 0;"/><path/></svg>',
    );
    expect(inlineSvgStyles('<svg class="a"/>'), '<svg class="a"/>');
  });

  group('repository', () {
    test('loads, then reuses fresh data until forced', () async {
      var calls = 0;
      final repository = repositoryWith(
        MockClient((_) async {
          calls++;
          return ok(sampleModels);
        }),
      );
      await Future.wait([repository.models.load(), repository.models.load()]);
      await repository.models.load();
      expect(calls, 1);
      expect(repository.models.version, '5.1');
      await repository.models.load(force: true);
      expect(calls, 2);
    });

    test('shows the saved copy when offline', () async {
      final directory = Directory.systemTemp.createTempSync('aa_test');
      await repositoryWith(backend(), directory: directory).models.load();
      final offline = repositoryWith(
        MockClient((_) async => throw const SocketException('offline')),
        directory: directory,
      );
      await offline.models.load();
      expect(offline.models.data, hasLength(4));
      expect(offline.models.error, LoadError.offline);
    });

    test('tells failures apart', () async {
      for (final (status, error) in [
        (403, LoadError.notOnPlan),
        (503, LoadError.notReady),
        (500, LoadError.unexpected),
      ]) {
        final repository = repositoryWith(MockClient((_) async => http.Response('{}', status)));
        await repository.models.load();
        expect(repository.models.error, error);
        expect(repository.models.data, isNull);
      }
      final garbled = repositoryWith(MockClient((_) async => http.Response('<html>', 200)));
      await garbled.models.load();
      expect(garbled.models.error, LoadError.unexpected);
    });

    test('borrows brand colors for media creators', () async {
      final repository = repositoryWith(backend());
      await repository.models.load();
      await repository.media('text-to-image').load();
      final creator = repository.media('text-to-image').data!.first.creator;
      expect(creator.color, isNull);
      expect(repository.colorOf(creator), const Color(0xFF1F1F1F));
    });

    test('remembers the comparison and caps it', () {
      final directory = Directory.systemTemp.createTempSync('aa_test');
      final comparison = repositoryWith(backend(), directory: directory).comparison;
      expect(['a', 'b', 'c', 'd', 'e'].map(comparison.toggle), [true, true, true, true, false]);
      comparison.toggle('b');
      expect(repositoryWith(backend(), directory: directory).comparison.ids, ['a', 'c', 'd']);
    });
  });
}
