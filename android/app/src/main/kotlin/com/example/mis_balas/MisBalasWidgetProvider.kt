package com.example.mis_balas

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Widget de la pantalla de inicio: balance del mes en la moneda elegida,
 * ingresos, gastos, cuánto de lo ingresado ya se gastó y botones
 * "+ Ingreso" / "− Gasto". Los datos los deja la app (HomeWidgetSync) cada vez
 * que cambian; aquí sólo se dibujan.
 *
 * Si hay movimientos en varias monedas, tocar la moneda de la cabecera pasa a
 * la siguiente sin abrir la app; cada widget recuerda la suya.
 *
 * La app lo redibuja directamente con [refreshAll] (canal "mis_balas/widget")
 * en vez de depender sólo del broadcast APPWIDGET_UPDATE, que algunos
 * lanzadores y capas de fabricante retrasan o descartan.
 */
class MisBalasWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id, widgetData)
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_NEXT_CURRENCY) {
            val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            if (id != AppWidgetManager.INVALID_APPWIDGET_ID) nextCurrency(context, id)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        val edit = selection(context).edit()
        for (id in appWidgetIds) edit.remove(selectionKey(id))
        edit.apply()
    }

    /** Al cambiar el tamaño se muestran u ocultan las filas que no caben. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        render(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    companion object {
        private const val TAG = "PorketWidget"

        /** Por debajo de esta altura (dp) no cabe la barra de progreso. */
        private const val COMPACT_HEIGHT_DP = 150

        private const val ACTION_NEXT_CURRENCY = "com.example.mis_balas.widget.NEXT_CURRENCY"

        /** Moneda elegida en cada widget (preferencias propias, no las de la app). */
        private fun selection(context: Context): SharedPreferences =
            context.getSharedPreferences("PorketWidget", Context.MODE_PRIVATE)

        private fun selectionKey(id: Int) = "currency_$id"

        /** Una moneda tal como la dejó la app en "w_currencies". */
        private data class Entry(
            val code: String,
            val label: String,
            val ingresos: String,
            val gastos: String,
            val balance: String,
            val negative: Boolean,
            val percent: Int,
            val fixed: String,
        )

        /** Monedas guardadas por la app; si falta la lista (versión vieja), sólo la principal. */
        private fun entries(all: Map<String, *>): List<Entry> {
            val json = all["w_currencies"] as? String
            if (!json.isNullOrEmpty()) {
                try {
                    val arr = JSONArray(json)
                    val list = (0 until arr.length()).map { i ->
                        val o = arr.getJSONObject(i)
                        Entry(
                            code = o.optString("code"),
                            label = o.optString("label", "CUP"),
                            ingresos = o.optString("ingresos", "0,00"),
                            gastos = o.optString("gastos", "0,00"),
                            balance = o.optString("balance", "0,00"),
                            negative = o.optBoolean("neg", false),
                            percent = o.optInt("pct", -1),
                            fixed = o.optString("fijos", ""),
                        )
                    }
                    if (list.isNotEmpty()) return list
                } catch (e: Exception) {
                    Log.w(TAG, "Lista de monedas inválida", e)
                }
            }
            return listOf(
                Entry(
                    code = "",
                    label = all["w_currency"] as? String ?: "CUP",
                    ingresos = all["w_ingresos"] as? String ?: "0,00",
                    gastos = all["w_gastos"] as? String ?: "0,00",
                    balance = all["w_balance"] as? String ?: "0,00",
                    negative = all["w_balance_neg"] as? Boolean ?: false,
                    percent = (all["w_spent_pct"] as? Number)?.toInt() ?: -1,
                    fixed = all["w_fijos"] as? String ?: "",
                ),
            )
        }

        /** Pasa el widget [id] a la siguiente moneda y lo redibuja. */
        private fun nextCurrency(context: Context, id: Int) {
            val data = HomeWidgetPlugin.getData(context)
            val list = entries(data.all)
            if (list.size > 1) {
                val current = selection(context).getString(selectionKey(id), null)
                val index = list.indexOfFirst { it.code == current }.coerceAtLeast(0)
                val next = list[(index + 1) % list.size]
                selection(context).edit().putString(selectionKey(id), next.code).apply()
            }
            render(context, AppWidgetManager.getInstance(context), id, data)
        }

        private fun nextCurrencyIntent(context: Context, id: Int): PendingIntent {
            val intent = Intent(context, MisBalasWidgetProvider::class.java)
                .setAction(ACTION_NEXT_CURRENCY)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                // Un PendingIntent distinto por widget.
                .setData(Uri.parse("porket://widget/$id/moneda"))
            return PendingIntent.getBroadcast(
                context, id, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** Redibuja todas las instancias del widget con los datos guardados. Devuelve cuántas hay. */
        fun refreshAll(context: Context): Int {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, MisBalasWidgetProvider::class.java))
            val data = HomeWidgetPlugin.getData(context)
            for (id in ids) render(context, manager, id, data)
            return ids.size
        }

        private fun render(
            context: Context,
            manager: AppWidgetManager,
            id: Int,
            data: SharedPreferences,
        ) {
            val views = try {
                buildViews(context, manager, id, data)
            } catch (e: Exception) {
                // Nunca dejar el widget en "No se puede cargar": se dibuja vacío.
                Log.e(TAG, "No se pudo dibujar el widget", e)
                buildViews(context, manager, id, null)
            }
            manager.updateAppWidget(id, views)
        }

        private fun buildViews(
            context: Context,
            manager: AppWidgetManager,
            id: Int,
            prefs: SharedPreferences?,
        ): RemoteViews {
            val all: Map<String, *> = prefs?.all ?: emptyMap<String, Any>()
            fun str(key: String, def: String = "") = all[key] as? String ?: def
            fun bool(key: String) = all[key] as? Boolean ?: false
            fun num(key: String) = (all[key] as? Number)?.toLong()

            val now = Date()
            val currentMonth = SimpleDateFormat("yyyy-MM", Locale.US).format(now)
            // Si el mes cambió y la app aún no se abrió, no se muestran los datos del mes anterior.
            val fresh = str("w_month_key") == currentMonth

            val list = entries(all)
            val chosen = selection(context).getString(selectionKey(id), null)
            val entry = list.firstOrNull { it.code == chosen } ?: list.first()
            val several = list.size > 1

            val views = RemoteViews(context.packageName, R.layout.mis_balas_widget)

            val month = str("w_month").takeIf { fresh && it.isNotEmpty() }
                ?: SimpleDateFormat("MMMM", Locale.forLanguageTag("es")).format(now)
                    .replaceFirstChar { it.uppercase() }
            views.setTextViewText(R.id.w_month, "· $month")
            views.setTextViewText(R.id.w_currency, if (several) "${entry.label} ▾" else entry.label)
            if (several) {
                views.setOnClickPendingIntent(R.id.w_currency, nextCurrencyIntent(context, id))
                views.setContentDescription(R.id.w_currency, "Moneda ${entry.label}. Toca para cambiarla")
            }

            val compact = isCompact(manager, id)
            if (fresh) {
                views.setTextViewText(R.id.w_ingresos, entry.ingresos)
                views.setTextViewText(R.id.w_gastos, entry.gastos)
                views.setTextViewText(R.id.w_balance, entry.balance)
                val balanceColor = if (entry.negative) R.color.widget_gasto else R.color.widget_text
                views.setTextColor(R.id.w_balance, context.getColor(balanceColor))

                // Porcentaje de lo ingresado que ya se gastó (-1: sin ingresos este mes).
                val pct = entry.percent
                val hidden = bool("w_hidden")
                val showBar = pct >= 0 && !hidden
                views.setViewVisibility(R.id.w_progress, if (showBar) View.VISIBLE else View.GONE)
                if (showBar) views.setProgressBar(R.id.w_progress, 100, pct.coerceIn(0, 100), false)

                val spent = when {
                    hidden -> ""
                    pct > 100 -> "Gastaste más de lo ingresado ($pct %)"
                    pct >= 0 -> "Gastado el $pct % de lo ingresado"
                    else -> ""
                }
                val detail = listOf(spent, entry.fixed).filter { it.isNotEmpty() }.joinToString(" · ")
                views.setTextViewText(R.id.w_detail, detail)
                views.setViewVisibility(R.id.w_detail, if (detail.isEmpty()) View.GONE else View.VISIBLE)
                val boxVisible = !compact && (showBar || detail.isNotEmpty())
                views.setViewVisibility(R.id.w_progress_box, if (boxVisible) View.VISIBLE else View.GONE)

                views.setTextViewText(R.id.w_updated, updatedLabel(num("w_updated_ms"), now))
            } else {
                views.setTextViewText(R.id.w_ingresos, "—")
                views.setTextViewText(R.id.w_gastos, "—")
                views.setTextViewText(R.id.w_balance, "—")
                views.setTextColor(R.id.w_balance, context.getColor(R.color.widget_text))
                views.setViewVisibility(R.id.w_progress, View.GONE)
                views.setTextViewText(R.id.w_detail, "Abre Porket para ver el nuevo mes")
                views.setViewVisibility(R.id.w_detail, View.VISIBLE)
                views.setViewVisibility(R.id.w_progress_box, if (compact) View.GONE else View.VISIBLE)
                views.setTextViewText(R.id.w_updated, "")
            }

            // Los botones abren el formulario con la moneda que se está viendo.
            val moneda = if (entry.code.isNotEmpty()) "&moneda=${entry.code}" else ""
            views.setOnClickPendingIntent(R.id.widget_root, launch(context, "misbalas://abrir"))
            views.setOnClickPendingIntent(R.id.btn_ingreso, launch(context, "misbalas://nuevo?tipo=ingreso$moneda"))
            views.setOnClickPendingIntent(R.id.btn_gasto, launch(context, "misbalas://nuevo?tipo=gasto$moneda"))
            return views
        }

        /** La app es sólo vertical: la altura que importa es la de la pantalla en vertical. */
        private fun isCompact(manager: AppWidgetManager, id: Int): Boolean {
            val height = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            return height in 1 until COMPACT_HEIGHT_DP
        }

        /** "Hoy, 14:32", "Ayer, 20:10" o "28 nov". */
        private fun updatedLabel(millis: Long?, now: Date): String {
            if (millis == null || millis <= 0) return ""
            val then = Calendar.getInstance().apply { timeInMillis = millis }
            val today = Calendar.getInstance().apply { time = now }
            val es = Locale.forLanguageTag("es")
            val time = SimpleDateFormat("HH:mm", es).format(then.time)
            val sameYear = then.get(Calendar.YEAR) == today.get(Calendar.YEAR)
            val dayDiff = today.get(Calendar.DAY_OF_YEAR) - then.get(Calendar.DAY_OF_YEAR)
            return when {
                sameYear && dayDiff == 0 -> "Hoy, $time"
                sameYear && dayDiff == 1 -> "Ayer, $time"
                else -> SimpleDateFormat("d MMM", es).format(then.time).trimEnd('.')
            }
        }

        // Cada enlace distinto genera su propio PendingIntent (Android los distingue por la URI).
        private fun launch(context: Context, uri: String) =
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(uri))
    }
}
