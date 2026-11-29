package com.example.mis_balas

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Widget de la pantalla de inicio: resumen del mes en la moneda principal y
 * botones "+ Ingreso" / "+ Gasto". Los datos los deja la app (HomeWidgetSync)
 * cada vez que cambian; aquí sólo se dibujan.
 */
class MisBalasWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = Date()
        val currentMonth = SimpleDateFormat("yyyy-MM", Locale.US).format(now)
        // Si el mes cambió y la app aún no se abrió, no se muestran los datos del mes anterior.
        val fresh = widgetData.getString("w_month_key", null) == currentMonth

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.mis_balas_widget)

            val month = if (fresh) {
                widgetData.getString("w_month", "") ?: ""
            } else {
                SimpleDateFormat("MMMM", Locale.forLanguageTag("es")).format(now)
                    .replaceFirstChar { it.uppercase() }
            }
            views.setTextViewText(R.id.w_month, "· $month")
            views.setTextViewText(R.id.w_currency, widgetData.getString("w_currency", "CUP"))

            if (fresh) {
                views.setTextViewText(R.id.w_ingresos, widgetData.getString("w_ingresos", "0,00"))
                views.setTextViewText(R.id.w_gastos, widgetData.getString("w_gastos", "0,00"))
                views.setTextViewText(R.id.w_balance, widgetData.getString("w_balance", "0,00"))
                val negative = widgetData.getBoolean("w_balance_neg", false)
                views.setTextColor(R.id.w_balance, Color.parseColor(if (negative) "#C9323C" else "#3F3F3F"))
                showLine(views, widgetData.getString("w_fijos", "") ?: "")
            } else {
                views.setTextViewText(R.id.w_ingresos, "—")
                views.setTextViewText(R.id.w_gastos, "—")
                views.setTextViewText(R.id.w_balance, "—")
                views.setTextColor(R.id.w_balance, Color.parseColor("#3F3F3F"))
                showLine(views, "Abre Mis Balas para ver el nuevo mes")
            }

            views.setOnClickPendingIntent(R.id.widget_root, launch(context, "misbalas://abrir"))
            views.setOnClickPendingIntent(R.id.btn_ingreso, launch(context, "misbalas://nuevo?tipo=ingreso"))
            views.setOnClickPendingIntent(R.id.btn_gasto, launch(context, "misbalas://nuevo?tipo=gasto"))

            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun showLine(views: RemoteViews, text: String) {
        views.setTextViewText(R.id.w_fijos, text)
        views.setViewVisibility(R.id.w_fijos, if (text.isEmpty()) View.GONE else View.VISIBLE)
    }

    // Cada enlace distinto genera su propio PendingIntent (Android los distingue por la URI).
    private fun launch(context: Context, uri: String) =
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(uri))
}
