import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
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
              headerHeight: 388,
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
                    const SizedBox(height: 14),
                    HeaderAmount(
                      label: 'Ingresos',
                      cents: month.ingresos,
                      icon: Icons.account_balance_wallet_outlined,
                      iconColor: AppColors.ingreso,
                      updated: s.lastUpdated(TxType.ingreso),
                      onTap: () => onSeeType(TxType.ingreso),
                    ),
                    const SizedBox(height: 16),
                    HeaderAmount(
                      label: 'Gastos',
                      cents: month.gastos,
                      icon: Icons.payments_outlined,
                      iconColor: AppColors.gasto,
                      updated: s.lastUpdated(TxType.gasto),
                      onTap: () => onSeeType(TxType.gasto),
                    ),
                    const SizedBox(height: 22),
                    ChartCard(
                      title: 'Comparación mensual',
                      subtitle: 'Últimos 6 meses',
                      child: ComparisonBarChart(months: s.lastMonths(6), height: 160),
                    ),
                  ],
                ),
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
