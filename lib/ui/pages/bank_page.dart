import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../data/ussd_codes.dart';
import '../widgets/common.dart';
import '../widgets/etecsa_balance_card.dart';
import 'cards_page.dart';

const _ussd = MethodChannel('mis_balas/ussd');

/// Ejecuta el código USSD directamente desde la app (Android, permiso de llamadas).
/// Si no se puede (permiso negado, otra plataforma), abre el marcador con el código.
Future<void> dialUssd(BuildContext context, UssdCode c) async {
  var code = c.build();
  if (c.param != null) {
    final value = await _askParam(context, c);
    if (value == null) return;
    code = c.build(value);
  }
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);

  // Los códigos del teléfono (*#06#...) solo los entiende el marcador, no ACTION_CALL.
  if (code.startsWith('*#')) {
    await _openDialer(messenger, code);
    return;
  }

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    String? status;
    try {
      status = await _ussd.invokeMethod<String>('call', {'code': code});
    } on PlatformException {
      status = 'error';
    } on MissingPluginException {
      status = 'error';
    }
    if (status == 'ok') return;
    if (status == 'denied') {
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Sin permiso de llamadas no se puede marcar directo.'),
          action: SnackBarAction(label: 'Abrir marcador', onPressed: () => _openDialer(messenger, code)),
        ),
      );
      return;
    }
  }
  await _openDialer(messenger, code);
}

/// Abre el marcador con el código escrito (sin llamar).
Future<void> _openDialer(ScaffoldMessengerState messenger, String code) async {
  // El '#' debe ir codificado (%23) o el marcador corta el código.
  final uri = Uri.parse('tel:${Uri.encodeComponent(code)}');
  final ok = await launchUrl(uri);
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: code));
    messenger.showSnackBar(SnackBar(content: Text('No se pudo abrir el marcador. Código copiado: $code')));
  }
}

Future<String?> _askParam(BuildContext context, UssdCode c) {
  final p = c.param!;
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final valid = ctrl.text.length >= p.minLength;
        return AlertDialog(
          title: Text(c.name),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: p.maxLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => set(() {}),
            decoration: InputDecoration(hintText: p.label),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            TextButton(onPressed: valid ? () => Navigator.pop(ctx, ctrl.text) : null, child: const Text('Marcar')),
          ],
        );
      },
    ),
  ).whenComplete(ctrl.dispose);
}

/// Códigos USSD de BANMET (Transfermóvil) para usar sin la aplicación ni datos.
class BankPage extends StatelessWidget {
  const BankPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: CurvedAppBar(
          title: 'Banca móvil',
          bottom: TabBar(
            indicatorColor: AppColors.sobrePrimario,
            labelColor: AppColors.sobrePrimario,
            unselectedLabelColor: AppColors.sobrePrimario.withValues(alpha: 0.6),
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(fontFamily: appFont, fontWeight: FontWeight.w700),
            tabs: const [
              Tab(text: 'Banca móvil'),
              Tab(text: 'ETECSA'),
            ],
          ),
        ),
        body: const TabBarView(children: [_BankTab(), _EtecsaTab()]),
      ),
    );
  }
}

/// Pestaña de BANMET: tarjetas, accesos rápidos y códigos de Transfermóvil.
class _BankTab extends StatelessWidget {
  const _BankTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const CardsSection(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: ChartCard(
            title: 'Accesos rápidos',
            subtitle: 'Banco Metropolitano · BANMET',
            child: Column(
              children: [
                Row(
                  children: [
                    _Quick(code: ussdSaldo, primary: true),
                    const SizedBox(width: 10),
                    _Quick(code: ussdUltimas),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _Quick(code: ussdAutenticar),
                    const SizedBox(width: 10),
                    _Quick(code: ussdTransferir),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Toca un código y se marca al instante; responde el menú en la ventana del USSD. '
                  'La primera vez se pide el permiso de llamadas. Si el banco lo pide, autentícate primero.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.tenue),
                ),
              ],
            ),
          ),
        ),
        for (final g in ussdGroups) ...[SectionTitle(g.title), for (final c in g.codes) _CodeTile(code: c)],
        const _Footer(
          'Mantén pulsado un código para copiarlo. Los códigos son los publicados por '
          'Transfermóvil para BANMET y pueden cambiar.',
        ),
      ],
    );
  }
}

/// Pestaña de ETECSA: lectura automática del saldo y códigos de Cubacel.
class _EtecsaTab extends StatelessWidget {
  const _EtecsaTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 18, 20, 0), child: EtecsaBalanceCard()),
        for (final g in etecsaGroups) ...[SectionTitle(g.title), for (final c in g.codes) _CodeTile(code: c)],
        const _Footer(
          'Mantén pulsado un código para copiarlo. Los códigos son los publicados por '
          'ETECSA y pueden cambiar.',
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 11.5, color: AppColors.tenue),
    ),
  );
}

void _copy(BuildContext context, UssdCode c) {
  Clipboard.setData(ClipboardData(text: c.display));
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copiado: ${c.display}')));
}

class _Quick extends StatelessWidget {
  const _Quick({required this.code, this.primary = false});
  final UssdCode code;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: primary ? AppColors.accion : AppColors.gris,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => dialUssd(context, code),
          onLongPress: () => _copy(context, code),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(code.icon, color: primary ? AppColors.sobreAccion : AppColors.accion, size: 22),
                const SizedBox(height: 8),
                Text(
                  code.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: primary ? AppColors.sobreAccion : AppColors.carbon,
                  ),
                ),
                Text(
                  code.display,
                  style: TextStyle(
                    fontSize: 12,
                    color: (primary ? AppColors.sobreAccion : AppColors.carbon).withValues(alpha: 0.7),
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

class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.code});
  final UssdCode code;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => dialUssd(context, code),
          onLongPress: () => _copy(context, code),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: AppColors.seleccion, borderRadius: BorderRadius.circular(10)),
                  child: Icon(code.icon, size: 19, color: AppColors.accion),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(code.name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      Text(code.display, style: TextStyle(fontSize: 12, color: AppColors.tenue)),
                      if (code.description != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          code.description!,
                          style: TextStyle(fontSize: 12, height: 1.3, color: AppColors.carbon.withValues(alpha: 0.75)),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.call_rounded, size: 20, color: AppColors.accion),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
