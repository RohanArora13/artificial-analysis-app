import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';
import 'model_sheet.dart';
import 'search.dart';

class ModelsScreen extends StatefulWidget {
  const ModelsScreen({super.key});

  @override
  State<ModelsScreen> createState() => _ModelsScreenState();
}

class _ModelsScreenState extends State<ModelsScreen> {
  var _metric = intelligence;
  var _allVariants = false;
  var _query = '';
  final _creators = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) RepositoryScope.of(context).models.load();
    });
  }

  Future<void> _pickCreators(List<LanguageModel> models) async {
    final creators = {for (final m in models) m.creator.id: m.creator}.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback change) {
            setSheetState(change);
            setState(() {});
          }

          return FractionallySizedBox(
            heightFactor: 0.75,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('Creators', style: Theme.of(context).textTheme.headlineSmall),
                      ),
                      TextButton(
                        onPressed: _creators.isEmpty ? null : () => update(_creators.clear),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final creator in creators)
                        CheckboxListTile(
                          value: _creators.contains(creator.id),
                          onChanged: (_) => update(() {
                            if (!_creators.remove(creator.id)) _creators.add(creator.id);
                          }),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                          secondary: CreatorLogo(creator, size: 24),
                          title: Text(creator.name),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resource = RepositoryScope.of(context).models;
    return ListenableBuilder(
      listenable: resource,
      builder: (context, _) {
        final all = resource.data ?? <LanguageModel>[];
        // Rank before filtering, so a model keeps its real position.
        final ranked = _metric.rank(_allVariants ? all : highestEffort(all));
        final rows = [
          for (final (i, m) in ranked.indexed)
            // Most models lack most numbers. List those only when searched for.
            if ((_query.isNotEmpty || _metric.value(m) != null) &&
                (_creators.isEmpty || _creators.contains(m.creator.id)) &&
                matchesQuery(m, _query))
              (rank: i + 1, model: m),
        ];
        final best = ranked.map(_metric.value).nonNulls.fold(0.0, (a, b) => a > b ? a : b);
        return PageScaffold(
          title: 'Models',
          description: '${_metric.description}. ${_metric.direction}.',
          leading: const BrandPill(),
          actions: [
            SquareButton(
              icon: Icons.filter_list,
              tooltip: 'Filter by creator',
              active: _creators.isNotEmpty,
              onPressed: all.isEmpty ? null : () => _pickCreators(all),
            ),
          ],
          onRefresh: () => resource.load(force: true),
          slivers: [
            SliverList.list(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SearchField(
                    hint: 'Search by model or creator',
                    onChanged: (value) => setState(() => _query = value.trim()),
                  ),
                ),
                const SizedBox(height: 12),
                PillTabs(
                  items: {for (final m in languageMetrics) m: m.label},
                  selected: _metric,
                  onSelected: (metric) => setState(() => _metric = metric),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      SegmentToggle(
                        items: const {false: 'Highest effort', true: 'All variants'},
                        selected: _allVariants,
                        onSelected: (value) => setState(() => _allVariants = value),
                      ),
                      Freshness(resource),
                    ],
                  ),
                ),
              ],
            ),
            if (all.isEmpty)
              SliverToBoxAdapter(
                child: ResourceView(resource: resource, builder: (_, _) => const SizedBox.shrink()),
              )
            else if (rows.isEmpty)
              const SliverToBoxAdapter(
                child: Message(
                  title: 'No models found',
                  message: 'Try another search or clear the creator filter.',
                ),
              )
            else
              SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) => _ModelRow(
                  rank: rows[i].rank,
                  model: rows[i].model,
                  metric: _metric,
                  best: best,
                ),
              ),
            if (rows.isNotEmpty)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(20), child: Attribution()),
              ),
          ],
        );
      },
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.rank,
    required this.model,
    required this.metric,
    required this.best,
  });

  final int rank;
  final LanguageModel model;
  final Metric<LanguageModel> metric;
  final double best;

  @override
  Widget build(BuildContext context) {
    final value = metric.value(model);
    return RankedRow(
      rank: value == null ? null : rank,
      name: model.name,
      detail: model.creator.name,
      creator: model.creator,
      value: metric.format(value),
      onTap: () => openModel(context, model.id),
      child: Bar(
        share: value == null || best == 0 ? null : value / best,
        color: colorFor(context, model.creator),
      ),
    );
  }
}

/// A leaderboard row: rank, logo, name, value, and a small chart underneath.
class RankedRow extends StatelessWidget {
  const RankedRow({
    super.key,
    required this.rank,
    required this.name,
    required this.detail,
    required this.creator,
    required this.value,
    required this.child,
    this.onTap,
  });

  final int? rank;
  final String name;
  final String detail;
  final Creator creator;
  final String value;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.colors.border)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 32,
                      child: Text(rank?.toString() ?? '', style: text.bodySmall!.merge(tabular)),
                    ),
                    CreatorLogo(creator, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: text.titleMedium),
                          const SizedBox(height: 2),
                          Text(detail, style: text.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(value, style: text.titleMedium!.merge(tabular)),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(padding: const EdgeInsets.only(left: 32), child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
