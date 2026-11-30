import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';

Future<void> openLoans(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => const LoansPage()));

Future<void> openLoanEditor(BuildContext context, {Loan? editing, LoanKind kind = LoanKind.meDeben}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => LoanEditorPage(editing: editing, kind: kind)));

/// Monto "real" (sin modo privado) para el mensaje que se envía.
String _plainMoney(int cents, Currency c) => '${formatAmount(cents)} ${c.short}';

/// Texto del recordatorio para mandar por WhatsApp.
String loanReminderText(Loan l) {
  final name = l.person.split(' ').first;
  final when = formatDate(l.date);
  final paid = l.paidCents > 0 ? ' (ya me devolviste ${_plainMoney(l.paidCents, l.currency)})' : '';
  if (l.kind == LoanKind.debo) {
    return 'Hola $name 👋 No me he olvidado de los ${_plainMoney(l.pendingCents, l.currency)} '
        'que me prestaste el $when. Te los devuelvo pronto. ¡Gracias!';
  }
  final due = l.dueDate == null ? '' : ' Quedamos para el ${formatDate(l.dueDate!)}.';
  return 'Hola $name 👋 Te escribo para recordarte los ${_plainMoney(l.pendingCents, l.currency)} '
      'pendientes de lo que te presté el $when$paid.$due ¡Gracias!';
}

/// Número para wa.me: solo dígitos; los de 8 cifras se toman como cubanos (+53).
String? whatsappNumber(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return null;
  if (digits.length == 8) return '53$digits';
  return digits;
}

Future<void> sendLoanReminder(BuildContext context, Loan l) async {
  final messenger = ScaffoldMessenger.of(context);
  final text = loanReminderText(l);
  final number = whatsappNumber(l.phone);
  final uri = Uri.parse('https://wa.me/${number ?? ''}?text=${Uri.encodeComponent(text)}');
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(
      const SnackBar(content: Text('No se pudo abrir WhatsApp. El mensaje quedó copiado para pegarlo.')),
    );
  }
}

/// Lista de préstamos y fiados: lo que te deben y lo que debes.
class LoansPage extends StatelessWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = s.viewCurrency;
    final pending = s.loans.where((l) => !l.settled).toList();
    final settled = s.loans.where((l) => l.settled).toList();
    List<Loan> of(LoanKind k) => pending.where((l) => l.kind == k).toList();

    return Scaffold(
      appBar: const CurvedAppBar(title: 'Préstamos y fiados'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _askKind(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 100),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: CurrencySwitcher(onHeader: false),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                _Summary(label: 'Te deben', cents: s.loansPending(LoanKind.meDeben, c), color: AppColors.ingresoTexto),
                const SizedBox(width: 10),
                _Summary(label: 'Debes', cents: s.loansPending(LoanKind.debo, c), color: AppColors.gastoTexto),
              ],
            ),
          ),
          if (s.loans.isEmpty)
            const EmptyState(
              icon: Icons.handshake_outlined,
              text: 'Anota lo que prestas o fías y lo que te prestan.\n'
                  'Desde aquí mandas el recordatorio por WhatsApp con un toque.',
            ),
          for (final k in LoanKind.values)
            if (of(k).isNotEmpty) ...[
              SectionTitle(k == LoanKind.meDeben ? 'Me deben' : 'Debo'),
              for (final l in of(k)) _LoanTile(loan: l),
            ],
          if (settled.isNotEmpty) ...[
            const SectionTitle('Saldados'),
            for (final l in settled) _LoanTile(loan: l),
          ],
        ],
      ),
    );
  }

  Future<void> _askKind(BuildContext context) async {
    final kind = await showModalBottomSheet<LoanKind>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.call_made_rounded, color: AppColors.ingresoTexto),
              title: const Text('Presté o fié'),
              subtitle: const Text('Alguien me debe'),
              onTap: () => Navigator.pop(ctx, LoanKind.meDeben),
            ),
            ListTile(
              leading: Icon(Icons.call_received_rounded, color: AppColors.gastoTexto),
              title: const Text('Me prestaron'),
              subtitle: const Text('Yo debo'),
              onTap: () => Navigator.pop(ctx, LoanKind.debo),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (kind != null && context.mounted) await openLoanEditor(context, kind: kind);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.cents, required this.color});
  final String label;
  final int cents;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          decoration: BoxDecoration(color: AppColors.superficie, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: AppColors.tenue)),
              const SizedBox(height: 4),
              AmountText(cents, size: 20, color: color),
            ],
          ),
        ),
      );
}

