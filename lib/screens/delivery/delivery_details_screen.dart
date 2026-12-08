import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/contact_actions.dart';
import '../../utils/format.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/status_badge.dart';
import 'confirm_delivery_screen.dart';

const _green = Color(0xFF2E9E5B);
const _orange = Color(0xFFE08A1E);

class DeliveryDetailsScreen extends StatefulWidget {
  final String orderId;
  const DeliveryDetailsScreen({super.key, required this.orderId});

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  // Live stream, so the screen updates right after the status changes.
  late final Stream<AppOrder?> _stream =
      OrderService().orderStream(widget.orderId);
  bool _busy = false;

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _markShipped() async {
    setState(() => _busy = true);
    try {
      await OrderService().markShipped(widget.orderId);
      _msg('Order marked as Shipped');
    } catch (e) {
      _msg('Could not update the order: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppOrder?>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Order')),
            body: Center(child: Text('Error: ${snap.error}')),
          );
        }
        if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Order')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final order = snap.data;
        if (order == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Order')),
            body: const Center(child: Text('This order no longer exists.')),
          );
        }

        return Scaffold(
          appBar: AppBar(title: Text('Order ${order.orderNumber}')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _statusHeader(order),
              const SizedBox(height: 12),
              _paymentBanner(order),
              const SizedBox(height: 12),
              _card(
                title: 'Customer',
                children: [
                  _contactRow(Icons.person_outline, order.fullName),
                  _contactRow(
                    Icons.phone_outlined,
                    order.contactNumber,
                    action: IconButton.filledTonal(
                      tooltip: 'Call customer',
                      icon: const Icon(Icons.call_outlined, size: 20),
                      onPressed: () => callNumber(context, order.contactNumber),
                    ),
                  ),
                  _contactRow(Icons.location_on_outlined, order.address),
                ],
              ),
              const SizedBox(height: 12),
              _card(
                title: 'Items (${order.itemCount})',
                children: [
                  for (final i in order.items) _itemRow(i),
                  const Divider(height: 24),
                  _totalRow('Subtotal', peso(order.subtotal)),
                  _totalRow('Delivery Fee', peso(order.deliveryFee)),
                  _totalRow('Total', peso(order.total), bold: true),
                ],
              ),
              const SizedBox(height: 20),
              _Stepper(status: order.status),
              if (order.proofImageUrl.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text('Proof of delivery',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: AppTheme.navy)),
                const SizedBox(height: 8),
                ProofPhoto(url: order.proofImageUrl),
              ],
              const SizedBox(height: 8),
            ],
          ),
          bottomNavigationBar: _bottomButton(order),
        );
      },
    );
  }

  Widget _statusHeader(AppOrder order) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ordered ${shortDateTime(order.createdAt)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                if (order.deliveredAt != null) ...[
                  const SizedBox(height: 2),
                  Text('Delivered ${shortDateTime(order.deliveredAt!)}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _green)),
                ],
              ],
            ),
          ),
          StatusBadge(order.status),
        ],
      ),
    );
  }

  /// Tells the rider clearly how much cash to collect (if any).
  Widget _paymentBanner(AppOrder order) {
    Color color = _green;
    IconData icon = Icons.verified_outlined;
    String text = 'Paid via ${order.paymentMethod}. No cash to collect.';

    if (order.isCod) {
      if (order.status == 'Delivered') {
        color = order.paymentReceived ? _green : _orange;
        icon = Icons.payments_outlined;
        text = order.paymentReceived
            ? 'Cash received: ${peso(order.total)}'
            : 'Cash on Delivery: ${peso(order.total)} (not recorded as received)';
      } else {
        color = _orange;
        icon = Icons.payments_outlined;
        text = 'Collect ${peso(order.total)} in cash from the customer';
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _contactRow(IconData icon, String text, {Widget? action}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Expanded(child: Text(text.isEmpty ? '-' : text)),
          ?action,
        ],
      ),
    );
  }

  Widget _itemRow(OrderItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 52,
              height: 52,
              color: AppTheme.softBlue,
              child: item.imageUrl.isEmpty
                  ? const Icon(Icons.image_not_supported_outlined, size: 20)
                  : CachedNetworkImage(
                      imageUrl: item.imageUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(
                          Icons.image_not_supported_outlined,
                          size: 20),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${item.size}  \u2022  ${item.color}  \u2022  x${item.quantity}',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
          ),
          Text(peso(item.total),
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool bold = false}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: bold ? 15 : 13,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _bottomButton(AppOrder order) {
    final ButtonStyle style = ElevatedButton.styleFrom(
      backgroundColor: AppTheme.navy,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

    Widget? button;
    if (order.status == 'Processing') {
      button = ElevatedButton(
        onPressed: _busy ? null : _markShipped,
        style: style,
        child: _busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : const Text('Mark as Shipped'),
      );
    } else if (order.status == 'Shipped') {
      button = ElevatedButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ConfirmDeliveryScreen(order: order),
          ),
        ),
        style: style,
        child: const Text('Confirm Delivery'),
      );
    }
    if (button == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(padding: const EdgeInsets.all(16), child: button),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppTheme.navy)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

/// Processing - Shipped - Delivered progress indicator.
class _Stepper extends StatelessWidget {
  final String status;
  const _Stepper({required this.status});

  static const _steps = ['Processing', 'Shipped', 'Delivered'];

  @override
  Widget build(BuildContext context) {
    final current = _steps.indexOf(status);
    final children = <Widget>[];
    for (var i = 0; i < _steps.length; i++) {
      final reached = i <= current;
      children.add(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 10,
              backgroundColor: reached ? AppTheme.navy : Colors.grey.shade300,
              child: reached
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
            const SizedBox(height: 4),
            Text(
              _steps[i],
              style: TextStyle(
                fontSize: 11,
                fontWeight: i == current ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      );
      if (i < _steps.length - 1) {
        children.add(
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Divider(
                thickness: 2,
                color: i < current ? AppTheme.navy : Colors.grey.shade300,
              ),
            ),
          ),
        );
      }
    }
    return Row(children: children);
  }
}