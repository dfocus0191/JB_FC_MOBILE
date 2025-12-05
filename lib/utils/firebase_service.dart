import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:hgp_web_app/utils/notification.dart';

/// Firebase 관련 서비스
class FirebaseService {
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  /// Firebase 초기 세팅 함수
  initFirebaseSetting() async {
    //await Firebase.initializeApp(); // Firebase 초기화
    await initDeviceToken(); // 앱이 시작될 때 토큰을 받습니다.
    await runForegroundService(); // 포그라운드 서비스 실행
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler); // 백그라운드 메시지 핸들러 등록
  }

  /// 디바이스 토큰을 받는 함수
  Future<void> initDeviceToken() async {
    String? token = await messaging.getToken();
    print("Device Token: $token"); // 토큰을 로그로 출력합니다.

  }

  /// 디바이스 토큰을 반환하는 함수
  Future<String?> getDeviceToken() async {
    String? token = await messaging.getToken();
    return token;
  }

  /// 앱이 실행중이 아닐 때 백그라운드 FCM 서비스 수신 시 처리 함수
  Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
    print("Handling a background message: ${message.messageId}");
  }

  /// 앱 실행 중 포어그라운드 FCM 서비스 수신 시 알림 메시지 띄워주는 함수
  runForegroundService() {
    //🔥 포어그라운드 메시지 처리 추가
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print("📩 Foreground 메시지 수신: ${message.notification?.title}");
      if (message.notification != null) {
        NotificationService.showNotification(
          message.notification!.title ?? "알림",
          message.notification!.body ?? "내용 없음",
        );
      }
    });
  }
}
