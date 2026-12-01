import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';

/// Colores disponibles para las cuentas.
const _accountColors = [
  AppColors.billete,
  AppColors.terracota,
  AppColors.salmon,
  AppColors.anil,
  AppColors.morado,
  AppColors.naranja,
  AppColors.mostaza,
  AppColors.rojo,
  AppColors.lavanda,
  AppColors.granate,
  Color(0xFF3F3F3F),
];

Future<Account?> openAccountEditor(BuildContext context, {Account? editing, Currency? currency}) =>
    Navigator.push<Account>(
      context,
      MaterialPageRoute(builder: (_) => AccountEditorPage(editing: editing, initialCurrency: currency)),
    );

/// Alta o edición de una cuenta.
class AccountEditorPage extends StatefulWidget {
  const AccountEditorPage({super.key, this.editing, this.initialCurrency});
  final Account? editing;
  final Currency? initialCurrency;

  @override
  State<AccountEditorPage> createState() => _AccountEditorPageState();
}

class _AccountEditorPageState extends State<AccountEditorPage> {
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late final _initial = TextEditingController(
      text: widget.editing == null ? '' : amountToInput(widget.editing!.initialCents));
  late Currency _currency =
      widget.editing?.currency ?? widget.initialCurrency ?? context.read<AppState>().viewCurrency;
  late String _icon = widget.editing?.icon ?? 'efectivo';
  late int _color = widget.editing?.color ?? _accountColors.first.toARGB32();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _initial.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final s = context.read<AppState>();
    final e = widget.editing;
    final a = Account(
      id: e?.id,
      name: _name.text.trim(),
      currency: _currency,
      initialCents: parseAmountInput(_initial.text),
      icon: _icon,
      color: _color,
      createdAt: e?.createdAt ?? DateTime.now(),
    );
    final saved = await s.saveAccount(a);
    if (!mounted) return;
    savedFeedback(context);
    Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final e = widget.editing;
    // Con transferencias, cambiar la moneda alteraría montos ya convertidos.
    final currencyLocked = e != null && s.transfersOf(e).isNotEmpty;
    final label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);

    return Scaffold(
      appBar: CurvedAppBar(title: e == null ? 'Nueva cuenta' : 'Editar cuenta'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text('Nombre', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            autofocus: e == null,
            maxLength: 24,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Ej. Efectivo USD, PayPal…', counterText: ''),
          ),
          const SizedBox(height: 16),
          Text('Moneda', style: label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in Currency.values)
                ChoiceChip(
                  label: Text(c.label),
                  selected: _currency == c,
                  onSelected: currencyLocked ? null : (_) => setState(() => _currency = c),
                  selectedColor: AppColors.accion,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _currency == c ? AppColors.sobreAccion : AppColors.carbon),
                ),
            ],
          ),
          if (currencyLocked)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('La moneda no se puede cambiar porque la cuenta tiene transferencias.',
                  style: TextStyle(fontSize: 12, color: AppColors.tenue)),
            ),
          const SizedBox(height: 16),
          Text('¿Cuánto hay ahora en la cuenta? (saldo inicial)', style: label),
          const SizedBox(height: 8),
          AmountField(controller: _initial, currency: _currency),
          const SizedBox(height: 4),
          Text(
            'Lo que tenías antes de empezar a anotar. A partir de aquí la app suma ingresos y resta gastos.',
            style: TextStyle(fontSize: 12, color: AppColors.tenue),
          ),
          const SizedBox(height: 16),
          Text('Icono', style: label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in accountIcons.entries)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _icon = entry.key),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _icon == entry.key ? AppColors.seleccion : AppColors.gris,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _icon == entry.key ? AppColors.accion : Colors.transparent, width: 2),
                    ),
                    child: Icon(entry.value, color: AppColors.carbon),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Color', style: label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in _accountColors)
                GestureDetector(
                  onTap: () => setState(() => _color = c.toARGB32()),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(color: _color == c.toARGB32() ? AppColors.carbon : Colors.transparent, width: 3),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Center(
            child: FilledButton(
              onPressed: _name.text.trim().isEmpty || _saving ? null : _save,
              child: const Text('Guardar cuenta'),
            ),
          ),
        ],
      ),
    );
  }
}

