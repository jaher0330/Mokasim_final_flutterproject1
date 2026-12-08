import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/app_user.dart';
import '../../models/product.dart';
import '../../providers/cart_provider.dart';
import '../../services/auth_service.dart';
import '../../services/category_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/order_ui.dart';
import '../../widgets/page_header.dart';
import '../admin/admin_dashboard_screen.dart';
import '../cart/cart_screen.dart';
import '../delivery/delivery_home_screen.dart';
import '../favorites/favorites_screen.dart';
import '../orders/order_history_screen.dart';
import '../profile/profile_screen.dart';
import 'catalog_view.dart';
import 'product_details_screen.dart';

const _pageBg = Color(0xFFF7F7FF);
const _lavender = Color(0xFFE9E8FA);
const _purple = Color(0xFF7B5CD6);
const _muted = Color(0xFF4A5170);
const _orange = Color(0xFFE08A1E);
const _red = Color(0xFFD64545);

/// The "Get 10% OFF" banner is only a design for now (no discount logic yet),
/// so it is hidden. Set this to true to show it.
const _showPromoBanner = false;

/// Each category card gets its own soft color.
const _tileColors = <Color>[
  Color(0xFF4A6FD8),
  Color(0xFF7B5CD6),
  Color(0xFF14877D),
  Color(0xFFF08A24),
  Color(0xFFD64545),
  Color(0xFF2E9E5B),
];

class HomeScreen extends StatelessWidget {
  final String uid;
  const HomeScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: auth.userDocStream(uid),
      builder: (context, snap) {
        if (snap.hasError) {
          return _problem(auth, 'Unable to load your account.\n${snap.error}');
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (!snap.hasData || !snap.data!.exists) {
          return _problem(auth,
              'This account has no profile. Please log out and register again.');
        }

        final user = AppUser.fromMap(uid, snap.data!.data()!);
        // Admins get their own dashboard instead of the customer home.
        if (user.isAdmin) return const AdminDashboardScreen();
        // Delivery staff only see their assigned deliveries.
        if (user.isDelivery) return DeliveryHomeScreen(user: user);
        return _CustomerShell(user: user, auth: auth);
      },
    );
  }

  Widget _problem(AuthService auth, String message) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: auth.logout,
                child: const Text('Logout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Customer app shell: five tabs with a bottom navigation bar.
class _CustomerShell extends StatefulWidget {
  final AppUser user;
  final AuthService auth;
  const _CustomerShell({required this.user, required this.auth});

  @override
  State<_CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<_CustomerShell> {
  int _index = 0;

  /// Tabs are only built the first time they are opened.
  final Set<int> _visited = {0};

  void _select(int i) {
    setState(() {
      _index = i;
      _visited.add(i);
    });
  }

  Widget _page(int i) {
    switch (i) {
      case 0:
        return _HomeDashboard(onMoreCategories: () => _select(1));
      case 1:
        return const _CategoriesTab();
      case 2:
        return const FavoritesScreen();
      case 3:
        return const CartScreen();
      default:
        return const ProfileScreen();
    }
  }

  PreferredSizeWidget _homeAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle.light,
      scrolledUnderElevation: 0,
      elevation: 0,
      toolbarHeight: 66,
      centerTitle: false,
      titleSpacing: 4,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      // Navy -> purple gradient, kapareho ng ibang tab.
      flexibleSpace: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppTheme.headerGradient),
            ),
          ),
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 70,
            bottom: -60,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
        ],
      ),
      title: const FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.checkroom, color: Colors.white, size: 34),
            SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'StyleNest',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                Text(
                  'Find Your Style. Feel at Home.',
                  style: TextStyle(color: Colors.white70, fontSize: 9.5),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        Consumer<CartProvider>(
          builder: (_, cart, _) => IconButton(
            tooltip: 'Cart',
            visualDensity: VisualDensity.compact,
            icon: Badge(
              isLabelVisible: cart.itemCount > 0,
              label: Text('${cart.itemCount}'),
              child: const Icon(Icons.shopping_cart_outlined,
                  color: Colors.white, size: 26),
            ),
            onPressed: () => _select(3),
          ),
        ),
        IconButton(
          tooltip: 'Wishlist',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.favorite_border_rounded,
              color: Colors.white, size: 26),
          onPressed: () => _select(2),
        ),
        IconButton(
          tooltip: 'My Orders',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.receipt_long_outlined,
              color: Colors.white, size: 26),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
          ),
        ),
        const SizedBox(width: 4),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(72),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: _HomeSearchField(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back on another tab returns to Home first instead of closing the app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        backgroundColor: _pageBg,
        // Other tabs have their own app bar.
        appBar: _index == 0 ? _homeAppBar() : null,
        drawer: _index == 0 ? _drawer() : null,
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < 5; i++)
              _visited.contains(i) ? _page(i) : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: Consumer<CartProvider>(
          builder: (_, cart, _) => AppBottomNav(
            currentIndex: _index,
            cartCount: cart.itemCount,
            onTap: _select,
          ),
        ),
      ),
    );
  }

  /// Side menu opened by the hamburger (three lines) button in the app bar.
  Widget _drawer() {
    final user = widget.user;

    void openScreen(Widget screen) {
      Navigator.pop(context); // close the drawer first
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    }

    void openTab(int i) {
      Navigator.pop(context);
      _select(i);
    }

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            margin: EdgeInsets.zero,
            decoration: const BoxDecoration(gradient: AppTheme.headerGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.checkroom, color: Colors.white, size: 36),
                const SizedBox(height: 10),
                Text(
                  user.name.isEmpty ? 'StyleNest' : user.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (user.email.isNotEmpty)
                  Text(
                    user.email,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('My Profile'),
            onTap: () => openTab(4),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('My Orders'),
            onTap: () => openScreen(const OrderHistoryScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: const Text('My Favorites'),
            onTap: () => openTab(2),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Logout'),
            onTap: () {
              Navigator.pop(context);
              widget.auth.logout();
            },
          ),
        ],
      ),
    );
  }
}

