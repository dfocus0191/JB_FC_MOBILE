import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/material.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
  FlutterLocalNotificationsPlugin();

  /// 초기화 함수 (앱 실행 시 한 번만 호출)
  static Future<void> init() async {
    const AndroidInitializationSettings androidInitSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initSettings =
    InitializationSettings(android: androidInitSettings);

    await _notificationsPlugin.initialize(initSettings);
  }

  /// 푸시 알림 표시 함수
  static Future<void> showNotification(String title, String body) async {
    const AndroidNotificationDetails androidDetails =
    AndroidNotificationDetails(
      'HGP', // 채널 ID
      'HGP MOBILE', // 채널 이름
      channelDescription: '푸시 알림을 위한 채널', // 채널 설명
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails notificationDetails =
    NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      0, // 알림 ID (같은 ID를 쓰면 기존 알림이 덮어쓰기됨)
      title,
      body,
      notificationDetails,
    );
  }
}

/// 토스트 메시지 표시 함수 (short)
void showToastMessage(String message) {
  Fluttertoast.showToast(
    msg: message,
    toastLength: Toast.LENGTH_SHORT, // 짧게 표시
    gravity: ToastGravity.BOTTOM, // 화면 아래쪽에 표시
    backgroundColor: Colors.black54,
    textColor: Colors.white,
    fontSize: 16.0,
  );
}

/// 토스트 메시지 표시 함수 (long)
void showToastMessageLong(String message) {
  Fluttertoast.showToast(
    msg: message,
    toastLength: Toast.LENGTH_LONG, // 짧게 표시
    gravity: ToastGravity.BOTTOM, // 화면 아래쪽에 표시
    backgroundColor: Colors.black54,
    textColor: Colors.white,
    fontSize: 16.0,
  );
}