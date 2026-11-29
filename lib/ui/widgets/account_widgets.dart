import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../pages/account_editor_page.dart';
import 'common.dart';

/// Icono de la cuenta sobre un fondo de su color.
class AccountIcon extends StatelessWidget {
  const AccountIcon(this.account, {super.key, this.size = 40});
  final Account account;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: account.colorValue.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Icon(account.iconData, color: account.colorValue, size: size * 0.52),
      );
}


/// "PayPal · USD", o solo el nombre si ya dice la moneda ("Efectivo USD").
String accountLabel(Account a) {
  final short = a.currency.short.replaceAll('.', '').toUpperCase();
  return a.name.toUpperCase().contains(short) ? a.name : '${a.name} · ${a.currency.short}';
}

/// Selector de cuenta en píldoras (nombre · moneda). Con [allowCreate] añade
/// "Nueva" para crear una cuenta desde ahí mismo y dejarla elegida.
class AccountPicker extends StatelessWidget {
  const AccountPicker({
    super.key,
    required this.selected,
    required this.onSelected,
    this.accounts,
    this.allowCreate = true,
    this.center = true,
  });

  final int? selected;
  final ValueChanged<Account> onSelected;

  /// Cuentas a mostrar; por defecto, todas.
  final List<Account>? accounts;
  final bool allowCreate;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = accounts ?? s.accounts;
    return Wrap(
      alignment: center ? WrapAlignment.center : WrapAlignment.start,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in list)
          ChoiceChip(
            avatar: Icon(a.iconData, size: 16, color: a.id == selected ? Colors.white : a.colorValue),
            label: Text(accountLabel(a)),
            selected: a.id == selected,
            onSelected: (_) => onSelected(a),
            selectedColor: AppColors.accion,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              color: a.id == selected ? Colors.white : AppColors.carbon,
            ),
          ),
        if (allowCreate)
          ActionChip(
            avatar: const Icon(Icons.add_rounded, size: 16, color: AppColors.accion),
            label: Text(s.accounts.isEmpty ? 'Crear una cuenta' : 'Nueva'),
            onPressed: () async {
              final a = await openAccountEditor(context);
              if (a != null) onSelected(a);
            },
          ),
      ],
    );
  }
}

/// Campo de monto con coma decimal ("1234,50"). Acepta montos pegados
/// con separador de miles ("1.234,50", "1,234.50").
class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.controller, required this.currency, this.onChanged});
  final TextEditingController controller;
  final Currency currency;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          // Acepta punto o coma; siempre se guarda con coma y hasta 2 decimales.
          TextInputFormatter.withFunction((old, value) {
            final t = normalizeAmountInput(value.text);
            if (t == null) return old;
            return value.copyWith(text: t, selection: TextSelection.collapsed(offset: t.length));
          }),
        ],
        onChanged: onChanged,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          hintText: '0,00',
          suffixText: currency.short,
          suffixStyle: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accion),
        ),
      );
}


/// Fila de una transferencia vista desde [account] (sale o entra).
class TransferTile extends StatelessWidget {
  const TransferTile({super.key, required this.transfer, required this.account});
  final Transfer transfer;
  final Account account;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final outgoing = transfer.fromAccountId == account.id;
    final other = s.accountById(outgoing ? transfer.toAccountId : transfer.fromAccountId);
    final cents = outgoing ? -transfer.amountFrom : transfer.amountTo;
    final title = outgoing ? 'A ${other?.name ?? 'otra cuenta'}' : 'De ${other?.name ?? 'otra cuenta'}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => showTransferDetail(context, transfer),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            child: Row(
              children: [
                const Icon(Icons.swap_horiz_rounded, size: 18, color: AppColors.morado),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      Text(
                        [
                          formatShortDate(transfer.date),
                          'Transferencia',
                          if (transfer.note.isNotEmpty) transfer.note,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppColors.tenue),
                      ),
                    ],
                  ),
                ),
                Text(
                  money(context, cents, sign: true, currency: account.currency),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.morado),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// Hoja con el detalle de una transferencia y la opción de eliminarla.
Future<void> showTransferDetail(BuildContext context, Transfer t) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final s = ctx.watch<AppState>();
      final from = s.accountById(t.fromAccountId);
      final to = s.accountById(t.toAccountId);
      Widget row(String k, String v) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Text(k, style: const TextStyle(color: AppColors.tenue)),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: AppColors.morado.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: const Icon(Icons.swap_horiz_rounded, color: AppColors.morado, size: 28),
              ),
              const SizedBox(height: 10),
              const Text('Transferencia', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              row('Desde', from?.name ?? 'Cuenta eliminada'),
              row('Sale', money(ctx, t.amountFrom, currency: from?.currency)),
              row('Hacia', to?.name ?? 'Cuenta eliminada'),
              row('Llega', money(ctx, t.amountTo, currency: to?.currency)),
              row('Fecha', formatDate(t.date)),
              if (t.note.isNotEmpty) row('Nota', t.note),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Eliminar transferencia'),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.peligro, minimumSize: const Size(0, 48)),
                  onPressed: () async {
                    final nav = Navigator.of(ctx);
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (d) => AlertDialog(
                        title: const Text('¿Eliminar la transferencia?'),
                        content: const Text('El saldo de las dos cuentas vuelve a como estaba.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
                          TextButton(
                            onPressed: () => Navigator.pop(d, true),
                            child: const Text('Eliminar', style: TextStyle(color: AppColors.peligro)),
                          ),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    await s.deleteTransfer(t);
                    nav.pop();
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
