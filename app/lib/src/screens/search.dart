import 'package:flutter/material.dart';

import '../data/metrics.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import 'model_sheet.dart';

/// Every word must appear in the model or creator name, in any order.
bool matchesQuery(LanguageModel model, String query) {
  final text = '${model.name} ${model.creator.name}'.toLowerCase();
  return query.toLowerCase().split(RegExp(r'\s+')).every(text.contains);
}

/// Search from the home page: opens the chosen model.
Future<void> searchModels(BuildContext context) async {
  final id = await pickModel(context, title: 'Search models');
  if (id != null && context.mounted) openModel(context, id);
}

Future<String?> pickModel(
  BuildContext context, {
  required String title,
  Set<String> exclude = const {},
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _ModelPicker(title: title, exclude: exclude),
);

class _ModelPicker extends StatefulWidget {
  const _ModelPicker({required this.title, required this.exclude});

  final String title;
  final Set<String> exclude;

  @override
  State<_ModelPicker> createState() => _ModelPickerState();
}

class _ModelPickerState extends State<_ModelPicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final all = RepositoryScope.of(context).models.data ?? [];
    final found = intelligence.rank(
      all.where((m) => !widget.exclude.contains(m.id) && matchesQuery(m, _query)),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.9,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: SearchField(
                hint: widget.title,
                autofocus: true,
                onChanged: (value) => setState(() => _query = value.trim()),
              ),
            ),
            Expanded(
              child: found.isEmpty
                  ? Center(
                      child: Text(
                        all.isEmpty ? 'Models haven’t loaded yet.' : 'No models match “$_query”.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  : ListView.builder(
                      itemCount: found.length,
                      itemBuilder: (context, i) => ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                        leading: CreatorLogo(found[i].creator, size: 24),
                        title: Text(found[i].name, style: Theme.of(context).textTheme.titleMedium),
                        subtitle: Text(found[i].creator.name),
                        trailing: Text(
                          intelligence.format(found[i].intelligence),
                          style: Theme.of(context).textTheme.labelLarge!.merge(tabular),
                        ),
                        onTap: () => Navigator.of(context).pop(found[i].id),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.autofocus = false,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    autofocus: autofocus,
    onChanged: onChanged,
    autocorrect: false,
    textInputAction: TextInputAction.search,
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: context.colors.muted),
      prefixIcon: const Icon(Icons.search, size: 20),
      isDense: true,
      filled: true,
      fillColor: context.colors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
