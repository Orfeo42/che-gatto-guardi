import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/user_repository.dart';

const fakeUserName = 'Local user';
const fakeUserId = 'user-id';
const otherUserId = 'user-2';
const otherUserName = 'Sitter Two';

const localUser = User(
  id: fakeUserId,
  oidcSubject: 'subject',
  name: fakeUserName,
  email: 'local@example.com',
  role: UserRole.admin,
  calendarId: null,
);
const otherUser = User(
  id: otherUserId,
  oidcSubject: 'subject-2',
  name: otherUserName,
  email: 'other@example.com',
  role: UserRole.sitter,
  calendarId: null,
);

class FakeUserRepository implements UserRepository {
  bool failing = false;
  int calls = 0;
  int listCalls = 0;
  List<User> users = [localUser, otherUser];

  @override
  Future<User> me() async {
    calls++;
    if (failing) {
      throw const ApiException(ApiFailure.network);
    }
    return localUser;
  }

  @override
  Future<List<User>> list() async {
    listCalls++;
    if (failing) {
      throw const ApiException(ApiFailure.network);
    }
    return users;
  }
}
