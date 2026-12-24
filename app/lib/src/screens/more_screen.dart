import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/controls.dart';
import 'appearance_screen.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) RepositoryScope.of(context).providers.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryScope.of(context);
    final providers = repository.providers;
    void push(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    void open(String path) =>
        launchUrl(Uri.parse('$siteUrl$path'), mode: LaunchMode.externalApplication);
    return PageScaffold(
      title: 'More',
      leading: const BrandPill(),
      slivers: [
        SliverList.list(
          children: [
            // Only a Commercial data plan includes providers. Hide the section without one.
            ListenableBuilder(
              listenable: providers,
              builder: (context, _) => providers.data == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: _Link(
                        title: 'API Providers',
                        subtitle: 'Speed, latency and price by provider',
                        onTap: () => push(const ProvidersScreen()),
                      ),
                    ),
            ),
            ListenableBuilder(
              listenable: repository.appearance,
              builder: (context, _) => _Link(
                title: 'Appearance',
                subtitle: describeAppearance(repository.appearance),
                onTap: () => push(const AppearanceScreen()),
              ),
            ),
            _Link(
              title: 'Methodology',
              subtitle: 'How every number is measured',
              external: true,
              onTap: () => open('/methodology'),
            ),
            _Link(
              title: 'artificialanalysis.ai',
              subtitle: 'The full site',
              external: true,
              onTap: () => open('/'),
            ),
            _Link(
              title: 'Privacy policy',
              subtitle: 'This app has no accounts and no tracking',
              external: true,
              onTap: () => open('/privacy-policy'),
            ),
            _Link(
              title: 'Open-source licenses',
              subtitle: 'Fonts and packages used in this app',
              onTap: () =>
                  showLicensePage(context: context, applicationName: 'Artificial Analysis'),
            ),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(flex: 3, child: _LastChecked()),
                  Expanded(flex: 2, child: Attribution()),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Last checked for new models 7 min ago", kept current while it is on screen.
class _LastChecked extends StatefulWidget {
  const _LastChecked();

  @override
  State<_LastChecked> createState() => _LastCheckedState();
}

class _LastCheckedState extends State<_LastChecked> {
  DateTime? _checkedAt;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sections stay built when another one is open. Only ask while this one shows.
    _timer?.cancel();
    if (!Visibility.of(context)) return;
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _load());
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final checkedAt = await RepositoryScope.of(context).lastChecked();
    // Also rebuilds when the time is the same, because its age is not.
    if (mounted) setState(() => _checkedAt = checkedAt ?? _checkedAt);
  }

  @override
  Widget build(BuildContext context) => _checkedAt == null
      ? const SizedBox.shrink()
      : Text(
          'Last checked for new models\n${formatAge(_checkedAt!, DateTime.now())}',
          style: Theme.of(context).textTheme.bodySmall,
        );
}

class _Link extends StatelessWidget {
  const _Link({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.external = false,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool external;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.colors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium!.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 3),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(external ? Icons.arrow_outward : Icons.arrow_forward, size: 16),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A leaderboard page over one dataset.
class _BoardScreen<T extends Object> extends StatelessWidget {
  const _BoardScreen({
    required this.title,
    required this.description,
    required this.resource,
    required this.rows,
  });

  final String title;
  final String description;
  final Resource<T> resource;
  final List<Widget> Function(BuildContext context, List<T> data) rows;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: title,
    description: description,
    onRefresh: () => resource.load(force: true),
    slivers: [
      SliverToBoxAdapter(
        child: ResourceView(
          resource: resource,
          builder: (context, data) => Column(
            children: [
              ...rows(context, data),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(child: Freshness(resource)),
                    const Expanded(child: Attribution()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

List<T> _byIndex<T>(List<T> data, double? Function(T) index) =>
    [...data]..sort((a, b) => (index(b) ?? -1).compareTo(index(a) ?? -1));

class ProvidersScreen extends StatelessWidget {
  const ProvidersScreen({super.key});

  @override
  Widget build(BuildContext context) => _BoardScreen<Provider>(
    title: 'API Providers',
    description: 'Each provider and the models it serves, fastest first.',
    resource: RepositoryScope.of(context).providers,
    rows: (context, data) => [
      for (final provider in data)
        SectionCard(
          title: provider.name,
          subtitle: provider.endpoints.length == 1
              ? '1 model'
              : '${provider.endpoints.length} models',
          child: Column(
            children: [
              for (final (i, endpoint) in _byIndex(provider.endpoints, (e) => e.speed).indexed) ...[
                if (i > 0) const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              endpoint.modelName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(formatSpeed(endpoint.speed), style: tabular),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${formatSeconds(endpoint.firstToken)} to first token · '
                        '${formatPrice(endpoint.inputPrice)} in / '
                        '${formatPrice(endpoint.outputPrice)} out',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
    ],
  );
}
