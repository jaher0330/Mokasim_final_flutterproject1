import 'package:cloud_firestore/cloud_firestore.dart';

class CartItem {
  final String id;
  final String productId;
  final String name;
  final String imageUrl;
  final String size;
  final String color;
  final double price;
  final int quantity;

  CartItem({
    required this.id,
    required this.productId,
    required this.name,
    required this.imageUrl,
    required this.size,
    required this.color,
    required this.price,
    required this.quantity,
  });

  double get total => price * quantity;

  factory CartItem.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    return CartItem(
      id: doc.id,
      productId: m['productId'] ?? '',
      name: m['name'] ?? '',
      imageUrl: m['imageUrl'] ?? '',
      size: m['size'] ?? '',
      color: m['color'] ?? '',
      price: (m['price'] ?? 0).toDouble(),
      quantity: (m['quantity'] ?? 1).toInt(),
    );
  }
}