import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// Resumen anual: balance, comparación, balance acumulado, categorías y tabla por mes.
class ChartsPage extends StatefulWidget {
  const ChartsPage({super.key});

  @override
  State<ChartsPage> createState() => _ChartsPageState();
}

class _ChartsPageState extends State<ChartsPage> {
  int _year = DateTime.now().year;
  TxType _pieType = TxType.gasto;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final months = s.yearMonths(_year);
    final inc = s.total(TxType.ingreso, year: _year);
    final exp = s.total(TxType.gasto, year: _year);
    final active = months.where((m) => m.ingresos > 0 || m.gastos > 0).length;
    final savingsRate = inc == 0 ? null : ((inc - exp) * 100 / inc);
    const pad = EdgeInsets.fromLTRB(20, 18, 20, 0);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          HeaderLayout(
            headerHeight: 296,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Año anterior',
                        color: AppColors.sobrePrimario,
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () => setState(() => _year--),
                      ),
                      Text('RESUMEN $_year',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: 0.4)),
                      IconButton(
                        tooltip: 'Año siguiente',
                        color: AppColors.sobrePrimario,
                        disabledColor: AppColors.sobrePrimario.withValues(alpha: 0.25),
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: _year < s.now.year ? () => setState(() => _year++) : null,
                      ),
                    ],
                  ),
                  const CurrencySwitcher(),
                  const SizedBox(height: 10),
                  Text('BALANCE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: AppColors.sobrePrimario)),
                  AmountText(inc - exp, size: 42, tapToHide: true, color: AppColors.sobrePrimario),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Kpi('Ingresos', money(context, inc), AppColors.ingreso),
                      _Kpi('Gastos', money(context, exp), AppColors.gasto),
                      _Kpi('Ahorro', savingsRate == null ? '—' : '${savingsRate.toStringAsFixed(0)}%', AppColors.ahorro),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ChartCard(
                    title: 'Comparación mensual',
                    subtitle: 'Año $_year',
                    child: ComparisonBarChart(months: months),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: pad,
            child: ChartCard(
              title: 'Balance acumulado',
              subtitle: active == 0 ? 'Sin movimientos' : 'Lo que te queda mes a mes',
              child: BalanceLineChart(months: months),
            ),
          ),
          Padding(
            padding: pad,
            child: ChartCard(
              title: 'Por categoría',
              subtitle: 'Año $_year',
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<TxType>(
                      segments: const [
                        ButtonSegment(value: TxType.gasto, label: Text('Gastos')),
                        ButtonSegment(value: TxType.ingreso, label: Text('Ingresos')),
                      ],
                      selected: {_pieType},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => setState(() => _pieType = v.first),
                    ),
                  ),
                  const SizedBox(height: 16),
                  CategoryPie(data: s.byCategory(_pieType, year: _year)),
                ],
              ),
            ),
          ),
          SectionTitle('Detalle por mes · $_year'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: AppColors.superficie,
                child: Column(
                  children: [
                    const _MonthRow(month: 'Mes', inc: 'Ingresos', exp: 'Gastos', bal: 'Balance', header: true),
                    for (final m in months.reversed)
                      if (m.ingresos > 0 || m.gastos > 0)
                        _MonthRow(
                          month: monthShort(m.month),
                          inc: s.hideAmounts ? hiddenAmount : formatAmount(m.ingresos, decimals: false),
                          exp: s.hideAmounts ? hiddenAmount : formatAmount(m.gastos, decimals: false),
                          bal: s.hideAmounts ? hiddenAmount : formatAmount(m.balance, decimals: false),
                          negative: m.balance < 0,
                        ),
                    if (active == 0)
                      const EmptyState(icon: Icons.table_rows_outlined, text: 'Sin movimientos este año'),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.label, this.value, this.dot);
  final String label;
  final String value;
  final Color dot;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text(label.toUpperCase(),
                    style: TextStyle(
                      color: AppColors.sobrePrimario.withValues(alpha: 0.7),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    )),
              ],
            ),
            FittedBox(
              child: Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.sobrePrimario)),
            ),
          ],
        ),
      );
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({
    required this.month,
    required this.inc,
    required this.exp,
    required this.bal,
    this.header = false,
    this.negative = false,
  });
  final String month, inc, exp, bal;
  final bool header, negative;

  @override
  Widget build(BuildContext context) {
    final st = TextStyle(
      fontSize: 12.5,
      fontWeight: header ? FontWeight.w700 : FontWeight.w500,
      color: header ? AppColors.sobrePrimario : AppColors.carbon,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: header ? AppColors.seleccion : null,
        border: Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: Row(
        children: [
          SizedBox(width: 44, child: Text(month, style: st)),
          Expanded(child: Text(inc, textAlign: TextAlign.right, style: st)),
          Expanded(child: Text(exp, textAlign: TextAlign.right, style: st)),
          Expanded(
            child: Text(
              bal,
              textAlign: TextAlign.right,
              style: st.copyWith(
                color: header ? AppColors.sobrePrimario : (negative ? AppColors.gastoTexto : AppColors.ingresoTexto),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
