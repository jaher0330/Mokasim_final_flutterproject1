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
const _red = Color(0xFFD64545);
const _orange = Color(0xFFE08A1E);
const _purple = Color(0xFF7C5CE0);
const _amber = Color(0xFFF08A24);
const _chipBg = Color(0xFFE9EAF8);

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// "Dec 2026"
String _monthLabel(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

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

/// Sales of one month, used by the comparison card.
class _MonthStat {
  final DateTime month;
  final double total;
  final int orders;
  const _MonthStat(this.month, this.total, this.orders);
}

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  // Created once so the stream is not recreated on every rebuild.
  late final Stream<List<AppOrder>> _orders = OrderService().allOrders();

  // The report covers whole months, from the first day of [_from]
  // to the last day of [_to] (never later than today).
  late DateTime _from = _thisMonth();
  late DateTime _to = _thisMonth();
  bool _deliveredOnly = false;
  bool _generating = false;

  static DateTime _thisMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  DateTime get _start => _from;

  DateTime get _end {
    final lastDay = DateTime(_to.year, _to.month + 1, 0);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return lastDay.isAfter(today) ? today : lastDay;
  }

  String get _rangeText =>
      _from == _to ? _monthLabel(_from) : '${_monthLabel(_from)}  -  ${_monthLabel(_to)}';

  Future<void> _pickMonth({required bool isFrom}) async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _MonthPickerSheet(
        title: isFrom ? 'From month' : 'To month',
        initial: isFrom ? _from : _to,
        maxMonth: _thisMonth(),
        minYear: 2024,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
        if (_to.isBefore(picked)) _to = picked;
      } else {
        _to = picked;
        if (_from.isAfter(picked)) _from = picked;
      }
    });
  }

  void _preset(int monthsBack, {bool yearToDate = false}) {
    final now = _thisMonth();
    setState(() {
      _to = now;
      _from = yearToDate
          ? DateTime(now.year, 1, 1)
          : DateTime(now.year, now.month - monthsBack, 1);
    });
  }

  bool _isPreset(int monthsBack, {bool yearToDate = false}) {
    final now = _thisMonth();
    if (_to != now) return false;
    final from = yearToDate
        ? DateTime(now.year, 1, 1)
        : DateTime(now.year, now.month - monthsBack, 1);
    return _from == from;
  }

  /// Orders inside the chosen months (and status filter).
  List<AppOrder> _filter(List<AppOrder> all) {
    final start = _start;
    // The end date is included for the whole day.
    final end = DateTime(_end.year, _end.month, _end.day)
        .add(const Duration(days: 1));
    return all.where((o) {
      final inRange = !o.createdAt.isBefore(start) && o.createdAt.isBefore(end);
      final statusOk = !_deliveredOnly || o.status == 'Delivered';
      return inRange && statusOk;
    }).toList();
  }

  /// Total sales and order count for every chosen month.
  List<_MonthStat> _monthly(List<AppOrder> orders) {
    final list = <_MonthStat>[];
    var m = _from;
    while (!m.isAfter(_to)) {
      final next = DateTime(m.year, m.month + 1, 1);
      final inMonth = orders
          .where((o) => !o.createdAt.isBefore(m) && o.createdAt.isBefore(next))
          .toList();
      list.add(_MonthStat(
        m,
        inMonth.fold(0.0, (acc, o) => acc + o.total),
        inMonth.length,
      ));
      m = next;
    }
    return list;
  }

  Future<void> _generate(List<AppOrder> orders) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _generating = true);
    try {
      final bytes = await buildSalesReportPdf(
        start: _start,
        end: _end,
        deliveredOnly: _deliveredOnly,
        orders: orders,
      );
      // Opens the system preview, where the admin can save, share or print.
      await Printing.layoutPdf(
        name: 'StyleNest_Sales_Report_${_from.year}-${_from.month}'
            '_to_${_to.year}-${_to.month}',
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
          final monthly = _monthly(orders);

          return Scaffold(
            backgroundColor: _bg,
            appBar: GradientAppBar(
              title: 'Sales Reports',
              subtitle: _rangeText,
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // From / To month
                Row(
                  children: [
                    Expanded(
                      child: _MonthButton(
                        label: 'From',
                        value: _monthLabel(_from),
                        onTap: () => _pickMonth(isFrom: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MonthButton(
                        label: 'To',
                        value: _monthLabel(_to),
                        onTap: () => _pickMonth(isFrom: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _PresetChip(
                        label: 'This month',
                        selected: _isPreset(0),
                        onTap: () => _preset(0),
                      ),
                      _PresetChip(
                        label: 'Last 3 months',
                        selected: _isPreset(2),
                        onTap: () => _preset(2),
                      ),
                      _PresetChip(
                        label: 'Last 6 months',
                        selected: _isPreset(5),
                        onTap: () => _preset(5),
                      ),
                      _PresetChip(
                        label: 'This year',
                        selected: _isPreset(0, yearToDate: true),
                        onTap: () => _preset(0, yearToDate: true),
                      ),
                    ],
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
                const SizedBox(height: 22),
                const _SectionTitle('Monthly Comparison'),
                const SizedBox(height: 10),
                _comparison(monthly),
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
                  label: Text(_from == _to
                      ? 'Generate PDF Report'
                      : 'Generate PDF Report (${_monthNames[_from.month - 1]} - ${_monthNames[_to.month - 1]})'),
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

  // ---------- Monthly comparison ----------

  Widget _comparison(List<_MonthStat> months) {
    final maxTotal = months.fold(0.0, (m, s) => s.total > m ? s.total : m);
    final withSales = months.where((s) => s.total > 0).toList();
    final canCompare = withSales.length >= 2;

    _MonthStat? best;
    _MonthStat? worst;
    if (withSales.isNotEmpty) {
      best = withSales.reduce((a, b) => b.total > a.total ? b : a);
      worst = withSales.reduce((a, b) => b.total < a.total ? b : a);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (best == null)
            Text('No sales in the chosen months.',
                style: TextStyle(color: Colors.grey.shade600))
          else if (!canCompare)
            Text(
              'Sales in ${_monthLabel(best.month)}: ${peso(best.total)}. '
              'Choose more months to compare.',
              style: const TextStyle(fontSize: 13, color: _muted),
            )
          else
            Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 13, color: _muted, height: 1.4),
                children: [
                  const TextSpan(text: 'Highest sales: '),
                  TextSpan(
                    text: '${_monthLabel(best.month)} (${peso(best.total)})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: _green),
                  ),
                  const TextSpan(text: '\nLowest sales: '),
                  TextSpan(
                    text: '${_monthLabel(worst!.month)} (${peso(worst.total)})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: _orange),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          for (var i = 0; i < months.length; i++)
            _monthRow(
              months[i],
              i > 0 ? months[i - 1] : null,
              maxTotal: maxTotal,
              isBest: canCompare && best != null && months[i] == best,
              isWorst: canCompare && worst != null && months[i] == worst,
            ),
        ],
      ),
    );
  }

  Widget _monthRow(
    _MonthStat s,
    _MonthStat? previous, {
    required double maxTotal,
    required bool isBest,
    required bool isWorst,
  }) {
    final fraction = maxTotal <= 0 ? 0.0 : (s.total / maxTotal).clamp(0.0, 1.0);
    final barColor = isBest
        ? _green
        : isWorst
            ? _orange
            : AppTheme.navy.withValues(alpha: 0.55);

    String? change;
    Color changeColor = _muted;
    if (previous != null && previous.total > 0) {
      final pct = (s.total - previous.total) / previous.total * 100;
      change = '${pct >= 0 ? '+' : '-'}${pct.abs().toStringAsFixed(1)}% vs ${_monthNames[previous.month.month - 1]}';
      changeColor = pct > 0 ? _green : (pct < 0 ? _red : _muted);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_monthLabel(s.month),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppTheme.navy)),
              if (isBest) ...[
                const SizedBox(width: 8),
                const _Tag(text: 'Highest', color: _green),
              ],
              if (isWorst) ...[
                const SizedBox(width: 8),
                const _Tag(text: 'Lowest', color: _orange),
              ],
              const Spacer(),
              Text(peso(s.total),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppTheme.navy)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                Container(height: 10, color: _chipBg),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(height: 10, color: barColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text('${s.orders} ${s.orders == 1 ? 'order' : 'orders'}',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
              const Spacer(),
              if (change != null)
                Text(change,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: changeColor)),
            ],
          ),
        ],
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

// ---------- Widgets ----------

class _MonthButton extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _MonthButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDeco(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(fontSize: 11.5, color: _muted)),
                      const SizedBox(height: 2),
                      Text(value,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navy)),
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
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppTheme.navy : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppTheme.navy.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.navy)),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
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

/// Bottom sheet with a year switcher and a 3 x 4 grid of months.
class _MonthPickerSheet extends StatefulWidget {
  final String title;
  final DateTime initial;
  final DateTime maxMonth;
  final int minYear;
  const _MonthPickerSheet({
    required this.title,
    required this.initial,
    required this.maxMonth,
    required this.minYear,
  });

  @override
  State<_MonthPickerSheet> createState() => _MonthPickerSheetState();
}

class _MonthPickerSheetState extends State<_MonthPickerSheet> {
  late int _year = widget.initial.year;

  bool _enabled(int month) =>
      !DateTime(_year, month, 1).isAfter(widget.maxMonth);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed:
                      _year > widget.minYear ? () => setState(() => _year--) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                  color: AppTheme.navy,
                ),
                SizedBox(
                  width: 90,
                  child: Text('$_year',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navy)),
                ),
                IconButton(
                  onPressed: _year < widget.maxMonth.year
                      ? () => setState(() => _year++)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                  color: AppTheme.navy,
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
              children: [
                for (var m = 1; m <= 12; m++)
                  _monthCell(m),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthCell(int month) {
    final enabled = _enabled(month);
    final selected =
        widget.initial.year == _year && widget.initial.month == month;
    return GestureDetector(
      onTap: enabled
          ? () => Navigator.pop(context, DateTime(_year, month, 1))
          : null,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTheme.navy : _chipBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(_monthNames[month - 1],
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : (enabled ? AppTheme.navy : Colors.grey.shade400))),
      ),
    );
  }
}