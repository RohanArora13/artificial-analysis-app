import 'package:flutter/material.dart';

import '../data/repository.dart';
import '../format.dart';
import '../theme.dart';

/// The grey pill with a strong selection from the site's home page. Tabs move closer
/// together to fit the screen. If they still do not fit, the row scrolls and keeps the
/// selected tab in the middle, so the ones next to it can be seen.
class PillTabs<T> extends StatefulWidget {
  const PillTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> items;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  State<PillTabs<T>> createState() => _PillTabsState<T>();
}

class _PillTabsState<T> extends State<PillTabs<T>> {
  static const _margin = 20.0;
  static const _border = 4.0;
  static const _widest = 14.0;
  static const _tightest = 7.0;

  final _keys = <T, GlobalKey>{};

  @override
  void didUpdateWidget(PillTabs<T> old) {
    super.didUpdateWidget(old);
    if (old.selected == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tab = _keys[widget.selected]?.currentContext;
      if (tab == null) return;
      // Only this row. Scrollable.ensureVisible would also move the page.
      Scrollable.of(tab).position.ensureVisible(
        tab.findRenderObject()!,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// The space on each side of a label.
  double _padding(double width, TextStyle style, TextScaler scaler) {
    var labels = 0.0;
    for (final label in widget.items.values) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      labels += painter.width.ceilToDouble();
      painter.dispose();
    }
    final room = (width - 2 * (_margin + _border) - labels) / (2 * widget.items.length);
    return room < _tightest ? _widest : room.clamp(_tightest, _widest);
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = _padding(constraints.maxWidth, style, MediaQuery.textScalerOf(context));
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: _margin),
          child: Container(
            padding: const EdgeInsets.all(_border),
            decoration: ShapeDecoration(color: context.colors.control, shape: StadiumBorder()),
            child: Row(
              children: [
                for (final MapEntry(:key, :value) in widget.items.entries)
                  Semantics(
                    key: _keys.putIfAbsent(key, GlobalKey.new),
                    button: true,
                    selected: key == widget.selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onSelected(key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: EdgeInsets.symmetric(horizontal: padding, vertical: 9),
                        decoration: ShapeDecoration(
                          color: key == widget.selected
                              ? context.colors.selected
                              : context.colors.control,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          value,
                          style: style.copyWith(
                            color: key == widget.selected
                                ? context.colors.onSelected
                                : context.colors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Choices inside a card. They wrap onto more lines, so all of them can be seen.
class ChipTabs<T> extends StatelessWidget {
  const ChipTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> items;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final MapEntry(:key, :value) in items.entries)
        Semantics(
          button: true,
          selected: key == selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelected(key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: key == selected ? context.colors.selected : context.colors.control,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                value,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: key == selected ? context.colors.onSelected : context.colors.ink,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The small square toggle the site uses for "Effort".
class SegmentToggle<T> extends StatelessWidget {
  const SegmentToggle({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> items;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: context.colors.control,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final MapEntry(:key, :value) in items.entries)
          Semantics(
            button: true,
            selected: key == selected,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: key == selected ? context.colors.paper : null,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(value, style: Theme.of(context).textTheme.labelMedium),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A rounded grey icon button, like the search and menu buttons on the site.
class SquareButton extends StatelessWidget {
  const SquareButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: tooltip,
    isSelected: active,
    icon: Icon(icon, size: 18),
    style: IconButton.styleFrom(
      fixedSize: const Size.square(44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: active ? context.colors.selected : context.colors.control,
      foregroundColor: active ? context.colors.onSelected : context.colors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// The site's card: thin border, colored square, serif title, grey description.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.marker,
    this.action,
    this.footer,
  });

  final String title;
  final String? subtitle;
  final Color? marker;

  /// A button at the end of the title row.
  final Widget? action;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: context.colors.border),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 16, height: 16, color: marker ?? context.colors.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
              ),
            ),
            ?action,
          ],
        ),
        if (subtitle case final subtitle?) ...[
          const SizedBox(height: 8),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 16),
        child,
        if (footer case final footer?) ...[const SizedBox(height: 12), footer],
      ],
    ),
  );
}

/// Loads a dataset and shows it, or explains why it cannot.
class ResourceView<T> extends StatefulWidget {
  const ResourceView({super.key, required this.resource, required this.builder});

  final Resource<T> resource;
  final Widget Function(BuildContext context, List<T> data) builder;

  @override
  State<ResourceView<T>> createState() => _ResourceViewState<T>();
}

class _ResourceViewState<T> extends State<ResourceView<T>> {
  @override
  void initState() {
    super.initState();
    widget.resource.load();
  }

  @override
  void didUpdateWidget(ResourceView<T> old) {
    super.didUpdateWidget(old);
    if (old.resource != widget.resource) widget.resource.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.resource,
    builder: (context, _) {
      final resource = widget.resource;
      if (resource.data case final data? when data.isNotEmpty) return widget.builder(context, data);
      if (resource.isLoading) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 96),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      final error = resource.error ?? LoadError.unexpected;
      return Message(
        title: error.title,
        message: error.message,
        action: error == LoadError.notOnPlan
            ? null
            : FilledButton(
                onPressed: () => resource.load(force: true),
                child: const Text('Try again'),
              ),
      );
    },
  );
}

class Message extends StatelessWidget {
  const Message({super.key, required this.title, required this.message, this.action});

  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 64),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: context.colors.muted),
          ),
          if (action case final action?) ...[const SizedBox(height: 20), action],
        ],
      ),
    ),
  );
}

/// "Updated 2 h ago", or a warning that the numbers are a saved copy.
class Freshness extends StatelessWidget {
  const Freshness(this.resource, {super.key});

  final Resource<Object> resource;

  @override
  Widget build(BuildContext context) {
    final updated = resource.updatedAt;
    if (updated == null) return const SizedBox.shrink();
    final age = formatAge(updated, DateTime.now());
    return Text(
      resource.error == null ? 'Updated $age' : 'Saved copy from $age. ${resource.error!.title}.',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

/// A scrolling page: serif title, optional actions, content at a readable width.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.slivers,
    this.title,
    this.description,
    this.actions = const [],
    this.onRefresh,
    this.leading,
  });

  final String? title;
  final String? description;
  final Widget? leading;
  final List<Widget> actions;
  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final scroll = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(
              children: [
                if (leading case final leading?)
                  leading
                else if (canPop)
                  SquareButton(
                    icon: Icons.arrow_back,
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                const Spacer(),
                for (final action in actions) ...[const SizedBox(width: 8), action],
              ],
            ),
          ),
        ),
        if (title case final title?)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Semantics(
                header: true,
                child: Text(title, style: Theme.of(context).textTheme.headlineLarge),
              ),
            ),
          ),
        if (description case final description?)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                description,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium!.copyWith(color: context.colors.muted),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ...slivers,
        SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
      ],
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: onRefresh == null
                ? scroll
                : RefreshIndicator(
                    onRefresh: onRefresh!,
                    color: context.colors.ink,
                    backgroundColor: context.colors.paper,
                    child: scroll,
                  ),
          ),
        ),
      ),
    );
  }
}
