package com.example.mis_balas

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telephony.SubscriptionManager
import android.telephony.TelephonyManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Canal "mis_balas/ussd": ejecuta códigos USSD directamente (ACTION_CALL),
 * pidiendo el permiso CALL_PHONE la primera vez, y lee respuestas de USSD de
 * un solo paso ("query", sendUssdRequest). Canal "mis_balas/icon":
 * cambia el ícono de la app en el lanzador.
 */
class MainActivity : FlutterActivity() {
    private val requestCode = 4440
    /** Acción que espera la respuesta al permiso de llamadas (true = concedido). */
    private var pendingAction: ((Boolean) -> Unit)? = null
    private val mainHandler = Handler(Looper.getMainLooper())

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
                    "query" -> {
                        val code = call.argument<String>("code")
                        if (code.isNullOrBlank()) {
                            result.error("bad_code", "Código vacío", null)
                        } else {
                            queryUssd(code, result)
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
                            try {
                                setIcon(name)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("icon_failed", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // Redibuja el widget de inicio al momento con los datos que dejó la app.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mis_balas/widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "refresh" -> try {
                        result.success(MisBalasWidgetProvider.refreshAll(applicationContext))
                    } catch (e: Exception) {
                        result.error("widget", e.message, null)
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
     * "permission" si hay que permitir instalar apps desde Porket (se abre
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

    /**
     * Los alias ".IconX" del manifiesto se resuelven contra el namespace del
     * código (com.example.mis_balas), no contra el applicationId
     * (io.github.sanjuli14.misbalas): por eso se usa el paquete de esta clase.
     */
    private fun aliasComponent(name: String) =
        ComponentName(packageName, "${MainActivity::class.java.`package`!!.name}.Icon$name")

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

    /** Ejecuta [action] con el permiso de llamadas, pidiéndolo si hace falta. */
    private fun withCallPermission(action: (Boolean) -> Unit) {
        if (hasCallPermission()) {
            action(true)
            return
        }
        // Si había una petición anterior sin responder, se descarta.
        pendingAction?.invoke(false)
        pendingAction = action
        requestPermissions(arrayOf(Manifest.permission.CALL_PHONE), requestCode)
    }

    private fun callUssd(code: String, result: MethodChannel.Result) {
        withCallPermission { granted -> result.success(if (granted) startCall(code) else "denied") }
    }

    /**
     * Envía un USSD y devuelve el texto de la respuesta, sin abrir ventanas.
     * Resultado: {"status": "ok"|"denied"|"unsupported"|"failed"|"timeout"|"error", "text": ...}.
     * Solo sirve para códigos de un paso (sin menú).
     */
    private fun queryUssd(code: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(mapOf("status" to "unsupported"))
            return
        }
        withCallPermission { granted ->
            if (!granted) {
                result.success(mapOf("status" to "denied"))
                return@withCallPermission
            }
            var done = false
            var timeout: Runnable? = null
            fun reply(status: String, text: String? = null) {
                if (done) return
                done = true
                timeout?.let { mainHandler.removeCallbacks(it) }
                result.success(mapOf("status" to status, "text" to text))
            }
            try {
                var tm = getSystemService(TelephonyManager::class.java)
                // En doble SIM, la línea de voz por defecto.
                val sub = SubscriptionManager.getDefaultVoiceSubscriptionId()
                if (sub != SubscriptionManager.INVALID_SUBSCRIPTION_ID) tm = tm.createForSubscriptionId(sub)
                tm.sendUssdRequest(code, object : TelephonyManager.UssdResponseCallback() {
                    override fun onReceiveUssdResponse(t: TelephonyManager, request: String, response: CharSequence) {
                        reply("ok", response.toString())
                    }

                    override fun onReceiveUssdResponseFailed(t: TelephonyManager, request: String, failureCode: Int) {
                        reply("failed", failureCode.toString())
                    }
                }, mainHandler)
                if (!done) {
                    timeout = Runnable { reply("timeout") }.also { mainHandler.postDelayed(it, 40_000) }
                }
            } catch (e: SecurityException) {
                reply("denied")
            } catch (e: Exception) {
                reply("error", e.message)
            }
        }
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
        val action = pendingAction ?: return
        pendingAction = null
        action(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
    }
}
