import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../format.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';
import 'models_screen.dart';

class MediaScreen extends StatefulWidget {
  const MediaScreen({super.key});

  @override
  State<MediaScreen> createState() => _MediaScreenState();
}

class _MediaScreenState extends State<MediaScreen> {
  var _category = mediaCategories.first;

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    final resource = repository.media(_category.id);
    final metric = _category.metric;
    return PageScaffold(
      title: 'Media',
      description: '${metric.description}. ${metric.direction}.',
      leading: const BrandPill(),
      onRefresh: () => resource.load(force: true),
      slivers: [
        SliverList.list(
          children: [
            PillTabs(
              items: const {
                MediaGroup.image: 'Image',
                MediaGroup.video: 'Video',
                MediaGroup.speech: 'Speech',
                MediaGroup.music: 'Music',
              },
              selected: _category.group,
              onSelected: (group) =>
                  setState(() => _category = mediaCategories.firstWhere((c) => c.group == group)),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SegmentToggle(
                items: {
                  for (final c in mediaCategories)
                    if (c.group == _category.group) c: c.label,
                },
                selected: _category,
                onSelected: (category) => setState(() => _category = category),
              ),
            ),
            const SizedBox(height: 8),
            // Brand colors come from the language models, so repaint when they load.
            ListenableBuilder(
              listenable: repository.models,
              builder: (context, _) => ResourceView(
                resource: resource,
                builder: (context, data) =>
                    _Ranking(category: _category, metric: metric, data: data),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking({required this.category, required this.metric, required this.data});

  final MediaCategory category;
  final Metric<MediaModel> metric;
  final List<MediaModel> data;

  @override
  Widget build(BuildContext context) {
    final ranked = metric.rank(data.where((m) => metric.value(m) != null));
    if (ranked.isEmpty) {
      return const Message(title: 'No scores yet', message: 'Nothing has been measured here.');
    }
    final values = ranked.map((m) => metric.value(m)!);
    final low = ranked
        .map((m) => metric.value(m)! - (m.margin ?? 0))
        .reduce((a, b) => a < b ? a : b);
    final high = ranked
        .map((m) => metric.value(m)! + (m.margin ?? 0))
        .reduce((a, b) => a > b ? a : b);
    final most = values.reduce((a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final (i, model) in ranked.indexed)
          RankedRow(
            rank: i + 1,
            name: model.name,
            detail: [
              model.creator.name,
              if (category.isArena && model.margin != null) '±${formatNumber(model.margin)}',
            ].join(' · '),
            creator: model.creator,
            value: metric.format(metric.value(model)),
            child: category.isArena
                ? IntervalBar(
                    value: metric.value(model)!,
                    margin: model.margin ?? 0,
                    min: low,
                    max: high,
                    color: colorFor(context, model.creator),
                  )
                : Bar(
                    share: most == 0 ? null : metric.value(model)! / most,
                    color: colorFor(context, model.creator),
                  ),
          ),
        if (category.isArena)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Text(
              'The shaded line is the 95% confidence interval. When two overlap, the order '
              'between those models is uncertain.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(child: Freshness(RepositoryScope.of(context).media(category.id))),
              const Expanded(child: Attribution()),
            ],
          ),
        ),
      ],
    );
  }
}
