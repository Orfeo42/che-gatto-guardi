import 'package:che_gatto_guardi/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home screen shows the app title', (tester) async {
    await tester.pumpWidget(const App());

    expect(find.text(appTitle), findsOneWidget);
  });
}
