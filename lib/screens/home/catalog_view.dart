import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/product.dart';
import '../../services/category_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import 'product_details_screen.dart';

class CatalogView extends StatefulWidget {
  /// Category selected when the catalog opens (e.g. from a home category tap).
  final String initialCategory;
  const CatalogView({super.key, this.initialCategory = 'All'});

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> {
  // Category names come from Firestore (managed by the admin).
  late final Stream<List<String>> _categoryNames = CategoryService().names();

  late final Stream<List<Product>> _stream = ProductService().productsStream();
  final _searchCtrl = TextEditingController();
  late String _selected = widget.initialCategory;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Puting pill na search bar na may soft shadow (pareho sa Home).
  Widget _searchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: AppTheme.softShadow,
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        decoration: InputDecoration(
          hintText: 'Search clothing...',
          hintStyle: TextStyle(color: Colors.grey.shade500),
          prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.navy),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear_rounded, color: AppTheme.muted),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }

  /// Isang linya ng chips na pwedeng i-swipe pakaliwa/kanan.
  Widget _chips() {
    return SizedBox(
      height: 42,
      child: StreamBuilder<List<String>>(
        stream: _categoryNames,
        builder: (context, catSnap) {
          final categories = [
            'All',
            ...(catSnap.data ?? CategoryService.defaults),
          ];
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final c = categories[i];
              final selected = _selected == c;
              return ChoiceChip(
                label: Text(c),
                selected: selected,
                showCheckmark: false,
                selectedColor: AppTheme.navy,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: selected ? AppTheme.navy : const Color(0xFFE3E6F2),
                ),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.navy,
                ),
                onSelected: (_) => setState(() => _selected = c),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: _searchField(),
        ),
        _chips(),
        const SizedBox(height: 8),
        Expanded(
          child: StreamBuilder<List<Product>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(child: Text('Error: ${snap.error}'));
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final products = snap.data!.where((p) {
                final matchesCategory =
                    _selected == 'All' || p.category == _selected;
                final matchesSearch =
                    _query.isEmpty || p.name.toLowerCase().contains(_query);
                return matchesCategory && matchesSearch;
              }).toList();

              if (products.isEmpty) {
                return const Center(
                  child: Text(
                    'No products found.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.muted,
                    ),
                  ),
                );
              }
              final n = products.length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Text(
                      '$n ${n == 1 ? 'product' : 'products'}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.muted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + bottomInset),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.66,
                      ),
                      itemCount: n,
                      itemBuilder: (_, i) => _ProductCard(product: products[i]),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  final Product product;
  const _ProductCard({required this.product});

  /// Maliit na tag sa photo, kapag may sinasabi lang na kapaki-pakinabang.
  Widget? _badge() {
    if (product.stock <= 0) {
      return const _StockBadge(text: 'Sold out', color: Color(0xFFD64545));
    }
    if (product.stock <= 5) {
      return _StockBadge(
        text: 'Only ${product.stock} left',
        color: const Color(0xFFE08A1E),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final badge = _badge();

    return Container(
      decoration: AppTheme.cardDecoration(20),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetailsScreen(product: product),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          color: AppTheme.softBlue,
                          child: Hero(
                            tag: 'product-${product.id}',
                            child: CachedNetworkImage(
                              imageUrl: product.imageUrl,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              placeholder: (_, _) => const Center(
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)),
                              errorWidget: (_, _, _) => const Center(
                                  child: Icon(Icons.image_not_supported)),
                            ),
                          ),
                        ),
                      ),
                      if (badge != null)
                        Positioned(left: 8, top: 8, child: badge),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '\u20B1${product.price.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  final String text;
  final Color color;
  const _StockBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}