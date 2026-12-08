import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

const orderMuted = Color(0xFF4A5170);

/// One color per order status (same colors as the delivery screens).
Color orderColor(String status) {
  switch (status) {
    case 'Pending':
      return const Color(0xFFF2A33A);
    case 'Processing':
      return const Color(0xFF4A6FD8);
    case 'Shipped':
      return const Color(0xFFE08A1E);
    case 'Delivered':
      return const Color(0xFF2E9E5B);
    default:
      return Colors.grey;
  }
}

IconData orderIcon(String status) {
  switch (status) {
    case 'Pending':
      return Icons.schedule_rounded;
    case 'Processing':
      return Icons.inventory_2_outlined;
    case 'Shipped':
      return Icons.local_shipping_outlined;
    case 'Delivered':
      return Icons.check_circle_outline_rounded;
    default:
      return Icons.receipt_long_outlined;
  }
}

BoxDecoration orderCardDeco() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: AppTheme.navy.withValues(alpha: 0.07),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    );

/// Colored pill with the status name.
class OrderStatusPill extends StatelessWidget {
  final String status;
  const OrderStatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = orderColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(orderIcon(status), size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            status,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cards fade and slide up one after the other.
class FadeSlideIn extends StatelessWidget {
  final int index;
  final Widget child;
  const FadeSlideIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final step = index > 6 ? 6 : index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + step * 80),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Soft lavender background with waves, same as the Home and Dashboard.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _BgPainter())),
        child,
      ],
    );
  }
}

class _BgPainter extends CustomPainter {
  const _BgPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF9F9FF), Color(0xFFEEF0FF)],
        ).createShader(rect),
    );

    final topBlob = Path()
      ..moveTo(w * 0.55, 0)
      ..cubicTo(w * 0.62, h * 0.04, w * 0.82, h * 0.03, w * 0.90, h * 0.07)
      ..cubicTo(w * 0.96, h * 0.10, w * 0.99, h * 0.12, w, h * 0.13)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(
      topBlob,
      Paint()..color = const Color(0xFF6C7BE8).withValues(alpha: 0.10),
    );

    final wave1 = Path()
      ..moveTo(0, h * 0.90)
      ..cubicTo(w * 0.25, h * 0.84, w * 0.55, h * 0.96, w, h * 0.86)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave1,
      Paint()..color = const Color(0xFF6C7BE8).withValues(alpha: 0.08),
    );
    final wave2 = Path()
      ..moveTo(0, h * 0.95)
      ..cubicTo(w * 0.30, h * 0.90, w * 0.65, h * 1.0, w, h * 0.93)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave2,
      Paint()..color = const Color(0xFF6C7BE8).withValues(alpha: 0.07),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}