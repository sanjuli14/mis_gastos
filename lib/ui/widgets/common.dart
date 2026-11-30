
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';


const _headerRadius = Radius.circular(42);

/// Fondo de cabecera: color principal sólido con esquinas inferiores amplias.
class HeaderBackground extends StatelessWidget {
  const HeaderBackground({super.key, required this.height});
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.primario,
          borderRadius: BorderRadius.vertical(bottom: _headerRadius),
        ),
      );
}

/// Cabecera + contenido que la monta (como la tarjeta del gráfico en el diseño).
/// [headerHeight] es la parte coloreada, medida desde arriba del contenido.
class HeaderLayout extends StatelessWidget {
  const HeaderLayout({super.key, required this.headerHeight, required this.child});
  final double headerHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        HeaderBackground(height: top + headerHeight),
        Padding(padding: EdgeInsets.only(top: top), child: child),
      ],
    );
  }
}

/// Monto con decimales pequeños y la moneda detrás: 95.000,96 CUP
class AmountText extends StatelessWidget {
  const AmountText(
    this.cents, {
    super.key,
    this.size = 34,
    this.color,
    this.showSign = false,
    this.currency,
    this.tapToHide = false,
  });

  final int cents;
  final double size;
  final Color? color;
  final bool showSign;

  /// Si es true, tocar el monto activa o quita el modo privado.
  final bool tapToHide;

  /// Moneda a mostrar; por defecto la que se está viendo.
  final Currency? currency;

  @override
  Widget build(BuildContext context) {
    final view = context.select<AppState, Currency>((s) => s.viewCurrency);
    final hidden = context.select<AppState, bool>((s) => s.hideAmounts);
    final cur = currency ?? view;
    final color = this.color ?? AppColors.carbon;

    Widget render(int value) {
      final parts = splitAmount(value);
      final sign = showSign && value > 0 ? '+' : '';
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            style: TextStyle(color: color, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -0.5),
            children: [
              if (hidden)
                TextSpan(text: hiddenAmount, style: TextStyle(fontSize: size))
              else ...[
                TextSpan(text: '$sign${parts.entero}', style: TextStyle(fontSize: size)),
                TextSpan(text: ',${parts.decimal}', style: TextStyle(fontSize: size * 0.5)),
              ],
              TextSpan(
                text: '  ${cur.short}',
                style: TextStyle(fontSize: size * 0.34, fontWeight: FontWeight.w700, letterSpacing: 0.3),
              ),
            ],
          ),
        ),
      );
    }

    // Los montos grandes cuentan hasta el valor nuevo cuando cambia.
    final Widget text = !tapToHide || hidden || AppColors.apagon
        ? render(cents)
        : TweenAnimationBuilder<double>(
            // Al cambiar de moneda no se anima desde el monto de la otra.
            key: ValueKey(cur),
            tween: Tween(end: cents.toDouble()),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => render(v.round()),
          );
    if (!tapToHide) return text;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        context.read<AppState>().toggleHideAmounts();
      },
      child: Tooltip(
        message: hidden ? 'Mostrar montos' : 'Ocultar montos',
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: child),
          ),
          child: KeyedSubtree(key: ValueKey(hidden), child: text),
        ),
      ),
    );
  }
}

/// Selector de moneda en forma de píldoras (CUP · USD · EURO · TRANSFERENCIA).
/// Cambia la moneda que se ve en totales y gráficos.
class CurrencySwitcher extends StatelessWidget {
  const CurrencySwitcher({super.key, this.onHeader = true});

