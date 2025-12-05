package com.hgp.mobile.hgp_web_app

import android.media.audiofx.BassBoost
import android.net.http.SslError
import android.provider.Settings
import android.webkit.ClientCertRequest
import android.webkit.SslErrorHandler
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import security.Cipher
import java.security.KeyStore
import java.security.cert.CertificateFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManagerFactory

class MainActivity : FlutterActivity() {
    private val CHANNEL = "hgp_web_app/security"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "ENCODE") { // ENCODE 수신 시 암호화
                    val input = call.arguments as? String

                    if (input != null) {
                        // 👉 받은 문자열을 암호화
                        val processed = Cipher.Encode(input);
                        result.success(processed)
                    } else {
                        result.error("INVALID_ARGUMENT", "Expected a string argument", null)
                    }
                } else if (call.method == "DECODE") { // DECODE 수신 시 복호화
                    val input = call.arguments as? String

                    if (input != null) {
                        // 👉 받은 문자열을 복호화
                        val processed = Cipher.Decode(input);
                        result.success(processed)
                    } else {
                        result.error("INVALID_ARGUMENT", "Expected a string argument", null)
                    }
                } else if (call.method == "SSL") { // SSL 수신 시 인증서 확인과정
                    val input = call.arguments as? String

                    if (input != null) {
                        // 👉 받은 문자열을 복호화
                        val processed = Cipher.Decode(input);
                        result.success(processed)
                    } else {
                        result.error("INVALID_ARGUMENT", "Expected a string argument", null)
                    }
                }
                else {
                    result.notImplemented()
                }
            }

        // Flutter에서 기본 WebView 대신 커스텀 WebView 사용 허용
        WebView.setWebContentsDebuggingEnabled(true)

        val certFactory = CertificateFactory.getInstance("X.509")
        val certInput = resources.openRawResource(R.raw.greenpower) // res/raw/greenpower.crt
        val cert = certFactory.generateCertificate(certInput)
        certInput.close()

        val keyStore = KeyStore.getInstance(KeyStore.getDefaultType())
        keyStore.load(null, null)
        keyStore.setCertificateEntry("server", cert)

        val tmf = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm())
        tmf.init(keyStore)

        val sslContext = SSLContext.getInstance("TLS")
        sslContext.init(null, tmf.trustManagers, null)

        // WebViewClient에서 이 SSLContext 사용
        val webView = WebView(this)
        webView.webViewClient = object : WebViewClient() {
            override fun onReceivedSslError(view: WebView?, handler: SslErrorHandler?, error: SslError?) {
                // 여기서 네이티브 인증서 검증
                handler?.proceed() // 테스트 용도로 강제 진행
            }

            override fun onReceivedClientCertRequest(view: WebView?, request: ClientCertRequest?) {
                // 여기에 클라이언트 인증서 로직 추가
                // 예: PFX 또는 키스토어에서 개인 키와 인증서 로드
                // request?.proceed(privateKey, certificateChain)
                request?.ignore() // 명시적으로 무시
            }
        }
    }
}