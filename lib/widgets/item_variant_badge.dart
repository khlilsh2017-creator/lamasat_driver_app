import 'package:flutter/material.dart';
import '../models/driver_models.dart';

/// شارة بصرية بارزة لتمييز الشكل/اللون/المقاس المستقل مقابل الطقم الكامل
class ItemVariantBadge extends StatelessWidget {
  final OrderItem item;
  final bool compact;

  const ItemVariantBadge({
    super.key,
    required this.item,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!item.hasVariantLabel && !item.isFullSet) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isVariant = item.hasVariantLabel;

    final Color accent = isVariant
        ? (isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5))
        : (isDark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB));
    final Color bg = isVariant
        ? const Color(0xFF4F46E5).withAlpha(isDark ? 60 : 24)
        : const Color(0xFF2563EB).withAlpha(isDark ? 60 : 24);
    final Color border = isVariant
        ? const Color(0xFF4F46E5).withAlpha(isDark ? 140 : 90)
        : const Color(0xFF2563EB).withAlpha(isDark ? 140 : 90);

    final String label = isVariant
        ? '🎨 ${item.variantLabel!.trim()}'
        : '📦 طقم كامل';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: compact ? 10.5 : 11.5,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
      ),
    );
  }
}
