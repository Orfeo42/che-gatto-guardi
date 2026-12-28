import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import '../core/reload_on_return.dart';
import 'customer_form_dialog.dart';
import 'customer_list_view_model.dart';

class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({
    super.key,
    required this.repository,
    required this.pageObserver,
  });

  final CustomerRepository repository;
  final PageObserver pageObserver;

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen>
    with ReloadOnReturn<CustomerListScreen> {
  late final CustomerListViewModel _viewModel = CustomerListViewModel(
    widget.repository,
  );
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  PageObserver get pageObserver => widget.pageObserver;

  @override
  Future<void> reloadOnReturn() => _showLoadFailure(_viewModel.refresh());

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

  void _open(String customerId) =>
      unawaited(context.push<void>('/customers/$customerId'));

  Future<void> _loadMore() => _showLoadFailure(_viewModel.loadMore());

  Future<void> _showLoadFailure(Future<void> loading) async {
    await loading;
    final failure = _viewModel.loadMoreFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  Future<void> _create() async {
    final input = await showCustomerForm(context);
    if (input == null || !mounted) {
      return;
    }
    try {
      final customer = await _viewModel.create(input);
      if (mounted) {
        _open(customer.id);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showFailure(context, error.failure, code: error.code);
      }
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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(pagePadding),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: _search,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: l10n.customersSearch,
                        ),
                      ),
                    ),
                    const SizedBox(width: gap),
                    FilledButton.icon(
                      onPressed: _create,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.add),
                    ),
                  ],
                ),
              ),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(AppLocalizations l10n) {
    final customers = _viewModel.customers;
    if (customers.isEmpty) {
      return Center(child: Text(l10n.customersEmpty));
    }
    return ListView(
      children: [
        for (final customer in customers)
          ListTile(
            title: Text(customer.name),
            subtitle: customer.phone == null ? null : Text(customer.phone!),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(customer.id),
          ),
        if (_viewModel.hasMore)
          Center(
            child: TextButton(
              onPressed: _viewModel.loadingMore ? null : _loadMore,
              child: Text(l10n.loadMore),
            ),
          ),
      ],
    );
  }
}
