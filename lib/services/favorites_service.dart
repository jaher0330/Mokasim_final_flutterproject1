import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Stores each customer's favorite products in Firestore at
/// users/{uid}/favorites/{productId}. Only the product id is saved, so the
/// favorites list always shows the latest product details.
class FavoritesService {
  CollectionReference<Map<String, dynamic>>? get _col {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('favorites');
  }

  /// Ids of all favorite products, updated live.
  Stream<Set<String>> favoriteIds() {
    final col = _col;
    if (col == null) return Stream.value(<String>{});
    return col
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  Future<void> setFavorite(String productId, bool isFavorite) async {
    final col = _col;
    if (col == null) return;
    if (isFavorite) {
      await col.doc(productId).set({'createdAt': FieldValue.serverTimestamp()});
    } else {
      await col.doc(productId).delete();
    }
  }
}