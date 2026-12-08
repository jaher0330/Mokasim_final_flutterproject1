import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/cart_item.dart';
import '../models/order_model.dart';

class OrderService {
  static const deliveryFee = 50.0;

  final _col = FirebaseFirestore.instance.collection('orders');

  /// Creates the order and returns its document id.
  Future<String> placeOrder({
    required String userId,
    required List<CartItem> items,
    required double subtotal,
    required String fullName,
    required String contactNumber,
    required String address,
    String paymentMethod = 'Cash on Delivery',
    String gcashReference = '',
    String paymentProofUrl = '',
  }) async {
    final doc = await _col.add({
      'userId': userId,
      'items': items
          .map((i) => OrderItem(
                productId: i.productId,
                name: i.name,
                imageUrl: i.imageUrl,
                size: i.size,
                color: i.color,
                price: i.price,
                quantity: i.quantity,
              ).toMap())
          .toList(),
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'total': subtotal + deliveryFee,
      'paymentMethod': paymentMethod,
      if (paymentMethod == 'GCash') ...{
        'gcashReference': gcashReference,
        'paymentProofUrl': paymentProofUrl,
        'paymentVerified': false,
      },
      'deliveryInfo': {
        'fullName': fullName,
        'contactNumber': contactNumber,
        'address': address,
      },
      'status': 'Pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Save the delivery details to the profile for next time (best effort).
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'contactNumber': contactNumber,
        'address': address,
      });
    } catch (_) {}

    return doc.id;
  }

  /// All orders of one customer, newest first.
  Stream<List<AppOrder>> userOrders(String uid) {
    return _col.where('userId', isEqualTo: uid).snapshots().map(_toSortedList);
  }

  /// Every order from every customer, newest first (admin only).
  Stream<List<AppOrder>> allOrders() {
    return _col.snapshots().map(_toSortedList);
  }

  /// Orders the admin assigned to one delivery staff member, newest first.
  Stream<List<AppOrder>> assignedOrders(String staffUid) {
    return _col
        .where('assignedTo', isEqualTo: staffUid)
        .snapshots()
        .map(_toSortedList);
  }

  /// All accounts whose role is 'delivery' (used by the admin to assign).
  Stream<List<AppUser>> deliveryStaff() {
    return FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'delivery')
        .snapshots()
        .map((s) => s.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList());
  }

  List<AppOrder> _toSortedList(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map((d) => AppOrder.fromDoc(d)).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Stream<AppOrder?> orderStream(String id) {
    return _col
        .doc(id)
        .snapshots()
        .map((d) => d.exists ? AppOrder.fromDoc(d) : null);
  }

  Future<void> updateStatus(String id, String status) =>
      _col.doc(id).update({'status': status});

  /// Admin: confirms a Pending order, assigns it to [staff] and deducts the
  /// ordered quantities from the product stock (never below zero).
  /// Everything happens in one transaction, so it all succeeds or none does.
  Future<void> confirmAndAssign({
    required AppOrder order,
    required AppUser staff,
  }) async {
    final db = FirebaseFirestore.instance;
    await db.runTransaction((tx) async {
      final orderRef = _col.doc(order.id);
      final orderSnap = await tx.get(orderRef);
      if (!orderSnap.exists) throw StateError('This order no longer exists.');
      if ((orderSnap.data()?['status'] ?? 'Pending') != 'Pending') {
        throw StateError('Only Pending orders can be confirmed.');
      }
      // A GCash order must have its payment verified before it is prepared.
      final data = orderSnap.data() ?? {};
      if (data['paymentMethod'] == 'GCash' && data['paymentVerified'] != true) {
        throw StateError('Verify the GCash payment first.');
      }

      // Total quantity needed per product.
      final needed = <String, int>{};
      for (final i in order.items) {
        if (i.productId.isEmpty) continue;
        needed[i.productId] = (needed[i.productId] ?? 0) + i.quantity;
      }

      // Firestore transactions require all reads before any write.
      final products = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final id in needed.keys) {
        products[id] = await tx.get(db.collection('products').doc(id));
      }

      for (final e in needed.entries) {
        final snap = products[e.key]!;
        if (!snap.exists) continue; // the product was deleted meanwhile
        final current = (snap.data()?['stock'] ?? 0).toInt();
        tx.update(snap.reference, {'stock': math.max(0, current - e.value)});
      }

      tx.update(orderRef, {
        'status': 'Processing',
        'assignedTo': staff.uid,
        'assignedToName': staff.name,
      });
    });
  }

  /// Admin: the GCash payment was checked and received.
  Future<void> verifyPayment(String id) => _col.doc(id).update({
        'paymentVerified': true,
        'paymentVerifiedAt': FieldValue.serverTimestamp(),
      });

  /// Delivery staff: the order has left for delivery.
  Future<void> markShipped(String id) =>
      _col.doc(id).update({'status': 'Shipped'});

  /// Delivery staff: the order reached the customer. [proofImageUrl] is the
  /// uploaded proof-of-delivery photo that the admin can view.
  Future<void> confirmDelivered(
    String id, {
    required bool paymentReceived,
    required String proofImageUrl,
  }) =>
      _col.doc(id).update({
        'status': 'Delivered',
        'paymentReceived': paymentReceived,
        'proofImageUrl': proofImageUrl,
        'deliveredAt': FieldValue.serverTimestamp(),
      });
}