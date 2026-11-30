import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';


import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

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
  final Currency currency;
  final String avatar;
  final ValueChanged<Currency> onCurrency;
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
              leading: Icon(Icons.photo_library_outlined, color: AppColors.accion),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: Icon(Icons.photo_camera_outlined, color: AppColors.accion),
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
    final label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);
    final shown = avatar == AppState.fotoAvatar ? photo : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('¿Cómo te llamas?', style: label),
        const SizedBox(height: 8),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          maxLength: 24,
          decoration: const InputDecoration(hintText: 'Tu nombre', counterText: ''),
        ),
        const SizedBox(height: 18),
        Text('Moneda principal', style: label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in Currency.values)
              ChoiceChip(
                label: Text(c.label),
                selected: currency == c,
                onSelected: (_) => onCurrency(c),
                selectedColor: AppColors.seleccion,
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: AppColors.carbon),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text('Foto de perfil', style: label),
        const SizedBox(height: 8),
        Row(
          children: [
            GestureDetector(
              onTap: onPhoto == null ? null : () => _pickPhoto(context),
              child: Container(
                width: 64,
                height: 64,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.negro,
                  image: DecorationImage(
                    image: shown == null ? const AssetImage(appLogo) : MemoryImage(shown),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            if (onPhoto != null)
              TextButton.icon(
                onPressed: () => _pickPhoto(context),
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(shown == null ? 'Poner foto' : 'Cambiar'),
              ),
            if (shown != null)
              TextButton(
                onPressed: () => onAvatar(AppState.avatarPorDefecto),
                child: const Text('Quitar'),
              ),
          ],
        ),
      ],
    );
  }
}
