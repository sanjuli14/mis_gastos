import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'movement_detail.dart';

/// Historial completo con búsqueda, filtro por tipo y agrupado por mes.
class MovementsPage extends StatefulWidget {
  const MovementsPage({super.key});

  @override
  State<MovementsPage> createState() => _MovementsPageState();
}

class _MovementsPageState extends State<MovementsPage> {
  final _search = TextEditingController();
  TxType? _type;
  Currency? _currency;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final q = _search.text.trim().toLowerCase();
    final list = s.movements.where((m) {
      if (_type != null && m.type != _type) return false;
      if (_currency != null && m.currency != _currency) return false;
      if (q.isEmpty) return true;
      final cat = s.categoryById(m.categoryId)?.name.toLowerCase() ?? '';
      return m.label.toLowerCase().contains(q) || cat.contains(q);
    }).toList();

    // Agrupar por mes manteniendo el orden descendente.
    final rows = <Object>[];
    String? current;
    for (final m in list) {
      final key = monthLong(m.date.year, m.date.month);
      if (key != current) {
        current = key;
        // Neto del mes por moneda (no se suman monedas distintas).
        final net = <Currency, int>{};
        for (final x in list.where((x) => x.date.year == m.date.year && x.date.month == m.date.month)) {
          net[x.currency] = (net[x.currency] ?? 0) + x.signedCents;
        }
        rows.add((key, net));
      }
      rows.add(m);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('HISTORIAL')),
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.primario,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
            ),
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Buscar por etiqueta o categoría',
                    prefixIcon: const Icon(Icons.search),
                    fillColor: Colors.white,
                    isDense: true,
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final c in <Currency?>[null, ...Currency.values])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c?.label ?? 'Todas las monedas'),
                            selected: _currency == c,
                            onSelected: (_) => setState(() => _currency = c),
                            backgroundColor: Colors.white.withValues(alpha: 0.5),
                            selectedColor: AppColors.carbon,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              color: _currency == c ? Colors.white : AppColors.carbon,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final t in [null, TxType.ingreso, TxType.gasto])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t?.plural ?? 'Todos'),
                          selected: _type == t,
                          onSelected: (_) => setState(() => _type = t),
                          backgroundColor: Colors.white.withValues(alpha: 0.5),
                          selectedColor: AppColors.accion,
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _type == t ? Colors.white : AppColors.carbon,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? const EmptyState(icon: Icons.search_off, text: 'No se encontraron movimientos')
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final r = rows[i];
                      if (r is Movement) {
                        return MovementTile(movement: r, onTap: () => showMovementDetail(context, r));
                      }
                      final (label, net) = r as (String, Map<Currency, int>);
                      return SectionTitle(
                        label,
                        trailing: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Wrap(
                            spacing: 8,
                            children: [
                              for (final e in net.entries)
                                Text(
                                  money(context, e.value, sign: true, currency: e.key),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: e.value >= 0 ? AppColors.ingresoTexto : AppColors.gastoTexto,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
