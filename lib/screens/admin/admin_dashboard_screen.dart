import 'dart:async';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/order_model.dart';
import '../../models/product.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/status_badge.dart';
import 'categories_screen.dart';
import 'customers_screen.dart';
import 'inventory_screen.dart';
import 'manage_orders_screen.dart';
import 'manage_products_screen.dart';
import 'sales_report_screen.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// A product with this many pieces left (or fewer) is shown as low on stock.
const _lowStockLimit = 5;

const _green = Color(0xFF2E9E5B);
const _red = Color(0xFFD64545);
const _orange = Color(0xFFE08A1E);
const _blue = Color(0xFF4A6FD8);
const _purple = Color(0xFF6B4FBF);
const _amber = Color(0xFFF08A24);
const _bg = Color(0xFFF7F7FF);
const _soft = Color(0xFFE9EAF8);
const _muted = Color(0xFF4A5170);
const _headerPurple = Color(0xFF7C5CE0);

enum _Period { week, month, sixMonths }

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<StreamSubscription<dynamic>> _subs = [];
  List<Product>? _products;
  List<AppOrder>? _orders;

  /// When each customer joined (null when unknown).
  List<DateTime?>? _customerJoined;
  String? _error;
  _Period _period = _Period.month;

  @override
  void initState() {
    super.initState();
    void onError(Object e) {
      if (mounted) setState(() => _error = '$e');
    }

    _subs.add(ProductService().productsStream().listen((v) {
      if (mounted) setState(() => _products = v);
    }, onError: onError));
    _subs.add(OrderService().allOrders().listen((v) {
      if (mounted) setState(() => _orders = v);
    }, onError: onError));
    _subs.add(FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'customer')
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      setState(() {
        _customerJoined = snap.docs
            .map((d) => (d.data()['createdAt'] as Timestamp?)?.toDate())
            .toList();
      });
    }, onError: onError));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _go(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final ready =
        _products != null && _orders != null && _customerJoined != null;

    final user = FirebaseAuth.instance.currentUser;
    final fullName = user?.displayName?.trim() ?? '';
    final email = user?.email ?? '';
    final firstName = fullName.isEmpty ? 'Admin' : fullName.split(' ').first;
    final pending = _orders?.where((o) => o.status == 'Pending').length ?? 0;

    Widget body;
    if (_error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load the dashboard.\n$_error',
              textAlign: TextAlign.center),
        ),
      );
    } else if (!ready) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _content(_products!, _orders!, _customerJoined!);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: _bg,
        drawer: _drawer(),
        body: Column(
          children: [
            _header(
              name: fullName,
              email: email,
              firstName: firstName,
              pending: pending,
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  // ---------- Header ----------

  Widget _header({
    required String name,
    required String email,
    required String firstName,
    required int pending,
  }) {
    final top = MediaQuery.of(context).padding.top;
    final initial = name.isEmpty ? 'A' : name[0].toUpperCase();

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.navy, _headerPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -34,
            child: CircleAvatar(
              radius: 74,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Positioned(
            left: -30,
            bottom: -50,
            child: CircleAvatar(
              radius: 60,
              backgroundColor: Colors.white.withValues(alpha: 0.05),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            top: top + 60,
            width: 150,
            child: const FittedBox(
              fit: BoxFit.fitHeight,
              alignment: Alignment.bottomRight,
              child: _RackArt(),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(8, top + 6, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Menu',
                      icon: const Icon(Icons.menu_rounded,
                          color: Colors.white, size: 28),
                      onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.checkroom, color: Colors.white, size: 28),
                    const SizedBox(width: 8),
                    const Text('StyleNest',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    const Spacer(),
                    Stack(
                      children: [
                        IconButton(
                          tooltip: 'Orders',
                          icon: const Icon(Icons.notifications_none_rounded,
                              color: Colors.white, size: 28),
                          onPressed: () => _go(const ManageOrdersScreen()),
                        ),
                        if (pending > 0)
                          Positioned(
                            right: 11,
                            top: 11,
                            child: Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                color: _red,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 1.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    PopupMenuButton<String>(
                      tooltip: 'Account',
                      offset: const Offset(0, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      onSelected: (v) {
                        if (v == 'logout') AuthService().logout();
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem<String>(
                          enabled: false,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(name.isEmpty ? 'Admin' : name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.navy)),
                              if (email.isNotEmpty)
                                Text(email,
                                    style: const TextStyle(
                                        fontSize: 12, color: _muted)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem<String>(
                          value: 'logout',
                          child: Row(
                            children: [
                              Icon(Icons.logout, size: 18),
                              SizedBox(width: 10),
                              Text('Logout'),
                            ],
                          ),
                        ),
                      ],
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Text(initial,
                            style: const TextStyle(
                                color: AppTheme.navy,
                                fontSize: 17,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 126),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Welcome back,\n$firstName!',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              height: 1.15,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(
                        'Here\u2019s what\u2019s happening with your store today.',
                        style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.8)),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_month_outlined,
                                size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(shortDate(DateTime.now()),
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Content ----------

  Widget _content(
    List<Product> products,
    List<AppOrder> orders,
    List<DateTime?> customerJoined,
  ) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);

    final salesThisMonth =
        _sumBetween(orders, monthStart, DateTime(now.year, now.month + 1, 1));
    final salesLastMonth = _sumBetween(orders, lastMonthStart, monthStart);
    final pending = orders.where((o) => o.status == 'Pending').length;
    final outOfStock = products.where((p) => p.stock <= 0).length;
    final lowStock =
        products.where((p) => p.stock > 0 && p.stock <= _lowStockLimit).length;
    final newCustomers =
        customerJoined.where((d) => d != null && !d.isBefore(monthStart)).length;

    final salesDelta = _delta(salesThisMonth, salesLastMonth, 'vs last month');

    final orderSub = pending > 0
        ? _Delta(Icons.schedule, _orange, '$pending pending', '')
        : const _Delta(Icons.check_circle, _green, 'All handled', '');
    final productSub = outOfStock > 0
        ? _Delta(Icons.warning_amber_rounded, _orange,
            '$outOfStock out of stock', '')
        : lowStock > 0
            ? _Delta(Icons.warning_amber_rounded, _orange,
                '$lowStock low on stock', '')
            : const _Delta(Icons.check_circle, _green, 'Stock levels OK', '');
    final customerSub = newCustomers > 0
        ? _Delta(Icons.arrow_upward, _green, '+$newCustomers this month', '')
        : _Delta(Icons.info_rounded, Colors.grey.shade500, 'No new this month',
            '');

    final topProducts = _topProducts(orders);
    final stockAlerts = (products.where((p) => p.stock <= _lowStockLimit).toList()
          ..sort((a, b) => a.stock.compareTo(b.stock)))
        .take(4)
        .toList();
    final recent = orders.take(5).toList(); // orders are already newest first

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _KpiCard(
                  icon: Icons.shopping_bag_outlined,
                  color: _blue,
                  label: 'Sales This Month',
                  value: peso(salesThisMonth),
                  sub: salesDelta,
                  series: _dailySeries(orders, 14),
                  onTap: () => _go(const SalesReportScreen()),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _KpiCard(
                  icon: Icons.assignment_turned_in_outlined,
                  color: _green,
                  label: 'Total Orders',
                  value: '${orders.length}',
                  sub: orderSub,
                  series: _dailySeries(orders, 14, count: true),
                  onTap: () => _go(const ManageOrdersScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _KpiCard(
                  icon: Icons.view_in_ar_outlined,
                  color: _purple,
                  label: 'Products',
                  value: '${products.length}',
                  sub: productSub,
                  onTap: () => _go(const InventoryScreen()),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _KpiCard(
                  icon: Icons.people,
                  color: _amber,
                  label: 'Customers',
                  value: '${customerJoined.length}',
                  sub: customerSub,
                  series: _monthlyCustomers(customerJoined),
                  onTap: () => _go(const CustomersScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _salesOverview(orders),
        const SizedBox(height: 16),
        _insightCard(salesThisMonth, salesLastMonth),
        const SizedBox(height: 16),
        _Section(
          title: 'Order Status',
          child: _StatusBreakdown(orders: orders),
        ),
        if (topProducts.isNotEmpty) ...[
          const SizedBox(height: 16),
          _Section(
            title: 'Top Selling Products',
            child: Column(
              children: [
                for (var i = 0; i < topProducts.length; i++)
                  _topRow(i + 1, topProducts[i]),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        _Section(
          title: 'Recent Orders',
          trailing: TextButton(
            onPressed: () => _go(const ManageOrdersScreen()),
            child: const Text('View all'),
          ),
          child: recent.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('No orders yet.',
                      style: TextStyle(color: Colors.grey.shade600)),
                )
              : Column(children: recent.map(_recentRow).toList()),
        ),
        if (stockAlerts.isNotEmpty) ...[
          const SizedBox(height: 16),
          _Section(
            title: 'Stock Alerts',
            trailing: TextButton(
              onPressed: () => _go(const InventoryScreen()),
              child: const Text('Manage'),
            ),
            child: Column(children: stockAlerts.map(_stockRow).toList()),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  // ---------- Sales overview ----------

  Widget _salesOverview(List<AppOrder> orders) {
    final data = _chartData(orders, _period);
    final delta = _delta(data.total, data.previousTotal, data.vs);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_rounded,
                  color: AppTheme.navy, size: 26),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Sales Overview',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navy)),
              ),
              const SizedBox(width: 8),
              _PeriodPill(
                value: _period,
                onChanged: (p) => setState(() => _period = p),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(peso(data.total),
              style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navy)),
          const SizedBox(height: 2),
          _DeltaLine(delta, size: 13, tintRest: true),
          const SizedBox(height: 10),
          // The key resets the chart's selection when the period changes.
          _SalesChart(key: ValueKey(_period), buckets: data.buckets),
          const SizedBox(height: 4),
          Center(
            child: Text('Tap or drag on the chart to see each day.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          ),
        ],
      ),
    );
  }

  Widget _insightCard(double thisMonth, double lastMonth) {
    final String title;
    final String body;
    if (thisMonth == 0 && lastMonth == 0) {
      title = 'No sales yet';
      body = 'Your sales will show up here once orders start coming in.';
    } else if (lastMonth == 0) {
      title = 'Great start!';
      body = 'You already have sales this month. Keep it going!';
    } else {
      final pct = (thisMonth - lastMonth) / lastMonth * 100;
      if (pct > 0) {
        title = 'Keep it up!';
        body =
            'Your sales are up ${pct.toStringAsFixed(0)}% compared to last month.';
      } else if (pct < 0) {
        title = 'Let\u2019s bounce back!';
        body =
            'Your sales are down ${pct.abs().toStringAsFixed(0)}% compared to last month.';
      } else {
        title = 'Holding steady';
        body = 'Your sales are the same as last month.';
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _headerPurple.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lightbulb_outline_rounded,
                color: _headerPurple, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navy)),
                const SizedBox(height: 2),
                Text(body,
                    style: const TextStyle(fontSize: 12.5, color: _muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => _go(const SalesReportScreen()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.navy,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
              textStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('View Details'),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  _ChartData _chartData(List<AppOrder> orders, _Period period) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final buckets = <_Bucket>[];
    final DateTime rangeStart;
    final DateTime previousStart;
    final String vs;

    if (period == _Period.sixMonths) {
      rangeStart = DateTime(now.year, now.month - 5, 1);
      previousStart = DateTime(now.year, now.month - 11, 1);
      vs = 'vs previous 6 months';
      for (var i = 0; i < 6; i++) {
        final start = DateTime(now.year, now.month - 5 + i, 1);
        final next = DateTime(now.year, now.month - 4 + i, 1);
        final inBucket = orders
            .where((o) =>
                !o.createdAt.isBefore(start) && o.createdAt.isBefore(next))
            .toList();
        buckets.add(_Bucket(
          axisLabel: _months[start.month - 1],
          tooltipLabel: '${_months[start.month - 1]} ${start.year}',
          total: inBucket.fold(0.0, (acc, o) => acc + o.total),
          orders: inBucket.length,
          showLabel: true,
        ));
      }
    } else {
      final days = period == _Period.week ? 7 : 30;
      rangeStart = DateTime(today.year, today.month, today.day - (days - 1));
      previousStart =
          DateTime(today.year, today.month, today.day - (2 * days - 1));
      vs = 'vs previous $days days';
      for (var i = 0; i < days; i++) {
        final start =
            DateTime(today.year, today.month, today.day - (days - 1) + i);
        final next = DateTime(start.year, start.month, start.day + 1);
        final inBucket = orders
            .where((o) =>
                !o.createdAt.isBefore(start) && o.createdAt.isBefore(next))
            .toList();
        buckets.add(_Bucket(
          axisLabel: period == _Period.week
              ? _weekdays[start.weekday - 1]
              : '${_months[start.month - 1]} ${start.day}',
          tooltipLabel: shortDate(start),
          total: inBucket.fold(0.0, (acc, o) => acc + o.total),
          orders: inBucket.length,
          showLabel: period == _Period.week || i % 5 == 0 || i == days - 1,
        ));
      }
    }

    return _ChartData(
      buckets: buckets,
      total: buckets.fold(0.0, (acc, b) => acc + b.total),
      previousTotal: _sumBetween(orders, previousStart, rangeStart),
      vs: vs,
    );
  }

  /// Daily totals (or order counts) for the last [days] days, for sparklines.
  List<double> _dailySeries(List<AppOrder> orders, int days,
      {bool count = false}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(days, (i) {
      final start =
          DateTime(today.year, today.month, today.day - (days - 1) + i);
      final next = DateTime(start.year, start.month, start.day + 1);
      final inDay = orders
          .where((o) =>
              !o.createdAt.isBefore(start) && o.createdAt.isBefore(next))
          .toList();
      return count
          ? inDay.length.toDouble()
          : inDay.fold(0.0, (acc, o) => acc + o.total);
    });
  }

  /// Running total of customers at the end of each of the last 6 months.
  List<double> _monthlyCustomers(List<DateTime?> joined) {
    final now = DateTime.now();
    return List.generate(6, (i) {
      final end = DateTime(now.year, now.month - 4 + i, 1);
      return joined
          .where((d) => d == null || d.isBefore(end))
          .length
          .toDouble();
    });
  }

  // ---------- Rows ----------

  List<_TopProduct> _topProducts(List<AppOrder> orders) {
    final map = <String, _TopProduct>{};
    for (final o in orders) {
      for (final i in o.items) {
        final key = i.productId.isEmpty ? i.name : i.productId;
        final cur = map[key];
        map[key] = _TopProduct(
          name: i.name,
          imageUrl:
              cur?.imageUrl.isNotEmpty == true ? cur!.imageUrl : i.imageUrl,
          quantity: (cur?.quantity ?? 0) + i.quantity,
          revenue: (cur?.revenue ?? 0) + i.total,
        );
      }
    }
    final list = map.values.toList()
      ..sort((a, b) => b.quantity.compareTo(a.quantity));
    return list.take(3).toList();
  }

  Widget _topRow(int rank, _TopProduct p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text('$rank',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: Colors.grey.shade500)),
          const SizedBox(width: 10),
          _Thumb(url: p.imageUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${p.quantity} sold',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
          ),
          Text(peso(p.revenue),
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: AppTheme.navy)),
        ],
      ),
    );
  }

  Widget _recentRow(AppOrder o) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.orderNumber,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${o.fullName} \u2022 ${o.dateText}',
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

  Widget _stockRow(Product p) {
    final out = p.stock <= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          _Thumb(url: p.imageUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Text(p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (out ? _red : _orange).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              out ? 'Out of stock' : 'Only ${p.stock} left',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: out ? _red : _orange,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Drawer ----------

  Widget _drawer() {
    Widget item(IconData icon, String label, VoidCallback onTap) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          iconColor: Colors.white,
          textColor: Colors.white,
          onTap: onTap,
        );

    // Closes the drawer, then opens the screen.
    void open(Widget screen) {
      Navigator.pop(context);
      _go(screen);
    }

    return Drawer(
      backgroundColor: AppTheme.navy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
                20, MediaQuery.of(context).padding.top + 24, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.navy, _headerPurple],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius:
                  const BorderRadius.only(bottomRight: Radius.circular(28)),
            ),
            child: const Row(
              children: [
                Icon(Icons.checkroom, color: Colors.white, size: 32),
                SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('StyleNest',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                    Text('Admin',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Scrollable, so every menu item stays reachable on small screens.
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                item(Icons.dashboard_outlined, 'Dashboard',
                    () => Navigator.pop(context)),
                item(Icons.people_outline, 'Customers',
                    () => open(const CustomersScreen())),
                item(Icons.inventory_2_outlined, 'Products',
                    () => open(const ManageProductsScreen())),
                item(Icons.category_outlined, 'Categories',
                    () => open(const CategoriesScreen())),
                item(Icons.receipt_long_outlined, 'Orders',
                    () => open(const ManageOrdersScreen())),
                item(Icons.warehouse_outlined, 'Inventory',
                    () => open(const InventoryScreen())),
                item(Icons.bar_chart_outlined, 'Sales Reports',
                    () => open(const SalesReportScreen())),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: item(Icons.logout, 'Logout', () {
              Navigator.pop(context);
              AuthService().logout();
            }),
          ),
        ],
      ),
    );
  }
}

// ---------- Helpers and data classes ----------

double _sumBetween(List<AppOrder> orders, DateTime start, DateTime end) {
  return orders
      .where((o) => !o.createdAt.isBefore(start) && o.createdAt.isBefore(end))
      .fold(0.0, (acc, o) => acc + o.total);
}

BoxDecoration _cardDeco() => BoxDecoration(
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

/// An icon plus a short message, e.g. "100.0% vs last month".
class _Delta {
  final IconData icon;
  final Color color;
  final String highlight;
  final String rest;
  const _Delta(this.icon, this.color, this.highlight, [this.rest = '']);
}

_Delta _delta(double current, double previous, String vs) {
  if (current == 0 && previous == 0) {
    return _Delta(Icons.info_rounded, Colors.grey.shade500, 'No sales yet');
  }
  if (previous == 0) {
    return _Delta(Icons.arrow_upward, _green, 'New sales', ' $vs');
  }
  final pct = (current - previous) / previous * 100;
  final up = pct >= 0;
  return _Delta(
    up ? Icons.arrow_upward : Icons.arrow_downward,
    up ? _green : _red,
    '${pct.abs().toStringAsFixed(1)}%',
    ' $vs',
  );
}

class _Bucket {
  final String axisLabel;
  final String tooltipLabel;
  final double total;
  final int orders;
  final bool showLabel;
  const _Bucket({
    required this.axisLabel,
    required this.tooltipLabel,
    required this.total,
    required this.orders,
    required this.showLabel,
  });
}

class _ChartData {
  final List<_Bucket> buckets;
  final double total;
  final double previousTotal;
  final String vs;
  const _ChartData({
    required this.buckets,
    required this.total,
    required this.previousTotal,
    required this.vs,
  });
}

class _TopProduct {
  final String name;
  final String imageUrl;
  final int quantity;
  final double revenue;
  const _TopProduct({
    required this.name,
    required this.imageUrl,
    required this.quantity,
    required this.revenue,
  });
}

// ---------- Widgets ----------

class _Section extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;
  const _Section({required this.title, this.trailing, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navy)),
              ?trailing,
            ],
          ),
          SizedBox(height: trailing != null ? 0 : 12),
          child,
        ],
      ),
    );
  }
}

/// "↑ 12% vs last month" style line.
class _DeltaLine extends StatelessWidget {
  final _Delta delta;
  final double size;
  final bool tintRest;
  const _DeltaLine(this.delta, {required this.size, this.tintRest = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(delta.icon, size: size + 3, color: delta.color),
        const SizedBox(width: 4),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: delta.highlight,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: delta.color),
                ),
                if (delta.rest.isNotEmpty)
                  TextSpan(
                    text: delta.rest,
                    style: TextStyle(
                      fontWeight: tintRest ? FontWeight.w600 : FontWeight.w500,
                      color: tintRest ? delta.color : _muted,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: size),
          ),
        ),
      ],
    );
  }
}

/// Clickable KPI card with a small sparkline. Tapping opens the matching screen.
class _KpiCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final _Delta sub;
  final List<double>? series;
  final VoidCallback onTap;
  const _KpiCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.sub,
    required this.onTap,
    this.series,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Container(
      decoration: _cardDeco(),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Stack(
            children: [
              Positioned(
                right: 8,
                bottom: 40,
                width: 66,
                height: 48,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SparkPainter(series ?? const <double>[], color),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(icon, color: color, size: 23),
                        ),
                        const Spacer(),
                        Icon(Icons.more_horiz,
                            color: Colors.grey.shade500, size: 22),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(right: 46),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF3A4260))),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(value,
                                style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.navy)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    _DeltaLine(sub, size: 11.5),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small smooth area chart used inside the KPI cards.
class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  const _SparkPainter(this.values, this.color);

  static const _decor = [0.25, 0.55, 0.38, 0.62, 0.45, 0.9];

  @override
  void paint(Canvas canvas, Size size) {
    List<double> data;
    var alpha = 1.0;
    final lo = values.isEmpty ? 0.0 : values.reduce(math.min);
    final hi = values.isEmpty ? 0.0 : values.reduce(math.max);
    if (values.length < 2 || hi - lo < 1e-9) {
      // Nothing to compare yet, so draw a soft decorative wave.
      data = _decor;
      alpha = 0.55;
    } else {
      data = [for (final v in values) (v - lo) / (hi - lo)];
    }

    final n = data.length;
    const pad = 3.0;
    final pts = [
      for (var i = 0; i < n; i++)
        Offset(
          size.width * i / (n - 1),
          pad + (size.height - 2 * pad) * (1 - data[i]),
        ),
    ];

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < n; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final mx = (p0.dx + p1.dx) / 2;
      line.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(line)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.32 * alpha),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color.withValues(alpha: 0.9 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.values != values || old.color != color;
}

/// 7 Days / 30 Days / 6 Months selector.
class _PeriodPill extends StatelessWidget {
  final _Period value;
  final ValueChanged<_Period> onChanged;
  const _PeriodPill({required this.value, required this.onChanged});

  static const _labels = {
    _Period.week: '7 Days',
    _Period.month: '30 Days',
    _Period.sixMonths: '6 Months',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F2FA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in _Period.values)
            GestureDetector(
              onTap: () => onChanged(p),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  color: p == value ? AppTheme.navy : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _labels[p]!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p == value ? Colors.white : _muted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String url;
  const _Thumb({required this.url});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 44,
        height: 44,
        color: _soft,
        child: url.isEmpty
            ? const Icon(Icons.image_not_supported_outlined, size: 20)
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) =>
                    const Icon(Icons.image_not_supported_outlined, size: 20),
              ),
      ),
    );
  }
}

/// One stacked bar showing how many orders are in each status.
class _StatusBreakdown extends StatelessWidget {
  final List<AppOrder> orders;
  const _StatusBreakdown({required this.orders});

  static const _colors = {
    'Pending': Color(0xFFF2A33A),
    'Processing': Color(0xFF4A6FD8),
    'Shipped': Color(0xFF2E9E5B),
    'Delivered': Color(0xFF14877D),
  };

  @override
  Widget build(BuildContext context) {
    final counts = {
      for (final s in AppOrder.statuses)
        s: orders.where((o) => o.status == s).length,
    };
    final total = orders.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 12,
            child: total == 0
                ? ColoredBox(color: Colors.grey.shade200)
                : Row(
                    children: [
                      for (final s in AppOrder.statuses)
                        if (counts[s]! > 0)
                          Expanded(
                            flex: counts[s]!,
                            child: ColoredBox(color: _colors[s]!),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            for (final s in AppOrder.statuses)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _colors[s],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('$s  ${counts[s]}',
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

// ---------- Sales chart ----------

/// Smooth area chart. Tap or drag to see the value of a day or month.
class _SalesChart extends StatefulWidget {
  final List<_Bucket> buckets;
  const _SalesChart({super.key, required this.buckets});

  @override
  State<_SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<_SalesChart> {
  static const _height = 220.0;

  /// Starts on the best day so the tooltip is visible right away.
  late int? _selected = _peak();

  int? _peak() {
    var best = -1;
    var max = 0.0;
    for (var i = 0; i < widget.buckets.length; i++) {
      if (widget.buckets[i].total > max) {
        max = widget.buckets[i].total;
        best = i;
      }
    }
    return best < 0 ? null : best;
  }

  void _select(double dx, double width) {
    final n = widget.buckets.length;
    final chartWidth =
        width - _SalesChartPainter.left - _SalesChartPainter.right;
    final rel = ((dx - _SalesChartPainter.left) / chartWidth).clamp(0.0, 1.0);
    setState(() => _selected = (rel * (n - 1)).round());
  }

  @override
  Widget build(BuildContext context) {
    final empty = widget.buckets.every((b) => b.total == 0);
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _select(d.localPosition.dx, width),
            onHorizontalDragUpdate: (d) => _select(d.localPosition.dx, width),
            child: Stack(
              children: [
                CustomPaint(
                  size: Size(width, _height),
                  painter: _SalesChartPainter(
                    buckets: widget.buckets,
                    selected: _selected,
                  ),
                ),
                if (empty)
                  Align(
                    alignment: const Alignment(0, -0.3),
                    child: Text('No sales in this period',
                        style: TextStyle(color: Colors.grey.shade500)),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SalesChartPainter extends CustomPainter {
  static const left = 46.0;
  static const right = 14.0;
  static const top = 14.0;
  static const bottom = 28.0;

  final List<_Bucket> buckets;
  final int? selected;
  _SalesChartPainter({required this.buckets, required this.selected});

  /// Rounds [v] up to a clean axis maximum (1, 2, 5 or 10 times a power of 10).
  static double _niceCeil(double v) {
    if (v <= 0) return 1000;
    final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    final f = v / exp;
    final nf = f <= 1 ? 1 : (f <= 2 ? 2 : (f <= 5 ? 5 : 10));
    return nf * exp;
  }

  static String _short(double v) {
    if (v >= 1000) {
      final k = v / 1000;
      return '\u20B1${k.toStringAsFixed(k == k.roundToDouble() ? 0 : 1)}k';
    }
    return '\u20B1${v.toStringAsFixed(0)}';
  }

  TextPainter _text(String text,
      {Color? color, double size = 10, bool bold = false}) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color ?? Colors.grey.shade700,
          fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = buckets.length;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    final maxValue =
        _niceCeil(buckets.fold(0.0, (m, b) => math.max(m, b.total)));

    final pts = [
      for (var i = 0; i < n; i++)
        Offset(
          left + w * i / (n - 1),
          top + h - h * (buckets[i].total / maxValue),
        ),
    ];

    // Faint vertical lines under each x-axis label.
    final vGrid = Paint()
      ..color = Colors.grey.shade200.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (var i = 0; i < n; i++) {
      if (buckets[i].showLabel) {
        canvas.drawLine(
            Offset(pts[i].dx, top), Offset(pts[i].dx, top + h), vGrid);
      }
    }

    // Horizontal grid lines with value labels (0, middle, top).
    final grid = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = top + h - h * i / 2;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      final tp = _text(_short(maxValue * i / 2));
      tp.paint(canvas, Offset(left - 8 - tp.width, y - tp.height / 2));
    }

    // Smooth curve through the points.
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < n; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final mx = (p0.dx + p1.dx) / 2;
      line.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
    }

    // Soft gradient under the curve.
    final fill = Path.from(line)
      ..lineTo(pts.last.dx, top + h)
      ..lineTo(pts.first.dx, top + h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.navy.withValues(alpha: 0.26),
            AppTheme.navy.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(left, top, w, h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppTheme.navy
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    // X-axis labels.
    for (var i = 0; i < n; i++) {
      if (!buckets[i].showLabel) continue;
      final tp = _text(buckets[i].axisLabel);
      final x = (pts[i].dx - tp.width / 2)
          .clamp(0.0, size.width - tp.width)
          .toDouble();
      tp.paint(canvas, Offset(x, top + h + 8));
    }

    // Dots: every point on short ranges, otherwise first (filled) and last (ring).
    final ring = Paint()
      ..color = AppTheme.navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final white = Paint()..color = Colors.white;
    final navy = Paint()..color = AppTheme.navy;
    for (var i = 0; i < n; i++) {
      if (n <= 7 || i == 0 || i == n - 1) {
        if (i == 0 && n > 7) {
          canvas.drawCircle(pts[i], 4.5, navy);
        } else {
          canvas.drawCircle(pts[i], 4.5, white);
          canvas.drawCircle(pts[i], 4.5, ring);
        }
      }
    }

    // The point the user is touching, with a white tooltip bubble.
    final sel = selected;
    if (sel != null && sel >= 0 && sel < n) {
      final p = pts[sel];
      canvas.drawLine(
        Offset(p.dx, top),
        Offset(p.dx, top + h),
        Paint()
          ..color = AppTheme.navy.withValues(alpha: 0.25)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(p, 6.5, navy);
      canvas.drawCircle(p, 3, white);

      final b = buckets[sel];
      final t1 = _text(b.tooltipLabel, color: Colors.grey.shade600, size: 10);
      final t2 = _text(
        '${peso(b.total)}  \u2022  ${b.orders} ${b.orders == 1 ? 'order' : 'orders'}',
        color: AppTheme.navy,
        size: 12,
        bold: true,
      );
      final boxW = math.max(t1.width, t2.width) + 22;
      final boxH = t1.height + t2.height + 16;
      final dx = (p.dx - boxW / 2).clamp(4.0, size.width - boxW - 4);
      final above = p.dy - boxH - 14 >= 0;
      final dy = above ? p.dy - boxH - 14 : p.dy + 14;
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx, dy, boxW, boxH),
        const Radius.circular(12),
      );
      final tipX = p.dx.clamp(dx + 16, dx + boxW - 16);

      canvas.drawShadow(
        Path()..addRRect(box),
        Colors.black.withValues(alpha: 0.35),
        5,
        false,
      );
      canvas.drawRRect(box, white);

      final pointer = Path();
      if (above) {
        pointer
          ..moveTo(tipX - 6, dy + boxH - 0.5)
          ..lineTo(tipX + 6, dy + boxH - 0.5)
          ..lineTo(p.dx, dy + boxH + 8)
          ..close();
      } else {
        pointer
          ..moveTo(tipX - 6, dy + 0.5)
          ..lineTo(tipX + 6, dy + 0.5)
          ..lineTo(p.dx, dy - 8)
          ..close();
      }
      canvas.drawPath(pointer, white);

      t1.paint(canvas, Offset(dx + 11, dy + 7));
      t2.paint(canvas, Offset(dx + 11, dy + 7 + t1.height + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _SalesChartPainter old) =>
      old.buckets != buckets || old.selected != selected;
}


// ---------- Header art ----------

/// Clothes photo (assets/hanger.jpg) inside a soft blob shape.
class _RackArt extends StatelessWidget {
  const _RackArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 182,
      height: 200,
      child: ClipPath(
        clipper: _BlobClipper(),
        child: Image.asset(
          'assets/hanger.jpg',
          fit: BoxFit.cover,
          alignment: Alignment.center,
          // If the photo is missing, the drawn rack is shown instead.
          errorBuilder: (_, error, _) {
            debugPrint('assets/hanger.jpg failed to load: $error');
            return const CustomPaint(painter: _RackPainter());
          },
        ),
      ),
    );
  }
}

class _BlobClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    final w = s.width;
    final h = s.height;
    return Path()
      ..moveTo(w * 0.30, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.86)
      ..cubicTo(w * 0.72, h * 0.98, w * 0.36, h * 0.96, w * 0.14, h * 0.74)
      ..cubicTo(w * -0.02, h * 0.56, w * 0.10, h * 0.36, w * 0.10, h * 0.22)
      ..cubicTo(w * 0.10, h * 0.08, w * 0.22, h * 0.04, w * 0.30, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _RackPainter extends CustomPainter {
  const _RackPainter();

  // x position (fraction of width), garment color, garment length
  static const _items = <(double, int, double)>[
    (0.06, 0xFFD9C4A7, 118.0),
    (0.20, 0xFFEDE6DA, 132.0),
    (0.34, 0xFFFFFFFF, 126.0),
    (0.50, 0xFF3B3F4E, 140.0),
    (0.66, 0xFF232845, 134.0),
    (0.82, 0xFF4A4F60, 128.0),
    (0.96, 0xFFCDB89B, 120.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF3F1EC), Color(0xFFDAD7EE)],
        ).createShader(rect),
    );

    double railY(double x) => 46 - 26 * (x / size.width);

    // Rail
    canvas.drawLine(
      Offset(0, railY(0)),
      Offset(size.width, railY(size.width)),
      Paint()
        ..color = const Color(0xFF2A2D3A)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    for (final it in _items) {
      final x = size.width * it.$1;
      final y = railY(x);
      _hanger(canvas, x, y);
      _jacket(canvas, x, y + 16, Color(it.$2), it.$3);
    }

    // Fade the bottom into the soft background
    final fade =
        Rect.fromLTWH(0, size.height * 0.62, size.width, size.height * 0.38);
    canvas.drawRect(
      fade,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00E4E2F3), Color(0xFFE4E2F3)],
        ).createShader(fade),
    );
  }

  void _hanger(Canvas c, double x, double y) {
    final p = Paint()
      ..color = const Color(0xFF2A2D3A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(x, y), Offset(x, y + 8), p);
    c.drawPath(
      Path()
        ..moveTo(x - 20, y + 20)
        ..lineTo(x, y + 8)
        ..lineTo(x + 20, y + 20),
      p,
    );
  }

  void _jacket(Canvas c, double x, double top, Color color, double len) {
    const half = 24.0;
    final body = Path()
      ..moveTo(x - half - 4, top + 12)
      ..quadraticBezierTo(x - 10, top + 2, x, top)
      ..quadraticBezierTo(x + 10, top + 2, x + half + 4, top + 12)
      ..lineTo(x + half + 1, top + len)
      ..lineTo(x - half - 1, top + len)
      ..close();
    c.drawPath(body, Paint()..color = color);

    // Shade the right half
    c.save();
    c.clipPath(body);
    c.drawRect(
      Rect.fromLTWH(x, top, half + 6, len),
      Paint()..color = Colors.black.withValues(alpha: 0.08),
    );
    c.restore();

    final line = Paint()
      ..color = Colors.black.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    c.drawPath(
      Path()
        ..moveTo(x - 9, top + 2)
        ..lineTo(x, top + 26)
        ..lineTo(x + 9, top + 2),
      line,
    );
    c.drawLine(Offset(x, top + 26), Offset(x, top + len), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}