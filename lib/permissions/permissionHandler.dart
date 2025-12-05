import 'package:permission_handler/permission_handler.dart';

class PermissionHandler {
  // 알림 권한을 요청하는 함수
  static Future<bool> requestNotificationPermission() async {
    // 알림 권한 상태 확인 및 요청
    PermissionStatus status = await Permission.notification.request();

    // 권한 상태에 따른 처리
    if (status.isGranted) {
      print("알림 권한이 허용되었습니다.");
      return true;
    } else if (status.isDenied) {
      print("알림 권한이 거부되었습니다.");
      return false;
    } else if (status.isPermanentlyDenied) {
      print("알림 권한이 영구적으로 거부되었습니다. 설정에서 권한을 변경해주세요.");
      openAppSettings();  // 사용자가 설정에서 권한을 변경할 수 있도록 설정 페이지를 열어줌
      return false;
    } else {
      print("알림 권한 상태가 변경되었습니다.");
      return false;
    }
  }
}