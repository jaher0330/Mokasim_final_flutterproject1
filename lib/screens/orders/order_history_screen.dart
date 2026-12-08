import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/order_ui.dart';
import 'order_details_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  // Created once so the stream is not recreated on every rebuild.
  late final Stream<List<AppOrder>> _orders =
      OrderService().userOrders(FirebaseAuth.instance.currentUser!.uid);

  String _filter = 'All';

  void _open(AppOrder o) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OrderDetailsScreen(orderId: o.id)),
    );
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
                _topBar(),
                Expanded(
                  child: StreamBuilder<List<AppOrder>>(
                    stream: _orders,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return Center(child: Text('Error: ${snap.error}'));
                      }
                      if (!snap.hasData) {
                        return const Center(
                            child: CircularProgressIndicator());
                      }
                      return _body(snap.data!);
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

  Widget _topBar() {
    return Padding(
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
          const Text('My Orders',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navy)),
        ],
      ),
    );
  }

  Widget _body(List<AppOrder> orders) {
    if (orders.isEmpty) {
      return _Empty(
        icon: Icons.receipt_long_outlined,
        title: 'You have no orders yet',
        hint: 'When you place an order, you can track it here.',
        buttonText: 'Start Shopping',
        onButton: () => Navigator.maybePop(context),
      );
    }

    final counts = {
      for (final s in AppOrder.statuses)
        s: orders.where((o) => o.status == s).length,
    };
    final inProgress = orders.where((o) => o.status != 'Delivered').length;

    // If the chosen status no longer has orders, go back to showing all.
    final filter =
        (_filter != 'All' && (counts[_filter] ?? 0) == 0) ? 'All' : _filter;
    final shown = filter == 'All'
        ? orders
        : orders.where((o) => o.status == filter).toList();

    final summary =
        '${orders.length} ${orders.length == 1 ? 'order' : 'orders'}'
        '${inProgress > 0 ? '  \u2022  $inProgress in progress' : ''}';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(summary,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: orderMuted)),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _FilterChip(
                label: 'All',
                count: orders.length,
                selected: filter == 'All',
                onTap: () => setState(() => _filter = 'All'),
              ),
              for (final s in AppOrder.statuses)
                if ((counts[s] ?? 0) > 0)
                  _FilterChip(
                    label: s,
                    count: counts[s]!,
                    selected: filter == s,
                    onTap: () => setState(() => _filter = s),
                  ),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? _Empty(
                  icon: Icons.search_off_rounded,
                  title: 'No $filter orders',
                  hint: 'Try a different filter.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => FadeSlideIn(
                    key: ValueKey(shown[i].id),
                    index: i,
                    child: _OrderCard(
                      order: shown[i],
                      onTap: () => _open(shown[i]),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppTheme.navy : Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppTheme.navy.withValues(alpha: selected ? 0.30 : 0.06),
                blurRadius: selected ? 12 : 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : AppTheme.navy,
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final AppOrder order;
  final VoidCallback onTap;
  const _OrderCard({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = orderColor(order.status);
    final steps = AppOrder.statuses;
    final current = steps.indexOf(order.status);
    final desc = AppOrder.statusDescriptions[order.status] ?? '';
    final count = order.itemCount;
    final radius = BorderRadius.circular(22);

    return Container(
      decoration: orderCardDeco(),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 6, color: color),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(order.orderNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.navy)),
                              ),
                              const SizedBox(width: 8),
                              OrderStatusPill(order.status),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.calendar_today_outlined,
                                  size: 14, color: Colors.grey.shade600),
                              const SizedBox(width: 6),
                              Text(order.dateText,
                                  style: const TextStyle(
                                      fontSize: 13, color: orderMuted)),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Progress: one segment per status.
                          Row(
                            children: [
                              for (var i = 0; i < steps.length; i++)
                                Expanded(
                                  child: Container(
                                    height: 5,
                                    margin: EdgeInsets.only(
                                        right: i == steps.length - 1 ? 0 : 4),
                                    decoration: BoxDecoration(
                                      color: i <= current
                                          ? color
                                          : Colors.grey.shade200,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (desc.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(desc,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: color)),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Icon(Icons.shopping_bag_outlined,
                                  size: 17, color: orderMuted),
                              const SizedBox(width: 6),
                              Text('$count ${count == 1 ? 'item' : 'items'}',
                                  style: const TextStyle(
                                      fontSize: 13, color: orderMuted)),
                              const Spacer(),
                              Text(peso(order.total),
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.navy)),
                              const SizedBox(width: 8),
                              Container(
                                width: 30,
                                height: 30,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF1F2FA),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.navy,
                                    size: 22),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final String? buttonText;
  final VoidCallback? onButton;
  const _Empty({
    required this.icon,
    required this.title,
    required this.hint,
    this.buttonText,
    this.onButton,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.navy.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 48, color: AppTheme.navy),
              ),
            ),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy)),
            const SizedBox(height: 4),
            Text(hint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: orderMuted)),
            if (buttonText != null) ...[
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: onButton,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
                child: Text(buttonText!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}