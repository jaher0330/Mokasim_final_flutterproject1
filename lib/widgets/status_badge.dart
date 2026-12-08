import 'package:flutter/material.dart';

/// Small colored pill showing an order status (Pending, Processing, ...).
class StatusBadge extends StatelessWidget {
  final String status;
  const StatusBadge(this.status, {super.key});

  // status -> (background, text color)
  static const _colors = <String, (Color, Color)>{
    'Pending': (Color(0xFFFFF1D6), Color(0xFFB26A00)),
    'Processing': (Color(0xFFE3EAFB), Color(0xFF2F4FA3)),
    'Shipped': (Color(0xFFDDF3E4), Color(0xFF1E7B3C)),
    'Delivered': (Color(0xFFD9F0EE), Color(0xFF0F6F66)),
  };

  @override
  Widget build(BuildContext context) {
    final c = _colors[status] ?? (const Color(0xFFEAEAEA), const Color(0xFF555555));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.$1,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: c.$2,
        ),
      ),
    );
  }
}