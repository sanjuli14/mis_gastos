import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'movement_form_page.dart';
import 'shopping_page.dart';

/// Hoja de detalle de un movimiento con acciones.
Future<void> showMovementDetail(BuildContext context, Movement m) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _Detail(movement: m),
  );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.movement});
  final Movement movement;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final m = s.byId(movement.id) ?? movement;
    final cat = s.categoryById(m.categoryId);
    final isIncome = m.type == TxType.ingreso;
    final template = m.parentId != null ? s.byId(m.parentId) : (m.isRecurring ? m : null);

    // El monto de una lista de compras sale de sus productos: se edita allí.
    final list = s.shoppingListOf(m);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CategoryIcon(cat, size: 56),
            const SizedBox(height: 10),
            Text(m.label.isNotEmpty ? m.label : (cat?.name ?? m.type.label),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            AmountText(m.signedCents, size: 32, showSign: true, currency: m.currency, color: isIncome ? AppColors.ingresoTexto : AppColors.gastoTexto),
            const SizedBox(height: 16),
            _row('Tipo', m.type.label),
            _row('Cuenta', s.accountById(m.accountId)?.name ?? 'Sin cuenta'),
            _row('Moneda', m.currency.label),
            _row('Categoría', cat?.name ?? 'Sin categoría'),
            _row('Fecha', formatDate(m.date)),
            if (template != null) ...[
              _row('Repetición', template.repeat.label),
              _row('Fin', template.repeatEnd == null ? 'Nunca' : formatDate(template.repeatEnd!)),
            ],
            _row('Registrado', formatDate(m.createdAt)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Eliminar'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.peligro,
                      minimumSize: const Size(0, 48),
                      side: BorderSide(color: AppColors.borde),
                    ),
                    onPressed: () => _delete(context, m, template),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: Icon(list == null ? Icons.edit_outlined : Icons.shopping_cart_outlined),
                    label: Text(list == null ? 'Editar' : 'Ver lista'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => list == null
                                ? MovementFormPage(type: m.type, editing: m)
                                : ShoppingListPage(listId: list.id!)),
                      );
                    },
                  ),
                ),
              ],
            ),
            if (template != null && (template.repeatEnd == null || template.repeatEnd!.isAfter(s.now)))
              TextButton.icon(
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Detener repetición'),
                onPressed: () async {
                  await s.stopSeries(m);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('La serie ya no generará más movimientos')));
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Text(k, style: TextStyle(color: AppColors.tenue)),
            const Spacer(),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Future<void> _delete(BuildContext context, Movement m, Movement? template) async {
    final s = context.read<AppState>();
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar movimiento?'),
        content: Text(template != null
            ? 'Forma parte de una serie repetitiva. Puedes borrar solo este o toda la serie.'
            : s.shoppingListOf(m) != null
                ? 'Es el gasto de una lista de compras: sus productos volverán a quedar pendientes.'
                : 'Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          if (template != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'series'),
              child: Text('Toda la serie', style: TextStyle(color: AppColors.peligro)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'one'),
            child: Text(template != null ? 'Solo este' : 'Eliminar', style: TextStyle(color: AppColors.peligro)),
          ),
        ],
      ),
    );
    if (choice == null) return;
    await s.deleteMovement(m, wholeSeries: choice == 'series');
    if (context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Movimiento eliminado')));
    }
  }
}
