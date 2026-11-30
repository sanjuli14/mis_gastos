import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'common.dart';

double _niceMax(double v) {
  if (v <= 0) return 100;
  final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  final f = v / exp;
  final nice = f <= 1 ? 1 : f <= 2 ? 2 : f <= 2.5 ? 2.5 : f <= 5 ? 5 : 10;
  return nice * exp;
}

/// Píldora oscura con el mes ("JUN"), como en el diseño.
Widget _monthPill(String text, {bool selected = false, bool compact = false}) => Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 7, vertical: 2),
      decoration: BoxDecoration(
        color: selected ? AppColors.accion : (AppColors.apagon ? AppColors.borde : AppColors.carbon),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: selected ? AppColors.sobreAccion : (AppColors.apagon ? AppColors.carbon : Colors.white),
          fontSize: compact ? 7.5 : 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );

TextStyle get _axisStyle => TextStyle(fontSize: 9, color: AppColors.tenue, fontWeight: FontWeight.w500);

FlTitlesData _titles({
  required List<MonthTotals> months,
  required double interval,
  int? selectedIndex,
  String Function(int i)? valueLabel,
}) =>
    FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 34,
          interval: interval,
          getTitlesWidget: (v, meta) => SideTitleWidget(
            meta: meta,
            child: Text(formatCompact(v), style: _axisStyle, maxLines: 1, softWrap: false),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: valueLabel == null ? 24 : 38,
          getTitlesWidget: (v, meta) {
            final i = v.toInt();
            if (i < 0 || i >= months.length) return const SizedBox.shrink();
            return SideTitleWidget(
              meta: meta,
              space: 4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (valueLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(valueLabel(i),
                          style: _axisStyle.copyWith(
                            fontSize: months.length > 6 ? 7.5 : 9,
                            color: i == selectedIndex ? AppColors.carbon : AppColors.tenue,
                            fontWeight: FontWeight.w700,
                          )),
                    ),
                  _monthPill(monthShort(months[i].month), selected: i == selectedIndex, compact: months.length > 6),
                ],
              ),
            );
          },
        ),
      ),
    );

FlGridData _grid(double interval) => FlGridData(
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (_) => FlLine(color: AppColors.borde, strokeWidth: 1, dashArray: [3, 3]),
    );

