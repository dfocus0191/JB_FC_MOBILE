import 'dart:io';  // Platform 클래스를 사용하기 위한 import
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hgp_web_app/permissions/permissionHandler.dart';
import 'package:hgp_web_app/utils/NativeHelper.dart';
import 'package:hgp_web_app/utils/notification.dart';
import 'package:hgp_web_app/utils/firebase_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:fluttertoast/fluttertoast.dart'; // fluttertoast 패키지 추가
import 'dart:convert';  // Base64 인코딩을 위해 필요
import 'dart:typed_data';  // 바이트 데이터를 다루기 위해 필요
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:package_info_plus/package_info_plus.dart';



InAppWebViewController? webViewController; // 웹뷰 컨트롤러
FirebaseService firebaseService = FirebaseService(); // 파이어베이스 서비스 객체
bool showBottomNavBar = true; // 바텀 네비게이션 바 상태 변수
String alarmCount = '0'; // 알람 총 개수
bool isPopupOpen = false; // 알림 open상태
bool isHandover = false; // 인수인계 페이지
FlutterLocalNotificationsPlugin notificationsPlugin = FlutterLocalNotificationsPlugin();

void main() async{
  WidgetsFlutterBinding.ensureInitialized(); // 웹뷰 바인딩

  const AndroidInitializationSettings initializationSettingsAndroid =
  AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings =
  InitializationSettings(android: initializationSettingsAndroid);

  await notificationsPlugin.initialize(initializationSettings);

  runApp(HgpMobileWebview());

  await NotificationService.init(); // 🔹 푸시 알림 초기화
  await Firebase.initializeApp(); // 파이어베이스 초기화
  firebaseService.initFirebaseSetting(); // 파이어베이스 초기세팅
  bool hasPermission = await PermissionHandler.requestNotificationPermission();
}

// class MyHttpOverrides extends HttpOverrides{
//   @override
//   HttpClient createHttpClient(SecurityContext? context){
//     return super.createHttpClient(context)
//       ..badCertificateCallback = (X509Certificate cert, String host, int port)=> true;
//   }
// }

void set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback) {

}

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("Handling a background message: ${message.messageId}");
}

Future<Uint8List> loadCertificate() async {
  final data = await rootBundle.load('assets/greenpower.crt');
  return data.buffer.asUint8List();
}

/**
 *  Webview Start
 */
class HgpMobileWebview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: WebviewScreen(),
    );
  }
}

class WebviewScreen extends StatefulWidget {
  WebviewScreen({Key? key}) : super(key: key);

  @override
  State<WebviewScreen> createState() => _WebviewScreenState();
}

class _WebviewScreenState extends State<WebviewScreen> {
  bool isLoading = true;
  DateTime backButtonPressedTime = DateTime.now();

  // 웹뷰 세팅
  InAppWebViewSettings settings = InAppWebViewSettings(
    isInspectable: kDebugMode,
    javaScriptEnabled: true,
    javaScriptCanOpenWindowsAutomatically: true,
    iframeAllowFullscreen: true,
    useOnDownloadStart: true,
    useOnLoadResource: false,
    allowFileAccessFromFileURLs: true,  // 보안 + 초기 검사 절차 최소화
    allowUniversalAccessFromFileURLs: true,
    useHybridComposition: true,
    cacheEnabled: true,  // 캐시 활성화
    clearCache: false,  // 캐시 삭제 방지 방금바꿈
    domStorageEnabled: true,  // DOM 저장소 활성화
    supportMultipleWindows: true, // 새 창 지원
    mediaPlaybackRequiresUserGesture: false, // ✅ 추가 (PDF 내부 미디어 포함)
  );

