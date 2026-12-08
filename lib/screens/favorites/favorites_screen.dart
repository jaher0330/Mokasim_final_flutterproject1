import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/product.dart';
import '../../services/favorites_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/page_header.dart';
import '../home/product_details_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  // Created once so the streams are not recreated on every rebuild.
  late final Stream<Set<String>> _ids = FavoritesService().favoriteIds();
  late final Stream<List<Product>> _products = ProductService().productsStream();

  Widget _page(Widget body, {String? subtitle}) {
    return Scaffold(
      body: Column(
        children: [
          PageHeader(
            title: 'My Favorites',
            subtitle: subtitle ?? 'Your saved styles',
            icon: Icons.favorite_rounded,
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Set<String>>(
      stream: _ids,
      builder: (context, idSnap) {
        return StreamBuilder<List<Product>>(
          stream: _products,
          builder: (context, productSnap) {
            if (idSnap.hasError || productSnap.hasError) {
              return _page(
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load your favorites.\n'
                      '${idSnap.error ?? productSnap.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }
            if (!idSnap.hasData || !productSnap.hasData) {
              return _page(const Center(child: CircularProgressIndicator()));
            }
            final favorites = productSnap.data!
                .where((p) => idSnap.data!.contains(p.id))
                .toList();
            if (favorites.isEmpty) {
              return _page(const _EmptyFavorites(),
                  subtitle: 'Nothing saved yet');
            }
            final n = favorites.length;
            return _page(
              GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.68,
                ),
                itemCount: n,
                itemBuilder: (_, i) => _FavoriteCard(product: favorites[i]),
              ),
              subtitle: '$n saved ${n == 1 ? 'item' : 'items'}',
            );
          },
        );
      },
    );
  }
}

class _EmptyFavorites extends StatelessWidget {
  const _EmptyFavorites();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 48,
              backgroundColor: AppTheme.softBlue,
              child: Icon(Icons.favorite_border_rounded,
                  size: 44, color: AppTheme.navy),
            ),
            SizedBox(height: 18),
            Text('No favorites yet',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy)),
            SizedBox(height: 6),
            Text(
              'Tap the heart on a product\nto save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  final Product product;
  const _FavoriteCard({required this.product});

  Future<void> _remove(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FavoritesService().setFavorite(product.id, false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Removed from favorites')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not remove it: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: AppTheme.softBlue),
                    CachedNetworkImage(
                      imageUrl: product.imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const Center(
                          child: CircularProgressIndicator(strokeWidth: 2)),
                      errorWidget: (_, _, _) => const Center(
                          child: Icon(Icons.image_not_supported)),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: InkWell(
                        onTap: () => _remove(context),
                        customBorder: const CircleBorder(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: AppTheme.softShadow,
                          ),
                          child: const Icon(Icons.favorite,
                              size: 18, color: AppTheme.danger),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.navy,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            peso(product.price),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: AppTheme.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(
                        color: AppTheme.navy,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_forward_rounded,
                          size: 16, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}