class _LoanTile extends StatelessWidget {
  const _LoanTile({required this.loan});
  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final l = loan;
    final now = context.read<AppState>().now;
    final overdue = !l.settled && l.dueDate != null && l.dueDate!.isBefore(DateTime(now.year, now.month, now.day));
    final color = l.kind == LoanKind.meDeben ? AppColors.ingresoTexto : AppColors.gastoTexto;
    final sub = [
      formatShortDate(l.date),
      if (l.paidCents > 0 && !l.settled) 'abonado ${money(context, l.paidCents, currency: l.currency)}',
      if (l.dueDate != null && !l.settled) '${overdue ? 'venció' : 'vence'} ${formatShortDate(l.dueDate!)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text(
              l.person.isEmpty ? '?' : l.person.characters.first.toUpperCase(),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          title: Text(l.person, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub,
              style: TextStyle(fontSize: 12, color: overdue ? AppColors.peligro : AppColors.tenue)),
          trailing: l.settled
              ? Icon(Icons.check_circle_rounded, color: AppColors.tenue)
              : AmountText(l.pendingCents, size: 17, color: color, currency: l.currency),
          onTap: () => _showLoan(context, l),
        ),
      ),
    );
  }
}

Future<void> _showLoan(BuildContext context, Loan l) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => _LoanSheet(loanId: l.id!),
    );

class _LoanSheet extends StatelessWidget {
  const _LoanSheet({required this.loanId});
  final int loanId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final l = s.loans.where((x) => x.id == loanId).firstOrNull;
    if (l == null) return const SizedBox(height: 80);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(k, style: TextStyle(color: AppColors.tenue))),
              Flexible(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.person, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text(l.kind == LoanKind.meDeben ? 'Te debe' : 'Le debes',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.tenue)),
            const SizedBox(height: 6),
            Center(
              child: AmountText(l.pendingCents,
                  size: 34,
                  currency: l.currency,
                  color: l.kind == LoanKind.meDeben ? AppColors.ingresoTexto : AppColors.gastoTexto),
            ),
            const SizedBox(height: 12),
            row('Total', money(context, l.amountCents, currency: l.currency)),
            if (l.paidCents > 0) row('Devuelto', money(context, l.paidCents, currency: l.currency)),
            row('Fecha', formatDate(l.date)),
            if (l.dueDate != null) row('Para el', formatDate(l.dueDate!)),
            if (l.phone.isNotEmpty) row('Teléfono', l.phone),
            if (l.note.isNotEmpty) row('Nota', l.note),
            const SizedBox(height: 16),
            if (!l.settled) ...[
              FilledButton.icon(
                onPressed: () => sendLoanReminder(context, l),
                icon: const Icon(Icons.chat_rounded),
                label: Text(l.kind == LoanKind.meDeben ? 'Recordar por WhatsApp' : 'Escribirle por WhatsApp'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _payment(context, l),
                      child: const Text('Registrar abono'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        savedFeedback(context);
                        s.addLoanPayment(l, l.pendingCents);
                      },
                      child: const Text('Saldado'),
                    ),
                  ),
                ],
              ),
            ] else
              OutlinedButton(
                onPressed: () => s.saveLoan(l.copyWith(paidCents: 0)),
                child: const Text('Marcar como pendiente'),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      openLoanEditor(context, editing: l);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: AppColors.peligro),
                    onPressed: () => _delete(context, l),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Eliminar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _payment(BuildContext context, Loan l) async {
    final s = context.read<AppState>();
    final cents = await showDialog<int>(context: context, builder: (_) => _PaymentDialog(loan: l));
    if (cents != null && cents > 0) {
      if (context.mounted) savedFeedback(context);
      await s.addLoanPayment(l, cents);
    }
  }

  Future<void> _delete(BuildContext context, Loan l) async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar el préstamo de ${l.person}?'),
        content: const Text('No se puede deshacer.'),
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
      nav.pop();
      await s.deleteLoan(l);
    }
  }
}

/// Pide el monto de un abono. El campo vive en su propio estado para que el
/// controlador se libere cuando el diálogo termina de cerrarse.
class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.loan});
  final Loan loan;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.loan;
    return AlertDialog(
      title: const Text('Registrar abono'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pendiente: ${money(context, l.pendingCents, currency: l.currency)}',
              style: TextStyle(color: AppColors.tenue)),
          const SizedBox(height: 10),
          AmountField(controller: _ctrl, currency: l.currency),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, parseAmountInput(_ctrl.text)), child: const Text('Guardar')),
      ],
    );
  }
}

