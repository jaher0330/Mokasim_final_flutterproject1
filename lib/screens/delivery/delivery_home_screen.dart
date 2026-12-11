import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/app_user.dart';
import '../../models/order_model.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../utils/contact_actions.dart';
import '../../utils/format.dart';
import '../../widgets/status_badge.dart';
import 'delivery_details_screen.dart';
import 'delivery_profile_screen.dart';

const _green = Color(0xFF2E9E5B);
const _orange = Color(0xFFE08A1E);
const _blue = Color(0xFF4A6FD8);
const _headerTop = Color(0xFF0F1F52);

enum _Kpi { toDeliver, onTheWay, doneToday }

Color _statusAccent(String status) {
  switch (status) {
    case 'Processing':
      return _blue;
    case 'Shipped':
      return _orange;
    case 'Delivered':
      return _green;
    default:
      return Colors.grey;
  }
}

class DeliveryHomeScreen extends StatefulWidget {
  final AppUser user;
  const DeliveryHomeScreen({super.key, required this.user});

  @override
  State<DeliveryHomeScreen> createState() => _DeliveryHomeScreenState();
}

class _DeliveryHomeScreenState extends State<DeliveryHomeScreen>
    with SingleTickerProviderStateMixin {
  // Created once so the stream is not recreated on every rebuild.
  late final Stream<List<AppOrder>> _orders =
      OrderService().assignedOrders(widget.user.uid);

  late final TabController _tab = TabController(length: 2, vsync: this);

  /// Which KPI card is currently used as a filter (null = show everything).
  _Kpi? _selected;

  @override
  void initState() {
    super.initState();
    // If the rider swipes to a tab that doesn't match the filter, clear it.
    _tab.addListener(() {
      if (_tab.indexIsChanging) return;
      final mismatch = (_selected == _Kpi.doneToday && _tab.index == 0) ||
          ((_selected == _Kpi.toDeliver || _selected == _Kpi.onTheWay) &&
              _tab.index == 1);
      if (mismatch && mounted) setState(() => _selected = null);
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  void _onKpiTap(_Kpi kpi) {
    HapticFeedback.selectionClick();
    setState(() => _selected = _selected == kpi ? null : kpi);
    if (_selected == _Kpi.doneToday) {
      _tab.animateTo(1);
    } else if (_selected != null) {
      _tab.animateTo(0);
    }
  }

  String _filterLabel(_Kpi kpi) {
    switch (kpi) {
      case _Kpi.toDeliver:
        return 'To Deliver';
      case _Kpi.onTheWay:
        return 'On the Way';
      case _Kpi.doneToday:
        return 'Delivered Today';
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to see your deliveries.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok == true) AuthService().logout();
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeliveryProfileScreen(user: widget.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F5FF),
        body: Stack(
          children: [
            const Positioned.fill(child: _BodyBackground()),
            StreamBuilder<List<AppOrder>>(
              stream: _orders,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Container(
                    color: _headerTop,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load your deliveries.\n${snap.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return Container(
                    color: _headerTop,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(color: Colors.white),
                  );
                }
                return _content(snap.data!);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The delivery rider photo (assets/delivery_rider.png). It fades into the
  /// header on the left and at the top. If the photo is missing, the drawn
  /// skyline and rider are shown instead.
  Widget _riderArt() {
    return IgnorePointer(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.transparent, Colors.black],
          stops: [0, 0.4],
        ).createShader(rect),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black],
            stops: [0, 0.35],
          ).createShader(rect),
          child: Image.asset(
            'assets/delivery_rider.png',
            fit: BoxFit.cover,
            alignment: Alignment.bottomRight,
            errorBuilder: (_, error, _) {
              debugPrint('assets/delivery_rider.png failed to load: $error');
              return CustomPaint(
                size: const Size(210, 112),
                painter: _HeaderArtPainter(),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header({
    required String firstName,
    required String initial,
    required int toDeliver,
    required int onTheWay,
    required int doneToday,
  }) {
    final today = DateTime.now();

    final String summary;
    final Color summaryDot;
    if (onTheWay > 0) {
      summary = onTheWay == 1
          ? '1 delivery is on the way'
          : '$onTheWay deliveries are on the way';
      summaryDot = _orange;
    } else if (toDeliver > 0) {
      summary = '$toDeliver waiting to be shipped';
      summaryDot = _blue;
    } else {
      summary = 'You\'re all caught up for today! \u{1F389}';
      summaryDot = const Color(0xFF2EE66B);
    }

    const radius = BorderRadius.vertical(bottom: Radius.circular(34));

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A1744), Color(0xFF1B3279), Color(0xFF3A55A8)],
        ),
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: _headerTop.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            // Big soft circles
            Positioned(
              left: -80,
              top: -100,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
            ),
            Positioned(
              right: -70,
              top: 20,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
            ),
            // Glow behind the skyline / rider
            Positioned(
              right: -50,
              top: 70,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF7FA2FF).withValues(alpha: 0.30),
                        const Color(0xFF7FA2FF).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title row
                    Row(
                      children: [
                        const Icon(Icons.local_shipping_outlined,
                            color: Colors.white, size: 26),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('My Deliveries',
                              style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ),
                        IconButton(
                          tooltip: 'Logout',
                          icon: const Icon(Icons.logout, color: Colors.white),
                          onPressed: _confirmLogout,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Greeting + avatar, with the rider photo behind
                    SizedBox(
                      height: 120,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            right: -16,
                            bottom: -14,
                            width: 170,
                            height: 192,
                            child: _riderArt(),
                          ),
                          Positioned.fill(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('${_greeting()}, $firstName',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white)),
                                      const SizedBox(height: 2),
                                      Text(shortDate(today),
                                          style: const TextStyle(
                                              fontSize: 13.5,
                                              color: Colors.white70)),
                                      const SizedBox(height: 10),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                            maxWidth: 215),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(22),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 9,
                                                height: 9,
                                                decoration: BoxDecoration(
                                                  color: summaryDot,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(summary,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.white)),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: _openProfile,
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: 0.10),
                                      border: Border.all(
                                          color: Colors.white, width: 2.5),
                                    ),
                                    child: Text(initial,
                                        style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // KPI cards
                    Row(
                      children: [
                        Expanded(
                          child: _Stat(
                            icon: Icons.inventory_2_outlined,
                            color: _blue,
                            value: toDeliver,
                            label: 'To Deliver',
                            selected: _selected == _Kpi.toDeliver,
                            onTap: () => _onKpiTap(_Kpi.toDeliver),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            icon: Icons.local_shipping_outlined,
                            color: _orange,
                            value: onTheWay,
                            label: 'On the Way',
                            selected: _selected == _Kpi.onTheWay,
                            onTap: () => _onKpiTap(_Kpi.onTheWay),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            icon: Icons.check_circle_outline,
                            color: _green,
                            value: doneToday,
                            label: 'Delivered Today',
                            selected: _selected == _Kpi.doneToday,
                            onTap: () => _onKpiTap(_Kpi.doneToday),
                          ),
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
    );
  }

  Widget _content(List<AppOrder> orders) {
    // Shipped orders first (already on the way), then the oldest waiting ones.
    final allActive = orders
        .where((o) => o.status == 'Processing' || o.status == 'Shipped')
        .toList()
      ..sort((a, b) {
        final byStatus = (a.status == 'Shipped' ? 0 : 1)
            .compareTo(b.status == 'Shipped' ? 0 : 1);
        return byStatus != 0 ? byStatus : a.createdAt.compareTo(b.createdAt);
      });
    final allDone = orders.where((o) => o.status == 'Delivered').toList()
      ..sort((a, b) => (b.deliveredAt ?? b.createdAt)
          .compareTo(a.deliveredAt ?? a.createdAt));

    final today = DateTime.now();
    final doneTodayList = allDone.where((o) {
      final d = o.deliveredAt;
      return d != null &&
          d.year == today.year &&
          d.month == today.month &&
          d.day == today.day;
    }).toList();

    final toDeliver = allActive.where((o) => o.status == 'Processing').length;
    final onTheWay = allActive.where((o) => o.status == 'Shipped').length;

    // Apply the selected KPI filter.
    final activeShown = switch (_selected) {
      _Kpi.toDeliver =>
        allActive.where((o) => o.status == 'Processing').toList(),
      _Kpi.onTheWay => allActive.where((o) => o.status == 'Shipped').toList(),
      _ => allActive,
    };
    final doneShown = _selected == _Kpi.doneToday ? doneTodayList : allDone;

    final name = widget.user.name.trim();
    final firstName = name.isEmpty ? 'Rider' : name.split(' ').first;
    final initial = name.isEmpty ? 'R' : name[0].toUpperCase();

    String activeTitle = 'No deliveries right now';
    String activeHint =
        'New orders assigned to you by the admin will show up here.';
    if (_selected == _Kpi.toDeliver) {
      activeTitle = 'Nothing waiting to be shipped';
      activeHint = 'Orders that are still being prepared will show up here.';
    } else if (_selected == _Kpi.onTheWay) {
      activeTitle = 'Nothing on the way';
      activeHint = 'Orders you are currently delivering will show up here.';
    }

    final doneTitle = _selected == _Kpi.doneToday
        ? 'No deliveries completed today'
        : 'No completed deliveries yet';
    final doneHint = _selected == _Kpi.doneToday
        ? 'Orders you deliver today will be listed here.'
        : 'Orders you deliver will be listed here.';

    return Column(
      children: [
        _header(
          firstName: firstName,
          initial: initial,
          toDeliver: toDeliver,
          onTheWay: onTheWay,
          doneToday: doneTodayList.length,
        ),

        // Pill tabs
        Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: TabBar(
            controller: _tab,
            indicator: BoxDecoration(
              color: _headerTop,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: _headerTop.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            splashBorderRadius: BorderRadius.circular(26),
            labelColor: Colors.white,
            unselectedLabelColor: _headerTop,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            unselectedLabelStyle:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            tabs: [
              Tab(height: 42, text: 'To Deliver (${activeShown.length})'),
              Tab(height: 42, text: 'Completed (${doneShown.length})'),
            ],
          ),
        ),

        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: _selected == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 10, 0),
                  child: Row(
                    children: [
                      Icon(Icons.filter_list,
                          size: 18, color: Colors.grey.shade600),
                      const SizedBox(width: 6),
                      Text('Showing: ${_filterLabel(_selected!)}',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700)),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() => _selected = null),
                        child: const Text('Show all'),
                      ),
                    ],
                  ),
                ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              _OrderList(
                orders: activeShown,
                completed: false,
                emptyIcon: Icons.inbox_outlined,
                emptyTitle: activeTitle,
                emptyHint: activeHint,
              ),
              _OrderList(
                orders: doneShown,
                completed: true,
                emptyIcon: Icons.task_alt,
                emptyTitle: doneTitle,
                emptyHint: doneHint,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lavender gradient with soft wave shapes at the bottom.
class _BodyBackground extends StatelessWidget {
  const _BodyBackground();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF7F8FF), Color(0xFFE8ECFF)],
        ),
      ),
      child: CustomPaint(painter: _BodyWavesPainter(), size: Size.infinite),
    );
  }
}

class _BodyWavesPainter extends CustomPainter {
  const _BodyWavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Big wave rising from the bottom-right
    final right = Path()
      ..moveTo(w, h * 0.52)
      ..cubicTo(w * 0.80, h * 0.58, w * 0.58, h * 0.78, w * 0.64, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      right,
      Paint()..color = const Color(0xFF4A6FD8).withValues(alpha: 0.09),
    );

    // Wave from the bottom-left
    final left = Path()
      ..moveTo(0, h * 0.76)
      ..cubicTo(w * 0.26, h * 0.70, w * 0.46, h * 0.90, w * 0.62, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      left,
      Paint()..color = const Color(0xFF4A6FD8).withValues(alpha: 0.07),
    );

    // Thin top-right swoosh
    final swoosh = Path()
      ..moveTo(w, h * 0.30)
      ..cubicTo(w * 0.86, h * 0.34, w * 0.76, h * 0.46, w * 0.80, h * 0.56)
      ..lineTo(w, h * 0.56)
      ..close();
    canvas.drawPath(
      swoosh,
      Paint()..color = const Color(0xFF4A6FD8).withValues(alpha: 0.05),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Night skyline + delivery rider on a scooter, drawn in code. Only used when
/// the rider photo cannot be loaded.
class _HeaderArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Back skyline (x, width, height as fractions)
    final back = Paint()
      ..color = const Color(0xFF8FA8F0).withValues(alpha: 0.10);
    const backBuildings = [
      [0.00, 0.10, 0.45],
      [0.08, 0.09, 0.62],
      [0.18, 0.10, 0.50],
      [0.30, 0.09, 0.80],
      [0.41, 0.10, 0.58],
      [0.53, 0.09, 0.72],
      [0.64, 0.10, 0.48],
      [0.76, 0.09, 0.66],
      [0.87, 0.13, 0.52],
    ];
    for (final b in backBuildings) {
      final bh = h * b[2];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * b[0], h - bh, w * b[1], bh),
          const Radius.circular(2),
        ),
        back,
      );
    }

    // Front skyline with lit windows
    final front = Paint()
      ..color = const Color(0xFF6F8CE6).withValues(alpha: 0.18);
    final windowPaint = Paint()
      ..color = const Color(0xFFCFE0FF).withValues(alpha: 0.38);
    const frontBuildings = [
      [0.03, 0.12, 0.40],
      [0.20, 0.11, 0.56],
      [0.36, 0.13, 0.36],
      [0.58, 0.11, 0.50],
      [0.80, 0.12, 0.42],
    ];
    for (final b in frontBuildings) {
      final bx = w * b[0];
      final bw = w * b[1];
      final bh = h * b[2];
      final top = h - bh;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, top, bw, bh),
          const Radius.circular(2),
        ),
        front,
      );
      for (double wy = top + 8; wy < h - 12; wy += 10) {
        for (double wx = bx + 4; wx < bx + bw - 4; wx += 7) {
          if ((wx + wy).floor() % 3 == 0) continue;
          canvas.drawRect(Rect.fromLTWH(wx, wy, 2.5, 3.5), windowPaint);
        }
      }
    }

    // Road glow
    final roadRect = Rect.fromLTWH(0, h - 8, w, 8);
    canvas.drawRect(
      roadRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            const Color(0xFF9DB8FF).withValues(alpha: 0.35),
            Colors.transparent,
          ],
        ).createShader(roadRect),
    );

    // Speed lines behind the scooter
    final streak = Paint()
      ..color = Colors.white.withValues(alpha: 0.20)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.12, h - 30), Offset(w * 0.28, h - 30), streak);
    canvas.drawLine(Offset(w * 0.05, h - 20), Offset(w * 0.24, h - 20), streak);
    canvas.drawLine(Offset(w * 0.16, h - 40), Offset(w * 0.27, h - 40), streak);

    // Soft glow under the scooter
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.30 + 52, h - 3),
        width: 110,
        height: 10,
      ),
      Paint()
        ..color = const Color(0xFF9DB8FF).withValues(alpha: 0.40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Scooter + rider
    canvas.save();
    canvas.translate(w * 0.30, h - 80);
    canvas.scale(1.2);
    _drawScooter(canvas);
    canvas.restore();
  }

  void _drawScooter(Canvas c) {
    final dark = Paint()..color = const Color(0xFF0B1840);
    final body = Paint()..color = const Color(0xFF2D4FA8);
    final bodyLight = Paint()..color = const Color(0xFF4A72DD);
    final jacket = Paint()..color = const Color(0xFF3A63D6);
    final skin = Paint()..color = const Color(0xFFE2B48F);
    final yellow = Paint()..color = const Color(0xFFFFD66B);
    final helmet = Paint()..color = const Color(0xFF8FB0FF);

    // Wheels
    for (final cx in [14.0, 63.0]) {
      c.drawCircle(Offset(cx, 58), 9, dark);
      c.drawCircle(Offset(cx, 58), 4, Paint()..color = const Color(0xFF5B7FE0));
    }

    // Delivery box (behind the rider)
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 16, 24, 22),
        const Radius.circular(3),
      ),
      bodyLight,
    );
    c.drawRect(
      const Rect.fromLTWH(0, 24, 24, 2),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    c.drawCircle(const Offset(12, 32), 3, yellow);

    // Rear body, seat, floorboard
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 38, 30, 11),
        const Radius.circular(5),
      ),
      body,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 35, 24, 6),
        const Radius.circular(3),
      ),
      dark,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(30, 46, 28, 6),
        const Radius.circular(3),
      ),
      body,
    );

    // Front shield
    final shield = Path()
      ..moveTo(52, 50)
      ..lineTo(54, 30)
      ..lineTo(62, 28)
      ..lineTo(62, 50)
      ..close();
    c.drawPath(shield, bodyLight);

    // Rider: leg
    c.drawPath(
      Path()
        ..moveTo(34, 38)
        ..lineTo(46, 38)
        ..lineTo(50, 48),
      Paint()
        ..color = const Color(0xFF14265F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Rider: torso
    c.drawPath(
      Path()
        ..moveTo(28, 38)
        ..lineTo(31, 19)
        ..quadraticBezierTo(36, 16, 42, 20)
        ..lineTo(41, 38)
        ..close(),
      jacket,
    );

    // Rider: arm to handlebar
    c.drawLine(
      const Offset(38, 24),
      const Offset(55, 22),
      Paint()
        ..color = const Color(0xFF2D4FA8)
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );

    // Rider: head + helmet
    c.drawCircle(const Offset(38, 12), 6, skin);
    c.drawArc(
      Rect.fromCircle(center: const Offset(38, 11.5), radius: 7.5),
      math.pi,
      math.pi,
      true,
      helmet,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(41, 9, 5, 3.5),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xFFDDE7FF),
    );

    // Handlebar + headlight + fork
    c.drawLine(
      const Offset(57, 29),
      const Offset(55, 20),
      Paint()
        ..color = const Color(0xFFBFD0FF)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(const Offset(63, 32), 3, yellow);
    c.drawLine(
      const Offset(60, 50),
      const Offset(63, 58),
      Paint()
        ..color = const Color(0xFF0B1840)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Clickable KPI card with a count-up number and a small "pop" when selected.
class _Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int value;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Stat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return AnimatedScale(
      scale: selected ? 1.04 : 1.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        elevation: selected ? 8 : 2,
        shadowColor: Colors.black45,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              borderRadius: radius,
              color: selected ? color.withValues(alpha: 0.08) : Colors.white,
              border: Border.all(
                color: selected ? color : Colors.transparent,
                width: 2,
              ),
            ),
            child: Stack(
              children: [
                // Decorative blob in the corner
                Positioned(
                  right: -22,
                  bottom: -22,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, color: color, size: 22),
                      ),
                      const SizedBox(height: 10),
                      TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: value),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => Text('$v',
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: _headerTop)),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(label,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey.shade700)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  final List<AppOrder> orders;
  final bool completed;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyHint;
  const _OrderList({
    required this.orders,
    required this.completed,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyHint,
  });

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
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
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: _headerTop.withValues(alpha: 0.07),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(emptyIcon, size: 46, color: _headerTop),
                ),
              ),
              const SizedBox(height: 16),
              Text(emptyTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(emptyHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600)),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, i) => _FadeSlideIn(
        key: ValueKey(orders[i].id),
        index: i,
        child: _DeliveryCard(order: orders[i], completed: completed),
      ),
    );
  }
}

