import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/page_header.dart';

/// Simpleng data na kailangan ng UI. I-map mo lang ang category model mo dito.
class CategoryItem {
  final String name;
  final int count;
  final String? imageUrl;
  const CategoryItem({
    required this.name,
    required this.count,
    this.imageUrl,
  });
}

class CategoriesView extends StatelessWidget {
  final List<CategoryItem> categories;
  final int totalProducts;
  final ValueChanged<CategoryItem> onCategoryTap;
  final VoidCallback onShopAll;

  const CategoriesView({
    super.key,
    required this.categories,
    required this.totalProducts,
    required this.onCategoryTap,
    required this.onShopAll,
  });

  // (background ng tile/chip, kulay ng icon/text)
  static const _palette = <(Color, Color)>[
    (Color(0xFFE6ECFA), Color(0xFF3F5FD0)),
    (Color(0xFFEBE5FA), Color(0xFF7C5CE0)),
    (Color(0xFFDDF0EE), Color(0xFF1E8E7E)),
    (Color(0xFFFDEBDD), Color(0xFFF08A24)),
    (Color(0xFFFBE5E5), Color(0xFFE57373)),
    (Color(0xFFE3F4EA), Color(0xFF2E9E5B)),
  ];

  static IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('shirt')) return Icons.checkroom_outlined;
    if (n.contains('pant')) return Icons.straighten_rounded;
    if (n.contains('dress')) return Icons.woman_rounded;
    if (n.contains('hood')) return Icons.dry_cleaning_outlined;
    if (n.contains('shoe')) return Icons.directions_walk_rounded;
    if (n.contains('access')) return Icons.watch_outlined;
    return Icons.category_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final n = categories.length;
    return Scaffold(
      body: Column(
        children: [
          PageHeader(
            title: 'Categories',
            icon: Icons.grid_view_rounded,
            subtitle: '$n ${n == 1 ? 'category' : 'categories'} • '
                '$totalProducts products',
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                    child: _AllProductsBanner(
                      total: totalProducts,
                      onTap: onShopAll,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.95,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) {
                        final c = categories[i];
                        final colors = _palette[i % _palette.length];
                        return _CategoryCard(
                          item: c,
                          icon: _iconFor(c.name),
                          tint: colors.$1,
                          color: colors.$2,
                          onTap: () => onCategoryTap(c),
                        );
                      },
                      childCount: categories.length,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AllProductsBanner extends StatelessWidget {
  final int total;
  final VoidCallback onTap;
  const _AllProductsBanner({required this.total, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppTheme.headerGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(Icons.apps_rounded,
                      color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'All Products',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$total items to explore',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.white,
                  shape: const StadiumBorder(),
                  child: InkWell(
                    onTap: onTap,
                    customBorder: const StadiumBorder(),
                    child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Shop All',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navy,
                              )),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded,
                              size: 18, color: AppTheme.navy),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final CategoryItem item;
  final IconData icon;
  final Color tint;
  final Color color;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.item,
    required this.icon,
    required this.tint,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = item.imageUrl != null && item.imageUrl!.isNotEmpty;
    return Container(
      decoration: AppTheme.cardDecoration(24),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(icon, color: color, size: 28),
                    ),
                    if (hasImage)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CachedNetworkImage(
                          imageUrl: item.imageUrl!,
                          width: 62,
                          height: 62,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            width: 62,
                            height: 62,
                            color: AppTheme.softBlue,
                          ),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${item.count} ${item.count == 1 ? 'item' : 'items'}',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: AppTheme.softBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.chevron_right_rounded,
                          size: 20, color: AppTheme.navy),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}