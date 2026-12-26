import 'dart:async';
import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../data/data_changes.dart';
import '../../data/dog_repository.dart';
import '../../data/price_repository.dart';
import '../../data/service_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/confirm_dialog.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import 'dog_detail_view_model.dart';
import 'dog_form_dialog.dart';
import 'dog_photo.dart';
import 'price_form_dialog.dart';

class DogDetailScreen extends StatefulWidget {
  const DogDetailScreen({
    super.key,
    required this.dogId,
    required this.dogs,
    required this.prices,
    required this.services,
    required this.currency,
    required this.dataChanges,
  });

  final String dogId;
  final DogRepository dogs;
  final PriceRepository prices;
  final ServiceRepository services;
  final String currency;
  final DataChanges dataChanges;

  @override
  State<DogDetailScreen> createState() => _DogDetailScreenState();
}

class _DogDetailScreenState extends State<DogDetailScreen> {
  late final DogDetailViewModel _viewModel = DogDetailViewModel(
    widget.dogId,
    widget.dogs,
    widget.prices,
    widget.services,
    widget.currency,
    dataChanges: widget.dataChanges,
  );
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) {
        showFailure(context, error.failure, code: error.code);
      }
      return;
    }
    final reloadFailure = _viewModel.reloadFailure;
    if (mounted && reloadFailure != null) {
      showFailure(context, reloadFailure);
    }
  }

  Future<void> _edit() async {
    final input = await showDogForm(context, dog: _viewModel.dog);
    if (input != null) {
      await _run(() => _viewModel.update(input));
    }
  }

  Future<void> _delete() async {
    final confirmed = await confirmDelete(
      context,
      AppLocalizations.of(context).deleteConfirm(_viewModel.dog!.name),
    );
    if (!confirmed) {
      return;
    }
    await _run(() async {
      await _viewModel.delete();
      if (mounted) {
        context.pop();
      }
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final Uint8List bytes;
    final String fileName;
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: photoMaxDimension,
        maxHeight: photoMaxDimension,
        imageQuality: photoQuality,
      );
      if (file == null) {
        return;
      }
      bytes = await file.readAsBytes();
      fileName = file.name;
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).photoReadError)),
        );
      }
      return;
    }
    await _run(() => _viewModel.putPhoto(bytes, fileName));
  }

  Future<void> _addPrice() async {
    final input = await showPriceForm(
      context,
      services: _viewModel.services,
      currency: _viewModel.currency,
    );
    if (input != null) {
      await _run(() => _viewModel.addPrice(input));
    }
  }

  Future<void> _deletePrice(DogPrice price) async {
    final confirmed = await confirmDelete(
      context,
      AppLocalizations.of(context)
          .deleteConfirm(_viewModel.serviceName(price.serviceId)),
    );
    if (confirmed) {
      await _run(() => _viewModel.deletePrice(price));
    }
  }

  String _priceWithUnit(AppLocalizations l10n, String locale, DogPrice price) {
    final amount = formatMoney(locale, price.price);
    final pricing = _viewModel.services
        .where((service) => service.id == price.serviceId)
        .firstOrNull
        ?.pricing;
    return pricing == null ? amount : l10n.pricePerUnit(pricing.name, amount);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => switch (_viewModel.status) {
        LoadStatus.loading => const Center(child: CircularProgressIndicator()),
        LoadStatus.error => LoadErrorView(
          failure: _viewModel.failure,
          onRetry: _viewModel.load,
        ),
        LoadStatus.loaded => _buildLoaded(context),
      },
    );
  }

  Widget _buildLoaded(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final dog = _viewModel.dog!;
    return PageBody(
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
                dog.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            IconButton(
              tooltip: l10n.edit,
              onPressed: _edit,
              icon: const Icon(Icons.edit),
            ),
            IconButton(
              tooltip: l10n.delete,
              onPressed: _delete,
              icon: const Icon(Icons.delete),
            ),
          ],
        ),
        if (dog.breed != null)
          ListTile(leading: const Icon(Icons.pets), title: Text(dog.breed!)),
        if (dog.notes != null)
          ListTile(leading: const Icon(Icons.notes), title: Text(dog.notes!)),
        const SizedBox(height: gap),
        Center(
          child: DogPhoto(url: dog.photoUrl, size: photoSize),
        ),
        const SizedBox(height: gap),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickPhoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library),
              label: Text(
                dog.photoUrl == null ? l10n.photoGallery : l10n.photoReplace,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _pickPhoto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera),
              label: Text(l10n.photoCamera),
            ),
            if (dog.photoUrl != null)
              OutlinedButton.icon(
                onPressed: () => _run(_viewModel.deletePhoto),
                icon: const Icon(Icons.hide_image),
                label: Text(l10n.photoRemove),
              ),
          ],
        ),
        const SizedBox(height: sectionGap),
        SectionHeader(title: l10n.pricesSection, onAdd: _addPrice),
        Text(l10n.pricesExceptionHint),
        if (_viewModel.prices.isEmpty) Text(l10n.pricesEmpty),
        for (final price in _viewModel.prices)
          ListTile(
            title: Text(
              '${_viewModel.serviceName(price.serviceId)}: '
              '${_priceWithUnit(l10n, locale, price)}',
            ),
            subtitle: Text(
              l10n.priceFrom(formatDisplayDate(locale, price.validFrom)),
            ),
            trailing: IconButton(
              tooltip: l10n.delete,
              onPressed: () => _deletePrice(price),
              icon: const Icon(Icons.delete),
            ),
          ),
      ],
    );
  }
}