/// Cards fade and slide up one after the other.
class _FadeSlideIn extends StatelessWidget {
  final int index;
  final Widget child;
  const _FadeSlideIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final step = index > 6 ? 6 : index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + step * 90),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Small blinking dot shown on orders that are on the way.
class _PulseDot extends StatefulWidget {
  final Color color;
  const _PulseDot({required this.color});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.5 * (1 - _c.value)),
              blurRadius: 2,
              spreadRadius: 6 * _c.value,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  final AppOrder order;
  final bool completed;
  const _DeliveryCard({required this.order, required this.completed});

  void _openDetails(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeliveryDetailsScreen(orderId: order.id),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.blueGrey.shade600),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: Color(0xFF2B3350)),
            ),
          ),
        ],
      ),
    );
  }

  /// Tells the rider whether they must collect cash.
  Widget _paymentLine() {
    final String text;
    final Color color;
    final IconData icon;
    if (!order.isCod) {
      text = '${order.paymentMethod}  \u2022  Already paid';
      color = _green;
      icon = Icons.verified_outlined;
    } else if (completed) {
      text = order.paymentReceived
          ? 'Cash received  \u2022  ${peso(order.total)}'
          : 'COD  \u2022  ${peso(order.total)}';
      color = order.paymentReceived ? _green : _orange;
      icon = Icons.sell_outlined;
    } else {
      text = 'COD  \u2022  Collect ${peso(order.total)}';
      color = _orange;
      icon = Icons.sell_outlined;
    }
    final count = order.itemCount;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: color)),
          ),
          Container(
            width: 1,
            height: 18,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: color.withValues(alpha: 0.35),
          ),
          Icon(Icons.inventory_2_outlined, size: 16, color: color),
          const SizedBox(width: 5),
          Text('$count ${count == 1 ? 'Item' : 'Items'}',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade800)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final outlined = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      foregroundColor: _headerTop,
      side: BorderSide(color: Colors.blueGrey.shade300, width: 1.3),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    );
    final filled = ElevatedButton.styleFrom(
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      backgroundColor: _headerTop,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    );
    final accent = _statusAccent(order.status);
    final radius = BorderRadius.circular(22);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: _headerTop.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => _openDetails(context),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 6, color: accent),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(order.orderNumber,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 17,
                                      color: _headerTop)),
                              if (order.status == 'Shipped') ...[
                                const SizedBox(width: 10),
                                _PulseDot(color: accent),
                              ],
                              const Spacer(),
                              StatusBadge(order.status),
                            ],
                          ),
                          const SizedBox(height: 4),
                          _infoRow(Icons.person_outline, order.fullName),
                          _infoRow(Icons.location_on_outlined, order.address,
                              maxLines: 2),
                          if (completed && order.deliveredAt != null)
                            _infoRow(Icons.check_circle_outline,
                                'Delivered ${shortDateTime(order.deliveredAt!)}'),
                          _paymentLine(),
                          const SizedBox(height: 14),
                          if (completed)
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () => _openDetails(context),
                                style: filled,
                                child: const Text('View Details'),
                              ),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => callNumber(
                                        context, order.contactNumber),
                                    icon: const Icon(Icons.call, size: 18),
                                    label: const Text('Call'),
                                    style: outlined,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _openDetails(context),
                                    icon: const Icon(Icons.check_circle,
                                        size: 18),
                                    label: const Text('Details'),
                                    style: filled,
                                  ),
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