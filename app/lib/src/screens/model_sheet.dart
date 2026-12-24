import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';

/// Shows a model in a sheet over most of the screen. Swiping up fills the screen,
/// swiping down closes it.
void openModel(BuildContext context, String id) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // The sheet has its own handle, inside the part that can be dragged both ways.
  showDragHandle: false,
  builder: (_) => ModelSheet(id: id),
);

/// Adds or removes a model from the comparison, and says so when it is full.
void toggleComparison(BuildContext context, String id) {
  if (RepositoryScope.of(context).comparison.toggle(id)) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(content: Text('You can compare up to 4 models. Remove one first.')),
    );
}

class ModelSheet extends StatefulWidget {
  const ModelSheet({super.key, required this.id});

  final String id;

  @override
  State<ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<ModelSheet> {
  static const _opened = 0.8;

  /// Changes when another effort level is chosen.
  late var _id = widget.id;

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: _opened,
      minChildSize: 0.5,
      snap: true,
      snapSizes: const [_opened],
      // Its own messenger, because messages of the page would be behind the sheet.
      builder: (context, controller) => ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: ListenableBuilder(
            listenable: Listenable.merge([repository.models, repository.comparison]),
            builder: (context, _) {
              final all = repository.models.data ?? <LanguageModel>[];
              final model = all.where((m) => m.id == _id).firstOrNull;
              return CustomScrollView(
                controller: controller,
                slivers: [
                  PinnedHeaderSliver(child: _toolbar(context, model)),
                  if (model == null)
                    const SliverToBoxAdapter(
                      child: Message(
                        title: 'Model not found',
                        message: 'It may have been removed or renamed since the last update.',
                      ),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                        child: Semantics(
                          header: true,
                          child: Text(model.name, style: Theme.of(context).textTheme.headlineLarge),
                        ),
                      ),
                    ),
                    SliverList.list(
                      children: _sections(context, model, all, (id) {
                        controller.jumpTo(0);
                        setState(() => _id = id);
                      }),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The handle and the buttons. They stay in place while the rest scrolls.
  Widget _toolbar(BuildContext context, LanguageModel? model) {
    final compared = RepositoryScope.of(context).comparison.ids.contains(_id);
    return Container(
      decoration: BoxDecoration(
        color: context.colors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: ShapeDecoration(color: context.colors.border, shape: StadiumBorder()),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SquareButton(
                icon: Icons.close,
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              if (model != null)
                SquareButton(
                  icon: compared ? Icons.check : Icons.compare_arrows,
                  tooltip: compared ? 'Remove from comparison' : 'Add to comparison',
                  active: compared,
                  onPressed: () => toggleComparison(context, _id),
                ),
              if (model?.slug case final slug?) ...[
                const SizedBox(width: 8),
                SquareButton(
                  icon: Icons.arrow_outward,
                  tooltip: 'Open on artificialanalysis.ai',
                  onPressed: () => launchUrl(
                    Uri.parse('$siteUrl/models/$slug'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    LanguageModel model,
    List<LanguageModel> all,
    ValueChanged<String> onVariant,
  ) {
    final color = colorFor(context, model.creator);
    final variants = intelligence.rank(
      all.where(
        (m) => m.id != model.id && m.creator.id == model.creator.id && m.baseName == model.baseName,
      ),
    );
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Row(
          children: [
            CreatorLogo(model.creator, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                [
                  model.creator.name,
                  if (model.releaseDate != null) 'Released ${formatDate(model.releaseDate)}',
                ].join(' · '),
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium!.copyWith(color: context.colors.muted),
              ),
            ),
          ],
        ),
      ),
      _StatGrid(model: model, all: all),
      SectionCard(
        title: 'Capability Indexes',
        subtitle: 'How well the model does in each field of work · Higher is better',
        marker: context.colors.accent,
        footer: const Attribution(),
        child: Column(
          children: [
            for (final MapEntry(:key, :value) in capabilityIndexes.entries)
              MeterRow(
                label: value,
                valueLabel: formatNumber(model.evaluations[key]),
                share: _share(all, key, model.evaluations[key]),
                color: color,
              ),
            Text(
              'Bars are relative to the best model in each field.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      SectionCard(
        title: 'Pricing',
        subtitle: 'USD per 1M tokens',
        marker: context.colors.orange,
        child: FactTable({
          'Input': formatPrice(model.inputPrice),
          'Output': formatPrice(model.outputPrice),
          'Cache hit': formatPrice(model.cacheHitPrice),
          'Cache write': formatPrice(model.cacheWritePrice),
        }),
      ),
      SectionCard(
        title: 'Performance',
        subtitle: 'Average across measured workloads',
        marker: context.colors.yellow,
        child: FactTable({
          'Output speed': formatSpeed(model.speed),
          'Time to first token': formatSeconds(model.firstToken),
          'Time to first answer token': formatSeconds(model.firstAnswer),
          if (model.contextWindow != null)
            'Context window': '${formatCompact(model.contextWindow)} tokens',
        }),
      ),
      if (model.benchmarks.isNotEmpty)
        SectionCard(
          title: 'Benchmarks',
          subtitle: 'Individual evaluation results',
          marker: context.colors.pink,
          footer: const Attribution(),
          child: FactTable({
            for (final MapEntry(:key, :value) in model.benchmarks.entries)
              benchmarkName(key): formatBenchmark(key, value),
          }),
        ),
      if (variants.isNotEmpty)
        SectionCard(
          title: 'Other effort levels',
          marker: context.colors.accentSoft,
          child: Column(
            children: [
              for (final variant in variants)
                InkWell(
                  onTap: () => onVariant(variant.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(child: Text(variant.name)),
                        const SizedBox(width: 12),
                        Text(formatNumber(variant.intelligence), style: tabular),
                        const SizedBox(width: 8),
                        Icon(Icons.chevron_right, size: 18, color: context.colors.muted),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  double? _share(List<LanguageModel> all, String key, double? value) {
    if (value == null) return null;
    final best = all.map((m) => m.evaluations[key]).nonNulls.reduce((a, b) => a > b ? a : b);
    return best <= 0 ? null : value / best;
  }
}

const _acronyms = {
  'aa', 'hle', 'gdp', 'pdf', 'lcr', 'mmmu', 'gpqa', 'mlcr', 'mka', 'wsr', //
};

/// Turns an API field into a readable name: `terminalbench_v4_1` to "Terminalbench v4.1".
String benchmarkName(String key) {
  final spaced = key.replaceAllMapped(RegExp(r'v(\d+)_(\d+)'), (m) => 'v${m[1]}.${m[2]}');
  return spaced
      .split('_')
      .map((w) {
        if (_acronyms.contains(w)) return w.toUpperCase();
        if (w.isEmpty || RegExp(r'^v\d').hasMatch(w)) return w;
        return w[0].toUpperCase() + w.substring(1);
      })
      .join(' ');
}

/// Scores come as fractions, except Elo ratings and indexes.
String formatBenchmark(String key, double value) =>
    key.endsWith('_elo') || key.endsWith('_index') || value.abs() > 1
    ? formatNumber(value)
    : formatPercent(value);

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.model, required this.all});

  final LanguageModel model;
  final List<LanguageModel> all;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        children: [
          for (final pair in [
            [(intelligence, context.colors.accent), (speed, context.colors.yellow)],
            [(costPerTask, context.colors.orange), (firstToken, context.colors.pink)],
          ])
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (metric, color)) in pair.indexed) ...[
                    if (i == 1) const SizedBox(width: 12),
                    Expanded(
                      child: MergeSemantics(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: context.colors.border),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(width: 10, height: 10, color: color),
                                  const SizedBox(width: 6),
                                  Expanded(child: Text(metric.label, style: text.bodySmall)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                metric == speed
                                    ? formatSpeed(model.speed)
                                    : metric.format(metric.value(model)),
                                style: serif(28),
                              ),
                              const SizedBox(height: 4),
                              Text(_position(metric), style: text.bodySmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _position(Metric<LanguageModel> metric) {
    if (metric.value(model) == null) return 'Not measured';
    final ranked = metric.rank(all.where((m) => metric.value(m) != null));
    return '#${ranked.indexWhere((m) => m.id == model.id) + 1} of ${ranked.length}';
  }
}

/// Label and value pairs, separated by thin lines.
class FactTable extends StatelessWidget {
  const FactTable(this.facts, {super.key});

  final Map<String, String> facts;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, MapEntry(:key, :value)) in facts.entries.indexed) ...[
        if (i > 0) const Divider(),
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    key,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium!.copyWith(color: context.colors.muted),
                  ),
                ),
                const SizedBox(width: 12),
                Text(value, style: Theme.of(context).textTheme.titleMedium!.merge(tabular)),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}