  /// 뒤로가기 처리 함수
  Future<bool> _goBack(BuildContext context) async {
    DateTime currentTime = DateTime.now(); // 현재 시간을 기록

    // 현재 웹뷰의 URL 가져오기
    Uri? currentUrl = await webViewController!.getUrl();
    String? currentUrlString = currentUrl?.toString();

    // webViewController?.evaluateJavascript(
    //     source: 'window.onFlutterBackPressed();'
    // );

    print("ISPOPUPOPEN전");
    if(isPopupOpen) {
      isPopupOpen = false;
      sendMessageToWebView('CLOSE');
      return Future.value(true); // 뒤로 갈 수 없다면 기본 뒤로 가기 동작 처리 (앱 종료)
    }

    print("isHandover전");
    if(isHandover) {
      print("isHandover내부");
      isHandover = false;
      sendMessageToWebView('HANDOVER');
      return Future.value(false); // 뒤로 가기 동작을 막음
    }

    print("현재 URL : " + currentUrlString!);

    print("특정url전");
    // 특정 URL일 경우 뒤로 가기를 막음
    if (currentUrlString == 'http://192.168.0.40:8081/web/index.html#/login'
    || currentUrlString.startsWith('http://192.168.0.40:8081/web/index.html#/home')) {
    // if (currentUrlString == 'http://192.168.0.40:8081/web/index.html/#/login'
    //     || currentUrlString == 'http://192.168.0.40:8081/web/index.html/#/home') {..
      // 특정 URL에서 뒤로 가기를 막고, 로그를 출력
      if(backButtonPressedTime == null ||
          currentTime.difference(backButtonPressedTime!) > const Duration(seconds: 3)) { // 3초 이내에 뒤로가기 버튼을 누른다면
        backButtonPressedTime = currentTime;
        showToastMessage("뒤로가기 버튼을 한번 더 누르면 종료됩니다.");
        return Future.value(false); // 뒤로 가기 동작을 막음
      }
      SystemNavigator.pop(); // 앱 종료
      return Future.value(true); // 앱 종료
    }
    // print("보내기직전 : ");
    //
    // // 1. Flutter에서 웹뷰에 팝업 상태 확인 요청
    // final result = await webViewController!.evaluateJavascript(source: 'checkAndClosePopup()');
    //
    // if (!result) {
    //   // 팝업이 떠 있어서 닫았음 → 뒤로가기 동작 막음
    //   return Future.value(false);
    // }


    print("캔고백전");
    if (await webViewController!.canGoBack()) {
      print("고백!");
      webViewController!.goBack();
      return Future.value(false); // 뒤로 가기 동작을 웹뷰에서 처리하도록 함
    } else {
      print("홈!");
      sendMessageToWebView('HOME');
      return Future.value(true); // 뒤로 갈 수 없다면 기본 뒤로 가기 동작 처리 (앱 종료)
    }
  }

  XFile? _image; //이미지를 담을 변수 선언
  final ImagePicker picker = ImagePicker(); //ImagePicker 초기화

  //이미지를 가져오는 함수
  Future getImage(ImageSource imageSource) async {
    //pickedFile에 ImagePicker로 가져온 이미지가 담긴다.
    final XFile? pickedFile = await picker.pickImage(source: imageSource);
    if (pickedFile != null) {
      setState(() {
        _image = XFile(pickedFile.path); //가져온 이미지를 _image에 저장
      });
      // 이미지를 Base64 형식으로 변환
      String base64Image = await _convertImageToBase64(pickedFile);

      print("크기 : " + base64Image.length.toString());

      // Base64 문자열을 WebView로 전송
      sendBigMessageToWebView(base64Image);
    }
  }

  // 이미지를 Base64로 변환하는 함수
  Future<String> _convertImageToBase64(XFile image) async {
    // 이미지를 바이트로 읽기
    final bytes = await image.readAsBytes();
    // 바이트를 Base64 문자열로 인코딩
    return base64Encode(Uint8List.fromList(bytes));
  }

  String? _fileName; // 파일 이름을 저장할 변수
  File? _file; // 파일 객체를 저장할 변수

  // 파일 선택 함수
  Future<void> pickFile() async {
    // 파일 선택 대화 상자 표시
    FilePickerResult? result = await FilePicker.platform.pickFiles();

    // 파일을 선택했다면
    if (result != null) {
      setState(() {
        // 선택된 파일의 경로와 이름을 객체에 담기
        _file = File(result.files.single.path!);
        _fileName = result.files.single.name;
      });
      print('선택한 파일: $_fileName');
      print('파일 경로: ${_file!.path}');
      //downloadFile(_file); // 파일을 url을 통해 다운로드 하는 함수
      await saveFile(_file!, _fileName.toString()); // 파일을 File 객체를 통해 다운로드 하는 함수
      sendFileToWebView(_file!, _fileName!.toString());
    } else {
      print("파일을 선택하지 않았습니다.");
    }
  }

