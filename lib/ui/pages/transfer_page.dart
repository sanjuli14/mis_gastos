import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';

Future<void> openTransfer(BuildContext context, {Account? from}) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TransferPage(from: from)),
    );

/// Pasar dinero de una cuenta a otra (no cuenta como ingreso ni gasto).
class TransferPage extends StatefulWidget {
  const TransferPage({super.key, this.from});
  final Account? from;

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  final _sent = TextEditingController();
  final _received = TextEditingController();
  final _note = TextEditingController();
  int? _fromId;
  int? _toId;
  DateTime _date = DateTime.now();
  bool _receivedTouched = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final accounts = context.read<AppState>().accounts;
    _fromId = widget.from?.id ?? (accounts.isEmpty ? null : accounts.first.id);
    final others = accounts.where((a) => a.id != _fromId);
    _toId = others.isEmpty ? null : others.first.id;
  }

  @override
  void dispose() {
    _sent.dispose();
    _received.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final from = s.accountById(_fromId);
    final to = s.accountById(_toId);
    final sameCurrency = from != null && to != null && from.currency == to.currency;
    final sent = parseAmountInput(_sent.text);
    final received = sameCurrency ? sent : parseAmountInput(_received.text);
    final valid = from != null && to != null && from.id != to.id && sent > 0 && received > 0;
    final label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);

    return Scaffold(
      appBar: const CurvedAppBar(title: 'Transferir'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text('Desde', style: label),
          const SizedBox(height: 8),
          AccountPicker(
            allowCreate: false,
            center: false,
            selected: _fromId,
            onSelected: (a) => setState(() {
              _fromId = a.id;
              if (_toId == a.id) _toId = null;
            }),
          ),
          const SizedBox(height: 16),
          Text('Hacia', style: label),
          const SizedBox(height: 8),
          AccountPicker(
            allowCreate: false,
            center: false,
            accounts: s.accounts.where((a) => a.id != _fromId).toList(),
            selected: _toId,
            onSelected: (a) => setState(() => _toId = a.id),
          ),
          const SizedBox(height: 16),
          Text(sameCurrency || to == null ? 'Monto' : 'Sale de ${from?.name ?? 'la cuenta'}', style: label),
          const SizedBox(height: 8),
          AmountField(
            controller: _sent,
            currency: from?.currency ?? Currency.cup,
            onChanged: (_) => setState(() {}),
          ),
          if (from != null && to != null && !sameCurrency) ...[
            const SizedBox(height: 16),
            Text('Llega a ${to.name}', style: label),
            const SizedBox(height: 8),
            AmountField(
              controller: _received,
              currency: to.currency,
              onChanged: (_) => setState(() => _receivedTouched = true),
            ),
            if (sent > 0 && received > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Cambio: 1 ${from.currency.short} = ${formatAmount((received * 100 / sent).round())} ${to.currency.short}',
                  style: TextStyle(fontSize: 12, color: AppColors.tenue),
                ),
              )
            else if (!_receivedTouched)
              Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Son monedas distintas: escribe cuánto llega en la otra moneda.',
                    style: TextStyle(fontSize: 12, color: AppColors.tenue)),
              ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Nota (opcional)', counterText: ''),
          ),
          const SizedBox(height: 10),
          Material(
            color: AppColors.gris,
            borderRadius: BorderRadius.circular(10),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              title: const Text('Fecha'),
              trailing: Text(formatShortDate(_date), style: TextStyle(color: AppColors.tenue)),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 26),
          Center(
            child: FilledButton(
              onPressed: !valid || _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      final nav = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      await s.addTransfer(Transfer(
                        fromAccountId: from.id!,
                        toAccountId: to.id!,
                        amountFrom: sent,
                        amountTo: received,
                        date: DateTime(_date.year, _date.month, _date.day, 12),
                        note: _note.text.trim(),
                        createdAt: DateTime.now(),
                      ));
                      if (context.mounted) savedFeedback(context);
                      nav.pop();
                      messenger.showSnackBar(const SnackBar(content: Text('Transferencia hecha')));
                    },
              child: const Text('Transferir'),
            ),
          ),
        ],
      ),
    );
  }
}

