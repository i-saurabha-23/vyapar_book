import 'package:flutter_test/flutter_test.dart';
import 'package:vyapar_book/main.dart';

void main() {
  testWidgets('Vyapar Book splash screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(firebaseInitError: null));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Create a new account'), findsOneWidget);
  });
}
