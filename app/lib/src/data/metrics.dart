import 'models.dart';
import '../format.dart';

/// A sortable number about a model, with how to show it and which way is better.
class Metric<T> {
  const Metric({
    required this.label,
    required this.description,
    required this.value,
    required this.format,
    this.lowerIsBetter = false,
  });

  final String label;
  final String description;
  final double? Function(T) value;
  final String Function(num?) format;
  final bool lowerIsBetter;

  String get direction => lowerIsBetter ? 'Lower is better' : 'Higher is better';

  /// Best first. Unmeasured items go last, whichever way is better.
  List<T> rank(Iterable<T> items) => [...items]
    ..sort((a, b) {
      final x = value(a), y = value(b);
      if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
      return lowerIsBetter ? x.compareTo(y) : y.compareTo(x);
    });
}

final intelligence = Metric<LanguageModel>(
  label: 'Intelligence',
  description: 'Artificial Analysis Intelligence Index',
  value: (m) => m.intelligence,
  format: formatNumber,
);
final speed = Metric<LanguageModel>(
  label: 'Speed',
  description: 'Output tokens per second',
  value: (m) => m.speed,
  format: formatNumber,
);
final firstToken = Metric<LanguageModel>(
  label: 'Latency',
  description: 'Seconds to first token',
  value: (m) => m.firstToken,
  format: formatSeconds,
  lowerIsBetter: true,
);
final costPerTask = Metric<LanguageModel>(
  label: 'Cost per Task',
  description: 'Average cost (USD) per Intelligence Index task',
  value: (m) => m.costPerTask,
  format: formatPrice,
  lowerIsBetter: true,
);
final inputPrice = Metric<LanguageModel>(
  label: 'Input price',
  description: 'USD per 1M input tokens',
  value: (m) => m.inputPrice,
  format: formatPrice,
  lowerIsBetter: true,
);
final outputPrice = Metric<LanguageModel>(
  label: 'Output price',
  description: 'USD per 1M output tokens',
  value: (m) => m.outputPrice,
  format: formatPrice,
  lowerIsBetter: true,
);
final cacheHitPrice = Metric<LanguageModel>(
  label: 'Cache hit price',
  description: 'USD per 1M input tokens read from the cache',
  value: (m) => m.cacheHitPrice,
  format: formatPrice,
  lowerIsBetter: true,
);
final firstAnswer = Metric<LanguageModel>(
  label: 'Time to first answer token',
  description: 'Seconds to first answer token, including thinking time',
  value: (m) => m.firstAnswer,
  format: formatSeconds,
  lowerIsBetter: true,
);

Metric<LanguageModel> capabilityMetric(String key) => Metric(
  label: capabilityIndexes[key]!,
  description: 'Artificial Analysis ${capabilityIndexes[key]} Index',
  value: (m) => m.evaluations[key],
  format: formatNumber,
);

final languageMetrics = [
  intelligence, speed, firstToken, costPerTask, inputPrice, outputPrice, //
];

/// Keeps the smartest variant of each model, as the site does by default.
List<LanguageModel> highestEffort(Iterable<LanguageModel> models) {
  final best = <String, LanguageModel>{};
  for (final model in intelligence.rank(models)) {
    best.putIfAbsent('${model.creator.id}/${model.baseName}', () => model);
  }
  return best.values.toList();
}

/// The models that were the smartest of all when they came out, oldest first.
List<LanguageModel> recordHolders(Iterable<LanguageModel> models) {
  final dated =
      [
        for (final m in models)
          if (m.releaseDate != null && m.intelligence != null) m,
      ]..sort((a, b) {
        final byDate = a.releaseDate!.compareTo(b.releaseDate!);
        return byDate != 0 ? byDate : b.intelligence!.compareTo(a.intelligence!);
      });
  var best = double.negativeInfinity;
  return [
    for (final m in dated)
      if (m.intelligence! > best) (m, best = m.intelligence!).$1,
  ];
}

/// The smartest models, at most [perCreator] from each lab so one lab cannot fill
/// the chart.
List<LanguageModel> frontier(Iterable<LanguageModel> models, {int count = 12, int perCreator = 2}) {
  final used = <String, int>{};
  return highestEffort(models)
      .where((m) => m.intelligence != null)
      .where((m) => (used[m.creator.id] = (used[m.creator.id] ?? 0) + 1) <= perCreator)
      .take(count)
      .toList();
}

enum MediaGroup { image, video, speech, music }

class MediaCategory {
  const MediaCategory(
    this.id,
    this.group,
    this.label,
    this.field,
    this.description, {
    this.lowerIsBetter = false,
  });

  final String id;
  final MediaGroup group;
  final String label;
  final String field;
  final String description;
  final bool lowerIsBetter;

  bool get isArena => field == 'elo';

  Metric<MediaModel> get metric => Metric(
    label: isArena ? 'Elo' : label,
    description: description,
    value: (m) => m.values[field],
    format: isArena ? formatNumber : formatPercent,
    lowerIsBetter: lowerIsBetter,
  );
}

const _elo = 'Arena Elo from blind preference votes';
const mediaCategories = [
  MediaCategory('text-to-image', MediaGroup.image, 'Text to Image', 'elo', _elo),
  MediaCategory('image-editing', MediaGroup.image, 'Image Editing', 'elo', _elo),
  MediaCategory('text-to-video-audio', MediaGroup.video, 'Text to Video', 'elo', _elo),
  MediaCategory('image-to-video-audio', MediaGroup.video, 'Image to Video', 'elo', _elo),
  MediaCategory('text-to-video', MediaGroup.video, 'Text to Video, silent', 'elo', _elo),
  MediaCategory('image-to-video', MediaGroup.video, 'Image to Video, silent', 'elo', _elo),
  MediaCategory('text-to-speech', MediaGroup.speech, 'Text to Speech', 'elo', _elo),
  MediaCategory(
    'speech-to-text',
    MediaGroup.speech,
    'Speech to Text',
    'aa_wer_index',
    'AA-WER Index, word error rate',
    lowerIsBetter: true,
  ),
  MediaCategory(
    'speech-to-speech',
    MediaGroup.speech,
    'Speech to Speech',
    'bba_score',
    'Big Bench Audio score',
  ),
  MediaCategory('music-with-vocals', MediaGroup.music, 'With Vocals', 'elo', _elo),
  MediaCategory('music-instrumental', MediaGroup.music, 'Instrumental', 'elo', _elo),
];
