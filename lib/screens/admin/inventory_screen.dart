import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/product.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_app_bar.dart';

/// A product with this many pieces left (or fewer) is shown as low on stock.
const _lowStockLimit = 5;

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  Future<void> _update(BuildContext context, Product p) async {
    final messenger = ScaffoldMessenger.of(context);
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _StockDialog(product: p),
    );
    if (value == null) return;

    try {
      await ProductService().updateStock(p.id, value);
      messenger.showSnackBar(
          SnackBar(content: Text('${p.name} stock updated to $value')));
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('Could not update the stock: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GradientAppBar(
        title: 'Inventory',
        subtitle: 'Track and update your stock',
      ),
      body: StreamBuilder<List<Product>>(
        stream: ProductService().productsStream(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final products = snap.data!;
          if (products.isEmpty) {
            return const Center(
              child: Text('No products yet.',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: AppTheme.muted)),
            );
          }
          return ListView.separated(
            padding: EdgeInsets.fromLTRB(
                16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final p = products[i];
              final out = p.stock <= 0;
              final low = !out && p.stock <= _lowStockLimit;
              final tone = out
                  ? AppTheme.danger
                  : low
                      ? const Color(0xFFE08A1E)
                      : const Color(0xFF2E9E5B);
              final label = out
                  ? 'Out of stock'
                  : low
                      ? 'Low stock: ${p.stock}'
                      : 'In stock: ${p.stock}';

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: AppTheme.cardDecoration(20),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 68,
                        height: 68,
                        color: AppTheme.softBlue,
                        child: CachedNetworkImage(
                          imageUrl: p.imageUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorWidget: (_, _, _) =>
                              const Icon(Icons.image_not_supported),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Buong lapad na ang pangalan; nasa ilalim ang stock at button.
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14.5,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.navy),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: tone.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(label,
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: tone)),
                              ),
                              const Spacer(),
                              ElevatedButton(
                                onPressed: () => _update(context, p),
                                style: ElevatedButton.styleFrom(
                                  // The app theme makes buttons full width, so override it here.
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                  textStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700),
                                ),
                                child: const Text('Update'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Dialog for typing a new stock number. A StatefulWidget so the text
/// controller is disposed safely after the dialog closes.
class _StockDialog extends StatefulWidget {
  final Product product;
  const _StockDialog({required this.product});

  @override
  State<_StockDialog> createState() => _StockDialogState();
}

class _StockDialogState extends State<_StockDialog> {
  late final _ctrl = TextEditingController(text: '${widget.product.stock}');
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final n = int.tryParse(_ctrl.text.trim());
    if (n == null || n < 0) {
      setState(() => _error = 'Enter a number, 0 or higher');
      return;
    }
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Update stock'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.product.name),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Stock quantity',
              errorText: _error,
            ),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}