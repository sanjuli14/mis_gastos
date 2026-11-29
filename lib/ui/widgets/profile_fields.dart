import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';


import '../../core/theme.dart';
import '../../state/app_state.dart';

/// Avatares como iconos (los emojis en web necesitan descargar una fuente).
const avatarOptions = <String, IconData>{
  'cara': Icons.sentiment_satisfied_alt,
  'genial': Icons.sentiment_very_satisfied,
  'persona': Icons.person,
  'mujer': Icons.face_3,
  'hombre': Icons.face_6,
  'estrella': Icons.star,
  'corona': Icons.workspace_premium,
  'cohete': Icons.rocket_launch,
  'mascota': Icons.pets,
  'planta': Icons.eco,
  'rayo': Icons.bolt,
  'diamante': Icons.diamond,
};

IconData avatarIcon(String key) => avatarOptions[key] ?? Icons.sentiment_satisfied_alt;
const currencyOptions = [r'$', 'Bs', '€', 'S/', 'Q', 'L', 'C\$', 'Gs', 'R\$', '£', '¥'];

/// Campos de perfil compartidos entre bienvenida y ajustes.
class ProfileFields extends StatelessWidget {
  const ProfileFields({
    super.key,
    required this.name,
    required this.currency,
    required this.avatar,
    required this.onCurrency,
    required this.onAvatar,
    this.photo,
    this.onPhoto,
  });

  final TextEditingController name;
  final String currency;
  final String avatar;
  final ValueChanged<String> onCurrency;
  final ValueChanged<String> onAvatar;

  /// Foto elegida (si [avatar] es la foto).
  final Uint8List? photo;
  final ValueChanged<Uint8List>? onPhoto;

  Future<void> _pickPhoto(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.accion),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: AppColors.accion),
              title: const Text('Tomar una foto'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      // Se reduce al elegir para guardarla pequeña dentro de la app.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 80,
        preferredCameraDevice: CameraDevice.front,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      onPhoto?.call(bytes);
      onAvatar(AppState.fotoAvatar);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir la galería o la cámara')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('¿Cómo te llamas?', style: label),
        const SizedBox(height: 8),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          maxLength: 24,
          decoration: const InputDecoration(hintText: 'Tu nombre', counterText: ''),
        ),
        const SizedBox(height: 18),
        const Text('Moneda', style: label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in currencyOptions)
              ChoiceChip(
                label: Text(c),
                selected: currency == c,
                onSelected: (_) => onCurrency(c),
                selectedColor: AppColors.seleccion,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.carbon),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const Text('Avatar', style: label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (onPhoto != null)
              GestureDetector(
                onTap: () => _pickPhoto(context),
                child: Container(
                  width: 46,
                  height: 46,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.seleccion,
                    border: Border.all(
                      color: avatar == AppState.fotoAvatar ? AppColors.accion : Colors.transparent,
                      width: 2,
                    ),
                    image: photo == null ? null : DecorationImage(image: MemoryImage(photo!), fit: BoxFit.cover),
                  ),
                  child: photo == null
                      ? const Icon(Icons.add_a_photo_outlined, color: AppColors.accion, size: 21)
                      : null,
                ),
              ),
            for (final a in avatarOptions.keys)
              GestureDetector(
                onTap: () => onAvatar(a),
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: avatar == a ? AppColors.seleccion : AppColors.fondo,
                    border: Border.all(color: avatar == a ? AppColors.accion : Colors.transparent, width: 2),
                  ),
                  child: Icon(avatarOptions[a], color: AppColors.carbon, size: 24),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
