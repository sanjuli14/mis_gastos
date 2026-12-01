import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/category_picker.dart';
import '../widgets/common.dart';

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('CATEGORÍAS'),
            bottom: TabBar(
              indicatorColor: AppColors.sobrePrimario,
              labelColor: AppColors.sobrePrimario,
              unselectedLabelColor: AppColors.sobrePrimario.withValues(alpha: 0.6),
              dividerColor: Colors.transparent,
              labelStyle: const TextStyle(fontFamily: appFont, fontWeight: FontWeight.w700),
              tabs: const [Tab(text: 'Ingresos'), Tab(text: 'Gastos')],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppColors.accion,
            foregroundColor: AppColors.sobreAccion,
            icon: const Icon(Icons.add),
            label: const Text('Nueva'),
            onPressed: () {
              final i = DefaultTabController.of(context).index;
              showCategoryEditor(context, type: i == 0 ? TxType.ingreso : TxType.gasto);
            },
          ),
          body: const TabBarView(
            children: [_List(type: TxType.ingreso), _List(type: TxType.gasto)],
          ),
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.type});
  final TxType type;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cats = s.categoriesOf(type);
    if (cats.isEmpty) {
      return const EmptyState(icon: Icons.category_outlined, text: 'No hay categorías');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
      itemCount: cats.length,
      itemBuilder: (_, i) {
        final c = cats[i];
        final uses = s.usageOf(c);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Material(
            color: AppColors.superficie,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: CategoryIcon(c),
              title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(uses == 1 ? '1 movimiento' : '$uses movimientos',
                  style: TextStyle(fontSize: 12, color: AppColors.tenue)),
              onTap: () => showCategoryEditor(context, type: type, editing: c),
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: AppColors.tenue),
                tooltip: 'Eliminar',
                onPressed: () => _delete(context, c, uses),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _delete(BuildContext context, Category c, int uses) async {
    final s = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar "${c.name}"?'),
        content: Text(uses == 0
            ? 'La categoría no tiene movimientos.'
            : 'Los $uses movimientos de esta categoría quedarán como "Sin categoría".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Eliminar', style: TextStyle(color: AppColors.peligro)),
          ),
        ],
      ),
    );
    if (ok == true) await s.deleteCategory(c);
  }
}
