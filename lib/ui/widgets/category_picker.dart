import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'common.dart';

/// Hoja con la cuadrícula de categorías del tipo indicado.
Future<Category?> showCategoryPicker(BuildContext context, TxType type, {int? selectedId}) {
  return showModalBottomSheet<Category>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CategoryPickerSheet(type: type, selectedId: selectedId),
  );
}

class _CategoryPickerSheet extends StatelessWidget {
  const _CategoryPickerSheet({required this.type, this.selectedId});
  final TxType type;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    final cats = context.watch<AppState>().categoriesOf(type);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Categorías de ${type.plural.toLowerCase()}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 96,
                  mainAxisExtent: 92,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: cats.length + 1,
                itemBuilder: (ctx, i) {
                  if (i == cats.length) {
                    return _Cell(
                      icon: CircleAvatar(
                        radius: 24,
                        backgroundColor: AppColors.fondo,
                        child: Icon(Icons.add, color: AppColors.accion),
                      ),
                      label: 'Nueva',
                      onTap: () async {
                        final c = await showCategoryEditor(context, type: type);
                        if (c != null && context.mounted) Navigator.pop(context, c);
                      },
                    );
                  }
                  final c = cats[i];
                  return _Cell(
                    icon: CategoryIcon(c, size: 48),
                    label: c.name,
                    selected: c.id == selectedId,
                    onTap: () => Navigator.pop(context, c),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.icon, required this.label, required this.onTap, this.selected = false});
  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.accion : Colors.transparent, width: 2),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Diálogo para crear o editar una categoría.
Future<Category?> showCategoryEditor(BuildContext context, {required TxType type, Category? editing}) {
  return showModalBottomSheet<Category>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CategoryEditor(type: type, editing: editing),
  );
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({required this.type, this.editing});
  final TxType type;
  final Category? editing;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late String _icon = widget.editing?.icon ?? 'otro';
  late int _color = widget.editing?.color ?? AppColors.serie.first.toARGB32();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final state = context.read<AppState>();
    final c = widget.editing == null
        ? Category(name: name, type: widget.type, icon: _icon, color: _color)
        : widget.editing!.copyWith(name: name, icon: _icon, color: _color);
    final saved = await state.saveCategory(c);
    if (!mounted) return;
    savedFeedback(context);
    Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final preview = Category(name: _name.text, type: widget.type, icon: _icon, color: _color);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(widget.editing == null ? 'Nueva categoría' : 'Editar categoría',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                CategoryIcon(preview, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: widget.editing == null,
                    maxLength: 20,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(hintText: 'Nombre', counterText: ''),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Color', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in AppColors.serie)
                  GestureDetector(
                    onTap: () => setState(() => _color = c.toARGB32()),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == c.toARGB32() ? AppColors.carbon : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Icono', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in categoryIcons.entries)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _icon = e.key),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _icon == e.key ? AppColors.seleccion : AppColors.fondo,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(e.value, color: AppColors.carbon, size: 22),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: FilledButton(
                onPressed: _name.text.trim().isEmpty ? null : _save,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
