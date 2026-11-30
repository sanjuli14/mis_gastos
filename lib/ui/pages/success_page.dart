import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

/// Confirmación a pantalla completa tras añadir un movimiento.
class SuccessPage extends StatelessWidget {
  const SuccessPage({super.key, required this.movement});
  final Movement movement;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final cat = s.categoryById(movement.categoryId);
    final isIncome = movement.type == TxType.ingreso;
    final line = Divider(color: AppColors.sobrePrimario.withValues(alpha: 0.18), height: 34, thickness: 1);

    return Scaffold(
      backgroundColor: AppColors.primario,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.realce(0.35),
                      foregroundColor: AppColors.sobrePrimario,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: 'Cerrar',
                  ),
                ),
              ),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: AppColors.superficie, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, size: 38, color: isIncome ? AppColors.ingreso : AppColors.gasto),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isIncome ? '¡Ingreso añadido!' : '¡Gasto añadido!',
                style: TextStyle(color: AppColors.sobrePrimario, fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              AmountText(movement.amountCents, size: 52, currency: movement.currency, color: AppColors.sobrePrimario),
              line,
              _Info('Cuenta', s.accountById(movement.accountId)?.name ?? 'Sin cuenta'),
              _Info('Moneda', movement.currency.label),
              _Info('Categoría', cat?.name ?? 'Sin categoría'),
              if (movement.label.isNotEmpty) _Info('Etiqueta', movement.label),
              _Info('Fecha', formatShortDate(movement.date)),
              if (movement.isRecurring) _Info('Repetir', movement.repeat.label),
              line,
              Text(
                'AÑADIDO EL ${formatDate(movement.createdAt).toUpperCase()}',
                style: TextStyle(
                  color: AppColors.sobrePrimario.withValues(alpha: 0.65),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              const Spacer(flex: 2),
              FilledButton(
                                onPressed: () => Navigator.pop(context),
                child: const Text('Listo'),
              ),
              const SizedBox(height: 26),
            ],
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.k, this.v);
  final String k;
  final String v;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Text(k, style: TextStyle(color: AppColors.sobrePrimario, fontWeight: FontWeight.w700, fontSize: 15)),
            const Spacer(),
            Flexible(
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: AppColors.sobrePrimario.withValues(alpha: 0.85), fontSize: 15)),
            ),
          ],
        ),
      );
}
