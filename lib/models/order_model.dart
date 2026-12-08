import 'package:cloud_firestore/cloud_firestore.dart';

class OrderItem {
  final String productId;
  final String name;
  final String imageUrl;
  final String size;
  final String color;
  final double price;
  final int quantity;

  OrderItem({
    required this.productId,
    required this.name,
    required this.imageUrl,
    required this.size,
    required this.color,
    required this.price,
    required this.quantity,
  });

  double get total => price * quantity;

  factory OrderItem.fromMap(Map<String, dynamic> m) => OrderItem(
        productId: m['productId'] ?? '',
        name: m['name'] ?? '',
        imageUrl: m['imageUrl'] ?? '',
        size: m['size'] ?? '',
        color: m['color'] ?? '',
        price: (m['price'] ?? 0).toDouble(),
        quantity: (m['quantity'] ?? 1).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'name': name,
        'imageUrl': imageUrl,
        'size': size,
        'color': color,
        'price': price,
        'quantity': quantity,
      };
}

class AppOrder {
  static const statuses = ['Pending', 'Processing', 'Shipped', 'Delivered'];

  static const statusDescriptions = {
    'Pending': 'The order has been placed and is waiting for confirmation.',
    'Processing': 'The order is being prepared.',
    'Shipped': 'The order has been sent out for delivery.',
    'Delivered': 'The order has reached the customer.',
  };

  final String id;
  final String userId;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double total;
  final String paymentMethod;
  final String fullName;
  final String contactNumber;
  final String address;
  final String status;
  final DateTime createdAt;

  /// Uid and name of the delivery staff the admin assigned (empty if none).
  final String assignedTo;
  final String assignedToName;

  /// True once the payment was received (set by delivery staff for COD).
  final bool paymentReceived;

  /// Photo uploaded by the delivery staff as proof of delivery (empty if none).
  final String proofImageUrl;

  /// GCash payments: the reference number and receipt screenshot submitted by
  /// the customer, and whether the admin has verified the payment.
  final String gcashReference;
  final String paymentProofUrl;
  final bool paymentVerified;

  /// When the delivery staff confirmed the delivery (null until delivered).
  final DateTime? deliveredAt;

  AppOrder({
    required this.id,
    required this.userId,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.paymentMethod,
    required this.fullName,
    required this.contactNumber,
    required this.address,
    required this.status,
    required this.createdAt,
    this.assignedTo = '',
    this.assignedToName = '',
    this.paymentReceived = false,
    this.proofImageUrl = '',
    this.gcashReference = '',
    this.paymentProofUrl = '',
    this.paymentVerified = false,
    this.deliveredAt,
  });

  static String numberFor(String id) =>
      'SN-${id.substring(0, id.length < 6 ? id.length : 6).toUpperCase()}';

  String get orderNumber => numberFor(id);

  bool get isCod => paymentMethod == 'Cash on Delivery';
  bool get isGcash => paymentMethod == 'GCash';

  int get itemCount => items.fold(0, (acc, i) => acc + i.quantity);

  String get dateText {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[createdAt.month - 1]} ${createdAt.day}, ${createdAt.year}';
  }

  factory AppOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data()!;
    final info = Map<String, dynamic>.from(m['deliveryInfo'] ?? {});
    return AppOrder(
      id: doc.id,
      userId: m['userId'] ?? '',
      items: (m['items'] as List? ?? [])
          .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      subtotal: (m['subtotal'] ?? 0).toDouble(),
      deliveryFee: (m['deliveryFee'] ?? 0).toDouble(),
      total: (m['total'] ?? 0).toDouble(),
      paymentMethod: m['paymentMethod'] ?? '',
      fullName: info['fullName'] ?? '',
      contactNumber: info['contactNumber'] ?? '',
      address: info['address'] ?? '',
      status: m['status'] ?? 'Pending',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      assignedTo: m['assignedTo'] ?? '',
      assignedToName: m['assignedToName'] ?? '',
      paymentReceived: m['paymentReceived'] ?? false,
      proofImageUrl: m['proofImageUrl'] ?? '',
      gcashReference: m['gcashReference'] ?? '',
      paymentProofUrl: m['paymentProofUrl'] ?? '',
      paymentVerified: m['paymentVerified'] ?? false,
      deliveredAt: (m['deliveredAt'] as Timestamp?)?.toDate(),
    );
  }
}