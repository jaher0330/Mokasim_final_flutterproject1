import 'package:cloud_firestore/cloud_firestore.dart';

class ProductCategory {
  final String id;
  final String name;
  final DateTime createdAt;

  ProductCategory({
    required this.id,
    required this.name,
    required this.createdAt,
  });
}

/// Product categories saved in the Firestore `categories` collection.
class CategoryService {
  /// Used until the admin sets up categories, so the app never has none.
  static const defaults = ['Shirts', 'Pants', 'Dresses', 'Hoodies', 'Others'];

  final _col = FirebaseFirestore.instance.collection('categories');

  /// Full category records (admin screen), in creation order.
  Stream<List<ProductCategory>> categories() {
    return _col.snapshots().map((snap) {
      final list = snap.docs
          .map((d) {
            final m = d.data();
            return ProductCategory(
              id: d.id,
              name: (m['name'] ?? '').toString(),
              // A just-written document has no server timestamp yet.
              createdAt:
                  (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
            );
          })
          .where((c) => c.name.isNotEmpty)
          .toList();
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    });
  }

  /// Category names for the catalog, home page and product form.
  /// Falls back to [defaults] while the collection is still empty.
  Stream<List<String>> names() {
    return categories().map(
      (list) => list.isEmpty ? defaults : list.map((c) => c.name).toList(),
    );
  }

  /// Saves the default categories once, so the admin can manage them.
  Future<void> seedDefaultsIfEmpty() async {
    final existing = await _col.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    final now = DateTime.now();
    for (var i = 0; i < defaults.length; i++) {
      batch.set(_col.doc(), {
        'name': defaults[i],
        // Slightly different times keep the default order.
        'createdAt': Timestamp.fromDate(now.add(Duration(milliseconds: i))),
      });
    }
    await batch.commit();
  }

  /// Returns an error message, or null when the category was added.
  Future<String?> add(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return 'Please enter a category name.';
    final all = await _col.get();
    final exists = all.docs.any(
      (d) => (d.data()['name'] ?? '').toString().toLowerCase() ==
          clean.toLowerCase(),
    );
    if (exists) return 'That category already exists.';
    await _col.add({
      'name': clean,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return null;
  }

  /// Returns an error message, or null when the category was deleted.
  /// A category that still has products cannot be deleted.
  Future<String?> delete(ProductCategory category) async {
    final used = await FirebaseFirestore.instance
        .collection('products')
        .where('category', isEqualTo: category.name)
        .limit(1)
        .get();
    if (used.docs.isNotEmpty) {
      return 'Some products still use "${category.name}". '
          'Move or delete those products first.';
    }
    await _col.doc(category.id).delete();
    return null;
  }
}