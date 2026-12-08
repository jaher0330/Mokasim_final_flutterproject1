import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/order_ui.dart';

class OrderDetailsScreen extends StatelessWidget {
  final String orderId;
  final bool adminMode;
  const OrderDetailsScreen({
    super.key,
    required this.orderId,
    this.adminMode = false,
  });

  Future<void> _updateStatus(
      BuildContext context, AppOrder order, String status) async {
    if (status == order.status) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await OrderService().updateStatus(order.id, status);
      messenger.showSnackBar(
        SnackBar(content: Text('Order status updated to $status')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not update the status: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FF),
        body: AppBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: AppTheme.navy, size: 26),
                        onPressed: () => Navigator.maybePop(context),
                      ),
                      const SizedBox(width: 2),
                      const Text('Order Details',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navy)),
                    ],
                  ),
                ),
                Expanded(
                  child: StreamBuilder<AppOrder?>(
                    stream: OrderService().orderStream(orderId),
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return Center(child: Text('Error: ${snap.error}'));
                      }
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(
                            child: CircularProgressIndicator());
                      }
                      final o = snap.data;
                      if (o == null) {
                        return const Center(child: Text('Order not found'));
                      }
                      return _content(context, o);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AppOrder o) {
    final color = orderColor(o.status);
    final showCodNote = o.isCod && o.status != 'Delivered';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(18),
          decoration: orderCardDeco(),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(orderIcon(o.status), color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.orderNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.navy)),
                    const SizedBox(height: 2),
                    Text(o.dateText,
                        style: const TextStyle(
                            fontSize: 13, color: orderMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusPill(o.status),
            ],
          ),
        ),

        if (adminMode) ...[
          const SizedBox(height: 16),
          _Card(
            title: 'Update Status',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in AppOrder.statuses)
                  ChoiceChip(
                    label: Text(s),
                    selected: o.status == s,
                    showCheckmark: false,
                    selectedColor: AppTheme.navy,
                    backgroundColor: const Color(0xFFF1F2FA),
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: o.status == s ? Colors.white : AppTheme.navy,
                    ),
                    onSelected: (_) => _updateStatus(context, o, s),
                  ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        _Card(title: 'Order Status', child: _timeline(o)),

        const SizedBox(height: 16),
        _Card(
          title: 'Items (${o.items.length})',
          child: Column(
            children: [
              for (var i = 0; i < o.items.length; i++) ...[
                if (i > 0)
                  Divider(height: 20, color: Colors.grey.shade200),
                _itemRow(o.items[i]),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),
        _Card(
          title: 'Delivery Information',
          child: Column(
            children: [
              _InfoLine(icon: Icons.person_outline, text: o.fullName),
              _InfoLine(icon: Icons.phone_outlined, text: o.contactNumber),
              _InfoLine(icon: Icons.location_on_outlined, text: o.address),
            ],
          ),
        ),

        const SizedBox(height: 16),
        _Card(
          title: 'Payment',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.payments_outlined,
                      size: 20, color: AppTheme.navy),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(o.paymentMethod,
                        style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.navy)),
                  ),
                ],
              ),
              if (showCodNote) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE08A1E).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Please prepare ${peso(o.total)} in cash for the rider.',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB26A00)),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _row('Subtotal', o.subtotal),
              _row('Delivery Fee', o.deliveryFee),
              Divider(height: 22, color: Colors.grey.shade200),
              _row('Total', o.total, bold: true),
            ],
          ),
        ),
      ],
    );
  }

  /// Vertical timeline: Pending, Processing, Shipped, Delivered.
  Widget _timeline(AppOrder o) {
    final steps = AppOrder.statuses;
    final current = steps.indexOf(o.status);
    final color = orderColor(o.status);

    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 30,
                  child: Column(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= current ? color : Colors.white,
                          border: Border.all(
                            color: i <= current
                                ? color
                                : Colors.grey.shade300,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          i <= current
                              ? Icons.check_rounded
                              : orderIcon(steps[i]),
                          size: 16,
                          color: i <= current
                              ? Colors.white
                              : Colors.grey.shade400,
                        ),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: i < current ? color : Colors.grey.shade200,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                        bottom: i < steps.length - 1 ? 16 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i],
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: i == current
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: i <= current
                                ? AppTheme.navy
                                : Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppOrder.statusDescriptions[steps[i]] ?? '',
                          style: TextStyle(
                              fontSize: 12.5, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _itemRow(dynamic i) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 62,
            height: 62,
            color: AppTheme.softBlue,
            child: CachedNetworkImage(
              imageUrl: i.imageUrl,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) =>
                  const Icon(Icons.image_not_supported_outlined),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(i.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.navy)),
              const SizedBox(height: 3),
              Text('Size ${i.size}  \u2022  ${i.color}  \u2022  x${i.quantity}',
                  style: const TextStyle(fontSize: 12.5, color: orderMuted)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(peso(i.total),
            style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.navy)),
      ],
    );
  }

  Widget _row(String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                fontSize: bold ? 16 : 14,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: bold ? AppTheme.navy : orderMuted,
              )),
          Text(peso(value),
              style: TextStyle(
                fontSize: bold ? 20 : 14,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: AppTheme.navy,
              )),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final Widget child;
  const _Card({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: orderCardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navy)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final has = text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppTheme.navy),
          const SizedBox(width: 12),
          Expanded(
            child: Text(has ? text : 'Not set',
                style: TextStyle(
                    fontSize: 14,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: has ? AppTheme.navy : Colors.grey.shade500)),
          ),
        ],
      ),
    );
  }
}