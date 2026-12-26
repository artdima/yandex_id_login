
import 'yandex_id_login_platform_interface.dart';

class YandexIdLogin {
  Future<String?> getPlatformVersion() {
    return YandexIdLoginPlatform.instance.getPlatformVersion();
  }
}
