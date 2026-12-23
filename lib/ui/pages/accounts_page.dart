import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';
import 'account_editor_page.dart';
import 'movement_detail.dart';
import 'transfer_page.dart';

void openAccount(BuildContext context, Account a) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AccountDetailPage(accountId: a.id!)),
    );

/// Tira horizontal "Mis cuentas" de la pantalla de Inicio.
class AccountsStrip extends StatelessWidget {
  const AccountsStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final accounts = s.accounts;
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          for (final a in accounts)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _AccountChip(account: a, balance: s.balanceOf(a)),
            ),
          _NewChip(
            icon: Icons.add_rounded,
            label: accounts.isEmpty ? 'Crear mi primera cuenta' : 'Nueva cuenta',
            onTap: () => openAccountEditor(context),
          ),
          if (accounts.length > 1)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: _NewChip(
                icon: Icons.swap_horiz_rounded,
                label: 'Transferir',
                onTap: () => openTransfer(context),
              ),
            ),
        ],
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({required this.account, required this.balance});
  final Account account;
  final int balance;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.superficie,
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openAccount(context, account),
        child: Container(
          width: 168,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: AppColors.carbon.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AccountIcon(account, size: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ],
              ),
              const Spacer(),
              Align(
                alignment: Alignment.centerLeft,
                child: AmountText(
                  balance,
                  size: 20,
                  currency: account.currency,
                  color: balance < 0 ? AppColors.gastoTexto : AppColors.carbon,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewChip extends StatelessWidget {
  const _NewChip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.realce(0.7),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: 124,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borde, width: 1.5),
            ),
            // Con la letra del sistema grande el contenido se reduce en vez de desbordarse.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 100,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: AppColors.accion),
                    const SizedBox(height: 6),
                    Text(label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.carbon)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Todas las cuentas, agrupadas por moneda con el total de cada una.
class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final currencies = [for (final c in Currency.values) if (s.accountsOf(c).isNotEmpty) c];
    return Scaffold(
      appBar: CurvedAppBar(
        title: 'Mis cuentas',
        actions: [
          if (s.accounts.length > 1)
            IconButton(
              tooltip: 'Transferir entre cuentas',
              icon: const Icon(Icons.swap_horiz_rounded),
              onPressed: () => openTransfer(context),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openAccountEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva cuenta'),
      ),
      body: s.accounts.isEmpty
          ? const EmptyState(
              icon: Icons.savings_outlined,
              text: 'Crea tus cuentas (efectivo, PayPal, banco…) con lo que tienes en cada una '
                  'y la app irá sumando lo que ahorras.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
              children: [
                for (final c in currencies) ...[
                  SectionTitle(
                    'Total ${c.label}',
                    trailing: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: AmountText(s.totalSaved(c), size: 18, currency: c),
                    ),
                  ),
                  for (final a in s.accountsOf(c)) _AccountRow(account: a, balance: s.balanceOf(a)),
                ],
              ],
            ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.account, required this.balance});
  final Account account;
  final int balance;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Material(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: AccountIcon(account),
            title: Text(account.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Saldo inicial ${money(context, account.initialCents, currency: account.currency)}',
                style: TextStyle(fontSize: 12, color: AppColors.tenue)),
            trailing: AmountText(
              balance,
              size: 18,
              currency: account.currency,
              color: balance < 0 ? AppColors.gastoTexto : AppColors.carbon,
            ),
            onTap: () => openAccount(context, account),
          ),
        ),
      );
}

/// Detalle de una cuenta: saldo, resumen e historial (movimientos y transferencias).
class AccountDetailPage extends StatelessWidget {
  const AccountDetailPage({super.key, required this.accountId});
  final int accountId;

  Future<void> _delete(BuildContext context, Account a) async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final n = s.movementsOf(a).length + s.transfersOf(a).length;
    final lists = s.shoppingLists.where((l) => l.accountId == a.id).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar "${a.name}"?'),
        content: Text([
          n == 0
              ? 'La cuenta no tiene movimientos.'
              : 'También se borrarán sus $n movimientos y transferencias. No se puede deshacer.',
          if (lists > 0) 'Sus listas de compras ($lists) también se borrarán.',
        ].join('\n')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Eliminar', style: TextStyle(color: AppColors.peligro)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.deleteAccount(a);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final a = s.accountById(accountId);
    if (a == null) return const Scaffold();
    final movements = s.movementsOf(a);
    final transfers = s.transfersOf(a);
    final inc = movements.where((m) => m.type == TxType.ingreso).fold<int>(0, (x, m) => x + m.amountCents);
    final exp = movements.where((m) => m.type == TxType.gasto).fold<int>(0, (x, m) => x + m.amountCents);
    final history = <(DateTime, Object)>[
      for (final m in movements) (m.date, m),
      for (final t in transfers) (t.date, t),
    ]..sort((x, y) => y.$1.compareTo(x.$1));

    return Scaffold(
      appBar: CurvedAppBar(
        title: a.name,
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => openAccountEditor(context, editing: a),
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context, a),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ChartCard(
              title: 'Saldo actual',
              subtitle: a.currency.label,
              child: Column(
                children: [
                  AmountText(s.balanceOf(a), size: 38, currency: a.currency, tapToHide: true),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Stat('Saldo inicial', money(context, a.initialCents, currency: a.currency), AppColors.carbon),
                      _Stat('Ingresos', money(context, inc, currency: a.currency), AppColors.ingresoTexto),
                      _Stat('Gastos', money(context, exp, currency: a.currency), AppColors.gastoTexto),
                    ],
                  ),
                  if (s.accounts.length > 1) ...[
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () => openTransfer(context, from: a),
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('Transferir a otra cuenta'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SectionTitle('Historial de la cuenta'),
          if (history.isEmpty)
            const EmptyState(icon: Icons.receipt_long_outlined, text: 'Esta cuenta aún no tiene movimientos')
          else
            for (final (_, item) in history)
              if (item is Movement)
                MovementTile(movement: item, onTap: () => showMovementDetail(context, item))
              else
                TransferTile(transfer: item as Transfer, account: a),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: AppColors.tenue)),
            FittedBox(child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color))),
          ],
        ),
      );
}

