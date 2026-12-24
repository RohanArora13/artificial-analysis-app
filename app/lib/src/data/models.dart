import 'dart:ui';

typedef Json = Map<String, dynamic>;

double? _double(Object? value) => value is num ? value.toDouble() : null;
Json _map(Object? value) => value is Map ? value.cast<String, dynamic>() : {};
DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value) : null;

Color? parseColor(Object? hex) {
  if (hex is! String) return null;
  final digits = hex.replaceFirst('#', '');
  final value = int.tryParse(digits, radix: 16);
  return digits.length == 6 && value != null ? Color(0xFF000000 | value) : null;
}

class Creator {
  const Creator({required this.id, required this.name, this.color});

  factory Creator.fromJson(Object? json) {
    final map = _map(json);
    final name = map['name']?.toString() ?? 'Unknown';
    return Creator(id: map['id']?.toString() ?? name, name: name, color: parseColor(map['color']));
  }

  final String id;
  final String name;

  /// Brand color. Only language model data includes it.
  final Color? color;
}

/// The six capability indexes, keyed by API field.
const capabilityIndexes = {
  'artificial_analysis_finance_and_accounting_index': 'Finance & Accounting',
  'artificial_analysis_strategy_and_ops_index': 'Strategy & Ops',
  'artificial_analysis_legal_index': 'Legal',
  'artificial_analysis_healthcare_and_medical_index': 'Healthcare & Medical',
  'artificial_analysis_engineering_index': 'Engineering',
  'artificial_analysis_economics_index': 'Economics',
};

class LanguageModel {
  LanguageModel.fromJson(Json json)
    : id = json['id'].toString(),
      name = json['name'].toString(),
      slug = json['slug']?.toString(),
      creator = Creator.fromJson(json['model_creator']),
      releaseDate = _date(json['release_date']),
      contextWindow = _double(json['context_window_tokens']),
      evaluations = {
        for (final e in _map(json['evaluations']).entries)
          if (e.value is num) e.key: (e.value as num).toDouble(),
      },
      costPerTask = _double(
        _map(
          _map(json['artificial_analysis_intelligence_index_cost'])['cost_per_task'],
        )['total_cost'],
      ),
      inputPrice = _double(_map(json['pricing'])['price_1m_input_tokens']),
      outputPrice = _double(_map(json['pricing'])['price_1m_output_tokens']),
      cacheHitPrice = _double(_map(json['pricing'])['price_1m_cache_hit_tokens']),
      cacheWritePrice = _double(_map(json['pricing'])['price_1m_cache_write_tokens']),
      speed = _double(_map(json['performance_v3'])['mean_output_tokens_per_second']),
      firstToken = _double(_map(json['performance_v3'])['mean_time_to_first_token_seconds']),
      firstAnswer = _double(
        _map(json['performance_v3'])['mean_time_to_first_answer_token_seconds'],
      );

  final String id;
  final String name;
  final String? slug;
  final Creator creator;
  final DateTime? releaseDate;
  final double? contextWindow;
  final Map<String, double> evaluations;
  final double? costPerTask;
  final double? inputPrice;
  final double? outputPrice;
  final double? cacheHitPrice;
  final double? cacheWritePrice;
  final double? speed;
  final double? firstToken;
  final double? firstAnswer;

  double? get intelligence => evaluations['artificial_analysis_intelligence_index'];

  /// The name without its effort level: "Model X (Max)" and "Model X (Low)" are
  /// variants of the same "Model X".
  late final String baseName = name.replaceFirst(RegExp(r'\s*\([^()]*\)\s*$'), '');

  /// The name for charts, where space is tight: "Model X (Max, Default Fallback)"
  /// becomes "Model X (Max)".
  String get shortName => name.replaceFirst(', Default Fallback)', ')');

  /// Individual benchmarks, which only paid plans include.
  late final Map<String, double> benchmarks = {
    for (final e in evaluations.entries)
      if (!e.key.startsWith('artificial_analysis_')) e.key: e.value,
  };
}

class MediaModel {
  MediaModel.fromJson(Json json)
    : id = json['id'].toString(),
      name = json['name'].toString(),
      creator = Creator.fromJson(json['model_creator']),
      margin = _double(json['ci_95']),
      values = {
        for (final e in json.entries)
          if (e.value is num) e.key: (e.value as num).toDouble(),
      };

  final String id;
  final String name;
  final Creator creator;

  /// Half-width of the 95% confidence interval on the Elo score.
  final double? margin;
  final Map<String, double> values;
}

class ProviderEndpoint {
  ProviderEndpoint.fromJson(Json json)
    : modelId = json['id'].toString(),
      modelName = [
        json['name'],
        if (json['endpoint_label'] != null) '· ${json['endpoint_label']}',
      ].join(' '),
      inputPrice = _double(_map(json['pricing'])['price_1m_input_tokens']),
      outputPrice = _double(_map(json['pricing'])['price_1m_output_tokens']),
      speed = _double(_map(json['performance_v3'])['mean_output_tokens_per_second']),
      firstToken = _double(_map(json['performance_v3'])['mean_time_to_first_token_seconds']);

  final String modelId;
  final String modelName;
  final double? inputPrice;
  final double? outputPrice;
  final double? speed;
  final double? firstToken;
}

class Provider {
  Provider.fromJson(Json json)
    : id = json['id'].toString(),
      name = json['name'].toString(),
      endpoints = [
        for (final m in json['models'] as List? ?? []) ProviderEndpoint.fromJson(_map(m)),
      ];

  final String id;
  final String name;
  final List<ProviderEndpoint> endpoints;
}
