import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/sales_report.dart';
import '../../widgets/status_badge.dart';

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
    final start = DateTime(_range.start.year, _range.start.month, _range.start.day);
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
    return StreamBuilder<List<AppOrder>>(
      stream: _orders,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Sales Reports')),
            body: Center(child: Text('Error: ${snap.error}')),
          );
        }
        if (!snap.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Sales Reports')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final orders = _filter(snap.data!);
        final summary = SalesSummary.from(orders);

        return Scaffold(
          appBar: AppBar(title: const Text('Sales Reports')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OutlinedButton.icon(
                onPressed: _pickRange,
                icon: const Icon(Icons.date_range),
                label: Text(
                  '${shortDate(_range.start)}  -  ${shortDate(_range.end)}',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppTheme.navy,
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('All orders')),
                  ButtonSegment(value: true, label: Text('Delivered only')),
                ],
                selected: {_deliveredOnly},
                onSelectionChanged: (s) =>
                    setState(() => _deliveredOnly = s.first),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                        label: 'Total Sales', value: peso(summary.totalSales)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                        label: 'Orders', value: '${summary.orderCount}'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                        label: 'Items Sold', value: '${summary.itemsSold}'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                        label: 'Average Order',
                        value: peso(summary.averageOrder)),
                  ),
                ],
              ),
              if (summary.topProducts.isNotEmpty) ...[
                const SizedBox(height: 24),
                const Text('Top Selling Products',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (var i = 0; i < summary.topProducts.length; i++)
                  _topRow(i + 1, summary.topProducts[i]),
              ],
              const SizedBox(height: 24),
              Text('Orders (${orders.length})',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (orders.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text('No orders in this period.',
                        style: TextStyle(color: Colors.grey.shade600)),
                  ),
                )
              else
                for (final o in orders) _orderRow(o),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ElevatedButton.icon(
                onPressed:
                    (orders.isEmpty || _generating) ? null : () => _generate(orders),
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
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _topRow(int rank, ProductSales p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppTheme.softBlue,
            child: Text('$rank',
                style: const TextStyle(fontSize: 12, color: AppTheme.navy)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(p.name,
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Text('${p.quantity} sold',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          const SizedBox(width: 12),
          Text(peso(p.revenue),
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _orderRow(AppOrder o) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.orderNumber,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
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
                      fontWeight: FontWeight.bold, color: AppTheme.navy)),
              const SizedBox(height: 4),
              StatusBadge(o.status),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}