  // 바텀네비게이션 뷰 숫자 변경
  Future<void> setBottomAlarmCount(String count) async {
    print("알람 개수 : " + count);
    setState(() {
      alarmCount = count;
    });
  }


  // 파일을 Base64로 변환하는 함수
  Future<String> convertFileToBase64(File file) async {
    // 파일을 바이트로 읽기
    List<int> fileBytes = await file.readAsBytes();

    // Base64로 인코딩
    return base64Encode(fileBytes);
  }

  // 파일을 다운로드 받는 함수 by File
  Future<void> saveFile(File sourceFile, String fileName) async {
    try {
      String newFilePath;
      print("다운로드");
      print("------------------------------------------------------------------");
      print(Platform.isAndroid);
      print("------------------------------------------------------------------");
      if (Platform.isAndroid) {
        // Android: 다운로드 폴더에 저장
        final downloadDirectory = Directory('/storage/emulated/0/Download');
        if (await downloadDirectory.exists()) {
          newFilePath = '${downloadDirectory.path}/$fileName';
        } else {
          throw Exception('다운로드 폴더가 존재하지 않습니다.');
        }
      } else if (Platform.isIOS) {
        // iOS: 앱 내 저장소에 저장
        final directory = await getApplicationDocumentsDirectory();
        newFilePath = '${directory.path}/$fileName';
      } else {
        throw Exception('지원되지 않는 플랫폼입니다.');
      }

      await sourceFile.copy(newFilePath);
      print('파일 저장 완료: $newFilePath');
    } catch (e) {
      print('파일 저장 실패: $e');
    }
  }

  // 파일을 다운로드 받는 함수 by File
  Future<void> saveToCustomDownloadFolder(File sourceFile, String fileName) async {
    try {
      // 다운로드 폴더 경로를 수동으로 지정
      final downloadDirectory = Directory('/storage/emulated/0/Download');

      if (await downloadDirectory.exists()) {
        final newFilePath = '${downloadDirectory.path}/${fileName}';  // 다운로드 폴더 내 경로 설정

        // 파일 복사
        await sourceFile.copy(newFilePath);
        print('파일이 다운로드 폴더에 저장되었습니다: $newFilePath'); // 알람으로 변경
      } else {
        print('다운로드 폴더가 존재하지 않습니다.');
      }
    } catch (e) {
      print('파일 저장 실패: $e');
    }
  }

  Future<void> saveBase64ToDownloadFolder(String base64String, String fileName) async {
    try {
      // Base64 문자열을 디코딩하여 바이트 배열로 변환
      final decodedBytes = base64Decode(base64String);

      String newFilePath;

      if (Platform.isAndroid) {
        print("다운로드 : 안드로이드");
        // 📂 Android: 다운로드 폴더에 저장
        final downloadDirectory = Directory('/storage/emulated/0/Download');

        if (await downloadDirectory.exists()) {
          newFilePath = '${downloadDirectory.path}/$fileName';
        } else {
          throw Exception('다운로드 폴더가 존재하지 않습니다.');
        }
      } else if (Platform.isIOS) {
        print("다운로드 : IOS");
        // 🍎 iOS: 앱 내 Documents 폴더에 저장
        final directory = await getApplicationDocumentsDirectory();
        newFilePath = '${directory.path}/$fileName';
      } else {
        throw Exception('지원되지 않는 플랫폼입니다.');
      }

      // 파일 저장
      final newFile = File(newFilePath);
      await newFile.writeAsBytes(decodedBytes);

      // ✅ 저장 완료 메시지
      Fluttertoast.showToast(
        msg: '📁 $fileName 파일이 저장되었습니다.',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        timeInSecForIosWeb: 1,
      );

      print('✅ 파일 저장 완료: $newFilePath');
    } catch (e) {
      print('❌ 파일 저장 실패: $e');
    }
  }

