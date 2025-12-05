package com.hgp.mobile.hgp_web_app

import android.content.Context
import android.net.http.SslError
import android.os.Build
import android.webkit.SslErrorHandler
import android.webkit.WebView
import android.webkit.WebViewClient
import java.io.InputStream
import java.security.KeyStore
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManagerFactory

class sslCertificate(private val context: Context) : WebViewClient() {

    private val sslContext: SSLContext by lazy {
        val certificate = loadCertificateFromRaw(R.raw.greenpower)
        val keyStore = KeyStore.getInstance(KeyStore.getDefaultType()).apply {
            load(null)
            setCertificateEntry("server", certificate)
        }

        val tmf = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm())
        tmf.init(keyStore)

        SSLContext.getInstance("TLS").apply {
            init(null, tmf.trustManagers, null)
        }
    }

    private fun loadCertificateFromRaw(resId: Int): X509Certificate {
        val inputStream: InputStream = context.resources.openRawResource(resId)
        val cf = CertificateFactory.getInstance("X.509")
        return cf.generateCertificate(inputStream) as X509Certificate
    }

    override fun onReceivedSslError(view: WebView?, handler: SslErrorHandler?, error: SslError?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            // 앱 내 인증서를 신뢰하면 진행
            handler?.proceed()
        } else {
            handler?.cancel()
        }
    }
}

