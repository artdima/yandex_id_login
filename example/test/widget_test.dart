import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yandex_id_login/yandex_id_login.dart';
import 'package:yandex_id_login_example/main.dart';

class _FakePlatform extends YandexIdLoginPlatform {
  final strategies = <YandexIdStrategy>[];
  int cancelCalls = 0;
  Completer<YandexIdResult> _pending = Completer<YandexIdResult>();

  void complete(YandexIdResult result) => _pending.complete(result);

  @override
  Future<YandexIdResult> signIn(YandexIdStrategy strategy) {
    strategies.add(strategy);
    _pending = Completer<YandexIdResult>();
    return _pending.future;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    complete(const YandexIdCancelled(YandexIdCancelReason.byApp));
  }
}

void main() {
  final initial = YandexIdLoginPlatform.instance;
  late _FakePlatform platform;

  setUp(() {
    platform = _FakePlatform();
    YandexIdLoginPlatform.instance = platform;
  });

  tearDown(() => YandexIdLoginPlatform.instance = initial);

  String status(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('status'))).data!;

  bool isEnabled(WidgetTester tester, String label) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  testWidgets('starts signed out with the sign-in buttons enabled', (
    tester,
  ) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('yandex_id_login example'), findsOneWidget);
    expect(status(tester), 'Not signed in.');
    expect(isEnabled(tester, 'Sign in with Yandex'), isTrue);
    expect(isEnabled(tester, 'Sign in in the browser'), isTrue);
    expect(isEnabled(tester, 'Cancel'), isFalse);
  });

  testWidgets('signs in through the Yandex app first by default', (
    tester,
  ) async {
    await tester.pumpWidget(const ExampleApp());

    await tester.tap(find.text('Sign in with Yandex'));
    await tester.pump();
    expect(platform.strategies, [YandexIdStrategy.appFirst]);
    expect(status(tester), 'Waiting for Yandex…');
    expect(isEnabled(tester, 'Sign in with Yandex'), isFalse);
    expect(isEnabled(tester, 'Sign in in the browser'), isFalse);
    expect(isEnabled(tester, 'Cancel'), isTrue);

    platform.complete(
      const YandexIdSuccess(token: 'secret-token-value', expiresIn: 3600),
    );
    await tester.pump();

    expect(
      status(tester),
      'Signed in. Token: secr… (18 characters), expires in: 3600 s, JWT: no.',
    );
    expect(find.textContaining('secret-token-value'), findsNothing);
    expect(isEnabled(tester, 'Sign in with Yandex'), isTrue);
  });

  testWidgets('the browser button asks for a web-only sign-in', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    await tester.tap(find.text('Sign in in the browser'));
    await tester.pump();

    expect(platform.strategies, [YandexIdStrategy.webOnly]);
  });

  testWidgets('the Cancel button cancels the sign-in in progress', (
    tester,
  ) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.tap(find.text('Sign in with Yandex'));
    await tester.pump();

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(platform.cancelCalls, 1);
    expect(status(tester), 'Cancelled (byApp).');
    expect(isEnabled(tester, 'Cancel'), isFalse);
  });

  test('describeResult covers every kind of result', () {
    expect(
      describeResult(const YandexIdSuccess(token: 'short', jwt: 'jwt')),
      'Signed in. Token: ***, expires in: unknown, JWT: yes.',
    );
    expect(
      describeResult(
        const YandexIdCancelled(YandexIdCancelReason.returnedWithoutResult),
      ),
      'Cancelled (returnedWithoutResult).',
    );
    expect(
      describeResult(
        const YandexIdFailure(
          YandexIdFailureCode.notConfigured,
          message: 'YAClientId is missing from Info.plist.',
        ),
      ),
      'Failed (notConfigured): YAClientId is missing from Info.plist.',
    );
    expect(
      describeResult(const YandexIdFailure(YandexIdFailureCode.busy)),
      'Failed (busy): no details',
    );
  });
}
