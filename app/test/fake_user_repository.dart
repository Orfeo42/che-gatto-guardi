import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/user_repository.dart';

const fakeUserName = 'Local user';

class FakeUserRepository implements UserRepository {
  bool failing = false;
  int calls = 0;

  @override
  Future<User> me() async {
    calls++;
    if (failing) {
      throw const ApiException(ApiFailure.network);
    }
    return const User(
      id: 'user-id',
      oidcSubject: 'subject',
      name: fakeUserName,
      email: 'local@example.com',
      role: UserRole.admin,
      calendarId: null,
    );
  }
}
