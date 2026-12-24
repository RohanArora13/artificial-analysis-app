import 'dart:convert';
import 'dart:io';

import 'package:artificial_analysis/src/data/repository.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Made-up data in the backend's format. Never put real benchmark data here: the
/// Data Platform Terms do not allow redistributing it.
Map<String, Object?> model(
  String name, {
  String creator = 'Northwind',
  String color = '#cc785c',
  num? intelligence = 50,
  num? speed = 100,
  num? cost = 2,
  num? input = 1.5,
}) => {
  'id': name,
  'name': name,
  'slug': name.toLowerCase().replaceAll(' ', '-'),
  'release_date': '2026-11-03',
  'model_creator': {'id': creator, 'name': creator, 'color': color},
  'evaluations': {
    'artificial_analysis_intelligence_index': intelligence,
    'artificial_analysis_coding_index': null,
    'artificial_analysis_legal_index': 41,
    'hle': 0.423,
  },
  'artificial_analysis_intelligence_index_cost': {
    'total_cost': 100,
    'cost_per_task': {'total_cost': cost},
  },
  'pricing': {'price_1m_input_tokens': input, 'price_1m_output_tokens': 6},
  'performance': {'median_output_tokens_per_second': null},
  'performance_v3': {
    'mean_output_tokens_per_second': speed,
    'mean_time_to_first_token_seconds': 0.8,
  },
};

final sampleModels = [
  model('Aurora 5 (Max)', intelligence: 65, speed: 80, cost: 11.56),
  model('Aurora 5 (Low)', intelligence: 40, speed: 120, cost: 3),
  model('Basalt 4', creator: 'Halcyon', color: '#1f1f1f', intelligence: 58, speed: 200),
  model('Cinder 1', creator: 'Meridian', color: '#34a853', intelligence: null, speed: null),
];

Map<String, Object?> media(String name, num elo) => {
  'id': name,
  'name': name,
  'model_creator': {'id': 'Halcyon', 'name': 'Halcyon'},
  'elo': elo,
  'ci_95': 11,
};

String envelope(List<Object?> data) => jsonEncode({
  'source': {'name': 'Artificial Analysis'},
  'updatedAt': '2026-12-23T12:00:00.000Z',
  'tier': 'free',
  'version': '5.1',
  'data': data,
});

http.Response ok(List<Object?> data) => http.Response.bytes(utf8.encode(envelope(data)), 200);

/// Answers like the backend. Override single paths to test failures.
http.Client backend([Map<String, http.Response Function()> overrides = const {}]) =>
    MockClient((request) async {
      final path = request.url.path.replaceFirst('/v1/', '');
      if (overrides[path] case final override?) return override();
      if (path == 'models') return ok(sampleModels);
      if (path.startsWith('media/')) {
        return ok([
          media('Prism 9', 1266),
          media('Prism 8', 1201),
          {...media('Prism 7', 0), 'elo': null, 'aa_wer_index': 0.045, 'bba_score': 0.54},
        ]);
      }
      return http.Response('{"error":"not_on_plan"}', 403);
    });

Repository repositoryWith(http.Client client, {Directory? directory}) => Repository(
  baseUrl: 'https://backend.test',
  directory: directory ?? Directory.systemTemp.createTempSync('aa_test'),
  client: client,
);

/// Loads the real fonts, so layout tests measure real text.
Future<void> loadFonts() async {
  for (final (family, files) in [
    ('Inter', ['Inter-400', 'Inter-500', 'Inter-600']),
    ('Newsreader', ['Newsreader']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }
}
