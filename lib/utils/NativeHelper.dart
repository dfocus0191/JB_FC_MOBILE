import 'package:flutter/services.dart';

class NativeHelper {
  static const MethodChannel _channel = MethodChannel('hgp_web_app/security');

  static Future<String?> getNativeMessage(String message, String encode) async {
    try {
      final String? result = await _channel.invokeMethod(encode, message);
      return result;
    } on PlatformException catch (e) {
      return "Failed to get message: '${e.message}'.";
    }
  }
}