BarTouchTooltipData _tooltip(String Function(BarChartRodData rod, int rodIndex) text) => BarTouchTooltipData(
      getTooltipColor: (_) => AppColors.relleno,
      tooltipBorderRadius: BorderRadius.circular(8),
      getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
        text(rod, ri),
        TextStyle(fontFamily: appFont, color: AppColors.sobreRelleno, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );

/// Barras finas dobles ingreso/gasto por mes ("Comparación mensual").
class ComparisonBarChart extends StatelessWidget {
  const ComparisonBarChart({super.key, required this.months, this.height = 180});
  final List<MonthTotals> months;
  final double height;

  @override
  Widget build(BuildContext context) {
    final currency = context.select<AppState, String>((s) => s.viewCurrency.short);
    final maxV = months.fold<int>(0, (a, m) => math.max(a, math.max(m.ingresos, m.gastos))) / 100;
    final top = _niceMax(maxV);
    final rodW = months.length > 6 ? 3.5 : 5.0;
    const radius = BorderRadius.vertical(top: Radius.circular(4));

    return Column(
      children: [
        SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              maxY: top,
              minY: 0,
              gridData: _grid(top / 4),
              borderData: FlBorderData(show: false),
              titlesData: _titles(months: months, interval: top / 4),
              alignment: BarChartAlignment.spaceAround,
              barTouchData: BarTouchData(
                touchTooltipData: _tooltip((rod, ri) =>
                    '${ri == 0 ? 'Ingresos' : 'Gastos'}\n${formatAmount((rod.toY * 100).round())} $currency'),
              ),
              barGroups: [
                for (var i = 0; i < months.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: months[i].ingresos / 100,
                        width: rodW,
                        color: AppColors.ingreso,
                        borderRadius: radius,
                      ),
                      BarChartRodData(
                        toY: months[i].gastos / 100,
                        width: rodW,
                        color: AppColors.gasto,
                        borderRadius: radius,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Legend(color: AppColors.ingreso, text: 'INGRESOS'),
            SizedBox(width: 22),
            _Legend(color: AppColors.gasto, text: 'GASTOS'),
          ],
        ),
      ],
    );
  }
}

/// Barras de un solo tipo, con el valor de cada mes encima de su píldora.
class SingleBarChart extends StatelessWidget {
  const SingleBarChart({
    super.key,
    required this.months,
    required this.type,
    this.selectedIndex,
    this.onMonthTap,
    this.height = 190,
  });
  final List<MonthTotals> months;
  final TxType type;
  final int? selectedIndex;
  final ValueChanged<int>? onMonthTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final currency = context.select<AppState, String>((s) => s.viewCurrency.short);
    int value(MonthTotals m) => type == TxType.ingreso ? m.ingresos : m.gastos;
    final maxV = months.fold<int>(0, (a, m) => math.max(a, value(m))) / 100;
    final top = _niceMax(maxV);
    final isIncome = type == TxType.ingreso;
    final strong = isIncome ? AppColors.ingreso : AppColors.gasto;
    final soft = isIncome ? AppColors.ingresoClaro : AppColors.gastoClaro;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: top,
          minY: 0,
          gridData: _grid(top / 4),
          borderData: FlBorderData(show: false),
          titlesData: _titles(
            months: months,
            interval: top / 4,
            selectedIndex: selectedIndex,
            valueLabel: (i) => value(months[i]) == 0 ? '' : formatCompact((value(months[i]) / 100000).roundToDouble() * 1000),
          ),
          alignment: BarChartAlignment.spaceAround,
          barTouchData: BarTouchData(
            touchCallback: (e, r) {
              if (onMonthTap != null && e is FlTapUpEvent && r?.spot != null) {
                onMonthTap!(r!.spot!.touchedBarGroupIndex);
              }
            },
            touchTooltipData: _tooltip((rod, _) => '${formatAmount((rod.toY * 100).round())} $currency'),
          ),
          barGroups: [
            for (var i = 0; i < months.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: value(months[i]) / 100,
                    width: months.length > 6 ? 13 : 24,
                    color: i == selectedIndex ? strong : soft,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Torta llena por categoría con leyenda de cuadritos ("Desglose").
class CategoryPie extends StatefulWidget {
  const CategoryPie({super.key, required this.data});
  final List<CategoryTotal> data;

  @override
  State<CategoryPie> createState() => _CategoryPieState();
}

class _CategoryPieState extends State<CategoryPie> {
  int? _touched;

  /// El color de la categoría, para que coincida con la de la lista;
  /// si dos categorías comparten color, se usa la serie para distinguirlas.
  Color _colorAt(int i) {
    final c = widget.data[i].category?.colorValue;
    if (c != null && widget.data.where((d) => d.category?.colorValue == c).length == 1) return c;
    return AppColors.serie[i % AppColors.serie.length];
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data.isEmpty) {
      return const EmptyState(icon: Icons.pie_chart_outline_rounded, text: 'Sin datos en este periodo');
    }
    final total = data.fold<int>(0, (a, d) => a + d.cents);
    final shown = data.take(6).toList();

    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: PieChart(
            PieChartData(
              sectionsSpace: 0,
              centerSpaceRadius: 0,
              startDegreeOffset: -90,
              pieTouchData: PieTouchData(
                touchCallback: (e, r) {
                  if (!e.isInterestedForInteractions || r?.touchedSection == null) {
                    if (_touched != null) setState(() => _touched = null);
                    return;
                  }
                  setState(() => _touched = r!.touchedSection!.touchedSectionIndex);
                },
              ),
              sections: [
                for (var i = 0; i < data.length; i++)
                  PieChartSectionData(
                    value: data[i].cents.toDouble(),
                    color: _colorAt(i),
                    radius: _touched == i ? 72 : 66,
                    showTitle: _touched == i,
                    title: '${(data[i].cents * 100 / total).round()}%',
                    titleStyle: TextStyle(
                      fontFamily: appFont,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.isDark(_colorAt(i)) ? Colors.white : const Color(0xFF3F3F3F),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < shown.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(width: 11, height: 11, color: _colorAt(i)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          shown[i].category?.name ?? 'Sin categoría',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _touched == i ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        '${(shown[i].cents * 100 / total).toStringAsFixed(0)}%',
                        style: TextStyle(fontSize: 12, color: AppColors.tenue, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              if (data.length > shown.length)
                Text('+${data.length - shown.length} más',
                    style: TextStyle(fontSize: 11, color: AppColors.tenue)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Línea del balance acumulado por mes.
class BalanceLineChart extends StatelessWidget {
  const BalanceLineChart({super.key, required this.months, this.height = 170});
  final List<MonthTotals> months;
  final double height;

  @override
  Widget build(BuildContext context) {
    final currency = context.select<AppState, String>((s) => s.viewCurrency.short);
    final values = <double>[];
    var acc = 0;
    for (final m in months) {
      acc += m.balance;
      values.add(acc / 100);
    }
    final maxAbs = values.fold<double>(0, (a, v) => math.max(a, v.abs()));
    final top = _niceMax(maxAbs);
    final hasNeg = values.any((v) => v < 0);

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: hasNeg ? -top : 0,
          maxY: top,
          gridData: _grid(top / 2),
          borderData: FlBorderData(show: false),
          titlesData: _titles(months: months, interval: top / 2),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.relleno,
              getTooltipItems: (spots) => spots
                  .map((s) => LineTooltipItem(
                        '${formatAmount((s.y * 100).round())} $currency',
                        TextStyle(fontFamily: appFont, color: AppColors.sobreRelleno, fontSize: 11, fontWeight: FontWeight.w600),
                      ))
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.accion,
              barWidth: 2.5,
              dotData: FlDotData(
                getDotPainter: (s, _, _, _) => FlDotCirclePainter(
                  radius: 3.5,
                  color: s.y >= 0 ? AppColors.ingreso : AppColors.gasto,
                  strokeWidth: 1.5,
                  strokeColor: AppColors.superficie,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.accion.withValues(alpha: 0.25), AppColors.accion.withValues(alpha: 0.01)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 9, height: 9, color: color),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontSize: 11, color: AppColors.tenue, fontWeight: FontWeight.w500)),
        ],
      );
}