  // 파일을 다운로드 받는 함수 by Url
  Future<void> downloadFile(String url) async {
    // 파일을 다운로드 받을 디렉토리 경로를 가져옴
    final directory = Directory('/storage/emulated/0/Download');
    final filePath = '${directory.path}/downloaded_file.jpg';  // 원하는 파일명으로 설정

    // HTTP 요청을 통해 파일 데이터를 받아옴
    final response = await http.get(Uri.parse(url));

    // 파일 저장
    if (response.statusCode == 200) {
      final file = File(filePath);
      await file.writeAsBytes(response.bodyBytes);
      print('File saved to: $filePath');
    } else {
      print('Error!!!!!!: ${response.statusCode}');
    }
  }

  String downloadFileBase64 ="";
  // 파일 수신을 위한 변수 선언
  Map<String, List<String?>> downloadChunksMap = {};
  Map<String, int> totalChunkCountMap = {};
  int _currentIndex = 0;


  @override
  Widget build(BuildContext context) {
    print('WebView load start: 웹뷰 안 1 ${DateTime.now()}');

    return PopScope(
      canPop: false,
      onPopInvoked: (bool didPop) {
        _goBack(context);
      },
      child: SafeArea(
        top: true,
        bottom: true,
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          body: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(
                  iosHttpShouldHandleCookies: true,
                  url: WebUri('http://192.168.0.40:8081/web/index.html'),
                ),
                onReceivedServerTrustAuthRequest: (controller, challenge) async {
                  // SSL 인증서 검증 무시 (테스트/개발용)
                  debugPrint("SSL Challenge Host: ${challenge.protectionSpace.host}");
                  return ServerTrustAuthResponse(
                    action: ServerTrustAuthResponseAction.PROCEED,
                  );
                },
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  useShouldOverrideUrlLoading: true,
                ),
                onWebViewCreated: (controller) async {
                  print('WebView load start: 웹뷰 안 2 ${DateTime.now()}');
                  webViewController = controller;
                  CookieManager cookieManager = CookieManager.instance();
                  await cookieManager.setCookie(
                    url: WebUri("http://192.168.0.40:8081/web/index.html"),
                    name: "myCookie",
                    value: "cookieValue",
                  );


                  //await webViewController!.clearCache();
                  print('WebView load start: 웹뷰 안 3 ${DateTime.now()}');
                  webViewController?.addJavaScriptHandler(
                    handlerName: 'hgpHandler',
                    callback: (input) async {
                      final data = input.first as Map<String, dynamic>;
                      final name = data['name'];
                      final decodedName = await NativeHelper.getNativeMessage(name, "DECODE");

                      print("Scanned Code: $name");
                      print("Decoded Code: $decodedName");

                      if (decodedName == "WebTest") {
                        sendMessageToWebView('Flutter : RESULT OK');
                      } else if (decodedName == "deviceInfo") {
                        String deviceInfo = (await getDeviceId()) ?? '';
                        String tokenInfo = (await firebaseService.getDeviceToken()) ?? '';
                        print("DEVICEINFO : " + deviceInfo + ' ' + tokenInfo);
                        // Fluttertoast.showToast(
                        //   msg: "기기 등록 완료", // URL을 토스트로 출력
                        //   toastLength: Toast.LENGTH_LONG,
                        //   gravity: ToastGravity.BOTTOM,
                        // );
                        sendMessageToWebView('deviceInfo|$deviceInfo|$tokenInfo');
                      } else if (decodedName == "deviceVersionCode") {
                        String versionCode = (await getAppVersionCode()).toString();
                        sendMessageToWebView('deviceVersionCode|$versionCode');
                      } else if (decodedName == "WebQrTest") {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => QRScanner()),
                        );
                      } else if (decodedName == "WebPictureTest") {
                        getImage(ImageSource.camera);
                      } else if (decodedName == "WebGalleryTest") {
                        getImage(ImageSource.gallery);
                      } else if (decodedName == "HANDOVER0") {
                        isHandover = false;
                      } else if (decodedName == "HANDOVER1") {
                        isHandover = true;
                      }else if (decodedName == "WebFileUploadTest") {
                        pickFile();
                      } else if(decodedName!.substring(0, 10) == "alarmCount") {
                        setBottomAlarmCount(decodedName!.substring(10));
                      } else if (decodedName.substring(0, 4) == "LINK") {
                        print("LINK!!");
                        downloadFile(decodedName.substring(4));
                      } else if (decodedName.length >= 19 &&
                          decodedName.substring(0, 19) == "WebFileDownloadTest") {
                        List<String> parts = decodedName.substring(20).split('|');
                        int partIndex = int.parse(parts[0]);
                        int totalChunks = int.parse(parts[1]);
                        String fileName = parts[2];
                        String chunkData = parts.sublist(3).join('|');

                        // 앱 다운로드 진행률 표시
                        showDownloadProgressNotification(fileName, partIndex, totalChunks);

                        if (!downloadChunksMap.containsKey(fileName)) {
                          downloadChunksMap[fileName] = List.filled(totalChunks, null);
                          totalChunkCountMap[fileName] = totalChunks;
                        }

                        downloadChunksMap[fileName]![partIndex - 1] = chunkData;

                        if (!downloadChunksMap[fileName]!.contains(null)) {
                          String downloadFileBase64 = downloadChunksMap[fileName]!.join();
                          print("✅ 모든 조각 수신 완료! 파일 크기: ${downloadFileBase64.length}");
                          saveBase64ToDownloadFolder(downloadFileBase64, fileName);
                          downloadChunksMap.remove(fileName);
                          totalChunkCountMap.remove(fileName);
                          Future.delayed(Duration(milliseconds: 300), () {
                            showDownloadProgressNotification(fileName,  1, 1);
                          });
                        }
                      } else if (decodedName == "leftMenuOpen") {
                        isPopupOpen = true;
                      } else if (decodedName == "leftMenuClose") {
                        isPopupOpen = false;
                      }
                    },
                  );
                  print('WebView load start: 웹뷰 안 3.5 ${DateTime.now()}');
                },
                onConsoleMessage: (controller, consoleMessage) {
                  print("웹뷰 콘솔 메시지: ${consoleMessage.message}");
                  if (consoleMessage.message.contains("blob:")) {
                    print("blob URL이 들어왔습니다: ${consoleMessage.message}");
                  }
                },
                onLoadStart: (controller, url) {
                  print('WebView load start: 웹뷰 안 4 ${DateTime.now()}');
                },
                onLoadStop: (controller, url) async {
                  print('WebView load start: 웹뷰 안 5 ${DateTime.now()}');
                  debugPrint('웹뷰 [onLoadStop]: $url');
                  try {
                    await controller.evaluateJavascript(source: """
                    if (document && document.readyState === 'complete') {
                      if(document.activeElement) {
                        document.activeElement.blur();
                      }
                      window.focus();
                      document.body.click();
                    } else {
                      window.addEventListener('load', function() {
                        if(document.activeElement) {
                          document.activeElement.blur();
                        }
                        window.focus();
                        document.body.click();
                      });
                    }
                  """);
                  } catch (e) {
                    debugPrint("JS 실행 에러: $e");
                  }
                  await Permission.manageExternalStorage.request();
                  setState(() {
                    isLoading = false;
                    showBottomNavBar = !(url?.toString().contains('login') ?? false); // URL 비교
                  });
                },
                onUpdateVisitedHistory: (controller, url, check) {
                  debugPrint('웹뷰 [onUpdateVisitedHistory]: $url');
                },
                // shouldOverrideUrlLoading: (controller, action) async {
                //   final url = action.request.url;
                //   debugPrint('웹뷰 [shouldOverrideUrlLoading]: $url');
                //   return NavigationActionPolicy.ALLOW;
                // },
                // ✅ Blob URL 인터셉트 처리
                shouldOverrideUrlLoading: (controller, navigationAction) async {
                  final uri = navigationAction.request.url;
                  if (uri != null && uri.scheme == "blob") {
                    // Blob URL을 직접 fetch하여 PDF로 변환해서 새 창으로 열기
                    final jsCode = """
        (async () => {
          const blob = await fetch("${uri.toString()}").then(r => r.blob());
          const dataUrl = await new Promise((resolve) => {
            const reader = new FileReader();
            reader.onloadend = () => resolve(reader.result);
            reader.readAsDataURL(blob);
          });
          window.location.href = dataUrl;
        })();
      """;
                    await controller.evaluateJavascript(source: jsCode);
                    return NavigationActionPolicy.CANCEL;
                  }
                  return NavigationActionPolicy.ALLOW;
                },
                onLoadError: (controller, url, code, message) {
                  print("Error loading $url: $message");
                },
                onLoadHttpError: (controller, url, statusCode, description) {
                  print("HTTP Error $statusCode: $description");
                },
              ),
              if (isLoading)
                const Center(
                  child: RepaintBoundary(
                    child: CircularProgressIndicator(),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: showBottomNavBar
              ? BottomNavigationBar(
            backgroundColor: const Color(0xFFFFFFFF),
            type: BottomNavigationBarType.fixed,
            currentIndex: _currentIndex,
            onTap: (index) {
              setState(() {
                _currentIndex = index;
                if (index == 0) {
                  sendMessageToWebView('HOME');
                } else if (index == 1) {
                  sendMessageToWebView('ALARM');
                } else if( index == 2) {
                  sendMessageToWebView('BROKEN');
                } else if( index == 3) {
                  sendMessageToWebView('MATERIAL');
                } else if( index == 4) {
                  sendMessageToWebView('WRITE');
                  isPopupOpen = true;
                }
              });
            },
            iconSize: 22,               // ← 아이콘 크기 줄이기 (기본 24~28)
            selectedFontSize: 10,       // ← 선택된 라벨 글씨 크기 줄이기
            unselectedFontSize: 10,     // ← 비선택 라벨 글씨 크기 줄이기
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home),
                label: '홈',
              ),
              BottomNavigationBarItem(
                icon: Stack(
                  children: [
                    const Icon(Icons.notifications),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          alarmCount,  // 추후 수정
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  ],
                ),
                label: '알림',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.campaign),
                label: '고장알림',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.move_down),
                label: '자재출고',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.edit),
                label: '알림작성',
              ),
            ],
          ) : null,
        ),
      ),
    );
  }

  // 디바이스 정보리턴
  // Future<String?> getDeviceId() async {
  //   final deviceInfo = DeviceInfoPlugin();
  //
  //   if (Platform.isAndroid) {
  //     final androidInfo = await deviceInfo.androidInfo;
  //     return androidInfo.id; // or androidInfo.androidId (고유값)
  //   } else if (Platform.isIOS) {
  //     final iosInfo = await deviceInfo.iosInfo;
  //     return iosInfo.identifierForVendor; // iOS 고유값
  //   } else {
  //     return null;
  //   }
  // }
  Future<String?> getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    String? deviceId = prefs.getString('device_id');

    if (deviceId == null) {
      deviceId = const Uuid().v4();
      await prefs.setString('device_id', deviceId);
    }

    return deviceId;
  }

  void showDownloadProgressNotification(String fileName, int receivedChunks, int totalChunks) {
    int progress = ((receivedChunks / totalChunks) * 100).toInt();
    int notificationId = fileName.hashCode; // 또는 고유 ID 생성

    notificationsPlugin.show(
      notificationId, // notification id
      fileName,
      progress.toString() + '%',
      NotificationDetails(
        android: AndroidNotificationDetails(
          'download_channel_id',
          'File Downloads',
          channelDescription: 'Notification for file download progress',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          onlyAlertOnce: true,
          playSound: false,           // 🔇 소리 끔
          enableVibration: false,     // 📳 진동 끔
          enableLights: false,        // 💡 LED 불빛도 끔
          showProgress: true,
          maxProgress: 100,
          progress: progress,
        ),
      ),
    );
  }

  Future<int> getAppVersionCode() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    final String buildNumber = packageInfo.buildNumber;
    return int.tryParse(buildNumber) ?? 0;
  }

  // Flutter에서 Vue.js로 메시지 보내는 함수
  void sendMessageToWebView(String message) {
    print("홈");
    print(message);
    webViewController?.evaluateJavascript(
        source: '''
        window.postMessage("$message", "*");
        '''
    );
  }

  // Flutter에서 Vue.js로 메시지 보내는 함수
  void sendBigMessageToWebView(String message) {
    int chunkSize = 1000000;  // 약 1MB씩 분할
    int totalChunks = (message.length / chunkSize).ceil();  // 전체 조각 수(소숫점 반올림)
    String messagePrefix = "Picture";

    // 메시지를 조각으로 나누어 전송
    for (int i = 0; i < totalChunks; i++) {
      int start = i * chunkSize;
      int end = start + chunkSize;
      String chunk = message.substring(start, end > message.length ? message.length : end);
      String chunkMessage = '$messagePrefix$chunk|$i|$totalChunks';

      // WebView로 메시지 전송
      webViewController?.evaluateJavascript(
          source: '''
        window.postMessage("$chunkMessage", "*");
      '''
      );
    }
  }

  void sendFileToWebView(File file, String fileName) async {
    // 파일을 Base64로 변환
    String base64File = await convertFileToBase64(file);
    print("파일의 크기 : " + base64File.length.toString());

    //base64File += base64File + fileName;

    // 파일 크기와 조각 크기 정의
    int chunkSize = 1000000; // 약 1MB씩 분할
    int totalChunks = (base64File.length / chunkSize)
        .ceil(); // 전체 조각 수(소숫점 반올림)
    String messagePrefix = "File";

    // 메시지를 조각으로 나누어 전송
    for (int i = 0; i < totalChunks; i++) {
      int start = i * chunkSize;
      int end = start + chunkSize;
      String chunk = base64File.substring(
          start, end > base64File.length ? base64File.length : end);
      String chunkMessage = '$messagePrefix$chunk|$i|$totalChunks|$fileName';

      // WebView로 메시지 전송
      webViewController?.evaluateJavascript(
          source: '''
        window.postMessage("$chunkMessage", "*");
      '''
      );
    }
  }
}

