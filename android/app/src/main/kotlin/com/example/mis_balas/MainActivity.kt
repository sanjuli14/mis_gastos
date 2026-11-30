package com.example.mis_balas

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Canal "mis_balas/ussd": ejecuta códigos USSD directamente (ACTION_CALL),
 * pidiendo el permiso CALL_PHONE la primera vez. Canal "mis_balas/icon":
 * cambia el ícono de la app en el lanzador.
 */
class MainActivity : FlutterActivity() {
    private val requestCode = 4440
    private var pendingCode: String? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mis_balas/ussd")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "call" -> {
                        val code = call.argument<String>("code")
                        if (code.isNullOrBlank()) {
                            result.error("bad_code", "Código vacío", null)
                        } else {
                            callUssd(code, result)
                        }
                    }
                    "hasPermission" -> result.success(hasCallPermission())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mis_balas/icon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "current" -> result.success(currentIcon())
                    "set" -> {
                        val name = call.argument<String>("name")
                        if (name == null || name !in iconAliases) {
                            result.error("bad_icon", "Ícono desconocido", null)
                        } else {
                            setIcon(name)
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mis_balas/updates")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Arquitecturas del teléfono, para elegir el APK de 64 o 32 bits.
                    "abis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "install" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("bad_path", "Ruta vacía", null)
                        } else {
                            result.success(installApk(path))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Abre el instalador de Android con el APK descargado. Devuelve "ok",
     * "permission" si hay que permitir instalar apps desde Mis Balas (se abre
     * esa pantalla de ajustes) o "error".
     */
    private fun installApk(path: String): String = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            val settings = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
            settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(settings)
            "permission"
        } else {
            val uri = FileProvider.getUriForFile(this, "$packageName.updates", java.io.File(path))
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            "ok"
        }
    } catch (e: Exception) {
        "error"
    }

    /** Alias del lanzador declarados en el manifiesto (".IconClasico"...). */
    private val iconAliases = listOf("Clasico", "Crema", "Cafe", "Menta", "Verde")

    private fun aliasComponent(name: String) = ComponentName(this, "$packageName.Icon$name")

    private fun currentIcon(): String = iconAliases.firstOrNull { name ->
        when (packageManager.getComponentEnabledSetting(aliasComponent(name))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            // Sin cambiar nunca: vale lo del manifiesto (solo el clásico).
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == "Clasico"
            else -> false
        }
    } ?: "Clasico"

    /** Activa primero el nuevo alias y luego apaga los demás, para que nunca falte el ícono. */
    private fun setIcon(name: String) {
        val pm = packageManager
        pm.setComponentEnabledSetting(
            aliasComponent(name),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP,
        )
        for (other in iconAliases) {
            if (other == name) continue
            pm.setComponentEnabledSetting(
                aliasComponent(other),
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
    }

    private fun hasCallPermission() =
        checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED

    private fun callUssd(code: String, result: MethodChannel.Result) {
        if (hasCallPermission()) {
            result.success(startCall(code))
            return
        }
        // Si había una petición anterior sin responder, se descarta.
        pendingResult?.success("denied")
        pendingCode = code
        pendingResult = result
        requestPermissions(arrayOf(Manifest.permission.CALL_PHONE), requestCode)
    }

    /** Devuelve "ok", o "error" si el sistema no permite la llamada. */
    private fun startCall(code: String): String = try {
        // El '#' debe ir codificado o Android corta el código.
        val intent = Intent(Intent.ACTION_CALL, Uri.parse("tel:" + Uri.encode(code)))
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
        "ok"
    } catch (e: Exception) {
        "error"
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != this.requestCode) return
        val result = pendingResult ?: return
        val code = pendingCode
        pendingResult = null
        pendingCode = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        result.success(if (granted && code != null) startCall(code) else "denied")
    }
}
