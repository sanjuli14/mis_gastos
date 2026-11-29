import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/fixed_expenses.dart';
import 'movement_detail.dart';

/// Pestaña de Ingresos o Gastos: total del año, barras por mes,
/// desglose por categoría del mes elegido e historial de ese mes.
class TypePage extends StatefulWidget {
  const TypePage({super.key, required this.type});
  final TxType type;

  @override
  State<TypePage> createState() => _TypePageState();
}

class _TypePageState extends State<TypePage> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _year = n.year;
    _month = n.month;
  }

  void _setYear(int y) {
    final n = DateTime.now();
    setState(() {
      _year = y;
      _month = y == n.year ? n.month : 12;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final type = widget.type;
    final isIncome = type == TxType.ingreso;
    final list = s.inPeriod(type: type, year: _year, month: _month).toList();
    final plural = type.plural.toLowerCase();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: HeaderLayout(
              headerHeight: 262,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(
                  children: [
                    const CurrencySwitcher(),
                    const SizedBox(height: 14),
                    HeaderAmount(
                      label: '${type.plural} $_year',
                      cents: s.total(type, year: _year),
                      icon: null,
                      size: 44,
                      updated: s.lastUpdated(type),
                    ),
                    const SizedBox(height: 22),
                    ChartCard(
                      title: '${type.plural} mensuales',
                      subtitle: 'Año $_year · toca un mes',
                      leading: IconButton(
                        tooltip: 'Año anterior',
                        visualDensity: VisualDensity.compact,
                        color: AppColors.tenue,
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () => _setYear(_year - 1),
                      ),
                      trailing: IconButton(
                        tooltip: 'Año siguiente',
                        visualDensity: VisualDensity.compact,
                        color: AppColors.tenue,
                        disabledColor: AppColors.borde,
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: _year < s.now.year ? () => _setYear(_year + 1) : null,
                      ),
                      child: SingleBarChart(
                        months: s.yearMonths(_year),
                        type: type,
                        selectedIndex: _month - 1,
                        onMonthTap: (i) => setState(() => _month = i + 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isIncome)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
              sliver: SliverToBoxAdapter(child: FixedExpensesCard()),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            sliver: SliverToBoxAdapter(
              child: ChartCard(
                title: 'Desglose de $plural',
                subtitle: '${monthLong(_year, _month)} · ${money(context, s.total(type, year: _year, month: _month))}',
                child: CategoryPie(data: s.byCategory(type, year: _year, month: _month)),
              ),
            ),
          ),
          SliverToBoxAdapter(child: SectionTitle('Historial de $plural · ${monthLong(_year, _month)}')),
          if (list.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: isIncome ? Icons.account_balance_wallet_outlined : Icons.payments_outlined,
                text: 'No hay $plural en este mes',
              ),
            )
          else
            SliverList.builder(
              itemCount: list.length,
              itemBuilder: (_, i) => MovementTile(
                movement: list[i],
                onTap: () => showMovementDetail(context, list[i]),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}
