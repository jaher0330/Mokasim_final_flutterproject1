import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';

class ProductService {
  final _col = FirebaseFirestore.instance.collection('products');

  Future<void> addProduct(Product p) => _col.add(p.toMap());

  /// Edits product details. Stock is intentionally not touched here, so
  /// editing a product never resets its inventory (use [updateStock]).
  Future<void> updateProduct(Product p) => _col.doc(p.id).update({
        'name': p.name,
        'description': p.description,
        'price': p.price,
        'category': p.category,
        'sizes': p.sizes,
        'colors': p.colors,
        'imageUrl': p.imageUrl,
      });

  Future<void> updateStock(String id, int stock) =>
      _col.doc(id).update({'stock': stock});

  Future<void> deleteProduct(String id) => _col.doc(id).delete();

  Stream<List<Product>> productsStream() {
    return _col
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => Product.fromDoc(d)).toList());
  }
}