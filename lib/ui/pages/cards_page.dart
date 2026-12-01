
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

/// Si los bytes son una imagen PNG (firma 89 50 4E 47).
bool isPng(List<int> b) => b.length > 4 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;

/// Colores disponibles para las tarjetas.
const _cardColors = [
  AppColors.negro,
  AppColors.cacao,
  AppColors.sandia,
  Color(0xFF2F6B4C),
  AppColors.terracota,
  AppColors.anil,
  AppColors.morado,
  AppColors.lavanda,
  AppColors.rojo,
  AppColors.granate,
  AppColors.naranja,
  AppColors.mostaza,
  Color(0xFF3F3F3F),
];

/// Sección "Mis tarjetas" (lista horizontal + añadir), usada en Banca móvil.
class CardsSection extends StatelessWidget {
  const CardsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final cards = context.watch<AppState>().cards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Mis tarjetas',
          trailing: TextButton.icon(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => openCardEditor(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Añadir'),
          ),
        ),
        SizedBox(
          height: 128,
          child: cards.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: _AddCardTile(onTap: () => openCardEditor(context)),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: cards.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => SizedBox(
                    width: 210,
                    child: GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => CardDetailPage(cardId: cards[i].id!)),
                      ),
                      child: BankCardView(card: cards[i], compact: true),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _AddCardTile extends StatelessWidget {
  const _AddCardTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.superficie,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde, width: 1.5),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_card_rounded, color: AppColors.accion),
                SizedBox(width: 10),
                Text(
                  'Guarda tu tarjeta y su QR',
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.carbon),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> openCardEditor(BuildContext context, {BankCard? editing}) {
  return Navigator.push(context, MaterialPageRoute(builder: (_) => CardEditorPage(editing: editing)));
}

/// Dibujo de la tarjeta (degradado del color elegido, banco, número, alias).
class BankCardView extends StatelessWidget {
  const BankCardView({super.key, required this.card, this.compact = false, this.showFull = false});
  final BankCard card;
  final bool compact;
  final bool showFull;

  @override
  Widget build(BuildContext context) {
    final base = card.colorValue;
    final dark = Color.lerp(base, Colors.black, 0.35)!;
    final number = showFull ? card.formattedNumber : card.maskedNumber;
    return AspectRatio(
      aspectRatio: compact ? 1.64 : 1.586,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(compact ? 16 : 20),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [base, dark]),
          boxShadow: [BoxShadow(color: base.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -40,
              child: Container(
                width: compact ? 110 : 170,
                height: compact ? 110 : 170,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 14 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        card.bank,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: compact ? 13 : 17,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const Spacer(),
                      if (card.qr != null || !compact)
                        Icon(Icons.qr_code_2_rounded, color: Colors.white.withValues(alpha: 0.85), size: compact ? 18 : 24),
                    ],
                  ),
                  const Spacer(),
                  if (!compact)
                    Container(
                      width: 40,
                      height: 30,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppColors.durazno.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      number,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 16 : 22,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 4 : 8),
                  Text(
                    card.alias.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: compact ? 11 : 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// QR de la tarjeta: la imagen guardada o, si no hay, uno generado con el número.
class CardQr extends StatelessWidget {
  const CardQr({super.key, required this.card, this.size = 220});
  final BankCard card;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (card.qr != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(card.qr!, width: size, height: size, fit: BoxFit.contain),
      );
    }
    return QrImageView(
      data: card.number,
      size: size,
      backgroundColor: Colors.white,
      eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.carbon),
      dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.carbon),
    );
  }
}

/// Detalle de una tarjeta: número completo, QR y acciones.
class CardDetailPage extends StatefulWidget {
  const CardDetailPage({super.key, required this.cardId});
  final int cardId;

  @override
  State<CardDetailPage> createState() => _CardDetailPageState();
}

