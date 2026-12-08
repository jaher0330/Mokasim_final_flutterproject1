import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../models/app_user.dart';
import '../../models/order_model.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import 'edit_delivery_profile_screen.dart';

const _green = Color(0xFF2E9E5B);
const _orange = Color(0xFFE08A1E);
const _blue = Color(0xFF4A6FD8);

class DeliveryProfileScreen extends StatefulWidget {
  final AppUser user;
  const DeliveryProfileScreen({super.key, required this.user});

  @override
  State<DeliveryProfileScreen> createState() => _DeliveryProfileScreenState();
}

class _DeliveryProfileScreenState extends State<DeliveryProfileScreen> {
  late final Stream<List<AppOrder>> _orders =
      OrderService().assignedOrders(widget.user.uid);

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _userDoc =
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .snapshots();

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content:
            const Text('You will need to log in again to see your deliveries.'),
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
    if (ok == true && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      AuthService().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user.name.trim().isEmpty
        ? 'Delivery Staff'
        : widget.user.name.trim();
    final authEmail = FirebaseAuth.instance.currentUser?.email;

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _userDoc,
        builder: (context, userSnap) {
          final data = userSnap.data?.data() ?? const <String, dynamic>{};
          String? read(String key) {
            final v = data[key]?.toString().trim();
            return (v == null || v.isEmpty) ? null : v;
          }

          final phone = read('phone') ?? read('contactNumber');
          final address = read('address');
          final photoUrl = read('photoUrl');

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header
              Center(
                child: CircleAvatar(
                  radius: 46,
                  backgroundColor: AppTheme.navy,
                  backgroundImage:
                      photoUrl != null ? NetworkImage(photoUrl) : null,
                  child: photoUrl == null
                      ? Text(
                          name[0].toUpperCase(),
                          style: const TextStyle(
                              fontSize: 34,
                              color: Colors.white,
                              fontWeight: FontWeight.w700),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(name,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 6),
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.navy.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Delivery Staff',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.navy)),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EditDeliveryProfileScreen(
                        user: widget.user,
                        phone: phone,
                        address: address,
                        photoUrl: photoUrl,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit Profile'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.navy,
                    minimumSize: const Size(0, 40),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Delivery summary
              StreamBuilder<List<AppOrder>>(
                stream: _orders,
                builder: (context, snap) {
                  final orders = snap.data ?? const <AppOrder>[];
                  final today = DateTime.now();
                  final delivered =
                      orders.where((o) => o.status == 'Delivered').toList();
                  final deliveredToday = delivered.where((o) {
                    final d = o.deliveredAt;
                    return d != null &&
                        d.year == today.year &&
                        d.month == today.month &&
                        d.day == today.day;
                  }).length;
                  final active = orders
                      .where((o) =>
                          o.status == 'Processing' || o.status == 'Shipped')
                      .length;
                  final cashCollected = delivered
                      .where((o) => o.isCod && o.paymentReceived)
                      .fold<double>(
                          0, (running, o) => running + o.total.toDouble());

                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.local_shipping_outlined,
                              color: _orange,
                              value: '$active',
                              label: 'Active',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.check_circle_outline,
                              color: _green,
                              value: '$deliveredToday',
                              label: 'Today',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.inventory_2_outlined,
                              color: _blue,
                              value: '${delivered.length}',
                              label: 'Total Delivered',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _InfoCard(
                        children: [
                          _InfoTile(
                            icon: Icons.payments_outlined,
                            label: 'Total COD Collected',
                            value: peso(cashCollected),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // Personal details
              _InfoCard(
                children: [
                  _InfoTile(
                    icon: Icons.person_outline,
                    label: 'Full Name',
                    value: name,
                  ),
                  _InfoTile(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: read('email') ?? authEmail,
                  ),
                  _InfoTile(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: phone,
                  ),
                  _InfoTile(
                    icon: Icons.location_on_outlined,
                    label: 'Address',
                    value: address,
                  ),
                  _InfoTile(
                    icon: Icons.badge_outlined,
                    label: 'Role',
                    value: 'Delivery Staff',
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Logout
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(value,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final List<Widget> children;
  const _InfoCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: children),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.trim().isNotEmpty;
    return ListTile(
      leading: Icon(icon, color: AppTheme.navy),
      title: Text(label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      subtitle: Text(
        hasValue ? value! : 'Not set',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: hasValue ? Colors.black87 : Colors.grey.shade500,
        ),
      ),
    );
  }
}