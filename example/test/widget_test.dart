import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login_example/main.dart';

void main() {
  testWidgets('the example app starts', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('yandex_id_login example'), findsOneWidget);
  });
}
