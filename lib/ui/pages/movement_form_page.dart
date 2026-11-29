import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/category_picker.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import 'success_page.dart';

/// Añadir o editar un ingreso/gasto.
class MovementFormPage extends StatefulWidget {
  const MovementFormPage({super.key, required this.type, this.editing, this.fixed = false});
  final TxType type;
  final Movement? editing;

  /// Alta de un gasto fijo: viene con "Repetir: cada mes".
  final bool fixed;

  @override
  State<MovementFormPage> createState() => _MovementFormPageState();
}

class _MovementFormPageState extends State<MovementFormPage> {
  late String _amount;
  late final TextEditingController _label;
  final _labelFocus = FocusNode();
  int? _categoryId;
  late Currency _currency;
  late DateTime _date;
  Repeat _repeat = Repeat.never;
  DateTime? _repeatEnd;
  bool _keypad = true;
  bool _saving = false;

  bool get _isEdit => widget.editing != null;
  bool get _isOccurrence => widget.editing?.parentId != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _amount = e == null ? '' : amountToInput(e.amountCents);
    _label = TextEditingController(text: e?.label ?? '');
    _categoryId = e?.categoryId;
    _currency = e?.currency ?? context.read<AppState>().viewCurrency;
    final n = DateTime.now();
    _date = e?.date ?? DateTime(n.year, n.month, n.day);
    _repeat = e?.repeat ?? (widget.fixed ? Repeat.monthly : Repeat.never);
    _repeatEnd = e?.repeatEnd;
    _keypad = e == null;
    _labelFocus.addListener(() {
      if (_labelFocus.hasFocus && _keypad) setState(() => _keypad = false);
    });
  }

  @override
  void dispose() {
    _label.dispose();
    _labelFocus.dispose();
    super.dispose();
  }

  void _onKey(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (_amount.isNotEmpty) _amount = _amount.substring(0, _amount.length - 1);
        return;
      }
      if (k == ',') {
        if (!_amount.contains(',')) _amount = _amount.isEmpty ? '0,' : '$_amount,';
        return;
      }
      if (_amount.contains(',') && _amount.split(',')[1].length >= 2) return;
      if (!_amount.contains(',') && _amount.replaceAll(',', '').length >= 10) return;
      if (_amount == '0') {
        _amount = k;
      } else {
        _amount += k;
      }
    });
  }

  String get _displayAmount {
    if (_amount.isEmpty) return '0';
    final parts = _amount.split(',');
    final entero = formatAmount((int.tryParse(parts[0]) ?? 0) * 100, decimals: false);
    return parts.length > 1 ? '$entero,${parts[1]}' : entero;
  }

  void _showKeypad() {
    _labelFocus.unfocus();
    setState(() => _keypad = true);
  }

  Future<void> _pickCategory() async {
    _labelFocus.unfocus();
    final c = await showCategoryPicker(context, widget.type, selectedId: _categoryId);
    if (c != null) setState(() => _categoryId = c.id);
  }

  Future<void> _pickDate() async {
    _labelFocus.unfocus();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickRepeat() async {
    _labelFocus.unfocus();
    final r = await showModalBottomSheet<Repeat>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Repetir', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            RadioGroup<Repeat>(
              groupValue: _repeat,
              onChanged: (v) => Navigator.pop(ctx, v),
              child: Column(
                children: [
                  for (final r in Repeat.values)
                    RadioListTile<Repeat>(
                      value: r,
                      title: Text(r.label),
                      activeColor: AppColors.accion,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (r != null) setState(() => _repeat = r);
  }

  Future<void> _pickRepeatEnd() async {
    _labelFocus.unfocus();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.all_inclusive),
              title: const Text('Nunca'),
              onTap: () => Navigator.pop(ctx, 'never'),
            ),
            ListTile(
              leading: const Icon(Icons.event),
              title: const Text('En una fecha'),
              onTap: () => Navigator.pop(ctx, 'date'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'never') {
      setState(() => _repeatEnd = null);
      return;
    }
    final d = await showDatePicker(
      context: context,
      initialDate: _repeatEnd ?? _date.add(const Duration(days: 30)),
      firstDate: _date,
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _repeatEnd = d);
  }

  Future<void> _save() async {
    final cents = parseAmountInput(_amount);
    final messenger = ScaffoldMessenger.of(context);
    if (cents <= 0) {
      messenger.showSnackBar(const SnackBar(content: Text('Ingresa un monto mayor a cero')));
      _showKeypad();
      return;
    }
    if (_categoryId == null) {
      // Abre el selector y, si se elige una, guarda sin volver a tocar el botón.
      await _pickCategory();
      if (!mounted || _categoryId == null) return;
    }
    setState(() => _saving = true);
    final state = context.read<AppState>();
    final repeatChanged = _isEdit &&
        (widget.editing!.repeat != _repeat || widget.editing!.date != _date);

    final m = Movement(
      id: widget.editing?.id,
      type: widget.type,
      amountCents: cents,
      currency: _currency,
      categoryId: _categoryId,
      label: _label.text.trim(),
      note: widget.editing?.note ?? '',
      date: _date,
      createdAt: widget.editing?.createdAt ?? DateTime.now(),
      repeat: _isOccurrence ? Repeat.never : _repeat,
      repeatEnd: _repeat == Repeat.never ? null : _repeatEnd,
      parentId: widget.editing?.parentId,
      // Si cambia la regla, la serie continúa desde la última ocurrencia ya creada.
      lastGenerated: repeatChanged ? (widget.editing!.lastGenerated ?? _date) : widget.editing?.lastGenerated,
    );

    if (_isEdit) {
      await state.updateMovement(m);
      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Cambios guardados')));
    } else {
      final saved = await state.addMovement(m);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (_, a, _) => FadeTransition(opacity: a, child: SuccessPage(movement: saved)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cat = state.categoryById(_categoryId);
    final title = _isEdit
        ? 'Editar ${widget.type.label.toLowerCase()}'
        : widget.fixed
            ? 'Añadir gasto fijo'
            : 'Añadir ${widget.type.label.toLowerCase()}';
    const accent = AppColors.accion;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: CurvedAppBar(title: title),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
              children: [
                _RowTile(
                  icon: cat?.iconData ?? Icons.grid_view_rounded,
                  iconColor: cat?.colorValue,
                  label: cat?.name ?? 'Elegir categoría',
                  strong: cat != null,
                  onTap: _pickCategory,
                ),
                const SizedBox(height: 30),
                const Center(child: Text('Ingresa el monto', style: TextStyle(color: AppColors.tenue, fontSize: 13))),
                GestureDetector(
                  onTap: _showKeypad,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: _keypad ? AppColors.accion : AppColors.borde, width: _keypad ? 2 : 1),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _displayAmount,
                            style: TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w700,
                              color: _amount.isEmpty ? AppColors.borde : AppColors.carbon,
                            ),
                          ),
                          if (_keypad) _Caret(color: accent),
                          Padding(
                            padding: const EdgeInsets.only(left: 10, bottom: 10),
                            child: Text(_currency.short,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.accion)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _CurrencyPicker(value: _currency, onChanged: (c) => setState(() => _currency = c)),
                const SizedBox(height: 26),
                const Center(child: Text('Añade una etiqueta', style: TextStyle(color: AppColors.tenue, fontSize: 13))),
                TextField(
                  controller: _label,
                  focusNode: _labelFocus,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 40,
                  onTap: () => setState(() => _keypad = false),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: AppColors.grafito),
                  decoration: const InputDecoration(
                    hintText: 'Ej. Freelance, Mercado…',
                    hintStyle: TextStyle(color: AppColors.borde, fontWeight: FontWeight.w500),
                    counterText: '',
                    filled: false,
                    border: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.borde)),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.borde)),
                  ),
                ),
                const SizedBox(height: 26),
                Container(
                  decoration: BoxDecoration(color: AppColors.gris, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    children: [
                      _OptionRow(label: 'Fecha', value: formatShortDate(_date), onTap: _pickDate),
                      if (!_isOccurrence) ...[
                        const Divider(indent: 14, endIndent: 14),
                        _OptionRow(label: 'Repetir', value: _repeat.label, onTap: _pickRepeat),
                        if (_repeat != Repeat.never) ...[
                          const Divider(indent: 14, endIndent: 14),
                          _OptionRow(
                            label: 'Fin de repetición',
                            value: _repeatEnd == null ? 'Nunca' : formatShortDate(_repeatEnd!),
                            onTap: _pickRepeatEnd,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                if (_isOccurrence)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Este movimiento forma parte de una serie repetitiva. Los cambios solo afectan a este.',
                      style: TextStyle(fontSize: 12, color: AppColors.tenue),
                    ),
                  ),
                const SizedBox(height: 28),
                Center(
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_isEdit ? 'Guardar cambios' : title),
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _keypad
                ? NumericKeypad(
                    onKey: _onKey,
                    onLongDelete: () => setState(() => _amount = ''),
                    onDone: () => setState(() => _keypad = false),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _Caret extends StatefulWidget {
  const _Caret({required this.color});
  final Color color;

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 550))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _c,
        child: Container(width: 3, height: 46, margin: const EdgeInsets.only(left: 3, top: 6), color: widget.color),
      );
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.icon, required this.label, required this.onTap, this.iconColor, this.strong = false});
  final IconData icon;
  final Color? iconColor;
  final String label;
  final bool strong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.gris,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Icon(icon, color: iconColor ?? AppColors.accion, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                      fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
                      color: strong ? AppColors.carbon : AppColors.tenue,
                    )),
              ),
              const Icon(Icons.chevron_right, color: AppColors.tenue),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.label, required this.value, required this.onTap});
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500))),
            Text(value, style: const TextStyle(color: AppColors.tenue)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.tenue, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Elección de la moneda del movimiento.
class _CurrencyPicker extends StatelessWidget {
  const _CurrencyPicker({required this.value, required this.onChanged});
  final Currency value;
  final ValueChanged<Currency> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in Currency.values)
          ChoiceChip(
            label: Text(c.label),
            selected: c == value,
            onSelected: (_) => onChanged(c),
            selectedColor: AppColors.accion,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: c == value ? Colors.white : AppColors.carbon,
            ),
          ),
      ],
    );
  }
}
