import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../widgets/brand.dart';
import 'search.dart';

/// Bars per chart by default. The Models and Media tabs have the full lists.
const chartLength = 30;

/// What the home page charts show until the user changes it.
List<LanguageModel> defaultChartModels(List<LanguageModel> all) =>
    frontier(all, count: chartLength, perCreator: chartLength);

Future<void> chooseChartModels(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const _ChartModelsSheet(),
);

class _ChartModelsSheet extends StatefulWidget {
  const _ChartModelsSheet();

  @override
  State<_ChartModelsSheet> createState() => _ChartModelsSheetState();
}

class _ChartModelsSheetState extends State<_ChartModelsSheet> {
  var _query = '';

  /// Shown models first. Set once, so rows do not jump away when they are ticked.
  List<LanguageModel>? _order;

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    final selection = repository.chartModels;
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) {
        final all = repository.models.data ?? [];
        final defaults = defaultChartModels(all);
        final defaultIds = {for (final m in defaults) m.id};
        final shown = {for (final m in selection.apply(defaults, all)) m.id};
        final order = _order ??= _sorted(all, shown);
        final rows = order.where((m) => matchesQuery(m, _query)).toList();
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: FractionallySizedBox(
            heightFactor: 0.9,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Models in charts', style: text.headlineSmall),
                            const SizedBox(height: 2),
                            Text('${shown.length} selected', style: text.bodySmall),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: selection.isChanged ? selection.reset : null,
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: SearchField(
                    hint: 'Search by model or creator',
                    onChanged: (value) => setState(() => _query = value.trim()),
                  ),
                ),
                Expanded(
                  child: rows.isEmpty
                      ? Center(child: Text('No models match “$_query”.', style: text.bodySmall))
                      : ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (context, i) {
                            final model = rows[i];
                            final score = model.intelligence;
                            return CheckboxListTile(
                              value: shown.contains(model.id),
                              onChanged: (value) => selection.setShown(
                                model.id,
                                shown: value ?? false,
                                isDefault: defaultIds.contains(model.id),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                              secondary: CreatorLogo(model.creator, size: 24),
                              title: Text(model.name, style: text.titleMedium),
                              subtitle: Text(
                                [
                                  model.creator.name,
                                  if (score != null) 'Intelligence ${intelligence.format(score)}',
                                ].join(' · '),
                                style: text.bodySmall,
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Only models that at least one of the charts has a number for.
  static List<LanguageModel> _sorted(List<LanguageModel> all, Set<String> shown) {
    final ranked = intelligence.rank(
      all.where((m) => [m.intelligence, m.speed, m.costPerTask].nonNulls.isNotEmpty),
    );
    return [
      ...ranked.where((m) => shown.contains(m.id)),
      ...ranked.where((m) => !shown.contains(m.id)),
    ];
  }
}
