import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';

Future<void> openShopping(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ShoppingPage()));

/// "Compras de enero · 3 de 8 · 1.250,00 CUP".
String shoppingSummary(BuildContext context, AppState s, ShoppingList l, {bool withName = true}) => [
      if (withName) l.name,
      if (l.items.isEmpty) 'Sin productos' else '${l.boughtCount} de ${l.items.length} comprados',
      if (l.spentCents > 0) money(context, l.spentCents, currency: s.accountById(l.accountId)?.currency),
    ].join(' · ');

/// "Compras de enero"; si ya hay lista de este mes, propone la del siguiente.
String suggestedListName(AppState s) {
  String of(DateTime d) => 'Compras de ${monthLong(d.year, d.month).split(' ').first.toLowerCase()}';
  final now = s.now;
  final current = of(now);
  return s.shoppingLists.any((l) => l.name == current) ? of(DateTime(now.year, now.month + 1)) : current;
}

/// Todas las listas de compras, de la más nueva a la más vieja.
class ShoppingPage extends StatelessWidget {
  const ShoppingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: const CurvedAppBar(title: 'Compras del mes'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva lista'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 100),
        children: [
          if (s.shoppingLists.isEmpty)
            const EmptyState(
              icon: Icons.shopping_cart_outlined,
              text: 'Crea una lista, elige la cuenta con la que pagas y anota los productos.\n'
                  'Al comprar pones el precio y se descuenta de esa cuenta.',
            ),
          for (final l in s.shoppingLists)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Material(
                color: AppColors.superficie,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.seleccion,
                    child: Icon(
                      l.items.isNotEmpty && l.boughtCount == l.items.length
                          ? Icons.check_rounded
                          : Icons.shopping_cart_outlined,
                      color: AppColors.accion,
                    ),
                  ),
                  title: Text(l.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${shoppingSummary(context, s, l, withName: false)}\n${s.accountById(l.accountId)?.name ?? ''}',
                    style: TextStyle(fontSize: 12, color: AppColors.tenue),
                  ),
                  trailing: Icon(Icons.chevron_right, color: AppColors.tenue),
                  onTap: () => _openList(context, l),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _openList(BuildContext context, ShoppingList l) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => ShoppingListPage(listId: l.id!)));

/// Crea, edita o repite una lista. Las nuevas se abren al guardarlas.
Future<void> _openEditor(BuildContext context, {ShoppingList? editing, ShoppingList? repeating}) async {
  final l = await Navigator.push<ShoppingList>(
    context,
    MaterialPageRoute(builder: (_) => ShoppingListEditorPage(editing: editing, repeating: repeating)),
  );
  if (l == null || editing != null || !context.mounted) return;
  if (repeating != null) {
    await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ShoppingListPage(listId: l.id!)));
  } else {
    await _openList(context, l);
  }
}

