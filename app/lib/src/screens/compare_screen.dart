import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';
import 'model_sheet.dart';
import 'search.dart';

class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    final comparison = repository.comparison;
    return PageScaffold(
      title: 'Compare',
      description: 'Up to ${Comparison.limit} models, side by side.',
      leading: const BrandPill(),
      slivers: [
        SliverToBoxAdapter(
          child: ResourceView(
            resource: repository.models,
            builder: (context, all) => ListenableBuilder(
              listenable: comparison,
              builder: (context, _) {
                final byId = {for (final m in all) m.id: m};
                final models = comparison.ids.map((id) => byId[id]).nonNulls.toList();
                return Column(
                  children: [
                    for (final model in models)
                      _Picked(model: model, onRemove: () => comparison.toggle(model.id)),
                    if (!comparison.isFull)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final id = await pickModel(
                                context,
                                title: 'Add a model',
                                exclude: comparison.ids.toSet(),
                              );
                              if (id != null) comparison.toggle(id);
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add a model'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: context.colors.border),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 20),
                    if (models.isEmpty)
                      _Suggestion(all: all)
                    else ...[
                      for (final metric in languageMetrics)
                        _MetricComparison(
                          title: metric.label,
                          subtitle: '${metric.description} · ${metric.direction}',
                          marker: _markers(context.colors)[languageMetrics.indexOf(metric)],
                          models: models,
                          metric: metric,
                        ),
                      for (final MapEntry(:key, :value) in capabilityIndexes.entries)
                        _MetricComparison(
                          title: value,
                          subtitle: 'Capability index · Higher is better',
                          marker: context.colors.accentSoft,
                          models: models,
                          metric: Metric(
                            label: value,
                            description: '',
                            value: (m) => m.evaluations[key],
                            format: formatNumber,
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  static List<Color> _markers(AppColors colors) => [
    colors.accent, colors.yellow, colors.pink, //
    colors.orange, colors.orange, colors.orange,
  ];
}

class _Picked extends StatelessWidget {
  const _Picked({required this.model, required this.onRemove});

  final LanguageModel model;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
    child: Row(
      children: [
        CreatorLogo(model.creator, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            onTap: () => openModel(context, model.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(model.name, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
        ),
        IconButton(
          onPressed: onRemove,
          tooltip: 'Remove ${model.name}',
          icon: Icon(Icons.close, size: 18, color: context.colors.muted),
        ),
      ],
    ),
  );
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.all});

  final List<LanguageModel> all;

  @override
  Widget build(BuildContext context) {
    final top = frontier(all, count: 3, perCreator: 1);
    return Message(
      title: 'Pick models to compare',
      message: 'See intelligence, speed and price next to each other.',
      action: top.length < 2
          ? null
          : FilledButton(
              onPressed: () {
                final comparison = RepositoryScope.of(context).comparison;
                for (final model in top) {
                  if (!comparison.ids.contains(model.id)) comparison.toggle(model.id);
                }
              },
              child: Text('Compare the top ${top.length} labs'),
            ),
    );
  }
}

class _MetricComparison extends StatelessWidget {
  const _MetricComparison({
    required this.title,
    required this.subtitle,
    required this.marker,
    required this.models,
    required this.metric,
  });

  final String title;
  final String subtitle;
  final Color marker;
  final List<LanguageModel> models;
  final Metric<LanguageModel> metric;

  @override
  Widget build(BuildContext context) {
    final most = models.map(metric.value).nonNulls.fold(0.0, (a, b) => a > b ? a : b);
    return SectionCard(
      title: title,
      subtitle: subtitle,
      marker: marker,
      footer: const Attribution(),
      child: Column(
        children: [
          for (final model in metric.rank(models))
            MeterRow(
              label: model.name,
              valueLabel: metric.format(metric.value(model)),
              share: switch (metric.value(model)) {
                final value? when most > 0 => value / most,
                _ => null,
              },
              color: colorFor(context, model.creator),
            ),
        ],
      ),
    );
  }
}
