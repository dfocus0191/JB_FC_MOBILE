import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class DeviceUuidHelper {
  static const _storageKey = 'device_uuid';
  static final Uuid _uuid = Uuid();

  /// 앱 삭제 전까지 유지되는 UUID 반환
  static Future<String> getDeviceUuid() async {
    final prefs = await SharedPreferences.getInstance();
    String? uuid = prefs.getString(_storageKey);

    if (uuid == null) {
      uuid = _uuid.v4();
      await prefs.setString(_storageKey, uuid);
    }

    return uuid;
  }
}