/// Read-only na search bar sa app bar: pagpindot, bubukas ang catalog.
class _HomeSearchField extends StatelessWidget {
  const _HomeSearchField();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: TextField(
        readOnly: true,
        onTap: () => _openCatalog(context),
        decoration: InputDecoration(
          hintText: 'Search for clothes...',
          hintStyle: TextStyle(color: Colors.grey.shade500),
          prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.navy),
          suffixIcon: IconButton(
            tooltip: 'Filter',
            icon: const Icon(Icons.tune_rounded, color: AppTheme.navy),
            onPressed: () => _openCatalog(context),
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
}

/// Opens the full catalog, optionally pre-filtered by category.
void _openCatalog(BuildContext context, [String category = 'All']) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => _CatalogPage(category: category)),
  );
}

class _CatalogPage extends StatelessWidget {
  final String category;
  const _CatalogPage({required this.category});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Gradient header na may back button, kapareho ng Home at ibang tab.
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 68,
        centerTitle: false,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        flexibleSpace: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppTheme.headerGradient),
              ),
            ),
            Positioned(
              right: -40,
              top: -50,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
          ],
        ),
        title: Text(
          category == 'All' ? 'All Products' : category,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: CatalogView(initialCategory: category),
    );
  }
}

// ---------- Categories tab ----------

/// One category with how many products it has and a sample photo.
class _CatInfo {
  final String name;
  final int count;
  final String imageUrl;
  const _CatInfo(this.name, this.count, this.imageUrl);
}

class _CategoriesTab extends StatefulWidget {
  const _CategoriesTab();

  @override
  State<_CategoriesTab> createState() => _CategoriesTabState();
}

