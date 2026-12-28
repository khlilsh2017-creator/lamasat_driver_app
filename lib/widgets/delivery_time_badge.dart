import 'package:flutter/material.dart';
import '../utils/delivery_time_utils.dart';

class DeliveryTimeBadge extends StatelessWidget {
  final DeliveryTimeInfo info;
  final bool compact;

  const DeliveryTimeBadge({
    super.key,
    required this.info,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: info.color.withAlpha(26),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: info.color.withAlpha(110), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            info.icon,
            size: compact ? 13.5 : 15,
            color: info.color,
          ),
          const SizedBox(width: 4),
          Text(
            info.label,
            style: TextStyle(
              color: info.color,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
