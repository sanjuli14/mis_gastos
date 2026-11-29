import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import 'pages/charts_page.dart';
import 'pages/home_page.dart';
import 'pages/movement_form_page.dart';
import 'pages/type_page.dart';

/// Estructura principal: 4 pestañas + botón central "+".
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onSeeType: (t) => _go(t == TxType.ingreso ? 1 : 2)),
      const TypePage(type: TxType.ingreso),
      const TypePage(type: TxType.gasto),
      const ChartsPage(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        heroTag: 'add',
        onPressed: () => showAddSheet(context),
        backgroundColor: AppColors.accion,
        foregroundColor: AppColors.sobreAccion,
        shape: const CircleBorder(),
        elevation: 6,
        tooltip: 'Añadir movimiento',
        child: const Icon(Icons.add_rounded, size: 34),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: AppColors.carbon.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, -4))],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
          children: [
            _NavItem(icon: Icons.home_outlined, active: Icons.home_rounded, label: 'Inicio', selected: _index == 0, onTap: () => _go(0)),
            _NavItem(icon: Icons.account_balance_wallet_outlined, active: Icons.account_balance_wallet_rounded, label: 'Ingresos', selected: _index == 1, onTap: () => _go(1)),
            const SizedBox(width: 72),
            _NavItem(icon: Icons.payments_outlined, active: Icons.payments_rounded, label: 'Gastos', selected: _index == 2, onTap: () => _go(2)),
            _NavItem(icon: Icons.insert_chart_outlined_rounded, active: Icons.insert_chart_rounded, label: 'Gráficos', selected: _index == 3, onTap: () => _go(3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.active,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData active;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.carbon : AppColors.tenue.withValues(alpha: 0.75);
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? active : icon, color: color, size: 24),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: selected ? 16 : 0,
              height: 3,
              margin: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(color: AppColors.accion, borderRadius: BorderRadius.circular(2)),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja inferior "Añadir ingreso / Añadir gasto / Cancelar".
Future<void> showAddSheet(BuildContext context) async {
  final type = await showModalBottomSheet<TxType>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.borde, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 22),
            _SheetOption(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Añadir ingreso',
              color: AppColors.ingreso,
              onTap: () => Navigator.pop(ctx, TxType.ingreso),
            ),
            const SizedBox(height: 10),
            _SheetOption(
              icon: Icons.payments_outlined,
              label: 'Añadir gasto',
              color: AppColors.gasto,
              onTap: () => Navigator.pop(ctx, TxType.gasto),
            ),
            const SizedBox(height: 26),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(150, 40),
                foregroundColor: AppColors.tenue,
              ),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    ),
  );
  if (type != null && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MovementFormPage(type: type)),
    );
  }
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({required this.icon, required this.label, required this.color, required this.onTap});
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primario,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: const TextStyle(color: AppColors.sobrePrimario, fontWeight: FontWeight.w600, fontSize: 15)),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.sobrePrimario),
            ],
          ),
        ),
      ),
    );
  }
}
