import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/product.dart';
import '../../services/category_service.dart';
import '../../services/cloudinary_service.dart';
import '../../services/product_service.dart';

class AddProductScreen extends StatefulWidget {
  /// If a product is passed, the screen works as "Edit Product".
  final Product? product;
  const AddProductScreen({super.key, this.product});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  static const _allSizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _colorsCtrl = TextEditingController();
  final _stockCtrl = TextEditingController(text: '0');

  // Categories come from Firestore (managed on the admin Categories screen).
  late final Stream<List<String>> _categoryNames = CategoryService().names();
  String? _category;
  final Set<String> _sizes = {};
  File? _image;
  bool _saving = false;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      _nameCtrl.text = p.name;
      _descCtrl.text = p.description;
      _priceCtrl.text =
          p.price == p.price.roundToDouble() ? '${p.price.toInt()}' : '${p.price}';
      _colorsCtrl.text = p.colors.join(', ');
      _category = p.category.isEmpty ? null : p.category;
      _sizes.addAll(p.sizes);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _colorsCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null) setState(() => _image = File(picked.path));
  }

  void _msg(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isEdit && _image == null) return _msg('Please select a product image');
    if (_sizes.isEmpty) return _msg('Please select at least one size');

    setState(() => _saving = true);
    try {
      var url = widget.product?.imageUrl ?? '';
      if (_image != null) {
        final uploaded = await CloudinaryService.uploadImage(_image!);
        if (uploaded == null) {
          _msg('Image upload failed. Please check your Cloudinary settings.');
          return;
        }
        url = uploaded;
      }

      final colors = _colorsCtrl.text
          .split(',')
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .toList();

      final product = Product(
        id: widget.product?.id ?? '',
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        price: double.parse(_priceCtrl.text.trim()),
        category: _category!,
        sizes: _allSizes.where(_sizes.contains).toList(),
        colors: colors,
        imageUrl: url,
        // Editing never changes stock (the Inventory screen does that).
        stock: _isEdit ? widget.product!.stock : int.parse(_stockCtrl.text.trim()),
      );

      if (_isEdit) {
        await ProductService().updateProduct(product);
      } else {
        await ProductService().addProduct(product);
      }

      if (!mounted) return;
      _msg(_isEdit ? 'Product updated successfully!' : 'Product added successfully!');
      Navigator.pop(context);
    } catch (e) {
      _msg('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _imageBox() {
    final existing = widget.product?.imageUrl ?? '';
    if (_image != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(_image!, fit: BoxFit.cover, width: double.infinity),
      );
    }
    if (existing.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          existing,
          fit: BoxFit.cover,
          width: double.infinity,
          errorBuilder: (_, _, _) =>
              const Center(child: Icon(Icons.image_not_supported, size: 40)),
        ),
      );
    }
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo, size: 40),
        SizedBox(height: 8),
        Text('Tap to select an image'),
      ],
    );
  }

  Widget _categoryField() {
    return StreamBuilder<List<String>>(
      stream: _categoryNames,
      builder: (context, snap) {
        final names = List<String>.from(snap.data ?? CategoryService.defaults);
        // Keep the product's current category selectable even if it was
        // removed from the category list.
        if (_category != null && !names.contains(_category)) {
          names.add(_category!);
        }
        return DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(
              labelText: 'Category', border: OutlineInputBorder()),
          items: names
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          validator: (v) => v == null ? 'Please select a category' : null,
          onChanged: (v) => setState(() => _category = v),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Product' : 'Add Product')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 200,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _imageBox(),
                ),
              ),
              if (_isEdit)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Tap the image to change it',
                      style: TextStyle(fontSize: 12)),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'Product Name', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter the product name'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Description', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a description'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Price (₱)', border: OutlineInputBorder()),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Please enter a valid price';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _categoryField(),
              if (!_isEdit) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _stockCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Initial Stock',
                    helperText: 'You can change this later in Inventory',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => int.tryParse((v ?? '').trim()) == null
                      ? 'Please enter the stock (0 or more)'
                      : null,
                ),
              ],
              const SizedBox(height: 16),
              const Text('Available Sizes'),
              Wrap(
                spacing: 8,
                children: _allSizes
                    .map((s) => FilterChip(
                          label: Text(s),
                          selected: _sizes.contains(s),
                          onSelected: (sel) => setState(() {
                            sel ? _sizes.add(s) : _sizes.remove(s);
                          }),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _colorsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Colors (comma-separated)',
                  hintText: 'Black, White, Navy',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter at least one color'
                    : null,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_isEdit ? 'Save Changes' : 'Save Product'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}