/// Alta o edición de un préstamo.
class LoanEditorPage extends StatefulWidget {
  const LoanEditorPage({super.key, this.editing, this.kind = LoanKind.meDeben});
  final Loan? editing;
  final LoanKind kind;

  @override
  State<LoanEditorPage> createState() => _LoanEditorPageState();
}

class _LoanEditorPageState extends State<LoanEditorPage> {
  late final _person = TextEditingController(text: widget.editing?.person ?? '');
  late final _phone = TextEditingController(text: widget.editing?.phone ?? '');
  late final _amount = TextEditingController(
      text: widget.editing == null ? '' : amountToInput(widget.editing!.amountCents));
  late final _note = TextEditingController(text: widget.editing?.note ?? '');
  late LoanKind _kind = widget.editing?.kind ?? widget.kind;
  late Currency _currency = widget.editing?.currency ?? context.read<AppState>().viewCurrency;
  late DateTime _date = widget.editing?.date ?? DateTime.now();
  late DateTime? _due = widget.editing?.dueDate;
  bool _saving = false;

  @override
  void dispose() {
    _person.dispose();
    _phone.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _valid => _person.text.trim().isNotEmpty && parseAmountInput(_amount.text) > 0;

  Future<void> _save() async {
    setState(() => _saving = true);
    final e = widget.editing;
    final amount = parseAmountInput(_amount.text);
    await context.read<AppState>().saveLoan(Loan(
          id: e?.id,
          kind: _kind,
          person: _person.text.trim(),
          phone: _phone.text.trim(),
          amountCents: amount,
          paidCents: (e?.paidCents ?? 0).clamp(0, amount),
          currency: _currency,
          date: _date,
          dueDate: _due,
          note: _note.text.trim(),
          createdAt: e?.createdAt ?? DateTime.now(),
        ));
    if (!mounted) return;
    savedFeedback(context);
    Navigator.pop(context);
  }

  Future<DateTime?> _pick(DateTime initial, DateTime first) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: DateTime(2100),
      );

  @override
  Widget build(BuildContext context) {
    final label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);
    return Scaffold(
      appBar: CurvedAppBar(title: widget.editing == null ? 'Nuevo préstamo' : 'Editar préstamo'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          SegmentedButton<LoanKind>(
            segments: const [
              ButtonSegment(value: LoanKind.meDeben, label: Text('Me deben'), icon: Icon(Icons.call_made_rounded)),
              ButtonSegment(value: LoanKind.debo, label: Text('Debo'), icon: Icon(Icons.call_received_rounded)),
            ],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() => _kind = v.first),
          ),
          const SizedBox(height: 18),
          Text(_kind == LoanKind.meDeben ? '¿Quién te debe?' : '¿A quién le debes?', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _person,
            autofocus: widget.editing == null,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Nombre', counterText: ''),
          ),
          const SizedBox(height: 16),
          Text('Teléfono (para WhatsApp, opcional)', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: 'Ej. 5 1234567'),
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
                  onSelected: (_) => setState(() => _currency = c),
                  selectedColor: AppColors.accion,
                  labelStyle: TextStyle(
                      fontWeight: FontWeight.w700, color: _currency == c ? AppColors.sobreAccion : AppColors.carbon),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Monto', style: label),
          const SizedBox(height: 8),
          AmountField(controller: _amount, currency: _currency, onChanged: (_) => setState(() {})),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _DateBox(
                  label: 'Fecha',
                  value: formatShortDate(_date),
                  onTap: () async {
                    final d = await _pick(_date, DateTime(2000));
                    if (d == null) return;
                    setState(() {
                      _date = d;
                      // La devolución no puede quedar antes del préstamo.
                      if (_due != null && _due!.isBefore(d)) _due = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DateBox(
                  label: 'Para cuándo',
                  value: _due == null ? 'Sin fecha' : formatShortDate(_due!),
                  onTap: () async {
                    final d = await _pick(_due ?? _date.add(const Duration(days: 7)), _date);
                    if (d != null) setState(() => _due = d);
                  },
                  onClear: _due == null ? null : () => setState(() => _due = null),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Nota (opcional)', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Ej. fiado de la bodega', counterText: ''),
          ),
          const SizedBox(height: 28),
          Center(
            child: FilledButton(
              onPressed: !_valid || _saving ? null : _save,
              child: const Text('Guardar'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.value, required this.onTap, this.onClear});
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.gris,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: TextStyle(fontSize: 11.5, color: AppColors.tenue)),
                      Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                if (onClear != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onClear,
                  )
                else
                  Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.tenue),
                  ),
              ],
            ),
          ),
        ),
      );
}
