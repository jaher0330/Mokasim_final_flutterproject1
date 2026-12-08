import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/app_user.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

const _green = Color(0xFF2E9E5B);
const _red = Color(0xFFD64545);
const _orange = Color(0xFFE08A1E);
const _blue = Color(0xFF4A6FD8);
const _muted = Color(0xFF4A5170);
const _bg = Color(0xFFF5F6FF);

const _avatarColors = [
  Color(0xFF4A6FD8),
  Color(0xFF6B4FBF),
  Color(0xFF14877D),
  Color(0xFFF08A24),
  Color(0xFFD64545),
  Color(0xFF2E9E5B),
];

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

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  // Created once so the streams are not recreated on every rebuild.
  late final Stream<List<AppUser>> _users = FirebaseFirestore.instance
      .collection('users')
      .snapshots()
      .map((s) => s.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList());
  late final Stream<List<AppOrder>> _orders = OrderService().allOrders();

  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(AppUser u) {
    if (_query.isEmpty) return true;
    return u.name.toLowerCase().contains(_query) ||
        u.email.toLowerCase().contains(_query) ||
        u.contactNumber.toLowerCase().contains(_query);
  }

  /// Changes a user's role between 'customer' and 'delivery'.
  Future<void> _changeRole(AppUser user, String newRole) async {
    final messenger = ScaffoldMessenger.of(context);
    final toDelivery = newRole == 'delivery';
    final name = user.name.isEmpty ? user.email : user.name;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
            toDelivery ? 'Make delivery staff?' : 'Remove from delivery staff?'),
        content: Text(
          toDelivery
              ? '$name will see the delivery screens instead of the shop '
                  'the next time they log in.'
              : '$name will go back to being a regular customer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'role': newRole});
      messenger.showSnackBar(SnackBar(
        content: Text(toDelivery
            ? '$name is now delivery staff'
            : '$name is now a customer'),
      ));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not change the role: $e')),
      );
    }
  }

  void _showDetails(AppUser user, List<AppOrder> orders) {
    final isStaff = user.isDelivery;
    final mine = isStaff
        ? orders.where((o) => o.assignedTo == user.uid).toList()
        : orders.where((o) => o.userId == user.uid).toList();
    final active = mine
        .where((o) => o.status == 'Processing' || o.status == 'Shipped')
        .length;
    final delivered = mine.where((o) => o.status == 'Delivered').length;
    final spent = mine.fold(0.0, (acc, o) => acc + o.total);
    final label = user.name.isEmpty ? user.email : user.name;
    final accent = _avatarColor(label);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Avatar(label: label, color: accent, size: 60),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name.isEmpty ? '(no name)' : user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navy)),
                        const SizedBox(height: 6),
                        _Pill(
                          text: isStaff ? 'Delivery Staff' : 'Customer',
                          color: isStaff ? _orange : _blue,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F7FF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    _InfoRow(
                        icon: Icons.email_outlined,
                        label: 'Email',
                        value: user.email),
                    _InfoRow(
                        icon: Icons.phone_outlined,
                        label: 'Phone',
                        value: user.contactNumber),
                    _InfoRow(
                        icon: Icons.location_on_outlined,
                        label: 'Address',
                        value: user.address),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: isStaff ? 'Active deliveries' : 'Orders',
                      value: isStaff ? '$active' : '${mine.length}',
                      color: isStaff ? _orange : _blue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniStat(
                      label: isStaff ? 'Completed' : 'Total of all orders',
                      value: isStaff ? '$delivered' : peso(spent),
                      color: _green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: isStaff
                    ? OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          if (active > 0) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text(
                                  'This staff member still has active deliveries.'),
                            ));
                            return;
                          }
                          _changeRole(user, 'customer');
                        },
                        icon: const Icon(Icons.person_remove_outlined),
                        label: const Text('Remove from delivery staff'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _red,
                          side: BorderSide(color: _red.withValues(alpha: 0.5)),
                          minimumSize: const Size.fromHeight(50),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _changeRole(user, 'delivery');
                        },
                        icon: const Icon(Icons.local_shipping_outlined),
                        label: const Text('Make delivery staff'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(50),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark
          .copyWith(statusBarColor: Colors.transparent),
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: _bg,
          body: Stack(
            children: [
              const Positioned.fill(
                child: CustomPaint(painter: _BgPainter()),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _topBar(),
                    Expanded(
                      child: StreamBuilder<List<AppUser>>(
                        stream: _users,
                        builder: (context, userSnap) {
                          if (userSnap.hasError) {
                            return Center(
                                child: Text('Error: ${userSnap.error}'));
                          }
                          if (!userSnap.hasData) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          return StreamBuilder<List<AppOrder>>(
                            stream: _orders,
                            builder: (context, orderSnap) {
                              final orders =
                                  orderSnap.data ?? const <AppOrder>[];
                              return _body(userSnap.data!, orders);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 16, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded,
                color: AppTheme.navy, size: 26),
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 2),
          const Text('Customers',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navy)),
        ],
      ),
    );
  }

  Widget _body(List<AppUser> all, List<AppOrder> orders) {
    final customersAll = all.where((u) => u.role == 'customer').toList();
    final staffAll = all.where((u) => u.isDelivery).toList();

    int byName(AppUser a, AppUser b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    final customers = customersAll.where(_matches).toList()..sort(byName);
    final staff = staffAll.where(_matches).toList()..sort(byName);

    final summary =
        '${customersAll.length} ${customersAll.length == 1 ? 'customer' : 'customers'}'
        '  \u2022  ${staffAll.length} delivery staff';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(summary,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w500, color: _muted)),
          ),
        ),

        // Pill tabs
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: AppTheme.navy.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TabBar(
            indicator: BoxDecoration(
              color: AppTheme.navy,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.navy.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            splashBorderRadius: BorderRadius.circular(26),
            labelColor: Colors.white,
            unselectedLabelColor: AppTheme.navy,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            unselectedLabelStyle:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            tabs: [
              Tab(height: 42, text: 'Customers (${customers.length})'),
              Tab(height: 42, text: 'Delivery Staff (${staff.length})'),
            ],
          ),
        ),

        // Search
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.navy.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                hintText: 'Search by name, email or number',
                hintStyle: TextStyle(color: Colors.grey.shade500),
                prefixIcon:
                    const Icon(Icons.search_rounded, color: AppTheme.navy),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: Icon(Icons.close_rounded,
                            color: Colors.grey.shade600),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ),

        Expanded(
          child: TabBarView(
            children: [
              _list(
                customers,
                orders,
                isStaff: false,
                emptyIcon: Icons.people_outline,
                emptyTitle: 'No customers found',
                emptyHint: 'Customers who sign up will show up here.',
              ),
              _list(
                staff,
                orders,
                isStaff: true,
                emptyIcon: Icons.local_shipping_outlined,
                emptyTitle: 'No delivery staff yet',
                emptyHint:
                    'Open a customer and tap "Make delivery staff" to add one.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _list(
    List<AppUser> users,
    List<AppOrder> orders, {
    required bool isStaff,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptyHint,
  }) {
    if (users.isEmpty) {
      final searching = _query.isNotEmpty;
      return _Empty(
        icon: searching ? Icons.search_off_rounded : emptyIcon,
        title: searching ? 'No results for "$_query"' : emptyTitle,
        hint: searching ? 'Try a different name, email or number.' : emptyHint,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: users.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final u = users[i];
        final label = u.name.isEmpty ? u.email : u.name;

        Widget chip;
        if (isStaff) {
          final active = orders
              .where((o) =>
                  o.assignedTo == u.uid &&
                  (o.status == 'Processing' || o.status == 'Shipped'))
              .length;
          chip = active > 0
              ? _Pill(text: '$active active', color: _orange)
              : const _Pill(text: 'Available', color: _green);
        } else {
          final count = orders.where((o) => o.userId == u.uid).length;
          chip = _Pill(
            text: '$count ${count == 1 ? 'order' : 'orders'}',
            color: count > 0 ? _blue : Colors.grey.shade600,
          );
        }

        return _FadeSlideIn(
          key: ValueKey(u.uid),
          index: i,
          child: _UserCard(
            label: label,
            email: u.email,
            chip: chip,
            onTap: () {
              HapticFeedback.selectionClick();
              _showDetails(u, orders);
            },
          ),
        );
      },
    );
  }
}

Color _avatarColor(String label) {
  if (label.isEmpty) return _avatarColors.first;
  return _avatarColors[label.toLowerCase().codeUnitAt(0) % _avatarColors.length];
}

// ---------- Widgets ----------

class _UserCard extends StatelessWidget {
  final String label;
  final String email;
  final Widget chip;
  final VoidCallback onTap;
  const _UserCard({
    required this.label,
    required this.email,
    required this.chip,
    required this.onTap,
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
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _Avatar(label: label, color: _avatarColor(label), size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navy)),
                      const SizedBox(height: 2),
                      Text(email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: _muted)),
                      const SizedBox(height: 8),
                      chip,
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F2FA),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.chevron_right_rounded,
                      color: AppTheme.navy, size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String label;
  final Color color;
  final double size;
  const _Avatar({required this.label, required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.85), color],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.30),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        label.isEmpty ? '?' : label[0].toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final has = value.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppTheme.navy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                const SizedBox(height: 1),
                Text(has ? value : 'Not set',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: has ? AppTheme.navy : Colors.grey.shade500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          ),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _muted)),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  const _Empty({required this.icon, required this.title, required this.hint});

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
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppTheme.navy.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 46, color: AppTheme.navy),
              ),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy)),
            const SizedBox(height: 4),
            Text(hint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: _muted)),
          ],
        ),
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

/// Soft lavender background with waves at the bottom (same as the dashboard).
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