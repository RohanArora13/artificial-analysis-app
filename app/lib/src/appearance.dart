import 'dart:io';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Light or dark, and the theme for each. Kept between launches.
class Appearance extends ChangeNotifier {
  Appearance(this._file) {
    try {
      for (final name in _file.readAsLinesSync()) {
        if (ThemeMode.values.asNameMap()[name] case final mode?) _mode = mode;
        if (AppTheme.values.asNameMap()[name] case final theme?) _remember(theme);
      }
    } on FileSystemException {
      // Nothing saved yet.
    }
  }

  final File _file;
  var _mode = ThemeMode.system;
  var _light = AppTheme.official;
  var _dark = AppTheme.dracula;

  /// Follows the phone unless the user picked light or dark.
  ThemeMode get mode => _mode;
  AppTheme get light => _light;
  AppTheme get dark => _dark;

  set mode(ThemeMode mode) {
    _mode = mode;
    _save();
  }

  /// Uses [theme] whenever the app is as light or dark as the theme is. If the user fixed
  /// the app to the other one, this switches it, so the theme shows at once.
  void choose(AppTheme theme) {
    _remember(theme);
    if (_mode != ThemeMode.system) {
      _mode = theme.brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light;
    }
    _save();
  }

  void _remember(AppTheme theme) =>
      theme.brightness == Brightness.dark ? _dark = theme : _light = theme;

  void _save() {
    try {
      _file.writeAsStringSync([_mode.name, _light.name, _dark.name].join('\n'));
    } on FileSystemException {
      // Still works for this launch.
    }
    notifyListeners();
  }
}