class _CardDetailPageState extends State<CardDetailPage> {
  bool _showFull = false;

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what copiado')));
  }

  Future<void> _share(BankCard c) async {
    final b = StringBuffer()
      ..writeln('${c.alias} (${c.bank})')
      ..writeln('Tarjeta: ${c.formattedNumber}');
    if (c.phone.isNotEmpty) b.writeln('Teléfono: ${c.phone}');
    // El QR puede ser PNG o JPEG según la imagen elegida: se mira su cabecera.
    // El alias se limpia para que sirva como nombre de archivo.
    final safeName = c.alias.replaceAll(RegExp(r'[^\w\- ]'), '_');
    final qr = c.qr;
    final files = <XFile>[
      if (qr != null)
        isPng(qr)
            ? XFile.fromData(qr, mimeType: 'image/png', name: 'qr-$safeName.png')
            : XFile.fromData(qr, mimeType: 'image/jpeg', name: 'qr-$safeName.jpg'),
    ];
    await SharePlus.instance.share(ShareParams(text: b.toString().trim(), files: files));
  }

  void _showQrFull(BankCard c) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(backgroundColor: Colors.white, title: Text(c.alias.toUpperCase())),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CardQr(card: c, size: MediaQuery.sizeOf(context).width * 0.8),
                const SizedBox(height: 20),
                Text(c.formattedNumber,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
                const SizedBox(height: 4),
                Text(c.bank, style: TextStyle(color: AppColors.tenue)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _delete(BankCard c) async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar "${c.alias}"?'),
        content: const Text('Se borrarán el número y el QR guardados en este teléfono.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Eliminar', style: TextStyle(color: AppColors.peligro)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.deleteCard(c);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = context.watch<AppState>().cards.where((c) => c.id == widget.cardId);
    if (cards.isEmpty) return const Scaffold();
    final c = cards.first;

    return Scaffold(
      appBar: CurvedAppBar(
        title: 'Tarjeta',
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => openCardEditor(context, editing: c),
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(c),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          GestureDetector(
            onTap: () => setState(() => _showFull = !_showFull),
            child: BankCardView(card: c, showFull: _showFull),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _showFull = !_showFull),
              icon: Icon(_showFull ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
              label: Text(_showFull ? 'Ocultar número' : 'Mostrar número'),
            ),
          ),
          const SizedBox(height: 6),
          ChartCard(
            title: 'Código QR',
            subtitle: c.qr != null ? 'QR guardado' : 'Generado con el número de la tarjeta',
            child: Column(
              children: [
                GestureDetector(onTap: () => _showQrFull(c), child: CardQr(card: c, size: 200)),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _showQrFull(c),
                  icon: const Icon(Icons.fullscreen_rounded),
                  label: const Text('Mostrar en grande para escanear'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _InfoRow(
            icon: Icons.credit_card_rounded,
            label: 'Número',
            value: c.formattedNumber,
            onCopy: () => _copy(c.number, 'Número'),
          ),
          if (c.phone.isNotEmpty)
            _InfoRow(
              icon: Icons.phone_iphone_rounded,
              label: 'Teléfono',
              value: c.phone,
              onCopy: () => _copy(c.phone, 'Teléfono'),
            ),
          const SizedBox(height: 20),
          Center(
            child: FilledButton.icon(
              onPressed: () => _share(c),
              icon: const Icon(Icons.share_rounded, size: 20),
              label: const Text('Compartir tarjeta'),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, required this.onCopy});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: CircleAvatar(backgroundColor: AppColors.seleccion, child: Icon(icon, color: AppColors.accion, size: 20)),
          title: Text(label, style: TextStyle(fontSize: 12, color: AppColors.tenue)),
          subtitle: Text(value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.carbon, letterSpacing: 0.6)),
          trailing: IconButton(
            tooltip: 'Copiar',
            icon: Icon(Icons.copy_rounded, color: AppColors.accion),
            onPressed: onCopy,
          ),
        ),
      ),
    );
  }
}

/// Alta o edición de una tarjeta.
class CardEditorPage extends StatefulWidget {
  const CardEditorPage({super.key, this.editing});
  final BankCard? editing;

  @override
  State<CardEditorPage> createState() => _CardEditorPageState();
}

class _CardEditorPageState extends State<CardEditorPage> {
  late final _alias = TextEditingController(text: widget.editing?.alias ?? '');
  late final _number = TextEditingController(text: widget.editing?.number ?? '');
  late final _phone = TextEditingController(text: widget.editing?.phone ?? '');
  late String _bank = widget.editing?.bank ?? cardBanks.first;
  late int _color = widget.editing?.color ?? _cardColors.first.toARGB32();
  late Uint8List? _qr = widget.editing?.qr;
  bool _saving = false;

  @override
  void dispose() {
    _alias.dispose();
    _number.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _valid => _alias.text.trim().isNotEmpty && _number.text.length == 16;

  BankCard get _preview => BankCard(
        id: widget.editing?.id,
        alias: _alias.text.trim().isEmpty ? 'Mi tarjeta' : _alias.text.trim(),
        bank: _bank,
        number: _number.text.isEmpty ? '0000000000000000' : _number.text.padRight(16, '•'),
        phone: _phone.text.trim(),
        color: _color,
        qr: _qr,
        createdAt: widget.editing?.createdAt ?? DateTime.now(),
      );

  Future<void> _pickQr() async {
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
              subtitle: const Text('Por ejemplo, la captura del QR de Transfermóvil'),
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
      // Se guarda reducida (sigue siendo escaneable) para no llenar la base de datos.
      final f = await ImagePicker().pickImage(source: source, maxWidth: 900, maxHeight: 900, imageQuality: 90);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      setState(() => _qr = bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No se pudo abrir la galería o la cámara')));
      }
    }
  }

  Future<void> _save() async {
    if (!_valid) return;
    setState(() => _saving = true);
    final s = context.read<AppState>();
    final e = widget.editing;
    final card = BankCard(
      id: e?.id,
      alias: _alias.text.trim(),
      bank: _bank,
      number: _number.text,
      phone: _phone.text.trim(),
      color: _color,
      qr: _qr,
      createdAt: e?.createdAt ?? DateTime.now(),
    );
    await s.saveCard(card);
    if (!mounted) return;
    savedFeedback(context);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final label = TextStyle(fontWeight: FontWeight.w700, color: AppColors.grafito, fontSize: 13);
    return Scaffold(
      appBar: CurvedAppBar(title: widget.editing == null ? 'Nueva tarjeta' : 'Editar tarjeta'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          BankCardView(card: _preview, showFull: true),
          const SizedBox(height: 22),
          Text('Nombre de la tarjeta', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _alias,
            maxLength: 24,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Ej. Mi tarjeta CUP, Sueldo…', counterText: ''),
          ),
          const SizedBox(height: 16),
          Text('Banco', style: label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final b in cardBanks)
                ChoiceChip(
                  label: Text(b),
                  selected: _bank == b,
                  onSelected: (_) => setState(() => _bank = b),
                  selectedColor: AppColors.accion,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _bank == b ? AppColors.sobreAccion : AppColors.carbon),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Número de la tarjeta (16 dígitos)', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _number,
            keyboardType: TextInputType.number,
            maxLength: 16,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: '9200 0000 0000 0000',
              counterText: '${_number.text.length}/16',
            ),
          ),
          const SizedBox(height: 8),
          Text('Teléfono asociado (opcional)', style: label),
          const SizedBox(height: 8),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            maxLength: 12,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+]'))],
            decoration: const InputDecoration(hintText: 'Ej. 5xxxxxxx', counterText: ''),
          ),
          const SizedBox(height: 16),
          Text('Color', style: label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final col in _cardColors)
                GestureDetector(
                  onTap: () => setState(() => _color = col.toARGB32()),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: col,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _color == col.toARGB32() ? AppColors.carbon : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Código QR', style: label),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                if (_qr != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(_qr!, width: 72, height: 72, fit: BoxFit.cover),
                  )
                else
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(color: AppColors.seleccion, borderRadius: BorderRadius.circular(8)),
                    child: Icon(Icons.qr_code_2_rounded, color: AppColors.accion, size: 36),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _qr == null ? 'Sin QR guardado' : 'QR guardado',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        _qr == null
                            ? 'Sube la captura de tu QR de Transfermóvil. Si no, se genera uno con el número.'
                            : 'Se mostrará para que te escaneen.',
                        style: TextStyle(fontSize: 12, color: AppColors.tenue),
                      ),
                      Row(
                        children: [
                          TextButton(onPressed: _pickQr, child: Text(_qr == null ? 'Subir QR' : 'Cambiar')),
                          if (_qr != null)
                            TextButton(
                              onPressed: () => setState(() => _qr = null),
                              child: Text('Quitar', style: TextStyle(color: AppColors.peligro)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Center(
            child: FilledButton(
              onPressed: _valid && !_saving ? _save : null,
              child: const Text('Guardar tarjeta'),
            ),
          ),
          if (!_valid)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Escribe un nombre y los 16 dígitos de la tarjeta.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.tenue),
              ),
            ),
        ],
      ),
    );
  }
}

/// Página con todas las tarjetas guardadas (desde Ajustes).
class CardsListPage extends StatelessWidget {
  const CardsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cards = context.watch<AppState>().cards;
    return Scaffold(
      appBar: const CurvedAppBar(title: 'Mis tarjetas'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openCardEditor(context),
        icon: const Icon(Icons.add_card_rounded),
        label: const Text('Añadir tarjeta'),
      ),
      body: cards.isEmpty
          ? const EmptyState(
              icon: Icons.credit_card_rounded,
              text: 'Guarda el número y el QR de tus tarjetas para tenerlos siempre a mano, sin internet.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(height: 18),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CardDetailPage(cardId: cards[i].id!)),
                ),
                child: BankCardView(card: cards[i]),
              ),
            ),
    );
  }
}
