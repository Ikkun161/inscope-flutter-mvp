import 'package:flutter_test/flutter_test.dart';
import 'package:inscope_app/main.dart';

void main() {
  testWidgets('InScope app shows login screen', (tester) async {
    await tester.pumpWidget(const InScopeApp());
    expect(find.text('InScope'), findsOneWidget);
    expect(find.text('Войти'), findsOneWidget);
  });
}
