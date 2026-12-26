import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:yandex_id_login_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the example app starts on a device', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('yandex_id_login example'), findsOneWidget);
  });
}
