import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/cart_item.dart';
import '../models/product.dart';

class CartProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _itemsSub;
  List<CartItem> _items = [];

  CartProvider() {
    _authSub = _auth.authStateChanges().listen(_onAuthChanged);
  }

  List<CartItem> get items => _items;
  bool get isEmpty => _items.isEmpty;
  int get itemCount => _items.fold(0, (acc, i) => acc + i.quantity);
  double get subtotal => _items.fold(0.0, (acc, i) => acc + i.total);

  CollectionReference<Map<String, dynamic>>? get _col {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return _db.collection('carts').doc(uid).collection('items');
  }

  void _onAuthChanged(User? user) {
    _itemsSub?.cancel();
    _items = [];
    if (user != null) {
      _itemsSub = _db
          .collection('carts')
          .doc(user.uid)
          .collection('items')
          .snapshots()
          .listen((snap) {
        _items = snap.docs.map((d) => CartItem.fromDoc(d)).toList();
        notifyListeners();
      }, onError: (_) {});
    }
    notifyListeners();
  }

  /// Adds [quantity] pieces (default 1).
  /// Same product + size + color increases the existing quantity.
  Future<void> add(
    Product p,
    String size,
    String color, {
    int quantity = 1,
  }) async {
    final col = _col;
    if (col == null) return;
    final id =
        '${p.id}_${size}_$color'.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '-');
    await col.doc(id).set({
      'productId': p.id,
      'name': p.name,
      'imageUrl': p.imageUrl,
      'price': p.price,
      'size': size,
      'color': color,
      'quantity': FieldValue.increment(quantity),
    }, SetOptions(merge: true));
  }

  Future<void> increase(CartItem item) async {
    await _col?.doc(item.id).update({'quantity': FieldValue.increment(1)});
  }

  Future<void> decrease(CartItem item) async {
    if (item.quantity <= 1) {
      await remove(item);
    } else {
      await _col?.doc(item.id).update({'quantity': FieldValue.increment(-1)});
    }
  }

  Future<void> remove(CartItem item) async {
    await _col?.doc(item.id).delete();
  }

  Future<void> clear() async {
    final col = _col;
    if (col == null) return;
    final batch = _db.batch();
    for (final item in _items) {
      batch.delete(col.doc(item.id));
    }
    await batch.commit();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _itemsSub?.cancel();
    super.dispose();
  }
}