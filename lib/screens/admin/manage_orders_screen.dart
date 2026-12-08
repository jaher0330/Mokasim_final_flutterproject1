import 'package:flutter/material.dart';
import '../../models/app_user.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/status_badge.dart';

class ManageOrdersScreen extends StatefulWidget {
  const ManageOrdersScreen({super.key});

  @override
  State<ManageOrdersScreen> createState() => _ManageOrdersScreenState();
}

class _ManageOrdersScreenState extends State<ManageOrdersScreen> {
  static const _tabs = ['All', 'Pending', 'Processing', 'Shipped', 'Delivered'];

  // Created once so the stream is not recreated on every rebuild.
  late final Stream<List<AppOrder>> _orders = OrderService().allOrders();

  /// Lets the admin pick a delivery staff member, then confirms the order.
  Future<void> _confirmAndAssign(AppOrder order) async {
    final messenger = ScaffoldMessenger.of(context);
    final staff = await showDialog<AppUser>(
      context: context,
      builder: (_) => const _AssignDialog(),
    );
    if (staff == null) return;

    try {
      await OrderService().confirmAndAssign(order: order, staff: staff);
      messenger.showSnackBar(SnackBar(
        content: Text('${order.orderNumber} confirmed and assigned to ${staff.name}'),
      ));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not confirm the order: $e')),
      );
    }
  }

  /// Shows the customer's GCash receipt so the admin can verify the payment.
  Future<void> _verifyPayment(AppOrder order) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify GCash payment'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.orderNumber,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Amount: ${peso(order.total)}'),
              Text('Reference no.: ${order.gcashReference}'),
              const SizedBox(height: 12),
              SizedBox(
                width: 260,
                child: order.paymentProofUrl.isEmpty
                    ? const Text('No receipt was uploaded.')
                    : ProofPhoto(url: order.paymentProofUrl, height: 240),
              ),
              const SizedBox(height: 12),
              Text(
                'Check the amount and reference number in your GCash app '
                'before verifying.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Mark as Verified'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await OrderService().verifyPayment(order.id);
      messenger.showSnackBar(const SnackBar(
        content: Text('Payment verified. You can now confirm and assign the order.'),
      ));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not verify the payment: $e')),
      );
    }
  }

  void _showDetails(AppOrder order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _OrderSheet(order: order),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: GradientAppBar(
          title: 'Orders',
          subtitle: 'Review, confirm and track orders',
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(58),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                dividerColor: Colors.transparent,
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                unselectedLabelStyle:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                tabs: _tabs.map((t) => Tab(text: t)).toList(),
              ),
            ),
          ),
        ),
        body: StreamBuilder<List<AppOrder>>(
          stream: _orders,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text('Error: ${snap.error}'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snap.data!;
            return TabBarView(
              children: _tabs.map((tab) {
                final list = tab == 'All'
                    ? all
                    : all.where((o) => o.status == tab).toList();
                if (list.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: AppTheme.softBlue,
                          child: Icon(Icons.receipt_long_outlined,
                              size: 36, color: AppTheme.navy),
                        ),
                        SizedBox(height: 14),
                        Text('No orders here',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navy)),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                      16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => _card(list[i]),
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }

  Widget _card(AppOrder order) {
    final pending = order.status == 'Pending';
    final meta = TextStyle(fontSize: 12.5, color: Colors.grey.shade600);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(order.orderNumber,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navy)),
              StatusBadge(order.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(peso(order.total),
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.accent)),
          const SizedBox(height: 4),
          Text(
            '${order.itemCount} items \u2022 ${order.fullName} \u2022 ${order.dateText}',
            style: meta,
          ),
          if (order.assignedToName.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('Delivery: ${order.assignedToName}', style: meta),
          ],
          if (order.isGcash) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  order.paymentVerified
                      ? Icons.verified_outlined
                      : Icons.hourglass_top,
                  size: 14,
                  color: order.paymentVerified
                      ? Colors.green.shade700
                      : Colors.orange.shade800,
                ),
                const SizedBox(width: 4),
                Text(
                  order.paymentVerified
                      ? 'GCash \u2022 Payment verified'
                      : 'GCash \u2022 Awaiting verification',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: order.paymentVerified
                        ? Colors.green.shade700
                        : Colors.orange.shade800,
                  ),
                ),
              ],
            ),
          ],
          if (order.proofImageUrl.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.photo_camera_outlined,
                    size: 14, color: Colors.green.shade700),
                const SizedBox(width: 4),
                Text('Proof of delivery attached',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade700)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton(
                onPressed: () => _showDetails(order),
                style: ElevatedButton.styleFrom(
                  // The app theme makes buttons full width, so override it here.
                  minimumSize: const Size(0, 40),
                  elevation: 0,
                  backgroundColor: AppTheme.softBlue,
                  foregroundColor: AppTheme.navy,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                child: const Text('View Details'),
              ),
              if (pending) ...[
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => order.isGcash && !order.paymentVerified
                      ? _verifyPayment(order)
                      : _confirmAndAssign(order),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    backgroundColor: AppTheme.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  child: Text(order.isGcash && !order.paymentVerified
                      ? 'Verify Payment'
                      : 'Confirm & Assign'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Dialog that lists delivery staff accounts and returns the chosen one.
class _AssignDialog extends StatefulWidget {
  const _AssignDialog();

  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<_AssignDialog> {
  late final Stream<List<AppUser>> _staff = OrderService().deliveryStaff();
  AppUser? _selected;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Assign to delivery staff'),
      content: SizedBox(
        width: double.maxFinite,
        child: StreamBuilder<List<AppUser>>(
          stream: _staff,
          builder: (context, snap) {
            if (snap.hasError) {
              return Text('Could not load delivery staff.\n${snap.error}');
            }
            if (!snap.hasData) {
              return const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final staff = snap.data!;
            if (staff.isEmpty) {
              return const Text(
                'There are no delivery staff accounts yet. In Firebase, set '
                'the role of a user to "delivery" first.',
              );
            }
            return ListView.builder(
              shrinkWrap: true,
              itemCount: staff.length,
              itemBuilder: (_, i) {
                final s = staff[i];
                final selected = _selected?.uid == s.uid;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: AppTheme.navy,
                  ),
                  title: Text(s.name.isEmpty ? s.email : s.name),
                  subtitle: s.name.isEmpty ? null : Text(s.email),
                  onTap: () => setState(() => _selected = s),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.pop(context, _selected),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

/// Bottom sheet with the full details of one order.
class _OrderSheet extends StatelessWidget {
  final AppOrder order;
  const _OrderSheet({required this.order});

  Widget _row(String label, String value, {bool bold = false}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: bold ? 15 : 13,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(text,
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: AppTheme.navy)),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Order ${order.orderNumber}',
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navy)),
                StatusBadge(order.status),
              ],
            ),
            Text(order.dateText,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            _title('Customer'),
            Text(order.fullName),
            Text(order.contactNumber),
            Text(order.address),
            _title('Items'),
            for (final i in order.items)
              _row('${i.name} (${i.size}, ${i.color}) x${i.quantity}',
                  peso(i.total)),
            const Divider(height: 20),
            _row('Subtotal', peso(order.subtotal)),
            _row('Delivery Fee', peso(order.deliveryFee)),
            _row('Total', peso(order.total), bold: true),
            _title('Payment and delivery'),
            _row('Payment', order.paymentMethod),
            if (order.isGcash) ...[
              _row('GCash reference', order.gcashReference),
              _row('Payment status',
                  order.paymentVerified ? 'Verified' : 'Awaiting verification'),
              if (order.paymentProofUrl.isNotEmpty) ...[
                _title('GCash receipt'),
                ProofPhoto(url: order.paymentProofUrl),
              ],
            ],
            if (order.isCod && order.status == 'Delivered')
              _row('Payment received', order.paymentReceived ? 'Yes' : 'No'),
            if (order.assignedToName.isNotEmpty)
              _row('Delivery staff', order.assignedToName),
            if (order.proofImageUrl.isNotEmpty) ...[
              _title('Proof of delivery'),
              ProofPhoto(url: order.proofImageUrl),
            ],
          ],
        ),
      ),
    );
  }
}