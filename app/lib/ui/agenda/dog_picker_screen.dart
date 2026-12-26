import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dog_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import '../dogs/dog_photo.dart';
import 'dog_picker_view_model.dart';

const double _selectedTileOpacity = 0.25;

Future<List<DogSearchResult>?> showDogPicker(
  BuildContext context, {
  required DogRepository dogs,
  required Set<String> excludedDogIds,
}) {
  return Navigator.of(context).push<List<DogSearchResult>>(
    MaterialPageRoute(
      builder: (context) =>
          _DogPickerScreen(dogs: dogs, excludedDogIds: excludedDogIds),
    ),
  );
}

class _DogPickerScreen extends StatefulWidget {
  const _DogPickerScreen({required this.dogs, required this.excludedDogIds});

  final DogRepository dogs;
  final Set<String> excludedDogIds;

  @override
  State<_DogPickerScreen> createState() => _DogPickerScreenState();
}

class _DogPickerScreenState extends State<_DogPickerScreen> {
  late final DogPickerViewModel _viewModel = DogPickerViewModel(
    widget.dogs,
    excludedDogIds: widget.excludedDogIds,
  );
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _viewModel.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      searchDebounce,
      () => unawaited(_viewModel.load(query: text.trim())),
    );
  }

  Future<void> _loadMore() async {
    await _viewModel.loadMore();
    final failure = _viewModel.loadMoreFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: contentMaxWidth),
          child: Padding(
            padding: const EdgeInsets.all(pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.back,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: Text(
                        l10n.appointmentPickDog,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: gap),
                TextField(
                  onChanged: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l10n.dogsSearch,
                  ),
                ),
                const SizedBox(height: gap),
                Expanded(
                  child: ListenableBuilder(
                    listenable: _viewModel,
                    builder: (context, _) => switch (_viewModel.status) {
                      LoadStatus.loading => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      LoadStatus.error => LoadErrorView(
                        failure: _viewModel.failure,
                        onRetry: _viewModel.load,
                      ),
                      LoadStatus.loaded => _buildList(l10n),
                    },
                  ),
                ),
                const SizedBox(height: gap),
                ListenableBuilder(
                  listenable: _viewModel,
                  builder: (context, _) => _buildConfirm(l10n),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ListView(
      children: [
        if (_viewModel.results.isEmpty)
          Padding(
            padding: const EdgeInsets.all(sectionGap),
            child: Center(child: Text(l10n.dogsEmpty)),
          ),
        for (final result in _viewModel.results) _buildRow(l10n, result),
        if (_viewModel.hasMore)
          Center(
            child: TextButton(
              onPressed: _viewModel.loadingMore ? null : _loadMore,
              child: Text(l10n.loadMore),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: gap),
          child: Text(
            l10n.dogPickerHint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRow(AppLocalizations l10n, DogSearchResult result) {
    final colors = Theme.of(context).colorScheme;
    final excluded = _viewModel.isExcluded(result.dog.id);
    final selected = _viewModel.isSelected(result.dog.id);
    return Material(
      key: ValueKey(result.dog.id),
      type: MaterialType.transparency,
      child: ListTile(
        leading: ClipOval(
          child: DogPhoto(url: result.dog.photoUrl, size: thumbnailSize),
        ),
        title: Text(
          result.dog.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(result.customerName),
        trailing: excluded
            ? Text(l10n.appointmentDogAdded)
            : selected
            ? const Icon(Icons.check)
            : null,
        enabled: !excluded,
        selected: selected,
        selectedColor: colors.onSurface,
        selectedTileColor: colors.secondaryContainer.withValues(
          alpha: _selectedTileOpacity,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(gap)),
        ),
        onTap: () => _viewModel.toggle(result),
      ),
    );
  }

  Widget _buildConfirm(AppLocalizations l10n) {
    final selection = _viewModel.selection;
    return FilledButton(
      onPressed: selection.isEmpty
          ? null
          : () => Navigator.pop(context, selection),
      child: Text(l10n.dogPickerConfirm(selection.length)),
    );
  }
}
