import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/date_picker.dart';
import '../core/date_time_format.dart';
import '../core/layout.dart';
import 'agenda_view_model.dart';
import 'appointment_status_label.dart';

const double _dialogWidth = 320;

class AssigneeField extends StatelessWidget {
  const AssigneeField({super.key, required this.viewModel});

  final AgendaViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DropdownButtonFormField<String?>(
      key: ValueKey(viewModel.userId),
      // A restored user is not among the items until the users are loaded.
      initialValue: viewModel.users.any((user) => user.id == viewModel.userId)
          ? viewModel.userId
          : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: l10n.agendaAssignee),
      items: [
        DropdownMenuItem(value: null, child: Text(l10n.agendaAllUsers)),
        for (final user in viewModel.users)
          DropdownMenuItem(value: user.id, child: Text(user.name)),
      ],
      onChanged: (value) => unawaited(viewModel.setUser(value)),
    );
  }
}

class FiltersButton extends StatelessWidget {
  const FiltersButton({super.key, required this.viewModel});

  final AgendaViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = viewModel.activeFilterCount;
    const icon = Icon(Icons.filter_list);
    if (count == 0) {
      return OutlinedButton.icon(
        onPressed: () => _showFilters(context, viewModel),
        icon: icon,
        label: Text(l10n.agendaFilters),
      );
    }
    return FilledButton.icon(
      onPressed: () => _showFilters(context, viewModel),
      icon: icon,
      label: Text(l10n.agendaFiltersActive(count)),
    );
  }
}

class FiltersIconButton extends StatelessWidget {
  const FiltersIconButton({super.key, required this.viewModel});

  final AgendaViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = viewModel.activeFilterCount;
    final icon = Badge.count(
      count: count,
      isLabelVisible: count > 0,
      child: const Icon(Icons.filter_list),
    );
    if (count == 0) {
      return IconButton(
        tooltip: l10n.agendaFilters,
        onPressed: () => _showFilters(context, viewModel),
        icon: icon,
      );
    }
    return IconButton.filled(
      tooltip: l10n.agendaFiltersActive(count),
      onPressed: () => _showFilters(context, viewModel),
      icon: icon,
    );
  }
}

void _showFilters(BuildContext context, AgendaViewModel viewModel) {
  unawaited(
    showDialog<void>(
      context: context,
      builder: (context) => _FiltersDialog(viewModel: viewModel),
    ),
  );
}

class _FiltersDialog extends StatelessWidget {
  const _FiltersDialog({required this.viewModel});

  final AgendaViewModel viewModel;

  Future<void> _pickEnd(BuildContext context) async {
    final picked = await pickDate(
      context,
      viewModel.listTo ?? viewModel.listFrom,
      first: viewModel.listFrom,
    );
    if (picked != null) {
      await viewModel.setListTo(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => AlertDialog(
        title: Text(l10n.agendaFilters),
        content: SizedBox(
          width: _dialogWidth,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: dialogFieldGap,
              children: [
                if (viewModel.showsListFilters) ...[
                  _buildStatus(l10n),
                  _buildEnd(context, l10n),
                ],
                AssigneeField(viewModel: viewModel),
              ],
            ),
          ),
        ),
        actions: [
          if (viewModel.activeFilterCount > 0)
            TextButton(
              onPressed: viewModel.clearFilters,
              child: Text(l10n.agendaFiltersClear),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus(AppLocalizations l10n) {
    return DropdownButtonFormField<AgendaStatusFilter>(
      key: ValueKey(viewModel.statusFilter),
      initialValue: viewModel.statusFilter,
      isExpanded: true,
      decoration: InputDecoration(labelText: l10n.agendaStatus),
      items: [
        for (final filter in AgendaStatusFilter.values)
          DropdownMenuItem(
            value: filter,
            child: Text(_statusLabel(l10n, filter)),
          ),
      ],
      onChanged: (filter) {
        if (filter != null) {
          unawaited(viewModel.setStatusFilter(filter));
        }
      },
    );
  }

  Widget _buildEnd(BuildContext context, AppLocalizations l10n) {
    final locale = Localizations.localeOf(context).toString();
    final to = viewModel.listTo;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        OutlinedButton.icon(
          onPressed: () => _pickEnd(context),
          icon: const Icon(Icons.calendar_today),
          label: Text(
            to == null
                ? l10n.agendaRangeUntil
                : '${l10n.agendaRangeUntil}: ${formatDay(locale, to)}',
          ),
        ),
        if (to != null)
          TextButton(
            onPressed: () => viewModel.setListTo(null),
            child: Text(l10n.agendaRangeClear),
          ),
      ],
    );
  }

  String _statusLabel(AppLocalizations l10n, AgendaStatusFilter filter) =>
      switch (filter) {
        AgendaStatusFilter.all => l10n.agendaFilterAll,
        AgendaStatusFilter.scheduled => AppointmentStatus.scheduled.label(l10n),
        AgendaStatusFilter.done => AppointmentStatus.done.label(l10n),
        AgendaStatusFilter.cancelled => AppointmentStatus.cancelled.label(l10n),
        AgendaStatusFilter.noShow => AppointmentStatus.noShow.label(l10n),
      };
}
