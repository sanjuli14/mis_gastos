import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Teclado numérico propio (1-9, coma, 0, borrar).
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({super.key, required this.onKey, this.onLongDelete, this.onDone});
  final ValueChanged<String> onKey;
  final VoidCallback? onLongDelete;
  final VoidCallback? onDone;

  static const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '0', '⌫'];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.gris,
      padding: EdgeInsets.fromLTRB(12, 4, 12, 8 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onDone != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onDone, child: const Text('Listo')),
            ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.4,
            children: [
              for (final k in _keys)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onKey(k),
                  onLongPress: k == '⌫' ? onLongDelete : null,
                  child: Center(
                    child: k == '⌫'
                        ? const Icon(Icons.backspace_outlined, color: AppColors.carbon)
                        : Text(
                            k,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: AppColors.carbon),
                          ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
