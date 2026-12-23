import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'notifications_dialog.dart';
import 'notifications_view_model.dart';

class NotificationsButton extends StatelessWidget {
  const NotificationsButton({super.key, required this.viewModel});

  final NotificationsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        if (viewModel.status == NotificationsStatus.hidden) {
          return const SizedBox.shrink();
        }
        return IconButton(
          tooltip: AppLocalizations.of(context).notifications,
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => NotificationsDialog(viewModel: viewModel),
          ),
          icon: Icon(
            viewModel.status == NotificationsStatus.on
                ? Icons.notifications_active
                : Icons.notifications_off,
          ),
        );
      },
    );
  }
}