  /// Si va sobre la cabecera (texto claro) o sobre el fondo de la página.
  final bool onHeader;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final used = s.usedCurrencies;
    final header = onHeader;
    final off = header ? AppColors.sobrePrimario.withValues(alpha: 0.75) : AppColors.tenue;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: header ? AppColors.sobrePrimario.withValues(alpha: 0.1) : AppColors.gris,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in Currency.values)
            GestureDetector(
              onTap: () => s.setViewCurrency(c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c == s.viewCurrency ? (header ? AppColors.realce(1) : AppColors.superficie) : Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: c == s.viewCurrency
                      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      c.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c == s.viewCurrency ? AppColors.accion : off,
                      ),
                    ),
                    if (used.contains(c) && c != s.viewCurrency) ...[
                      const SizedBox(width: 4),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(color: AppColors.accion, shape: BoxShape.circle),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bloque centrado: ETIQUETA / (icono) monto / Última actualización.
class HeaderAmount extends StatelessWidget {
  const HeaderAmount({
    super.key,
    required this.label,
    required this.cents,
    required this.icon,
    this.iconColor,
    this.updated,
    this.caption,
    this.size = 38,
    this.onTap,
  });

  final String label;
  final int cents;
  final IconData? icon;
  final Color? iconColor;
  final DateTime? updated;

  /// Texto bajo el monto; si es null se muestra la última actualización.
  final String? caption;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sub = AppColors.sobrePrimario.withValues(alpha: 0.7);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: AppColors.sobrePrimario,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Container(
                  width: size * 0.78,
                  height: size * 0.78,
                  decoration: BoxDecoration(color: AppColors.superficie, shape: BoxShape.circle),
                  child: Icon(icon, size: size * 0.42, color: iconColor ?? AppColors.carbon),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(child: AmountText(cents, size: size, tapToHide: true, color: AppColors.sobrePrimario)),
            ],
          ),
          Text(
            caption ??
                (updated == null ? 'Sin registros todavía' : 'Última actualización: ${formatShortDate(updated!)}'),
            textAlign: TextAlign.center,
            style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

/// Vibración corta al guardar (si está activada en Ajustes).
void savedFeedback(BuildContext context) {
  if (context.read<AppState>().haptics) HapticFeedback.mediumImpact();
}

/// Texto plano con moneda: "1.234,50 CUP".
String money(BuildContext context, int cents, {bool sign = false, Currency? currency}) {
  final st = context.read<AppState>();
  final c = currency ?? st.viewCurrency;
  if (st.hideAmounts) return '$hiddenAmount ${c.short}';
  final s = sign ? (cents >= 0 ? '+' : '-') : (cents < 0 ? '-' : '');
  return '$s${formatAmount(cents.abs())} ${c.short}';
}

/// Etiqueta de sección pequeña en mayúsculas ("HISTORIAL DE MOVIMIENTOS").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: TextStyle(
                color: AppColors.grafito,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
                letterSpacing: 0.6,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Tarjeta blanca con sombra suave, título en mayúsculas y subtítulo.
class ChartCard extends StatelessWidget {
  const ChartCard({super.key, required this.title, this.subtitle, required this.child, this.leading, this.trailing});
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: AppColors.carbon.withValues(alpha: 0.08), blurRadius: 24, offset: const Offset(0, 8)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(width: 36, child: leading),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      title.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: AppColors.carbon,
                        letterSpacing: 0.2,
                      ),
                    ),
                    if (subtitle != null)
                      Text(subtitle!,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: AppColors.tenue)),
                  ],
                ),
              ),
              SizedBox(width: 36, child: trailing),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key, this.size = 40});
  final Category? category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = category?.colorValue ?? AppColors.tenue;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        category?.iconData ?? Icons.category_outlined,
        size: size * 0.52,
        color: Color.lerp(color, AppColors.carbon, 0.35),
      ),
    );
  }
}

/// Fila plana del historial: etiqueta y fecha a la izquierda, monto a la derecha.
class MovementTile extends StatelessWidget {
  const MovementTile({super.key, required this.movement, this.onTap});
  final Movement movement;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cat = state.categoryById(movement.categoryId);
    final isIncome = movement.type == TxType.ingreso;
    final title = movement.label.isNotEmpty ? movement.label : (cat?.name ?? movement.type.label);
    final recurring = movement.isRecurring || movement.parentId != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isIncome ? AppColors.ingreso : AppColors.gasto,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      const SizedBox(height: 1),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              [
                                formatShortDate(movement.date),
                                cat?.name ?? 'Sin categoría',
                                ?state.accountById(movement.accountId)?.name,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: AppColors.tenue),
                            ),
                          ),
                          if (recurring) ...[
                            const SizedBox(width: 4),
                            Icon(Icons.repeat_rounded, size: 12, color: AppColors.tenue),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  money(context, movement.signedCents, sign: true, currency: movement.currency),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: isIncome ? AppColors.ingresoTexto : AppColors.gastoTexto,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 32),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.tenue.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.tenue)),
        ],
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.size = 48, this.onTap});
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final photo = context.select<AppState, Object?>((s) => s.avatarPhoto) as Uint8List?;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.negro,
          // Sin foto se muestra el logo de la app.
          image: DecorationImage(
            image: photo == null ? const AssetImage(appLogo) : MemoryImage(photo),
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}

/// Selector compacto "‹ 2026 ›".
class PeriodSwitcher extends StatelessWidget {
  const PeriodSwitcher({super.key, required this.label, required this.onPrev, required this.onNext});
  final String label;
  final VoidCallback onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, VoidCallback? f, String t) => IconButton(
          onPressed: f,
          tooltip: t,
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          color: AppColors.tenue,
          disabledColor: AppColors.borde,
          icon: Icon(i),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.chevron_left_rounded, onPrev, 'Anterior'),
        Text(label, style: TextStyle(fontSize: 12, color: AppColors.tenue)),
        btn(Icons.chevron_right_rounded, onNext, 'Siguiente'),
      ],
    );
  }
}

/// Barra superior propia con el estilo del diseño (fondo principal y curva).
class CurvedAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CurvedAppBar({super.key, required this.title, this.actions, this.bottom});
  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize => Size.fromHeight(64 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) => AppBar(
        title: Text(title.toUpperCase()),
        toolbarHeight: 64,
        actions: actions,
        bottom: bottom,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(26))),
      );
}
