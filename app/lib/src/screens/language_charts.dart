import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';
import 'chart_models_sheet.dart';
import 'model_sheet.dart';

/// The language model charts on the home page, in the same groups as on the site.
class LanguageCharts extends StatelessWidget {
  const LanguageCharts({super.key, required this.models});

  final List<LanguageModel> models;

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    final selection = repository.chartModels;
    final defaults = defaultChartModels(models);
    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) {
        final shown = selection.apply(defaults, models);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selection.isChanged
                        ? 'Your selection of ${shown.length} models. Swipe a chart to see more.'
                        : 'The ${shown.length} smartest models at their highest effort. '
                              'Swipe a chart to see more.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Freshness(repository.models),
                ],
              ),
            ),
            if (shown.isEmpty)
              Message(
                title: 'No models selected',
                message: 'Choose which models the charts show.',
                action: FilledButton(
                  onPressed: () => chooseChartModels(context),
                  child: const Text('Choose models'),
                ),
              ),
            _Section('Intelligence', [
              MetricChart(
                title: 'Intelligence Index',
                metrics: {intelligence: ''},
                models: shown,
                marker: context.colors.accent,
              ),
              _IntelligenceScatter(
                title: 'Intelligence vs. Cost',
                subtitle: 'Up and to the left is better. Slide over the dots to explore.',
                marker: context.colors.pink,
                metric: costPerTask,
                axis: const LogAxis(unit: r'$'),
                xLabel: 'Cost per Intelligence Index task (USD, log scale)',
                models: shown,
              ),
              _EffortChart(shown: shown, all: models),
              _TimelineChart(models: models),
            ]),
            _Section('Capability Indexes', [
              MetricChart(
                title: 'Capabilities',
                metrics: {
                  for (final MapEntry(:key, :value) in _capabilities.entries)
                    capabilityMetric(key): value,
                },
                models: shown,
                marker: context.colors.accentSoft,
              ),
            ]),
            _Section('Cost', [
              MetricChart(
                title: 'Cost per Task',
                metrics: {costPerTask: ''},
                models: shown,
                marker: context.colors.orange,
              ),
              MetricChart(
                title: 'Pricing',
                metrics: {inputPrice: 'Input', outputPrice: 'Output', cacheHitPrice: 'Cache hit'},
                models: shown,
                marker: context.colors.orange,
              ),
            ]),
            _Section('Performance', [
              MetricChart(
                title: 'Output Speed',
                metrics: {speed: ''},
                models: shown,
                marker: context.colors.yellow,
              ),
              MetricChart(
                title: 'Latency',
                metrics: {firstToken: 'First token', firstAnswer: 'First answer token'},
                models: shown,
                marker: context.colors.yellow,
              ),
              _IntelligenceScatter(
                title: 'Intelligence vs. Speed',
                subtitle: 'Up and to the right is better. Slide over the dots to explore.',
                marker: context.colors.pink,
                metric: speed,
                axis: const LogAxis(),
                xLabel: 'Output tokens per second (log scale)',
                models: shown,
              ),
            ]),
          ],
        );
      },
    );
  }

  static const _capabilities = {
    'artificial_analysis_finance_and_accounting_index': 'Finance',
    'artificial_analysis_strategy_and_ops_index': 'Strategy',
    'artificial_analysis_legal_index': 'Legal',
    'artificial_analysis_healthcare_and_medical_index': 'Healthcare',
    'artificial_analysis_engineering_index': 'Engineering',
    'artificial_analysis_economics_index': 'Economics',
  };
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.charts);

  final String title;
  final List<Widget> charts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        child: Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.headlineLarge),
        ),
      ),
      ...charts,
    ],
  );
}

