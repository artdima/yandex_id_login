import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:yandex_id_login_example/main.dart';

/// Runs on a device or simulator and checks what unit tests cannot: that the
/// native plugin is registered and answers on the method channel. A real
/// sign-in needs a Yandex account and is verified manually.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the example app starts on a device', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('Sign in with Yandex'), findsOneWidget);
  });

  testWidgets('the native plugin answers on its method channel', (
    tester,
  ) async {
    const channel = MethodChannel('yandex_id_login');

    // Throws MissingPluginException when the plugin is not registered.
    expect(await channel.invokeMethod<Object?>('cancel'), isNull);
  });
}
