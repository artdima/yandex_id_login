import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/yandex_id_login.dart';
import 'package:yandex_id_login/yandex_id_login_platform_interface.dart';
import 'package:yandex_id_login/yandex_id_login_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockYandexIdLoginPlatform
    with MockPlatformInterfaceMixin
    implements YandexIdLoginPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final YandexIdLoginPlatform initialPlatform = YandexIdLoginPlatform.instance;

  test('$MethodChannelYandexIdLogin is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelYandexIdLogin>());
  });

  test('getPlatformVersion', () async {
    YandexIdLogin yandexIdLoginPlugin = YandexIdLogin();
    MockYandexIdLoginPlatform fakePlatform = MockYandexIdLoginPlatform();
    YandexIdLoginPlatform.instance = fakePlatform;

    expect(await yandexIdLoginPlugin.getPlatformVersion(), '42');
  });
}