/// Opens the sheet that adds models to the charts and removes them.
class _ChooseModels extends StatelessWidget {
  const _ChooseModels();

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => chooseChartModels(context),
    icon: const Icon(Icons.tune, size: 16),
    label: const Text('Edit', semanticsLabel: 'Edit models in charts'),
    style: TextButton.styleFrom(
      backgroundColor: context.colors.control,
      foregroundColor: context.colors.ink,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      minimumSize: const Size(0, 36),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// Bars for one metric, or for the chosen one of several.
class MetricChart extends StatefulWidget {
  const MetricChart({
    super.key,
    required this.title,
    required this.metrics,
    required this.models,
    required this.marker,
  });

  final String title;

  /// Each metric with its name on the switch. A single metric has no switch.
  final Map<Metric<LanguageModel>, String> metrics;
  final List<LanguageModel> models;
  final Color marker;

  @override
  State<MetricChart> createState() => _MetricChartState();
}

class _MetricChartState extends State<MetricChart> {
  var _selected = 0;

  @override
  Widget build(BuildContext context) {
    final metrics = widget.metrics.keys.toList();
    bool measured(Metric<LanguageModel> metric) =>
        widget.models.any((m) => metric.value(m) != null);
    if (!metrics.any(measured)) return const SizedBox.shrink();
    final metric = metrics[_selected];
    final ranked = metric.rank(widget.models.where((m) => metric.value(m) != null));
    return SectionCard(
      title: widget.title,
      subtitle: '${metric.description} · ${metric.direction}',
      marker: widget.marker,
      action: const _ChooseModels(),
      footer: const Attribution(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (metrics.length > 1) ...[
            ChipTabs(
              items: {for (final (i, name) in widget.metrics.values.indexed) i: name},
              selected: _selected,
              onSelected: (i) => setState(() => _selected = i),
            ),
            const SizedBox(height: 16),
          ],
          if (ranked.isEmpty)
            const Message(
              title: 'No scores yet',
              message: 'None of the selected models have been measured here.',
            )
          else
            ColumnChart(
              // Start from the best model again after switching.
              key: ValueKey(_selected),
              valueName: metric.label,
              items: [
                for (final m in ranked)
                  ChartItem(
                    label: m.shortName,
                    value: metric.value(m)!,
                    valueLabel: metric.format(metric.value(m)),
                    creator: m.creator,
                    onTap: () => openModel(context, m.id),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

Map<String, String> _score(LanguageModel m) => {
  'Intelligence Index': intelligence.format(m.intelligence),
};

class _IntelligenceScatter extends StatelessWidget {
  const _IntelligenceScatter({
    required this.title,
    required this.subtitle,
    required this.marker,
    required this.metric,
    required this.axis,
    required this.xLabel,
    required this.models,
  });

  final String title;
  final String subtitle;
  final Color marker;
  final Metric<LanguageModel> metric;
  final ScatterAxis axis;
  final String xLabel;
  final List<LanguageModel> models;

  @override
  Widget build(BuildContext context) {
    final measured = [
      for (final m in models)
        if (m.intelligence != null && (metric.value(m) ?? 0) > 0) m,
    ];
    if (measured.length < 2) return const SizedBox.shrink();
    // Name the effort level only where a model appears more than once.
    bool repeated(LanguageModel m) => measured.any((o) => o.id != m.id && o.baseName == m.baseName);
    return SectionCard(
      title: title,
      subtitle: subtitle,
      marker: marker,
      action: const _ChooseModels(),
      footer: const Attribution(),
      child: ScatterChart(
        xLabel: xLabel,
        yLabel: 'Intelligence Index',
        axis: axis,
        points: [
          for (final m in measured)
            ScatterPoint(
              x: metric.value(m)!,
              y: m.intelligence!,
              label: repeated(m) ? m.shortName : m.baseName,
              name: m.shortName,
              facts: {metric.label: metric.format(metric.value(m)), ..._score(m)},
              creator: m.creator,
              onTap: () => openModel(context, m.id),
            ),
        ],
      ),
    );
  }
}

/// How cost and intelligence change with effort: one line per model.
class _EffortChart extends StatelessWidget {
  const _EffortChart({required this.shown, required this.all});

  final List<LanguageModel> shown;
  final List<LanguageModel> all;

  /// More lines than this cannot be told apart on a phone.
  static const _limit = 8;

  @override
  Widget build(BuildContext context) {
    String release(LanguageModel m) => '${m.creator.id}/${m.baseName}';
    final variants = <String, List<LanguageModel>>{};
    for (final m in all) {
      if (m.intelligence != null && (m.costPerTask ?? 0) > 0) {
        (variants[release(m)] ??= []).add(m);
      }
    }
    final lines = [
      for (final key in {for (final m in intelligence.rank(shown)) release(m)})
        if (variants[key] case final levels? when levels.length > 1)
          [
            for (final (i, m) in ([
              ...levels,
            ]..sort((a, b) => a.costPerTask!.compareTo(b.costPerTask!))).indexed)
              ScatterPoint(
                x: m.costPerTask!,
                y: m.intelligence!,
                label: i == levels.length - 1 ? m.baseName : '',
                name: m.shortName,
                facts: {costPerTask.label: formatPrice(m.costPerTask), ..._score(m)},
                creator: m.creator,
                onTap: () => openModel(context, m.id),
              ),
          ],
    ].take(_limit).toList();
    if (lines.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: 'Cost by Effort Level',
      subtitle:
          'Each line is one model, from its cheapest to its most expensive effort level. '
          'Shows the smartest $_limit with several levels.',
      marker: context.colors.accent,
      action: const _ChooseModels(),
      footer: const Attribution(),
      child: ScatterChart(
        xLabel: 'Cost per Intelligence Index task (USD, log scale)',
        yLabel: 'Intelligence Index',
        axis: const LogAxis(unit: r'$'),
        points: [for (final line in lines) ...line],
        lines: lines,
      ),
    );
  }
}

/// Every measured model by release date, with a line through the record holders.
class _TimelineChart extends StatelessWidget {
  const _TimelineChart({required this.models});

  final List<LanguageModel> models;

  @override
  Widget build(BuildContext context) {
    final dated = highestEffort(
      models,
    ).where((m) => m.intelligence != null && m.releaseDate != null).toList();
    if (dated.length < 2) return const SizedBox.shrink();
    final records = recordHolders(dated);
    ScatterPoint point(LanguageModel m) => ScatterPoint(
      x: m.releaseDate!.millisecondsSinceEpoch.toDouble(),
      y: m.intelligence!,
      label: records.contains(m) ? m.baseName : '',
      name: m.shortName,
      facts: {'Released': formatDate(m.releaseDate), ..._score(m)},
      creator: m.creator,
      onTap: () => openModel(context, m.id),
    );
    final leaders = [for (final m in records) point(m)];
    return SectionCard(
      title: 'Intelligence Over Time',
      subtitle: 'All measured models at their highest effort. The line joins each new leader.',
      marker: context.colors.accent,
      footer: const Attribution(),
      child: ScatterChart(
        xLabel: 'Release date',
        yLabel: 'Intelligence Index',
        axis: const DateAxis(),
        points: [
          for (final m in dated)
            if (!records.contains(m)) point(m),
          ...leaders,
        ],
        lines: [leaders],
        lineColor: context.colors.muted,
      ),
    );
  }
}
