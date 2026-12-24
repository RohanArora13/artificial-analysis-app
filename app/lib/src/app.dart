import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/repository.dart';
import 'screens/compare_screen.dart';
import 'screens/home_screen.dart';
import 'screens/media_screen.dart';
import 'screens/models_screen.dart';
import 'screens/more_screen.dart';
import 'theme.dart';

class App extends StatelessWidget {
  const App({super.key, required this.repository});

  final Repository repository;

  @override
  Widget build(BuildContext context) => RepositoryScope(
    repository: repository,
    child: ListenableBuilder(
      listenable: repository.appearance,
      builder: (context, _) => MaterialApp(
        title: 'Artificial Analysis',
        theme: buildTheme(repository.appearance.light.colors),
        darkTheme: buildTheme(repository.appearance.dark.colors),
        themeMode: repository.appearance.mode,
        debugShowCheckedModeBanner: false,
        // Keeps the clock and battery readable when the app and the phone differ.
        builder: (context, child) => AnnotatedRegion(
          value: (context.colors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: context.colors.paper,
                systemNavigationBarIconBrightness: context.colors.isDark
                    ? Brightness.light
                    : Brightness.dark,
              ),
          child: child!,
        ),
        home: const Shell(),
      ),
    ),
  );
}

/// The five sections, with the site's pill control as the navigation bar.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  var _index = 0;
  final _opened = {0};

  static const _tabs = [
    (Icons.insights_outlined, 'Home'),
    (Icons.format_list_numbered, 'Models'),
    (Icons.compare_arrows, 'Compare'),
    (Icons.perm_media_outlined, 'Media'),
    (Icons.more_horiz, 'More'),
  ];

  void open(int index) => setState(() {
    _index = index;
    _opened.add(index);
  });

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(onOpenModels: () => open(1), onOpenMedia: () => open(3)),
      const ModelsScreen(),
      const CompareScreen(),
      const MediaScreen(),
      const MoreScreen(),
    ];
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) open(0);
      },
      child: Scaffold(
        // Sections are built on first visit, then kept so they hold their place.
        body: IndexedStack(
          index: _index,
          children: [
            for (final (i, screen) in screens.indexed)
              _opened.contains(i) ? screen : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: _NavigationPill(index: _index, onSelected: open),
      ),
    );
  }
}

class _NavigationPill extends StatelessWidget {
  const _NavigationPill({required this.index, required this.onSelected});

  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.paper,
      border: Border(top: BorderSide(color: context.colors.border)),
    ),
    child: SafeArea(
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Row(
              children: [
                for (final (i, (icon, label)) in ShellState._tabs.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      label: label,
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(i),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 52,
                              height: 30,
                              decoration: ShapeDecoration(
                                color: i == index ? context.colors.selected : context.colors.paper,
                                shape: const StadiumBorder(),
                              ),
                              child: Icon(
                                icon,
                                size: 19,
                                color: i == index
                                    ? context.colors.onSelected
                                    : context.colors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.3),
                              style: Theme.of(context).textTheme.labelMedium!.copyWith(
                                fontSize: 11,
                                color: i == index ? context.colors.ink : context.colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