/// Una lista: productos pendientes y comprados, lo gastado y el saldo que queda.
class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key, required this.listId});
  final int listId;

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final _new = TextEditingController();
  final _newFocus = FocusNode();

  @override
  void dispose() {
    _new.dispose();
    _newFocus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = _new.text.trim();
    if (name.isEmpty) return;
    _new.clear();
    _newFocus.requestFocus(); // para seguir anotando sin tocar otra vez
    await context.read<AppState>().saveShoppingItem(ShoppingItem(listId: widget.listId, name: name));
  }

  Future<void> _edit(ShoppingItem i, Currency c) async {
    final s = context.read<AppState>();
    final result = await showDialog<ShoppingItem>(
      context: context,
      builder: (_) => _ItemDialog(item: i, currency: c),
    );
    if (result == null) return;
    if (mounted) savedFeedback(context);
    await s.saveShoppingItem(result);
  }

  Future<void> _deleteItem(ShoppingItem i) async {
    final s = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    await s.deleteShoppingItem(i);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('"${i.name}" eliminado'),
        action: SnackBarAction(label: 'Deshacer', onPressed: () => s.saveShoppingItem(i)),
      ));
  }

  Future<void> _deleteList(ShoppingList l) async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final hasExpense = l.movementId != null;
    final withExpense = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar "${l.name}"?'),
        content: Text(hasExpense
            ? 'Puedes borrar solo la lista y conservar el gasto, o borrar también el gasto '
                'para que el dinero vuelva a la cuenta.'
            : 'Se borrarán sus productos. No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          if (hasExpense)
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Lista y gasto', style: TextStyle(color: AppColors.peligro)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(hasExpense ? 'Solo la lista' : 'Eliminar', style: TextStyle(color: AppColors.peligro)),
          ),
        ],
      ),
    );
    if (withExpense == null) return;
    nav.pop();
    await s.deleteShoppingList(l, withExpense: withExpense);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final l = s.shoppingListById(widget.listId);
    final account = s.accountById(l?.accountId);
    if (l == null || account == null) return const Scaffold();
    final pending = l.items.where((i) => !i.bought).toList();
    final bought = l.items.where((i) => i.bought).toList();
    final balance = s.balanceOf(account);

    Widget tile(ShoppingItem i) => _ItemTile(
          key: ValueKey(i.id),
          item: i,
          currency: account.currency,
          onTap: () => _edit(i, account.currency),
          onToggle: () => i.bought ? s.saveShoppingItem(i.withPrice(null)) : _edit(i, account.currency),
          onDelete: () => _deleteItem(i),
        );

    return Scaffold(
      appBar: CurvedAppBar(
        title: l.name,
        actions: [
          IconButton(
            tooltip: 'Editar lista',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _openEditor(context, editing: l),
          ),
          IconButton(
            tooltip: 'Eliminar lista',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _deleteList(l),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ChartCard(
              title: 'Gastado',
              subtitle: l.items.isEmpty ? 'Sin productos' : '${bought.length} de ${l.items.length} comprados',
              child: Column(
                children: [
                  AmountText(l.spentCents, size: 36, currency: account.currency, color: AppColors.gastoTexto),
                  const SizedBox(height: 10),
                  Text(
                    'Quedan ${money(context, balance, currency: account.currency)} en ${account.name}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: balance < 0 ? AppColors.peligro : AppColors.tenue),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: TextField(
              controller: _new,
              focusNode: _newFocus,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onEditingComplete: _add,
              decoration: InputDecoration(
                hintText: 'Añadir producto',
                counterText: '',
                suffixIcon: IconButton(
                  tooltip: 'Añadir producto',
                  icon: Icon(Icons.add_rounded, color: AppColors.accion),
                  onPressed: _add,
                ),
              ),
            ),
          ),
          if (pending.isNotEmpty) ...[
            const SectionTitle('Por comprar'),
            for (final i in pending) tile(i),
          ],
          if (bought.isNotEmpty) ...[
            const SectionTitle('Comprado'),
            for (final i in bought) tile(i),
          ],
          if (l.items.isNotEmpty) ...[
            const SizedBox(height: 22),
            Center(
              child: OutlinedButton.icon(
                onPressed: () => _openEditor(context, repeating: l),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Repetir lista'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    super.key,
    required this.item,
    required this.currency,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });
  final ShoppingItem item;
  final Currency currency;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final i = item;
    final last = i.lastPriceCents;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 4, right: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: Checkbox(value: i.bought, activeColor: AppColors.accion, onChanged: (_) => onToggle()),
          title: Text(i.name, style: TextStyle(fontWeight: FontWeight.w600, color: i.bought ? AppColors.tenue : null)),
          subtitle: last == null
              ? null
              : Text('Antes: ${money(context, last, currency: currency)}',
                  style: TextStyle(fontSize: 12, color: AppColors.tenue)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i.bought)
                Text(money(context, i.priceCents!, currency: currency),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.gastoTexto)),
              IconButton(
                tooltip: 'Eliminar ${i.name}',
                icon: Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.tenue),
                onPressed: onDelete,
              ),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Nombre y precio de un producto. Sin precio queda pendiente.
class _ItemDialog extends StatefulWidget {
  const _ItemDialog({required this.item, required this.currency});
  final ShoppingItem item;
  final Currency currency;

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _price = TextEditingController(
      text: widget.item.priceCents == null ? '' : amountToInput(widget.item.priceCents!));

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final cents = parseAmountInput(_price.text);
    Navigator.pop(context, widget.item.renamed(_name.text.trim()).withPrice(cents == 0 ? null : cents));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('¿Cuánto costó?'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Producto', counterText: ''),
            ),
            const SizedBox(height: 10),
            AmountField(controller: _price, currency: widget.currency),
            const SizedBox(height: 8),
            Text('Sin precio queda por comprar.', style: TextStyle(fontSize: 12, color: AppColors.tenue)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _name.text.trim().isEmpty ? null : _save, child: const Text('Guardar')),
        ],
      );
}

/// Nombre y cuenta de una lista (nueva, editada o repetida de otra).
class ShoppingListEditorPage extends StatefulWidget {
  const ShoppingListEditorPage({super.key, this.editing, this.repeating});
  final ShoppingList? editing;
  final ShoppingList? repeating;

  @override
  State<ShoppingListEditorPage> createState() => _ShoppingListEditorPageState();
}

class _ShoppingListEditorPageState extends State<ShoppingListEditorPage> {
  late final _name = TextEditingController(text: widget.editing?.name ?? suggestedListName(context.read<AppState>()));
  late int? _accountId = (widget.editing ?? widget.repeating)?.accountId;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final s = context.read<AppState>();
    final e = widget.editing;
    final r = widget.repeating;
    final name = _name.text.trim();
    final saved = r != null
        ? await s.repeatShoppingList(r, name: name, accountId: _accountId!)
        : await s.saveShoppingList(
            ShoppingList(id: e?.id, name: name, accountId: _accountId!, createdAt: e?.createdAt ?? s.now));
    if (!mounted) return;
    savedFeedback(context);
    Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);
    final e = widget.editing;
    // Con precios puestos solo se puede pasar a otra cuenta de la misma moneda.
    final locked = e != null && e.items.any((i) => i.bought || i.lastPriceCents != null);
    final currency = s.accountById(e?.accountId)?.currency;
    return Scaffold(
      appBar: CurvedAppBar(
          title: e != null ? 'Editar lista' : (widget.repeating != null ? 'Repetir lista' : 'Nueva lista')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text('Nombre', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Ej. Compras de enero', counterText: ''),
          ),
          const SizedBox(height: 18),
          Text('¿De qué cuenta sale el dinero?', style: label),
          const SizedBox(height: 8),
          AccountPicker(
            selected: _accountId,
            onSelected: (a) => setState(() => _accountId = a.id),
            accounts: locked && currency != null ? s.accountsOf(currency) : null,
            allowCreate: !locked,
            center: false,
          ),
          if (locked) ...[
            const SizedBox(height: 8),
            Text('Ya hay precios puestos: solo puedes elegir cuentas de la misma moneda.',
                style: TextStyle(fontSize: 12, color: AppColors.tenue)),
          ],
          const SizedBox(height: 28),
          Center(
            child: FilledButton(
              onPressed: _saving || _name.text.trim().isEmpty || _accountId == null ? null : _save,
              child: const Text('Guardar'),
            ),
          ),
        ],
      ),
    );
  }
}