// webview End

/**
 * QR SCAN START
 */
class scannerApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QR Code Scanner Example',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: ScannerPage(),
    );
  }
}

class ScannerPage extends StatelessWidget {
  String scannedResult = ''; // 스캔된 QR 코드 내용을 저장할 변수

  // QRScanner를 바로 호출하는 함수
  Future<void> _startQRScanner(BuildContext context) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => QRScanner()), // QRScanner 페이지로 바로 이동
    );

    if (result != null) {
      scannedResult = result; // 스캔된 QR 코드 내용 업데이트
      print("Scanned!! QR Code: $result");
      // 여기서 QR 코드에서 얻은 데이터를 처리하는 코드 추가
      webViewController?.evaluateJavascript(
          source: '''
        window.postMessage("QR : $result", "*");
        '''
      );
    }
  }

  // Flutter에서 Vue.js로 메시지 보내는 함수
  void sendMessageToWebView(String message) {
    print("여기");
    message = "QR : " + message;
    webViewController?.evaluateJavascript(
        source: '''
        window.postMessage("$message", "*");
        '''
    );
  }

  @override
  Widget build(BuildContext context) {
    // _startQRScanner를 바로 호출하기 위한 코드를 추가
    Future.delayed(Duration.zero, () {
      _startQRScanner(context); // 앱이 시작되면 바로 QRScanner 호출
    });

    return Scaffold(
      appBar: AppBar(
        title: Text('QR Code Scanner'),
      ),
      body: Center(
        child: CircularProgressIndicator(), // QR 코드 스캔 진행 중 표시
      ),
    );
  }
}

