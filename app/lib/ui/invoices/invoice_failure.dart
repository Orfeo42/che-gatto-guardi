import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../core/failure_message.dart';

void showInvoiceFailure(
  BuildContext context,
  ApiException error, {
  String? invalidMessage,
  String? conflictMessage,
}) {
  final detail = error.detail;
  final message = switch (error.failure) {
    ApiFailure.invalid when invalidMessage != null => invalidMessage,
    ApiFailure.conflict when conflictMessage != null => conflictMessage,
    _ => null,
  };
  if (message == null) {
    showFailure(context, error.failure);
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          if (detail != null)
            Text(detail, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}
