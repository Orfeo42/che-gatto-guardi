import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_settings_repository.dart';
import '../../fake_user_repository.dart';

void main() {
  late FakeUserRepository repository;
  late FakeSettingsRepository settings;
  late ShellViewModel viewModel;
  late List<ShellStatus> statuses;

  setUp(() {
    repository = FakeUserRepository();
    settings = FakeSettingsRepository();
    viewModel = ShellViewModel(repository, settings);
    statuses = [];
    viewModel.addListener(() => statuses.add(viewModel.status));
  });

  test('starts loading', () {
    expect(viewModel.status, ShellStatus.loading);
  });

  test('goes from loading to loaded with the user name', () async {
    await viewModel.load();

    expect(statuses, [ShellStatus.loading, ShellStatus.loaded]);
    expect(viewModel.userName, fakeUserName);
  });

  test('goes from loading to error when the repository fails', () async {
    repository.failing = true;

    await viewModel.load();

    expect(statuses, [ShellStatus.loading, ShellStatus.error]);
  });

  test('retry after an error loads the user', () async {
    repository.failing = true;
    await viewModel.load();
    repository.failing = false;
    statuses.clear();

    await viewModel.load();

    expect(statuses, [ShellStatus.loading, ShellStatus.loaded]);
    expect(viewModel.userName, fakeUserName);
    expect(repository.calls, 2);
  });

  test('loaded exposes the served currency', () async {
    await viewModel.load();

    expect(viewModel.currency, testCurrency);
  });

  test('goes from loading to error when the settings fail', () async {
    settings.failing = true;

    await viewModel.load();

    expect(statuses, [ShellStatus.loading, ShellStatus.error]);
    expect(viewModel.currency, isEmpty);
  });

  test('retry after a settings failure loads user and currency', () async {
    settings.failing = true;
    await viewModel.load();
    settings.failing = false;
    statuses.clear();

    await viewModel.load();

    expect(statuses, [ShellStatus.loading, ShellStatus.loaded]);
    expect(viewModel.currency, testCurrency);
    expect(viewModel.userName, fakeUserName);
  });
}
