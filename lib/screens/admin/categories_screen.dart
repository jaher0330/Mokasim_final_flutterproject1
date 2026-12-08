import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/product.dart';
import '../../services/category_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_app_bar.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _service = CategoryService();

  // Created once so the streams are not recreated on every rebuild.
  late final Stream<List<ProductCategory>> _categories = _service.categories();
  late final Stream<List<Product>> _products = ProductService().productsStream();

  @override
  void initState() {
    super.initState();
    // First time only: save the default categories so they can be managed.
    _service.seedDefaultsIfEmpty().catchError((_) {});
  }

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddCategoryDialog(),
    );
    if (name == null) return;
    try {
      final error = await _service.add(name);
      messenger.showSnackBar(
        SnackBar(content: Text(error ?? 'Category added')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not add the category: $e')),
      );
    }
  }

  Future<void> _delete(ProductCategory category) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete category?'),
        content: Text('"${category.name}" will be removed from the app.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final error = await _service.delete(category);
      messenger.showSnackBar(
        SnackBar(content: Text(error ?? 'Category deleted')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete the category: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(
        title: 'Categories',
        subtitle: 'Organize your catalog',
        actions: [
          HeaderActionButton(
            label: 'Add Category',
            icon: Icons.add_rounded,
            onPressed: _add,
          ),
        ],
      ),
      body: StreamBuilder<List<ProductCategory>>(
        stream: _categories,
        builder: (context, catSnap) {
          if (catSnap.hasError) {
            return Center(child: Text('Error: ${catSnap.error}'));
          }
          if (!catSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final categories = catSnap.data!;
          if (categories.isEmpty) {
            return const Center(child: Text('Setting up categories...'));
          }
          return StreamBuilder<List<Product>>(
            stream: _products,
            builder: (context, productSnap) {
              final products = productSnap.data ?? const <Product>[];
              return ListView.separated(
                padding: EdgeInsets.fromLTRB(
                    16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final c = categories[i];
                  final inCat =
                      products.where((p) => p.category == c.name).toList();
                  final count = inCat.length;
                  // Actual na photo ng unang product sa category.
                  final photo = inCat
                      .map((p) => p.imageUrl)
                      .firstWhere((u) => u.isNotEmpty, orElse: () => '');
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: AppTheme.cardDecoration(20),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 58,
                            height: 58,
                            alignment: Alignment.center,
                            color: AppTheme.softBlue,
                            child: photo.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: photo,
                                    width: 58,
                                    height: 58,
                                    fit: BoxFit.cover,
                                    alignment: Alignment.topCenter,
                                    errorWidget: (_, _, _) => _letter(c.name),
                                  )
                                : _letter(c.name),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.navy)),
                              const SizedBox(height: 2),
                              Text(
                                count == 1 ? '1 product' : '$count products',
                                style: const TextStyle(
                                    fontSize: 12.5, color: AppTheme.muted),
                              ),
                            ],
                          ),
                        ),
                        Tooltip(
                          message: 'Delete',
                          child: Material(
                            color: AppTheme.danger.withValues(alpha: 0.10),
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: () => _delete(c),
                              customBorder: const CircleBorder(),
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(Icons.delete_outline_rounded,
                                    size: 21, color: AppTheme.danger),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _letter(String name) => Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: AppTheme.navy,
        ),
      );
}

/// Dialog for typing a new category name. A StatefulWidget so the text
/// controller is disposed safely after the dialog closes.
class _AddCategoryDialog extends StatefulWidget {
  const _AddCategoryDialog();

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final value = _ctrl.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Please enter a category name');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add category'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 20,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: 'Category name',
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Add')),
      ],
    );
  }
}