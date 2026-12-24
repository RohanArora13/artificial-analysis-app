import 'package:flutter/material.dart';

import '../appearance.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/controls.dart';

const _modes = {ThemeMode.system: 'System', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'};

/// The current choice in a few words, such as "System · Official / Dracula".
String describeAppearance(Appearance appearance) =>
    '${_modes[appearance.mode]} · ${switch (appearance.mode) {
      ThemeMode.system => '${appearance.light.label} / ${appearance.dark.label}',
      ThemeMode.light => appearance.light.label,
      ThemeMode.dark => appearance.dark.label,
    }}';

/// Where the user picks light or dark, and a theme for each.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = RepositoryScope.of(context).appearance;
    return ListenableBuilder(
      listenable: appearance,
      builder: (context, _) => PageScaffold(
        title: 'Appearance',
        description: appearance.mode == ThemeMode.system
            ? 'Follows your phone. Pick one theme for light and one for dark.'
            : 'Stays ${_modes[appearance.mode]!.toLowerCase()}, whatever your phone uses.',
        slivers: [
          SliverList.list(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: PillTabs(
                  items: _modes,
                  selected: appearance.mode,
                  onSelected: (mode) => appearance.mode = mode,
                ),
              ),
              const SizedBox(height: 28),
              _Themes(
                title: 'Light themes',
                brightness: Brightness.light,
                chosen: appearance.light,
                onChosen: appearance.choose,
              ),
              const SizedBox(height: 28),
              _Themes(
                title: 'Dark themes',
                brightness: Brightness.dark,
                chosen: appearance.dark,
                onChosen: appearance.choose,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Themes extends StatelessWidget {
  const _Themes({
    required this.title,
    required this.brightness,
    required this.chosen,
    required this.onChosen,
  });

  final String title;
  final Brightness brightness;
  final AppTheme chosen;
  final ValueChanged<AppTheme> onChosen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, theme) in AppTheme.of(brightness).indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _ThemeCard(
                  theme: theme,
                  isChosen: theme == chosen,
                  onTap: () => onChosen(theme),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// A tiny page in the theme's own colors, with its name below.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.theme, required this.isChosen, required this.onTap});

  final AppTheme theme;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = theme.colors;
    return Semantics(
      button: true,
      selected: isChosen,
      label: theme.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Container(
              height: 132,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.paper,
                borderRadius: BorderRadius.circular(12),
              ),
              // On top, so the thicker border does not move what is inside.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isChosen ? context.colors.selected : context.colors.border,
                  width: isChosen ? 2.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Aa',
                        textScaler: TextScaler.noScaling,
                        style: serif(24, color: colors.ink),
                      ),
                      const Spacer(),
                      if (isChosen)
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(color: colors.selected, shape: BoxShape.circle),
                          child: Icon(Icons.check, size: 14, color: colors.onSelected),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(height: 4, width: 40, color: colors.muted),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, (color, height)) in [
                        (colors.accent, 46.0),
                        (colors.pink, 37.0),
                        (colors.orange, 29.0),
                        (colors.yellow, 22.0),
                        (colors.accentSoft, 15.0),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: 3),
                        Expanded(
                          child: Container(
                            height: height,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              theme.label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium!.copyWith(
                color: isChosen ? context.colors.ink : context.colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
