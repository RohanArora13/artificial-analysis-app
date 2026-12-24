import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';
import 'chart_models_sheet.dart';
import 'language_charts.dart';
import 'search.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenModels, required this.onOpenMedia});

  final VoidCallback onOpenModels;
  final VoidCallback onOpenMedia;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Null means language models.
  MediaGroup? _group;

  static const _groups = <MediaGroup?, String>{
    null: 'Language',
    MediaGroup.image: 'Image',
    MediaGroup.video: 'Video',
    MediaGroup.speech: 'Speech',
    MediaGroup.music: 'Music',
  };

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    final text = Theme.of(context).textTheme;
    final categories = mediaCategories.where((c) => c.group == _group);
    return PageScaffold(
      leading: const BrandPill(),
      actions: [
        SquareButton(
          icon: Icons.search,
          tooltip: 'Search models',
          onPressed: () => searchModels(context),
        ),
      ],
      onRefresh: () => Future.wait([
        repository.models.load(force: true),
        for (final c in categories) repository.media(c.id).load(force: true),
      ]),
      slivers: [
        SliverList.list(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text('Independent analysis of AI', style: text.displayLarge),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Understand the AI landscape to choose the best model for your use case',
                    style: text.bodyLarge,
                  ),
                ],
              ),
            ),
            PillTabs(
              items: _groups,
              selected: _group,
              onSelected: (group) => setState(() => _group = group),
            ),
            const SizedBox(height: 24),
            if (_group == null)
              ResourceView(
                resource: repository.models,
                builder: (context, models) => Column(
                  children: [
                    LanguageCharts(models: models),
                    _Banner(
                      title: 'Model leaderboard',
                      subtitle: 'Intelligence / Speed / Cost',
                      onTap: widget.onOpenModels,
                    ),
                  ],
                ),
              )
            else
              for (final category in categories)
                MediaChart(category: category, onOpen: widget.onOpenMedia),
          ],
        ),
      ],
    );
  }
}

/// The top models of one media category.
class MediaChart extends StatelessWidget {
  const MediaChart({super.key, required this.category, required this.onOpen});

  final MediaCategory category;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final metric = category.metric;
    return SectionCard(
      title: category.label,
      subtitle: '${metric.description} · ${metric.direction}',
      marker: switch (category.group) {
        MediaGroup.image => context.colors.pink,
        MediaGroup.video => context.colors.orange,
        MediaGroup.speech => context.colors.yellow,
        MediaGroup.music => context.colors.accentSoft,
      },
      footer: const Attribution(),
      child: ResourceView(
        resource: RepositoryScope.of(context).media(category.id),
        builder: (context, data) {
          final top = metric
              .rank(data.where((m) => metric.value(m) != null))
              .take(chartLength)
              .toList();
          if (top.isEmpty) {
            return const Message(
              title: 'No scores yet',
              message: 'Nothing has been measured here.',
            );
          }
          final lowest = top.map((m) => metric.value(m)!).reduce((a, b) => a < b ? a : b);
          // Elo has no zero. Start a round 100 below the lowest bar and say so.
          final baseline = category.isArena ? ((lowest - 40) / 50).floor() * 50.0 : 0.0;
          return Column(
            children: [
              ColumnChart(
                baseline: baseline,
                valueName: metric.label,
                items: [
                  for (final m in top)
                    ChartItem(
                      label: m.name,
                      value: metric.value(m)!,
                      valueLabel: metric.format(metric.value(m)),
                      creator: m.creator,
                      onTap: onOpen,
                    ),
                ],
              ),
              if (category.isArena)
                Text(
                  'Bars start at ${baseline.round()}, not zero.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The gradient banner from the site's home page.
class _Banner extends StatelessWidget {
  const _Banner({required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: context.colors.banner,
            stops: const [0, 0.45, 0.75, 1],
          ),
        ),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: serif(36, color: context.colors.onBanner),
            ),
            const SizedBox(height: 16),
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium!.copyWith(color: context.colors.onBanner),
            ),
          ],
        ),
      ),
    ),
  );
}