class _CategoriesTabState extends State<_CategoriesTab> {
  late final Stream<List<String>> _names = CategoryService().names();
  late final Stream<List<Product>> _products =
      ProductService().productsStream();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: StreamBuilder<List<String>>(
        stream: _names,
        builder: (context, catSnap) {
          final names = catSnap.data ?? CategoryService.defaults;
          return StreamBuilder<List<Product>>(
            stream: _products,
            builder: (context, prodSnap) {
              final products = prodSnap.data ?? const <Product>[];
              final cats = <_CatInfo>[
                for (final n in names)
                  () {
                    final inCat =
                        products.where((p) => p.category == n).toList();
                    final photo = inCat
                        .map((p) => p.imageUrl)
                        .firstWhere((u) => u.isNotEmpty, orElse: () => '');
                    return _CatInfo(n, inCat.length, photo);
                  }(),
              ];
              return _body(cats, products.length);
            },
          );
        },
      ),
    );
  }

  Widget _body(List<_CatInfo> cats, int total) {
    final summary =
        '${cats.length} ${cats.length == 1 ? 'category' : 'categories'}'
        '  \u2022  $total ${total == 1 ? 'product' : 'products'}';

    return Column(
      children: [
        // Gradient header na pareho ng Cart, Favorites, at Profile.
        PageHeader(
          title: 'Categories',
          subtitle: summary,
          icon: Icons.grid_view_rounded,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            children: [
              FadeSlideIn(
                index: 0,
                child: _AllProductsCard(
                  count: total,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _openCatalog(context);
                  },
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent: 176,
                ),
                itemCount: cats.length,
                itemBuilder: (_, i) => FadeSlideIn(
                  key: ValueKey(cats[i].name),
                  index: i + 1,
                  child: _CategoryTile(
                    info: cats[i],
                    color: _tileColors[i % _tileColors.length],
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _openCatalog(context, cats[i].name);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Wide card sa taas na nagbubukas ng buong catalog (navy -> purple na).
class _AllProductsCard extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _AllProductsCard({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: const BoxDecoration(gradient: AppTheme.headerGradient),
            child: InkWell(
              onTap: onTap,
              child: Stack(
                children: [
                  Positioned(
                    right: -26,
                    top: -30,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 26,
                    bottom: -34,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: const Icon(Icons.apps_rounded,
                              color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'All Products',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$count ${count == 1 ? 'item' : 'items'} to explore',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Shop All',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.navy,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(Icons.arrow_forward_rounded,
                                  size: 15, color: AppTheme.navy),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final _CatInfo info;
  final Color color;
  final VoidCallback onTap;
  const _CategoryTile({
    required this.info,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    final empty = info.count == 0;
    final pillColor = empty ? Colors.grey.shade600 : color;
    final hasImage = info.imageUrl.isNotEmpty;
    final initial = info.name.isEmpty ? '?' : info.name[0].toUpperCase();

    return Container(
      decoration: AppTheme.cardDecoration(22),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Maliit na actual na photo ng product (walang icon na).
                Align(
                  alignment: Alignment.centerLeft,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      color: color.withValues(alpha: empty ? 0.08 : 0.12),
                      child: hasImage
                          ? CachedNetworkImage(
                              imageUrl: info.imageUrl,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              placeholder: (_, _) => const SizedBox.shrink(),
                              errorWidget: (_, _, _) => Text(
                                initial,
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: color,
                                ),
                              ),
                            )
                          // Wala pang product: simpleng letra lang.
                          : Text(
                              initial,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: color.withValues(alpha: 0.6),
                              ),
                            ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: empty
                            ? AppTheme.navy.withValues(alpha: 0.6)
                            : AppTheme.navy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: pillColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            empty
                                ? 'No items yet'
                                : '${info.count} ${info.count == 1 ? 'item' : 'items'}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: pillColor,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: AppTheme.softBlue,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.chevron_right_rounded,
                              color: AppTheme.navy, size: 20),
                        ),
                      ],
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

// ---------- Home tab ----------

class _HomeDashboard extends StatefulWidget {
  /// Opens the Categories tab (the "More" circle).
  final VoidCallback onMoreCategories;
  const _HomeDashboard({required this.onMoreCategories});

  @override
  State<_HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<_HomeDashboard> {
  // Category names come from Firestore (managed by the admin).
  late final Stream<List<String>> _categoryNames = CategoryService().names();

  // Created once so the stream is not recreated on every rebuild.
  late final Stream<List<Product>> _stream = ProductService().productsStream();
  late final Stream<List<Product>> _bannerStream =
      ProductService().productsStream();
  late final Stream<List<Product>> _photoStream =
      ProductService().productsStream();

  /// How many products are shown under "Featured Products".
  static const _featuredLimit = 12;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_pageBg, Color(0xFFEEF0FF)],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          _banner(context),
          const SizedBox(height: 20),
          _categoryRow(context),
          const SizedBox(height: 22),
          Row(
            children: [
              const Text('\u{1F525}', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Featured Products',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _openCatalog(context),
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    'See All \u2192',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _purple,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _featured(),
          if (_showPromoBanner) ...[
            const SizedBox(height: 18),
            _PromoBanner(onClaim: () => _openCatalog(context)),
          ],
        ],
      ),
    );
  }

  Widget _banner(BuildContext context) {
    return StreamBuilder<List<Product>>(
      stream: _bannerStream,
      builder: (context, snap) {
        // The newest products that have a photo are shown in the banner.
        final featured = (snap.data ?? const <Product>[])
            .where((p) => p.imageUrl.isNotEmpty)
            .take(4)
            .toList();
        return _HeroBanner(
          products: featured,
          onShopNow: () => _openCatalog(context),
        );
      },
    );
  }

  Widget _categoryRow(BuildContext context) {
    return StreamBuilder<List<String>>(
      stream: _categoryNames,
      builder: (context, snap) {
        final all = snap.data ?? CategoryService.defaults;
        final shown = all.take(5).toList();
        return StreamBuilder<List<Product>>(
          stream: _photoStream,
          builder: (context, prodSnap) {
            final products = prodSnap.data ?? const <Product>[];
            // Unang product na may photo sa category na iyon.
            String photoOf(String name) => products
                .where((p) => p.category == name && p.imageUrl.isNotEmpty)
                .map((p) => p.imageUrl)
                .firstWhere((_) => true, orElse: () => '');
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final name in shown)
                  Expanded(
                    child: _CategoryCircle(
                      label: name,
                      imageUrl: photoOf(name),
                      fallback:
                          name.isEmpty ? '?' : name[0].toUpperCase(),
                      onTap: () => _openCatalog(context, name),
                    ),
                  ),
                Expanded(
                  child: _CategoryCircle(
                    label: 'More',
                    icon: Icons.apps_rounded,
                    onTap: widget.onMoreCategories,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _featured() {
    return StreamBuilder<List<Product>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Error: ${snap.error}'),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        // Newest products first (the stream is ordered by createdAt).
        final products = snap.data!.take(_featuredLimit).toList();
        if (products.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: Text('No products yet.')),
          );
        }
        // Part of the page scroll, so the products continue downward.
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 10),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            childAspectRatio: 0.6,
          ),
          itemCount: products.length,
          itemBuilder: (_, i) => _FeaturedCard(product: products[i]),
        );
      },
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  final String label;

  /// Actual na photo ng product. Kapag wala, [fallback] ang ipapakita.
  final String? imageUrl;

  /// Letra na lalabas kapag walang photo.
  final String fallback;

  /// Icon na ipapakita imbes na photo (ginagamit lang ng "More").
  final IconData? icon;
  final VoidCallback onTap;
  const _CategoryCircle({
    required this.label,
    required this.onTap,
    this.fallback = '',
    this.imageUrl,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.navy.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipOval(
                child: Container(
                  color: _lavender,
                  alignment: Alignment.center,
                  child: icon != null
                      ? Icon(icon, color: AppTheme.navy, size: 27)
                      : hasImage
                      ? CachedNetworkImage(
                          imageUrl: imageUrl!,
                          width: 55,
                          height: 55,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          placeholder: (_, _) => const SizedBox.shrink(),
                          errorWidget: (_, _, _) => _fallbackText(),
                        )
                      : _fallbackText(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackText() => Text(
        fallback,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AppTheme.navy,
        ),
      );
}

class _FeaturedCard extends StatelessWidget {
  final Product product;
  const _FeaturedCard({required this.product});

  /// A small tag on the photo, only when it says something useful.
  Widget? _badge() {
    if (product.stock <= 0) {
      return const _TagBadge(text: 'Sold out', color: _red);
    }
    if (product.stock <= 5) {
      return _TagBadge(text: 'Only ${product.stock} left', color: _orange);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailsScreen(product: product),
          ),
        );

    final badge = _badge();

    return Container(
      decoration: AppTheme.cardDecoration(20),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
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
                          color: _lavender,
                          child: Hero(
                            tag: 'product-${product.id}',
                            child: CachedNetworkImage(
                              imageUrl: product.imageUrl,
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
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.navy,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '\u20B1${product.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accent,
                        ),
                      ),
                    ),
                    // Opens details so the customer can pick a size first.
                    Material(
                      color: AppTheme.navy,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: open,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(Icons.shopping_cart_outlined,
                              color: Colors.white, size: 20),
                        ),
                      ),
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

class _TagBadge extends StatelessWidget {
  final String text;
  final Color color;
  const _TagBadge({required this.text, required this.color});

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

/// "Get 10% OFF" strip (design only, hidden by [_showPromoBanner]).
class _PromoBanner extends StatelessWidget {
  final VoidCallback onClaim;
  const _PromoBanner({required this.onClaim});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE6E4FA), Color(0xFFD7D4F4)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.card_giftcard_rounded,
                color: AppTheme.navy, size: 30),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Get 10% OFF',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
                Text(
                  'on your first order!',
                  style: TextStyle(fontSize: 12.5, color: _muted),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onClaim,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 42),
              backgroundColor: AppTheme.navy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
              textStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            child: const Text('Claim Now \u2192'),
          ),
        ],
      ),
    );
  }
}

/// Photo banner that slides through the newest products.
class _HeroBanner extends StatefulWidget {
  final List<Product> products;
  final VoidCallback onShopNow;
  const _HeroBanner({required this.products, required this.onShopNow});

  @override
  State<_HeroBanner> createState() => _HeroBannerState();
}

class _HeroBannerState extends State<_HeroBanner> {
  static const _height = 240.0;
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  /// Moves to the next photo every few seconds (only when there are several).
  void _startTimer() {
    _timer?.cancel();
    if (widget.products.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients || widget.products.length < 2) return;
      final next = (_page + 1) % widget.products.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void didUpdateWidget(covariant _HeroBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.products.length != widget.products.length) _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Widget _shopButton() {
    return ElevatedButton(
      onPressed: widget.onShopNow,
      style: ElevatedButton.styleFrom(
        // The app theme makes buttons full width, so override it here.
        minimumSize: const Size(0, 42),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.navy,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Shop Now'),
          SizedBox(width: 8),
          Icon(Icons.arrow_forward_rounded, size: 18),
        ],
      ),
    );
  }

  /// "New Season / New Style" with an italic purple "Style".
  Widget _copy() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: _lavender,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'New Season',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.navy,
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text.rich(
          TextSpan(
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              height: 1.12,
              fontWeight: FontWeight.w800,
            ),
            children: [
              TextSpan(text: 'New Season\nNew '),
              TextSpan(
                text: 'Style',
                style: TextStyle(
                  color: Color(0xFFB794F4),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Elevate your look with\nStyleNest.',
          style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.3),
        ),
        const SizedBox(height: 12),
        _shopButton(),
      ],
    );
  }

  /// Shrinks the text block when needed, so it can never overflow the banner
  /// (big phone font sizes, small screens, and so on).
  Widget _fittedCopy() {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: _copy(),
    );
  }

  /// Shown while there are no products with a photo yet.
  Widget _fallback() {
    return Container(
      decoration: const BoxDecoration(gradient: AppTheme.headerGradient),
      child: Stack(
        children: [
          const Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.checkroom, size: 110, color: Colors.white24),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 120, 38),
              child: _fittedCopy(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slide(Product p) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: p.imageUrl,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          placeholder: (_, _) => const ColoredBox(color: AppTheme.navy),
          errorWidget: (_, _, _) => const ColoredBox(color: AppTheme.navy),
        ),
        // Dark fade on the left keeps the text easy to read over any photo.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xF21B2A4A), Color(0xB34A3FA0), Color(0x007C5CE0)],
              stops: [0.0, 0.5, 0.85],
            ),
          ),
        ),
        Padding(
          // Extra space at the bottom keeps the dots clear of the button.
          padding: const EdgeInsets.fromLTRB(20, 16, 120, 38),
          child: _fittedCopy(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.products.length;
    final page = _page < n ? _page : 0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: SizedBox(
          height: _height,
          child: n == 0
              ? _fallback()
              : Stack(
                  children: [
                    PageView.builder(
                      controller: _controller,
                      itemCount: n,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => _slide(widget.products[i]),
                    ),
                    if (n > 1)
                      Positioned(
                        left: 20,
                        bottom: 14,
                        child: Row(
                          children: [
                            for (var i = 0; i < n; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                margin: const EdgeInsets.only(right: 5),
                                width: i == page ? 20 : 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: i == page
                                      ? Colors.white
                                      : Colors.white54,
                                  borderRadius: BorderRadius.circular(4),
                                ),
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