class QRScanner extends StatefulWidget {
  const QRScanner({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _QRScannerState();
}

class _QRScannerState extends State<QRScanner> {
  Barcode? result;
  QRViewController? controller;
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');

  // qr_code_scanner의 hot reload를 보장하려면 안드로이드의 경우에는 pauseCamera(),
  // iOS의 경우에는 resumeCamera()를 처리해줘야한다.
  @override
  void reassemble() {
    super.reassemble();
    if (Platform.isAndroid) {
      controller!.pauseCamera();
    }
    controller!.resumeCamera();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: <Widget>[
          //_buildQrView를 실행하면서 스캐너를 뷰에 뿌려줌
          Expanded(flex: 4, child: _buildQrView(context)),
        ],
      ),
    );
  }

  Widget _buildQrView(BuildContext context) {
    // 디바이스의 크기에 따라 scanArea를 지정 반응형(?)과 비슷한 개념
    var scanArea = (MediaQuery.of(context).size.width < 400 ||
        MediaQuery.of(context).size.height < 400)
        ? 240.0
        : 400.0;
    // To ensure the Scanner view is properly sizes after rotation
    // we need to listen for Flutter SizeChanged notification and update controller
    return QRView(
      key: qrKey,
      onQRViewCreated: _onQRViewCreated,  // QRView가 생성되면 _onQRViewCreated를 실행

      // QR을 읽힐 네모난 칸의 디자인을 설정
      overlay: QrScannerOverlayShape(
          borderColor: Colors.blueAccent, // 모서리 테두리 색
          borderRadius: 10, // 둥글게 둥글게
          borderLength: 30, // 테두리 길이 길면 길수록 네모에 가까워진다.
          borderWidth: 10, // 테두리 너비
          cutOutSize: scanArea),
      // 카메라 사용 권한을 체크한다.
      onPermissionSet: (ctrl, p) => _onPermissionSet(context, ctrl, p),
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    setState(() {
      this.controller = controller; // 컨트롤러를 통해 스캐너를 제어
    });

    // 인식시킬 QR코드가 여러개 붙어있을 경우 여러개를 한번에 인식해버리는
    // 문제가 발생하여 먼저 인식된 QR코드 하나만 인식하기위한 코드
    int counter = 0;
    controller.scannedDataStream.listen((scanData) async{
      counter++; // QR코드가 인식되면 counter를 1 올려준다.
      await controller.pauseCamera(); // 인식되었으니 카메라를 멈춘다.

      setState(() {
        result = scanData; // 스캔된 데이터를 담는다.
        print('barcode_result----------------');
        print(result!.code);

        // result를 다시 url로 담는다.
        String url = result!.code.toString();

        if (counter == 1) {
          // QR 코드가 스캔되었을 때, 결과를 토스트로 표시
          // Fluttertoast.showToast(
          //   msg: "Scanned URL: $url", // URL을 토스트로 출력
          //   toastLength: Toast.LENGTH_SHORT,
          //   gravity: ToastGravity.BOTTOM,
          // );
          webViewController?.evaluateJavascript(
                source: '''
          window.postMessage("QR : $url", "*");
          '''
            );
        }

        if(counter == 1){
          // QR이 인식 되었을 경우 스캐너를 닫으며 결과를 넘긴다.
          Navigator.pop(context, url);
        }
      });
    });
  }

  // 권한 체크를 위한 함수
  void _onPermissionSet(BuildContext context, QRViewController ctrl, bool p) {
    //log('${DateTime.now().toIso8601String()}_onPermissionSet $p');
    if (!p) { // 카메라 사용 권한이 없을 경우
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('no Permission')),
      );
    }
  }

  // 요거는 자세히는 모르겠으나 사용이 끝나면 컨트롤러를 폐기시키는 듯.
  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }
}


