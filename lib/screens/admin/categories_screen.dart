import 'package:flutter/material.dart';
import '../../models/product.dart';
import '../../services/category_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';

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
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Category'),
              onPressed: _add,
              style: ElevatedButton.styleFrom(
                // The app theme makes buttons full width, so override it here.
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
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
                padding: const EdgeInsets.all(16),
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final c = categories[i];
                  final count =
                      products.where((p) => p.category == c.name).length;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: AppTheme.softBlue,
                          child: Icon(Icons.category_outlined,
                              color: AppTheme.navy),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(
                                count == 1 ? '1 product' : '$count products',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.redAccent),
                          onPressed: () => _delete(c),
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