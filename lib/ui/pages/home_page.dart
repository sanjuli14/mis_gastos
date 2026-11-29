import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'accounts_page.dart';
import 'bank_page.dart';
import 'movement_detail.dart';
import 'movements_page.dart';
import 'settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onSeeType});
  final ValueChanged<TxType> onSeeType;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = s.now;
    final month = s.monthTotals(now.year, now.month);
    final recent = s.movements.take(10).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: HeaderLayout(
              headerHeight: 330,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.userName.isEmpty ? 'Hola' : s.userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.sobrePrimario,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  height: 1.1,
                                ),
                              ),
                              Text(
                                formatLongToday(now),
                                style: TextStyle(
                                  color: AppColors.sobrePrimario.withValues(alpha: 0.7),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filled(
                          tooltip: 'Banca móvil',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.45),
                            foregroundColor: AppColors.carbon,
                            fixedSize: const Size(44, 44),
                          ),
                          icon: const Icon(Icons.account_balance_outlined, size: 22),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const BankPage()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        UserAvatar(
                          size: 50,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const SettingsPage()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const CurrencySwitcher(),
                    const SizedBox(height: 16),
                    HeaderAmount(
                      label: 'Total ahorrado',
                      cents: s.totalSaved(s.viewCurrency),
                      icon: Icons.savings_outlined,
                      iconColor: AppColors.morado,
                      size: 42,
                      caption: _accountsCaption(s.accountsOf(s.viewCurrency).length),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AccountsPage()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _MonthStats(
                      ingresos: month.ingresos,
                      gastos: month.gastos,
                      monthName: monthLong(now.year, now.month).split(' ').first,
                      onSeeType: onSeeType,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SectionTitle(
                'Mis cuentas',
                trailing: s.accounts.isEmpty
                    ? null
                    : TextButton(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AccountsPage()),
                        ),
                        child: const Text('Ver todas'),
                      ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: AccountsStrip()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                children: [
                  ChartCard(
                    title: 'Comparación mensual',
                    subtitle: 'Últimos 6 meses',
                    child: ComparisonBarChart(months: s.lastMonths(6), height: 160),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionTitle(
              'Historial de movimientos',
              trailing: s.movements.isEmpty
                  ? null
                  : TextButton(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const MovementsPage()),
                      ),
                      child: const Text('Ver todo'),
                    ),
            ),
          ),
          if (recent.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                text: 'Aún no tienes movimientos.\nToca el botón + para añadir el primero.',
              ),
            )
          else
            SliverList.builder(
              itemCount: recent.length,
              itemBuilder: (_, i) => MovementTile(
                movement: recent[i],
                onTap: () => showMovementDetail(context, recent[i]),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}

String _accountsCaption(int n) => switch (n) {
      0 => 'Crea tus cuentas para ver lo ahorrado',
      1 => 'En 1 cuenta',
      _ => 'En $n cuentas',
    };

/// Lo del mes: ingresos, gastos y lo que se ahorró (ingresos − gastos).
class _MonthStats extends StatelessWidget {
  const _MonthStats({required this.ingresos, required this.gastos, required this.monthName, required this.onSeeType});
  final int ingresos;
  final int gastos;
  final String monthName;
  final ValueChanged<TxType> onSeeType;

  @override
  Widget build(BuildContext context) {
    final saved = ingresos - gastos;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text('EN ${monthName.toUpperCase()}',
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.tenue, letterSpacing: 0.6)),
          const SizedBox(height: 6),
          Row(
            children: [
              _Stat(label: 'Entró', cents: ingresos, color: AppColors.ingresoTexto, onTap: () => onSeeType(TxType.ingreso)),
              _Stat(label: 'Salió', cents: gastos, color: AppColors.gastoTexto, onTap: () => onSeeType(TxType.gasto)),
              _Stat(
                label: saved >= 0 ? 'Ahorraste' : 'Te faltó',
                cents: saved,
                color: saved >= 0 ? AppColors.morado : AppColors.gastoTexto,
                sign: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.cents, required this.color, this.onTap, this.sign = false});
  final String label;
  final int cents;
  final Color color;
  final VoidCallback? onTap;
  final bool sign;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Column(
              children: [
                Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.grafito)),
                const SizedBox(height: 2),
                AmountText(cents, size: 18, color: color, showSign: sign),
              ],
            ),
          ),
        ),
      );
}