// QR SCAN END

/**
 * CAMERA START
 */
class CameraApp extends StatefulWidget {
  const CameraApp({Key? key}) : super(key: key);

  @override
  State<CameraApp> createState() => _MyAppState();
}

class _MyAppState extends State<CameraApp> {
  XFile? _image; //이미지를 담을 변수 선언
  final ImagePicker picker = ImagePicker(); //ImagePicker 초기화

  //이미지를 가져오는 함수
  Future getImage(ImageSource imageSource) async {
    //pickedFile에 ImagePicker로 가져온 이미지가 담긴다.
    final XFile? pickedFile = await picker.pickImage(source: imageSource);
    if (pickedFile != null) {
      setState(() {
        _image = XFile(pickedFile.path); //가져온 이미지를 _image에 저장
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: Text("Camera Test")),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 30, width: double.infinity),
            _buildPhotoArea(),
            SizedBox(height: 20),
            _buildButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoArea() {
    return _image != null
        ? Container(
      width: 300,
      height: 300,
      child: Image.file(File(_image!.path)), //가져온 이미지를 화면에 띄워주는 코드
    )
        : Container(
      width: 300,
      height: 300,
      color: Colors.grey,
    );
  }

  Widget _buildButton() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ElevatedButton(
          onPressed: () {
            getImage(ImageSource.camera); //getImage 함수를 호출해서 카메라로 찍은 사진 가져오기
          },
          child: Text("카메라"),
        ),
        SizedBox(width: 30),
        ElevatedButton(
          onPressed: () {
            getImage(ImageSource.gallery); //getImage 함수를 호출해서 갤러리에서 사진 가져오기
          },
          child: Text("갤러리"),
        ),
      ],
    );
  }
}
// CAMERA END

