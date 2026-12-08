import 'package:cloud_firestore/cloud_firestore.dart';

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final String category;
  final List<String> sizes;
  final List<String> colors;
  final String imageUrl;

  /// Units in stock. Older products without this field count as 0.
  final int stock;

  Product({
    this.id = '',
    required this.name,
    required this.description,
    required this.price,
    required this.category,
    required this.sizes,
    required this.colors,
    required this.imageUrl,
    this.stock = 0,
  });

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data()!;
    return Product(
      id: doc.id,
      name: m['name'] ?? '',
      description: m['description'] ?? '',
      price: (m['price'] ?? 0).toDouble(),
      category: m['category'] ?? '',
      sizes: List<String>.from(m['sizes'] ?? []),
      colors: List<String>.from(m['colors'] ?? []),
      imageUrl: m['imageUrl'] ?? '',
      stock: (m['stock'] ?? 0).toInt(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'description': description,
        'price': price,
        'category': category,
        'sizes': sizes,
        'colors': colors,
        'imageUrl': imageUrl,
        'stock': stock,
        'createdAt': FieldValue.serverTimestamp(),
      };
}