import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/product.dart';
import '../../providers/cart_provider.dart';
import '../../services/favorites_service.dart';
import '../../theme/app_theme.dart';
import '../cart/checkout_screen.dart';

class ProductDetailsScreen extends StatefulWidget {
  final Product product;
  const ProductDetailsScreen({super.key, required this.product});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  static const _buyNowColor = Color(0xFF6B4FBF);

  String? _size;
  String? _color;
  int _qty = 1;
  bool _busy = false;

  // Live set of favorite product ids, so the heart always shows the saved state.
  late final Stream<Set<String>> _favoriteIds = FavoritesService().favoriteIds();

  @override
  void initState() {
    super.initState();
    // Nothing to choose when the product has a single color.
    if (widget.product.colors.length == 1) {
      _color = widget.product.colors.first;
    }
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Validates the options and adds the chosen quantity to the cart.
  /// Returns true when the item was added.
  Future<bool> _addItem() async {
    if (_size == null) {
      _msg('Please select a size');
      return false;
    }
    if (_color == null) {
      _msg('Please select a color');
      return false;
    }
    setState(() => _busy = true);
    try {
      await context
          .read<CartProvider>()
          .add(widget.product, _size!, _color!, quantity: _qty);
      return true;
    } catch (e) {
      _msg('Could not add to cart: $e');
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFavorite(Product p, bool isFavorite) async {
    try {
      await FavoritesService().setFavorite(p.id, !isFavorite);
      _msg(isFavorite ? 'Removed from favorites' : 'Added to favorites');
    } catch (e) {
      _msg('Could not update favorites: $e');
    }
  }

  Future<void> _addToCart() async {
    if (await _addItem()) _msg('Added to cart');
  }

  Future<void> _buyNow() async {
    final added = await _addItem();
    if (!added || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;

    return Scaffold(
      appBar: AppBar(title: const Text('Product Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _image(p),
            const SizedBox(height: 16),
            Text(
              p.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(p.category, style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 6),
            Text(
              '\u20B1${p.price.toStringAsFixed(0)}',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppTheme.navy,
              ),
            ),
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(p.description, style: TextStyle(color: Colors.grey.shade800)),
            ],
            const SizedBox(height: 18),
            const Text('Size:', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: p.sizes
                  .map((s) => _OptionBox(
                        label: s,
                        selected: _size == s,
                        onTap: () => setState(() => _size = s),
                      ))
                  .toList(),
            ),
            if (p.colors.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('Color:',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: p.colors
                    .map((c) => _OptionBox(
                          label: c,
                          selected: _color == c,
                          onTap: () => setState(() => _color = c),
                        ))
                    .toList(),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Quantity:',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                _quantityControl(),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: _busy ? null : _addToCart,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.navy,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Add to Cart'),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _busy ? null : _buyNow,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _buyNowColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Buy Now'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _image(Product p) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 300,
        width: double.infinity,
        color: AppTheme.softBlue,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: 'product-${p.id}',
              child: CachedNetworkImage(
                imageUrl: p.imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) =>
                    const Center(child: CircularProgressIndicator()),
                errorWidget: (_, _, _) => const Center(
                    child: Icon(Icons.image_not_supported, size: 48)),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: StreamBuilder<Set<String>>(
                stream: _favoriteIds,
                builder: (context, snap) {
                  final isFavorite = snap.data?.contains(p.id) ?? false;
                  return IconButton(
                    style:
                        IconButton.styleFrom(backgroundColor: Colors.white70),
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: Colors.redAccent,
                    ),
                    onPressed: () => _toggleFavorite(p, isFavorite),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quantityControl() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove),
            onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$_qty',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => setState(() => _qty++),
          ),
        ],
      ),
    );
  }
}

/// Square selectable box used for sizes and colors.
class _OptionBox extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _OptionBox({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        // No alignment or fixed height here: they make the box stretch to
        // full width inside a Wrap. Padding sizes the box around its label.
        constraints: const BoxConstraints(minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.navy : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.navy : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }
}