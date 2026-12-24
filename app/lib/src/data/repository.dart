import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../appearance.dart';
import 'models.dart';

enum LoadError {
  offline('Can’t reach the server', 'Check your connection and try again.'),
  notReady('Data is on its way', 'The server is still collecting this. Try again soon.'),
  notOnPlan('Not available yet', 'This app’s data plan doesn’t include this section.'),
  unexpected('Something went wrong', 'The server sent an unexpected answer. Try again later.');

  const LoadError(this.title, this.message);
  final String title;
  final String message;
}

/// One dataset: what is loaded, how old it is, and what went wrong last.
class Resource<T> extends ChangeNotifier {
  Resource._(this._repository, this.id, this._parse);

  final Repository _repository;
  final String id;
  final T Function(Json) _parse;

  List<T>? data;
  DateTime? updatedAt;
  String? version;
  LoadError? error;
  Future<void>? _loading;
  DateTime? _checkedAt;

  bool get isLoading => _loading != null;

  /// Shows the saved copy at once, then asks the server unless it did so recently.
  Future<void> load({bool force = false}) {
    if (_loading case final loading?) return loading;
    final checked = _checkedAt;
    if (!force && checked != null && DateTime.now().difference(checked) < _freshFor) {
      return Future.value();
    }
    return _loading = _load().whenComplete(() {
      _loading = null;
      notifyListeners();
    });
  }

  static const _freshFor = Duration(minutes: 15);

  Future<void> _load() async {
    final file = File('${_repository.directory.path}/${id.replaceAll('/', '_')}.json');
    if (data == null) {
      try {
        _apply(await file.readAsString());
        notifyListeners();
      } on Object {
        // No saved copy, or an unreadable one. The server's answer replaces it.
      }
    }
    try {
      final response = await _repository._client
          .get(Uri.parse('${_repository.baseUrl}/v1/$id'))
          .timeout(const Duration(seconds: 20));
      error = switch (response.statusCode) {
        200 => null,
        403 => LoadError.notOnPlan,
        503 => LoadError.notReady,
        _ => LoadError.unexpected,
      };
      // The plan rarely changes, so there is no point in asking again right away.
      if (error == LoadError.notOnPlan) _checkedAt = DateTime.now();
      if (error != null) return;
      final body = utf8.decode(response.bodyBytes);
      _apply(body);
      _checkedAt = DateTime.now();
      await file.writeAsString(body);
    } on FileSystemException {
      // The data is on screen. Only saving it for next time failed.
    } on SocketException {
      error = LoadError.offline;
    } on http.ClientException {
      error = LoadError.offline;
    } on TimeoutException {
      error = LoadError.offline;
    } on Object {
      error = LoadError.unexpected;
    }
  }

  void _apply(String body) {
    final json = jsonDecode(body) as Json;
    final parsed = [
      for (final row in json['data'] as List)
        if (row is Map) _parse(row.cast<String, dynamic>()),
    ];
    data = parsed;
    updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '');
    version = json['version'] as String?;
  }
}

class Repository {
  Repository({required this.baseUrl, required this.directory, http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;

  /// Where datasets and the user's choices are saved.
  final Directory directory;
  final http.Client _client;

  late final models = Resource._(this, 'models', LanguageModel.fromJson);
  late final providers = Resource._(this, 'providers', Provider.fromJson);
  final _media = <String, Resource<MediaModel>>{};

  Resource<MediaModel> media(String category) =>
      _media.putIfAbsent(category, () => Resource._(this, 'media/$category', MediaModel.fromJson));

  /// When the backend last checked for new models. Null when it can't be reached or
  /// has not checked yet.
  Future<DateTime?> lastChecked() async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/v1/status'))
          .timeout(const Duration(seconds: 20));
      final json = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      return DateTime.tryParse(json['checkedAt'] as String? ?? '');
    } on Object {
      return null;
    }
  }

  /// Media data has no brand colors, so borrow them from the language models.
  Color? colorOf(Creator creator) =>
      creator.color ??
      models.data
          ?.map((m) => m.creator)
          .where((c) => c.id == creator.id || c.name == creator.name)
          .firstOrNull
          ?.color;

  late final chartModels = ChartModels(File('${directory.path}/chart_models.txt'));
  late final appearance = Appearance(File('${directory.path}/appearance.txt'));
  late final comparison = Comparison(File('${directory.path}/comparison.txt'));
}

/// Ids of the models picked for comparison. Kept between launches.
class Comparison extends ChangeNotifier {
  Comparison(this._file) {
    try {
      ids.addAll(_file.readAsLinesSync().where((id) => id.isNotEmpty).take(limit));
    } on FileSystemException {
      // Nothing saved yet.
    }
  }

  static const limit = 4;
  final File _file;
  final List<String> ids = [];

  bool get isFull => ids.length >= limit;

  /// Returns false when the list is full and nothing changed.
  bool toggle(String id) {
    if (!ids.remove(id)) {
      if (isFull) return false;
      ids.add(id);
    }
    try {
      _file.writeAsStringSync(ids.join('\n'));
    } on FileSystemException {
      // Still works for this launch.
    }
    notifyListeners();
    return true;
  }
}

/// The models the user added to or removed from the home page charts. Only the changes
/// are kept, so new top models still show up on their own.
class ChartModels extends ChangeNotifier {
  ChartModels(this._file) {
    try {
      for (final line in _file.readAsLinesSync().where((line) => line.length > 1)) {
        (line.startsWith('+') ? _added : _removed).add(line.substring(1));
      }
    } on FileSystemException {
      // Nothing saved yet.
    }
  }

  final File _file;
  final _added = <String>{};
  final _removed = <String>{};

  bool get isChanged => _added.isNotEmpty || _removed.isNotEmpty;

  /// The [defaults] with the user's changes applied. [all] is where added ones come from.
  List<LanguageModel> apply(List<LanguageModel> defaults, List<LanguageModel> all) {
    final usual = {for (final m in defaults) m.id};
    return [
      for (final m in defaults)
        if (!_removed.contains(m.id)) m,
      for (final m in all)
        if (_added.contains(m.id) && !usual.contains(m.id)) m,
    ];
  }

  void setShown(String id, {required bool shown, required bool isDefault}) {
    _added.remove(id);
    _removed.remove(id);
    if (shown != isDefault) (shown ? _added : _removed).add(id);
    _save();
  }

  void reset() {
    _added.clear();
    _removed.clear();
    _save();
  }

  void _save() {
    try {
      _file.writeAsStringSync(
        [for (final id in _added) '+$id', for (final id in _removed) '-$id'].join('\n'),
      );
    } on FileSystemException {
      // Still works for this launch.
    }
    notifyListeners();
  }
}

/// Makes the [Repository] available to every screen.
class RepositoryScope extends InheritedWidget {
  const RepositoryScope({super.key, required this.repository, required super.child});

  final Repository repository;

  static Repository of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RepositoryScope>()!.repository;

  @override
  bool updateShouldNotify(RepositoryScope old) => repository != old.repository;
}
