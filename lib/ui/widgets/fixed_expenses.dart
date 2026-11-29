import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../pages/movement_detail.dart';
import '../pages/movement_form_page.dart';
import 'common.dart';

/// Tarjeta "Gastos fijos": lo que se paga todos los meses, su total mensual
/// y si ya se registró este mes.
class FixedExpensesCard extends StatelessWidget {
  const FixedExpensesCard({super.key});

  void _add(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MovementFormPage(type: TxType.gasto, fixed: true)),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.fixedExpenses;
    final done = list.where(s.registeredThisMonth).length;

    return ChartCard(
      title: 'Gastos fijos',
      subtitle: list.isEmpty ? 'Lo que pagas todos los meses' : '${list.length} gastos · $done de ${list.length} registrados este mes',
      child: Column(
        children: [
          if (list.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.gasto.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Total fijo al mes',
                        style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.carbon)),
                  ),
                  AmountText(s.fixedMonthlyTotal, size: 22, color: AppColors.gastoTexto),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final t in list) _FixedRow(t: t),
          ] else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Añade el alquiler, la corriente, internet… y se registrarán solos cada mes.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.tenue, fontSize: 13),
              ),
            ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => _add(context),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Añadir gasto fijo'),
          ),
        ],
      ),
    );
  }
}

class _FixedRow extends StatelessWidget {
  const _FixedRow({required this.t});
  final Movement t;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cat = s.categoryById(t.categoryId);
    final registered = s.registeredThisMonth(t);
    final next = s.nextDate(t);
    final title = t.label.isNotEmpty ? t.label : (cat?.name ?? 'Gasto fijo');
    final when = t.repeat == Repeat.monthly ? 'Día ${t.date.day} de cada mes' : t.repeat.label;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showMovementDetail(context, t),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            CategoryIcon(cat, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(when, style: const TextStyle(fontSize: 11.5, color: AppColors.tenue)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  money(context, t.amountCents, currency: t.currency),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.carbon),
                ),
                const SizedBox(height: 3),
                _Status(registered: registered, next: next),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.registered, required this.next});
  final bool registered;
  final DateTime? next;

  @override
  Widget build(BuildContext context) {
    final (text, color, icon) = registered
        ? ('Registrado', AppColors.accion, Icons.check_circle_rounded)
        : (next == null ? 'Terminado' : 'Próximo: ${formatShortDate(next!).replaceAll(RegExp(r' \d{4}$'), '')}',
            AppColors.naranja, Icons.schedule_rounded);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}
