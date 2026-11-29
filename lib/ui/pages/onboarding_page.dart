import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/profile_fields.dart';

/// Primera apertura: nombre, moneda y avatar.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _name = TextEditingController();
  Currency _currency = Currency.cup;
  String _avatar = 'cara';
  Uint8List? _photo;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primario,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset('assets/icono.png', width: 120, height: 120, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Mis Balas',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.sobrePrimario, fontSize: 34, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              kIsWeb
                  ? 'Controla tus ingresos y gastos.\nTodo se guarda en este navegador, sin cuentas.'
                  : 'Controla tus ingresos y gastos.\nTodo se guarda en tu teléfono, sin internet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.sobrePrimario.withValues(alpha: 0.75), fontSize: 15),
            ),
            const SizedBox(height: 28),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: ProfileFields(
                  name: _name,
                  currency: _currency,
                  avatar: _avatar,
                  onCurrency: (c) => setState(() => _currency = c),
                  onAvatar: (a) => setState(() => _avatar = a),
                  photo: _photo,
                  onPhoto: (p) => setState(() => _photo = p),
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
                            onPressed: () => context.read<AppState>().saveProfile(
                    name: _name.text,
                    currency: _currency,
                    avatar: _avatar,
                    photo: _avatar == AppState.fotoAvatar ? _photo : null,
                  ),
              child: const Text('Empezar'),
            ),
          ],
        ),
      ),
    );
  }
}
