import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/address_repository.dart';
import '../../data/dog_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import '../dogs/dog_photo.dart';
import 'dog_picker_link.dart';
import 'dog_picker_view_model.dart';

const double _selectedTileOpacity = 0.25;
const double _progressSize = 20;
const double _progressStroke = 2;

class DogPickerScreen extends StatefulWidget {
  const DogPickerScreen({
    super.key,
    required this.dogs,
    required this.addresses,
    required this.link,
  });

  final DogRepository dogs;
  final AddressRepository addresses;
  final DogPickerLink link;

  @override
  State<DogPickerScreen> createState() => _DogPickerScreenState();
}

class _DogPickerScreenState extends State<DogPickerScreen> {
  late final DogPickerViewModel _viewModel = DogPickerViewModel(
    widget.dogs,
    widget.addresses,
    excludedDogIds: () => widget.link.editor?.dogIds ?? const {},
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

  bool get _onScreen =>
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      TickerMode.valuesOf(context).enabled;

  Future<void> _confirm() async {
    final picks = await _viewModel.prepareSelection();
    if (!mounted || !_onScreen) {
      return;
    }
    if (picks == null) {
      final failure = _viewModel.prepareFailure;
      if (failure != null) {
        showFailure(context, failure);
      }
      return;
    }
    widget.link.editor?.addDogs(picks);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: contentMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverFloatingHeader(child: _buildHeader(l10n)),
                    ListenableBuilder(
                      listenable: _viewModel,
                      builder: (context, _) => _buildResults(l10n),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  pagePadding,
                  gap,
                  pagePadding,
                  gap,
                ),
                child: ListenableBuilder(
                  listenable: _viewModel,
                  builder: (context, _) => _buildConfirm(l10n),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Material(
      color: theme.canvasColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          pagePadding,
          pagePadding,
          pagePadding,
          gap,
        ),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: l10n.back,
                  onPressed: context.pop,
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Text(
                    l10n.appointmentPickDog,
                    style: theme.textTheme.headlineSmall,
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
          ],
        ),
      ),
    );
  }

  Widget _buildResults(AppLocalizations l10n) {
    return switch (_viewModel.status) {
      LoadStatus.loading => const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      ),
      LoadStatus.error => SliverFillRemaining(
        hasScrollBody: false,
        child: LoadErrorView(
          failure: _viewModel.failure,
          onRetry: _viewModel.load,
        ),
      ),
      LoadStatus.loaded => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: pagePadding),
        sliver: _buildList(l10n),
      ),
    };
  }

  Widget _buildList(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return SliverList.list(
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
        subtitle: Text(
          result.customerName,
          style: excluded ? null : TextStyle(color: colors.onSurfaceVariant),
        ),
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
    final count = _viewModel.selection.length;
    final preparing = _viewModel.preparing;
    return FilledButton(
      onPressed: count == 0 || preparing ? null : _confirm,
      child: preparing
          ? const SizedBox.square(
              dimension: _progressSize,
              child: CircularProgressIndicator(strokeWidth: _progressStroke),
            )
          : Text(l10n.dogPickerConfirm(count)),
    );
  }
}
