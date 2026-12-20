import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_user_repository.dart';

void main() {
  late FakeUserRepository repository;
  late ShellViewModel viewModel;
  late List<ShellStatus> statuses;

  setUp(() {
    repository = FakeUserRepository();
    viewModel = ShellViewModel(repository);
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
}
