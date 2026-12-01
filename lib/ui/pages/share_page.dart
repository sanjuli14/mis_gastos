import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_info.dart';
import '../../core/theme.dart';
import '../widgets/common.dart';

/// Tarjeta informativa de la app con el enlace para compartirla.
class SharePage extends StatelessWidget {
  const SharePage({super.key});

  Future<void> _share(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: AppInfo.shareText,
      subject: '${AppInfo.name} — ${AppInfo.tagline}',
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  void _copy(BuildContext context) {
    Clipboard.setData(const ClipboardData(text: AppInfo.downloadUrl));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enlace copiado')));
  }

  @override
  Widget build(BuildContext context) {
    final ready = AppInfo.hasRepoUrl;
    return Scaffold(
      appBar: const CurvedAppBar(title: 'Compartir la app'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
        children: [
          const AppPromoCard(),
          const SizedBox(height: 22),
          Center(
            child: FilledButton.icon(
              onPressed: ready ? () => _share(context) : null,
              icon: const Icon(Icons.share_rounded, size: 20),
              label: const Text('Compartir'),
              style: FilledButton.styleFrom(minimumSize: const Size(240, 50)),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: ready ? () => _copy(context) : null,
              icon: const Icon(Icons.link_rounded, size: 20),
              label: const Text('Copiar enlace'),
            ),
          ),
          if (!ready)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'El enlace de descarga aún no está configurado.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.tenue),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tarjeta de presentación: icono, nombre, lema, funciones y enlace.
// La tarjeta se comparte como imagen: siempre con sus colores claros,
// sin importar el tema o el modo apagón.
const _texto = Color(0xFF3F3F3F);
const _tenue = Color(0xFF6A6E74);

class AppPromoCard extends StatelessWidget {
  const AppPromoCard({super.key});

  static const _featureIcons = [
    Icons.bolt_rounded,
    Icons.insert_chart_rounded,
    Icons.repeat_rounded,
    Icons.account_balance_rounded,
    Icons.lock_rounded,
  ];
  static const _featureColors = [
    AppColors.billete,
    AppColors.salmon,
    AppColors.terracota,
    Color(0xFF2F6B4C),
    AppColors.negro,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: AppColors.negro.withValues(alpha: 0.18), blurRadius: 32, offset: const Offset(0, 14)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabecera con degradado y la identidad de la app.
          Container(
            clipBehavior: Clip.hardEdge,
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.negro, Color(0xFF2B2117)],
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: -40,
                  top: -50,
                  child: _Circle(size: 150, color: Colors.white.withValues(alpha: 0.08)),
                ),
                Positioned(
                  right: 30,
                  bottom: -90,
                  child: _Circle(size: 110, color: AppColors.sandia.withValues(alpha: 0.6)),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.negro,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 16, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(appLogo, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      AppInfo.name,
                      style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.05),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppInfo.tagline,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 14),
                    const Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Pill('Gratis'),
                        _Pill('Sin internet'),
                        _Pill('Android'),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Funciones.
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CONTROLA TU DINERO, FÁCIL',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _tenue, letterSpacing: 0.8),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < AppInfo.features.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _featureColors[i].withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(_featureIcons[i], color: _featureColors[i], size: 20),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppInfo.features[i].$1,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: _texto)),
                              const SizedBox(height: 1),
                              Text(AppInfo.features[i].$2,
                                  style: TextStyle(fontSize: 13, color: _tenue, height: 1.3)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // Enlace de descarga.
          Container(
            margin: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F5F1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE4E2DA)),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: AppColors.sandia, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.download_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Descárgala gratis', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _texto)),
                      Text(
                        AppInfo.hasRepoUrl ? AppInfo.downloadUrl.replaceFirst(RegExp(r'^https?://'), '') : 'Enlace próximamente',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A6547), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Text('v${AppInfo.version}', style: TextStyle(fontSize: 11, color: _tenue)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}
