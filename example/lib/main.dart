import 'package:material_ui/material_ui.dart';
import 'package:yandex_id_login/yandex_id_login.dart';

void main() {
  runApp(const ExampleApp());
}

/// Demo application for the yandex_id_login plugin.
class ExampleApp extends StatelessWidget {
  /// Creates the demo application.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: SignInPage());
  }
}

/// A page with the sign-in buttons and the outcome of the last attempt.
class SignInPage extends StatefulWidget {
  /// Creates the page.
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  String _status = 'Not signed in.';
  bool _busy = false;

  Future<void> _signIn(YandexIdStrategy strategy) async {
    setState(() {
      _busy = true;
      _status = 'Waiting for Yandex…';
    });
    final result = await YandexIdLogin.signIn(strategy: strategy);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = describeResult(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('yandex_id_login example')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _signIn(YandexIdStrategy.appFirst),
              child: const Text('Sign in with Yandex'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : () => _signIn(YandexIdStrategy.webOnly),
              child: const Text('Sign in in the browser'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? YandexIdLogin.cancel : null,
              child: const Text('Cancel'),
            ),
            const SizedBox(height: 24),
            Text(
              _status,
              key: const Key('status'),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// The text the example shows for a sign-in [result].
///
/// A real app sends the token to its backend. The example only proves that a
/// token arrived, so it never displays the token in full.
String describeResult(YandexIdResult result) => switch (result) {
  YandexIdSuccess(:final token, :final expiresIn, :final jwt) =>
    'Signed in. Token: ${_mask(token)}, '
        'expires in: ${expiresIn == null ? 'unknown' : '$expiresIn s'}, '
        'JWT: ${jwt == null ? 'no' : 'yes'}.',
  YandexIdCancelled(:final reason) => 'Cancelled (${reason.name}).',
  YandexIdFailure(:final code, :final message) =>
    'Failed (${code.name}): ${message ?? 'no details'}',
};

String _mask(String token) => token.length <= 8
    ? '***'
    : '${token.substring(0, 4)}… (${token.length} characters)';
