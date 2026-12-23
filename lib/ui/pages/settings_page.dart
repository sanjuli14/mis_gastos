import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/profile_fields.dart';
import 'accounts_page.dart';
import 'appearance_page.dart';
import 'loans_page.dart';
import 'bank_page.dart';
import 'cards_page.dart';
import 'categories_page.dart';
import 'updates_page.dart';
import 'share_page.dart';
import 'shopping_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('AJUSTES')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.primario,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
            ),
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 26),
            child: Row(
              children: [
                const UserAvatar(size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.userName.isEmpty ? 'Sin nombre' : s.userName,
                          style: TextStyle(color: AppColors.sobrePrimario, fontSize: 22, fontWeight: FontWeight.w700)),
                      Text('Moneda principal: ${s.currency.label} · ${s.movements.length} movimientos',
                          style: TextStyle(color: AppColors.sobrePrimario.withValues(alpha: 0.7), fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle('General'),
          _Tile(
            icon: Icons.person_outline,
            title: 'Perfil y moneda',
            subtitle: 'Nombre, foto y moneda principal',
            onTap: () => _editProfile(context),
          ),
          _Tile(
            icon: Icons.palette_outlined,
            title: 'Apariencia',
            subtitle: '${s.appTheme.label}${s.apagon ? ' · modo apagón' : ''}${s.hideAmounts ? ' · montos ocultos' : ''}',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AppearancePage())),
          ),
          _Tile(
            icon: Icons.shopping_cart_outlined,
            title: 'Compras del mes',
            subtitle: 'Listas de compras que se descuentan de una cuenta',
            onTap: () => openShopping(context),
          ),
          _Tile(
            icon: Icons.handshake_outlined,
            title: 'Préstamos y fiados',
            subtitle: s.loans.where((l) => !l.settled).isEmpty
                ? 'Quién te debe y lo que debes'
                : '${s.loans.where((l) => !l.settled).length} pendientes',
            onTap: () => openLoans(context),
          ),
          _Tile(
            icon: Icons.category_outlined,
            title: 'Categorías',
            subtitle: '${s.categories.length} categorías',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesPage())),
          ),
          _Tile(
            icon: Icons.savings_outlined,
            title: 'Mis cuentas',
            subtitle: s.accounts.isEmpty
                ? 'Efectivo, PayPal, banco… con su saldo'
                : s.accounts.length == 1
                    ? '1 cuenta · añade otra para transferir'
                    : '${s.accounts.length} cuentas · transferir entre ellas',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountsPage())),
          ),
          _Tile(
            icon: Icons.credit_card_rounded,
            title: 'Mis tarjetas',
            subtitle: s.cards.isEmpty ? 'Guarda el número y el QR de tus tarjetas' : '${s.cards.length} guardadas',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CardsListPage())),
          ),
          _Tile(
            icon: Icons.account_balance_outlined,
            title: 'Banca móvil (BANMET)',
            subtitle: 'Saldo, pagos y transferencias con códigos USSD',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BankPage())),
          ),
          _Tile(
            icon: Icons.ios_share_rounded,
            title: 'Compartir Porket',
            subtitle: 'Recomiéndala con una tarjeta y el enlace de descarga',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SharePage())),
          ),
          // Solo en Android: descarga e instala el APK de la última versión.
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            _Tile(
              icon: Icons.system_update_rounded,
              title: 'Actualizaciones',
              subtitle: 'Versión ${AppInfo.version} · novedades y descarga (usa internet)',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdatesPage())),
            ),
          const SectionTitle('Datos'),
          _Tile(
            icon: Icons.upload_outlined,
            title: 'Copiar respaldo',
            subtitle: 'Copia todos tus datos (también tus tarjetas y QR) al portapapeles. Guárdalo en un lugar privado',
            onTap: () => _export(context),
          ),
          _Tile(
            icon: Icons.download_outlined,
            title: 'Restaurar respaldo',
            subtitle: 'Pega un respaldo copiado antes',
            onTap: () => _import(context),
          ),
          _Tile(
            icon: Icons.delete_forever_outlined,
            title: 'Borrar todos los datos',
            subtitle: 'Elimina movimientos y restablece categorías',
            danger: true,
            onTap: () => _wipe(context),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text('${AppInfo.name} ${AppInfo.version} · Funciona sin internet',
                style: TextStyle(color: AppColors.tenue, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Future<void> _editProfile(BuildContext context) async {
    final s = context.read<AppState>();
    final name = TextEditingController(text: s.userName);
    var currency = s.currency;
    var avatar = s.avatar;
    var photo = s.avatarPhoto;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProfileFields(
                  name: name,
                  currency: currency,
                  avatar: avatar,
                  onCurrency: (c) => set(() => currency = c),
                  onAvatar: (a) => set(() => avatar = a),
                  photo: photo,
                  onPhoto: (p) => set(() => photo = p),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () async {
                    await s.saveProfile(
                      name: name.text,
                      currency: currency,
                      avatar: avatar,
                      photo: avatar == AppState.fotoAvatar ? photo : null,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    name.dispose();
  }

  Future<void> _export(BuildContext context) async {
    final json = await context.read<AppState>().exportJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Respaldo copiado. Pégalo en una nota o envíatelo para guardarlo.')),
      );
    }
  }

  Future<void> _import(BuildContext context) async {
    final s = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: clip?.text ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar respaldo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Se reemplazarán todos los datos actuales por los del respaldo.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 6,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              decoration: const InputDecoration(hintText: 'Pega aquí el respaldo'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restaurar')),
        ],
      ),
    );
    final text = ctrl.text;
    ctrl.dispose();
    if (ok != true) return;
    try {
      await s.importJson(text);
      messenger.showSnackBar(const SnackBar(content: Text('Respaldo restaurado')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('El texto no es un respaldo válido de Porket')));
    }
  }

  Future<void> _wipe(BuildContext context) async {
    final s = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar todo?'),
        content: const Text('Se eliminarán todos los movimientos y las categorías personalizadas. '
            'Te recomendamos copiar un respaldo antes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Borrar', style: TextStyle(color: AppColors.peligro)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.wipeAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos borrados')));
      }
    }
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap, this.danger = false});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = danger ? AppColors.peligro : AppColors.accion;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: CircleAvatar(
            backgroundColor: danger ? c.withValues(alpha: 0.12) : AppColors.seleccion,
            child: Icon(icon, color: c, size: 22),
          ),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: danger ? c : null)),
          subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: AppColors.tenue)),
          trailing: Icon(Icons.chevron_right, color: AppColors.tenue),
          onTap: onTap,
        ),
      ),
    );
  }
}
