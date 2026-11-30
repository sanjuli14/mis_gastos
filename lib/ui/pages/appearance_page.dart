import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icon.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

/// Tema de color, modo apagón, ícono de la app y vibración.
class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  AppIcon? _icon;

  @override
  void initState() {
    super.initState();
    if (AppIcon.supported) AppIcon.current().then((i) => mounted ? setState(() => _icon = i) : null);
  }

  Future<void> _setIcon(AppIcon i) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await i.apply();
    if (!mounted) return;
    if (ok) {
      setState(() => _icon = i);
      messenger.showSnackBar(const SnackBar(
        content: Text('Ícono cambiado. Si desapareció de la pantalla de inicio, búscala entre tus apps.'),
      ));
    } else {
      messenger.showSnackBar(const SnackBar(content: Text('No se pudo cambiar el ícono')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: const CurvedAppBar(title: 'Apariencia'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const SectionTitle('Tema de color'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final t in AppTheme.values)
                  _Swatch(
                    color: t.color,
                    label: t.label,
                    selected: s.appTheme == t,
                    onTap: () => s.setAppearance(theme: t),
                  ),
              ],
            ),
          ),
          const SectionTitle('Batería'),
          _SwitchTile(
            icon: Icons.battery_saver_outlined,
            title: 'Modo apagón',
            subtitle: 'Interfaz negra y mínima que gasta menos batería, para cuando hay que estirar la carga',
            value: s.apagon,
            onChanged: (v) => s.setAppearance(apagon: v),
          ),
          const SectionTitle('Detalles'),
          _SwitchTile(
            icon: Icons.vibration_rounded,
            title: 'Vibrar al guardar',
            subtitle: 'Una vibración corta cuando guardas un movimiento, cuenta o préstamo',
            value: s.haptics,
            onChanged: s.setHaptics,
          ),
          _SwitchTile(
            icon: s.hideAmounts ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            title: 'Modo privado',
            subtitle: 'Oculta los montos (****). También puedes tocar el total en Inicio',
            value: s.hideAmounts,
            onChanged: (_) => s.toggleHideAmounts(),
          ),
          if (AppIcon.supported) ...[
            const SectionTitle('Ícono de la app'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Wrap(
                spacing: 14,
                runSpacing: 12,
                children: [
                  for (final i in AppIcon.values)
                    _IconOption(icon: i, selected: _icon == i, onTap: () => _setIcon(i)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
              child: Text(
                'Al cambiarlo, en algunos teléfonos el acceso directo desaparece de la pantalla de inicio: '
                'búscala de nuevo entre tus apps y vuelve a ponerla.',
                style: TextStyle(fontSize: 12, color: AppColors.tenue),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.label, required this.selected, required this.onTap});
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: selected ? AppColors.carbon : Colors.transparent, width: 3),
              ),
              child: selected ? const Icon(Icons.check_rounded, color: Colors.white) : null,
            ),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 12, color: AppColors.grafito)),
          ],
        ),
      );
}

class _IconOption extends StatelessWidget {
  const _IconOption({required this.icon, required this.selected, required this.onTap});
  final AppIcon icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: icon.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: selected ? AppColors.accion : AppColors.borde, width: selected ? 3 : 1),
              ),
              child: Image.asset(appLogoClear),
            ),
            const SizedBox(height: 4),
            Text(icon.label, style: TextStyle(fontSize: 12, color: AppColors.grafito)),
          ],
        ),
      );
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Material(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(12),
          child: SwitchListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            secondary: CircleAvatar(
              backgroundColor: AppColors.seleccion,
              child: Icon(icon, color: AppColors.accion, size: 22),
            ),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: AppColors.tenue)),
            value: value,
            onChanged: onChanged,
          ),
        ),
      );
}
