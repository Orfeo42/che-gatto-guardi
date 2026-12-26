import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/layout.dart';
import 'notifications_view_model.dart';

class NotificationsDialog extends StatelessWidget {
  const NotificationsDialog({super.key, required this.viewModel});

  final NotificationsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.notifications),
      content: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) => _buildContent(context, l10n),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, AppLocalizations l10n) {
    final status = viewModel.status;
    if (status == NotificationsStatus.unsupported) {
      return Text(l10n.notificationsUnsupported);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.notificationsOnDevice),
          subtitle: Text(l10n.notificationsDescription),
          value: status == NotificationsStatus.on,
          onChanged: viewModel.busy ? null : viewModel.setEnabled,
        ),
        if (viewModel.busy) const LinearProgressIndicator(),
        if (status == NotificationsStatus.denied)
          _buildProblem(context, l10n.notificationsDenied),
        if (viewModel.failed) _buildProblem(context, l10n.notificationsFailed),
      ],
    );
  }

  Widget _buildProblem(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: gap),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
