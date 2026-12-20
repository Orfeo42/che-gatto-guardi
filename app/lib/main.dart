import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'data/user_repository.dart';
import 'ui/app.dart';
import 'ui/shell/shell_view_model.dart';

void main() {
  final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
  final shellViewModel = ShellViewModel(ApiUserRepository(UsersClient(dio)));
  unawaited(shellViewModel.load());
  runApp(App(shellViewModel: shellViewModel));
}
