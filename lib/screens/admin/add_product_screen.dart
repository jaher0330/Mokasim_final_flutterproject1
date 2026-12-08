import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/product.dart';
import '../../services/category_service.dart';
import '../../services/cloudinary_service.dart';
import '../../services/product_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_app_bar.dart';

const _bg = Color(0xFFF7F7FF);
const _field = Color(0xFFF4F5FC);
const _chipBg = Color(0xFFE9EAF8);
const _muted = Color(0xFF4A5170);
const _accent = Color(0xFF7C5CE0);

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

  // ---------- Styling helpers ----------

  InputDecoration _dec(String label,
      {String? hint, String? helper}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: c == Colors.transparent
              ? BorderSide.none
              : BorderSide(color: c, width: w),
        );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      filled: true,
      fillColor: _field,
      labelStyle: const TextStyle(color: _muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(_accent, 1.5),
      errorBorder: border(const Color(0xFFD64545)),
      focusedErrorBorder: border(const Color(0xFFD64545), 1.5),
    );
  }

  Widget _card({
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navy)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  // ---------- Parts ----------

  Widget _imageBox() {
    final existing = widget.product?.imageUrl ?? '';
    Widget? photo;
    if (_image != null) {
      photo = Image.file(_image!, fit: BoxFit.cover, width: double.infinity);
    } else if (existing.isNotEmpty) {
      photo = Image.network(
        existing,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (_, _, _) =>
            const Center(child: Icon(Icons.image_not_supported, size: 40)),
      );
    }

    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        height: 220,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _field,
          borderRadius: BorderRadius.circular(18),
          border: photo == null
              ? Border.all(color: _accent.withValues(alpha: 0.35), width: 1.5)
              : null,
        ),
        child: photo == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add_a_photo_outlined,
                        size: 30, color: _accent),
                  ),
                  const SizedBox(height: 12),
                  const Text('Tap to select an image',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: AppTheme.navy)),
                  const SizedBox(height: 2),
                  const Text('JPG or PNG from your gallery',
                      style: TextStyle(fontSize: 12, color: _muted)),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  photo,
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Change photo',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navy)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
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
          decoration: _dec('Category'),
          borderRadius: BorderRadius.circular(16),
          items: names
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          validator: (v) => v == null ? 'Please select a category' : null,
          onChanged: (v) => setState(() => _category = v),
        );
      },
    );
  }

  Widget _sizeChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _allSizes.map((s) {
        final selected = _sizes.contains(s);
        return FilterChip(
          label: Text(s),
          selected: selected,
          showCheckmark: false,
          backgroundColor: _chipBg,
          selectedColor: AppTheme.navy,
          side: BorderSide.none,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.navy,
          ),
          onSelected: (sel) => setState(() {
            sel ? _sizes.add(s) : _sizes.remove(s);
          }),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: _bg,
        appBar: GradientAppBar(
          title: _isEdit ? 'Edit Product' : 'Add Product',
          subtitle: _isEdit
              ? 'Update the details of this product'
              : 'Fill in the details of the new product',
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            children: [
              _card(
                title: 'Product Photo',
                child: _imageBox(),
              ),
              const SizedBox(height: 16),
              _card(
                title: 'Product Details',
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration:
                          _dec('Product Name'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Please enter the product name'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: _dec('Description'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Please enter a description'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _dec('Price (₱)'),
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        if (n == null || n <= 0) {
                          return 'Please enter a valid price';
                        }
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
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: _dec(
                          'Initial Stock',
                          helper: 'You can change this later in Inventory',
                        ),
                        validator: (v) => int.tryParse((v ?? '').trim()) == null
                            ? 'Please enter the stock (0 or more)'
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _card(
                title: 'Sizes and Colors',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Available Sizes',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _muted)),
                    const SizedBox(height: 8),
                    _sizeChips(),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _colorsCtrl,
                      decoration: _dec(
                        'Colors (comma-separated)',
                        hint: 'Black, White, Navy',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Please enter at least one color'
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.navy,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppTheme.navy.withValues(alpha: 0.5),
                elevation: 0,
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
                textStyle:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              child: _saving
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(_isEdit ? 'Save Changes' : 'Save Product'),
            ),
          ),
        ),
      ),
    );
  }
}