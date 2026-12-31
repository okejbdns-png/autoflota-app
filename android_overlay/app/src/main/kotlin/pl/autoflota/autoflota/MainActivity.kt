package pl.autoflota.autoflota

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.TextView
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private var alertLaunch = false
    private var cover: View? = null
    private val handler = Handler(Looper.getMainLooper())

    // ---------------------------------------------------------- alert pełnoekranowy

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun isAlert(i: Intent?): Boolean {
        val p = i?.getStringExtra("payload") ?: return false
        return p.contains("\"t\":\"alert\"")
    }

    private fun handleIntent(i: Intent?) {
        if (!isAlert(i)) return
        alertLaunch = true
        showOverLock(true)
        addCover()
        // zabezpieczenie: gdyby aplikacja nie zdążyła pokazać alertu, zamknij okno
        handler.postDelayed({
            if (cover != null) closeAlert()
        }, 12000)
    }

    @Suppress("DEPRECATION")
    private fun showOverLock(on: Boolean) {
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    // Zasłona nie pozwala zobaczyć danych aplikacji nad ekranem blokady,
    // zanim pojawi się właściwy ekran alertu.
    private fun addCover() {
        if (cover != null) return
        val tv = TextView(this)
        tv.text = "AutoFlota\nPilny termin…"
        tv.setTextColor(Color.WHITE)
        tv.textSize = 22f
        tv.gravity = Gravity.CENTER
        tv.setBackgroundColor(Color.parseColor("#0A0F1E"))
        addContentView(
            tv,
            ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        )
        cover = tv
    }

    private fun removeCover() {
        val c = cover
        if (c != null) {
            (c.parent as? ViewGroup)?.removeView(c)
        }
        cover = null
    }

    private fun closeAlert() {
        removeCover()
        showOverLock(false)
        if (alertLaunch) {
            alertLaunch = false
            finish()
        }
    }

    // ---------------------------------------------------------- kanał do Fluttera

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "autoflota/installer")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // ---- aktualizacje aplikacji
                    "cacheDir" -> result.success(cacheDir.absolutePath)
                    "canInstall" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(ok)
                    }
                    "installSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val i = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:" + packageName)
                            )
                            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                        }
                        result.success(true)
                    }
                    "install" -> {
                        try {
                            val path = call.argument<String>("path")
                            val file = File(path!!)
                            val uri = FileProvider.getUriForFile(
                                this,
                                packageName + ".fileprovider",
                                file
                            )
                            val i = Intent(Intent.ACTION_VIEW)
                            i.setDataAndType(uri, "application/vnd.android.package-archive")
                            i.addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_ACTIVITY_NEW_TASK
                            )
                            startActivity(i)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL", e.message, null)
                        }
                    }

                    // ---- duże alerty na ekranie
                    "alertLaunch" -> result.success(alertLaunch)
                    "alertReady" -> {
                        removeCover()
                        result.success(true)
                    }
                    "finishAlert" -> {
                        closeAlert()
                        result.success(true)
                    }
                    "alertConsumed" -> {
                        removeCover()
                        showOverLock(false)
                        alertLaunch = false
                        result.success(true)
                    }
                    "unlock" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                            km.requestDismissKeyguard(
                                this,
                                object : KeyguardManager.KeyguardDismissCallback() {
                                    override fun onDismissSucceeded() {
                                        result.success(true)
                                    }

                                    override fun onDismissCancelled() {
                                        result.success(false)
                                    }

                                    override fun onDismissError() {
                                        result.success(false)
                                    }
                                }
                            )
                        } else {
                            result.success(true)
                        }
                    }
                    "canFullScreen" -> {
                        val ok = if (Build.VERSION.SDK_INT >= 34) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            nm.canUseFullScreenIntent()
                        } else {
                            true
                        }
                        result.success(ok)
                    }
                    "fullScreenSettings" -> {
                        if (Build.VERSION.SDK_INT >= 34) {
                            val i = Intent(
                                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                Uri.parse("package:" + packageName)
                            )
                            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
