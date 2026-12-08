import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/sales_report.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/status_badge.dart';

const _bg = Color(0xFFF7F7FF);
const _muted = Color(0xFF4A5170);
const _blue = Color(0xFF4A6FD8);
const _green = Color(0xFF2E9E5B);
const _purple = Color(0xFF7C5CE0);
const _amber = Color(0xFFF08A24);
const _chipBg = Color(0xFFE9EAF8);

BoxDecoration _cardDeco() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: AppTheme.navy.withValues(alpha: 0.07),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  // Created once so the stream is not recreated on every rebuild.
  late final Stream<List<AppOrder>> _orders = OrderService().allOrders();

  // Starts with the current month up to today.
  late DateTimeRange _range = () {
    final now = DateTime.now();
    return DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month, now.day),
    );
  }();
  bool _deliveredOnly = false;
  bool _generating = false;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  /// Orders inside the chosen dates (and status filter).
  List<AppOrder> _filter(List<AppOrder> all) {
    final start =
        DateTime(_range.start.year, _range.start.month, _range.start.day);
    // The end date is included for the whole day.
    final end = DateTime(_range.end.year, _range.end.month, _range.end.day)
        .add(const Duration(days: 1));
    return all.where((o) {
      final inRange = !o.createdAt.isBefore(start) && o.createdAt.isBefore(end);
      final statusOk = !_deliveredOnly || o.status == 'Delivered';
      return inRange && statusOk;
    }).toList();
  }

  Future<void> _generate(List<AppOrder> orders) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _generating = true);
    try {
      final bytes = await buildSalesReportPdf(
        start: _range.start,
        end: _range.end,
        deliveredOnly: _deliveredOnly,
        orders: orders,
      );
      // Opens the system preview, where the admin can save, share or print.
      await Printing.layoutPdf(
        name: 'StyleNest_Sales_Report',
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not generate the report: $e')),
      );
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: StreamBuilder<List<AppOrder>>(
        stream: _orders,
        builder: (context, snap) {
          if (snap.hasError) {
            return Scaffold(
              backgroundColor: _bg,
              appBar: const GradientAppBar(title: 'Sales Reports'),
              body: Center(child: Text('Error: ${snap.error}')),
            );
          }
          if (!snap.hasData) {
            return const Scaffold(
              backgroundColor: _bg,
              appBar: GradientAppBar(title: 'Sales Reports'),
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final orders = _filter(snap.data!);
          final summary = SalesSummary.from(orders);

          return Scaffold(
            backgroundColor: _bg,
            appBar: GradientAppBar(
              title: 'Sales Reports',
              subtitle: '${shortDate(_range.start)}  -  ${shortDate(_range.end)}',
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Date range
                Container(
                  decoration: _cardDeco(),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _pickRange,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _purple.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.date_range,
                                  size: 20, color: _purple),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Date range',
                                      style: TextStyle(
                                          fontSize: 11.5, color: _muted)),
                                  Text(
                                    '${shortDate(_range.start)}  -  ${shortDate(_range.end)}',
                                    style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.navy),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                color: AppTheme.navy),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('All orders')),
                      ButtonSegment(
                          value: true, label: Text('Delivered only')),
                    ],
                    selected: {_deliveredOnly},
                    onSelectionChanged: (s) =>
                        setState(() => _deliveredOnly = s.first),
                    style: SegmentedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.navy,
                      selectedBackgroundColor: AppTheme.navy,
                      selectedForegroundColor: Colors.white,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        icon: Icons.payments_outlined,
                        color: _blue,
                        label: 'Total Sales',
                        value: peso(summary.totalSales),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatTile(
                        icon: Icons.receipt_long_outlined,
                        color: _green,
                        label: 'Orders',
                        value: '${summary.orderCount}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        icon: Icons.shopping_bag_outlined,
                        color: _purple,
                        label: 'Items Sold',
                        value: '${summary.itemsSold}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatTile(
                        icon: Icons.trending_up_rounded,
                        color: _amber,
                        label: 'Average Order',
                        value: peso(summary.averageOrder),
                      ),
                    ),
                  ],
                ),
                if (summary.topProducts.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const _SectionTitle('Top Selling Products'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: _cardDeco(),
                    child: Column(
                      children: [
                        for (var i = 0; i < summary.topProducts.length; i++)
                          _topRow(i + 1, summary.topProducts[i]),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                _SectionTitle('Orders (${orders.length})'),
                const SizedBox(height: 10),
                if (orders.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    decoration: _cardDeco(),
                    child: Column(
                      children: [
                        Icon(Icons.inbox_outlined,
                            size: 38, color: Colors.grey.shade400),
                        const SizedBox(height: 8),
                        Text('No orders in this period.',
                            style: TextStyle(color: Colors.grey.shade600)),
                      ],
                    ),
                  )
                else
                  for (final o in orders) _orderRow(o),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ElevatedButton.icon(
                  onPressed: (orders.isEmpty || _generating)
                      ? null
                      : () => _generate(orders),
                  icon: _generating
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Generate PDF Report'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.navy,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        AppTheme.navy.withValues(alpha: 0.35),
                    disabledForegroundColor: Colors.white70,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(54),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _topRow(int rank, ProductSales p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: _chipBg,
              shape: BoxShape.circle,
            ),
            child: Text('$rank',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppTheme.navy)),
                Text('${p.quantity} sold',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
          ),
          Text(peso(p.revenue),
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppTheme.navy)),
        ],
      ),
    );
  }

  Widget _orderRow(AppOrder o) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.orderNumber,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: AppTheme.navy)),
                const SizedBox(height: 2),
                Text('${shortDate(o.createdAt)} \u2022 ${o.fullName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(peso(o.total),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(height: 4),
              StatusBadge(o.status),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(
            fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.navy));
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: 12),
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy)),
          ),
        ],
      ),
    );
  }
}