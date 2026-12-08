import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../models/order_model.dart';
import '../../providers/cart_provider.dart';
import '../../services/cloudinary_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/store_config.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _cod = 'Cash on Delivery';
  static const _gcash = 'GCash';

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  String _payment = _cod;
  File? _receipt; // screenshot of the GCash payment
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  /// Pre-fills the form with the saved profile details.
  Future<void> _loadProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final m = snap.data();
      if (m != null && mounted) {
        _nameCtrl.text = m['name'] ?? '';
        _phoneCtrl.text = m['contactNumber'] ?? '';
        _addressCtrl.text = m['address'] ?? '';
      }
    } catch (_) {}
  }

  void _msg(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pickReceipt() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked != null) setState(() => _receipt = File(picked.path));
    } catch (e) {
      if (mounted) _msg('Could not open the gallery: $e');
    }
  }

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final cart = context.read<CartProvider>();
    if (cart.isEmpty) {
      _msg('Your cart is empty');
      return;
    }

    final isGcash = _payment == _gcash;
    if (isGcash && _receipt == null) {
      _msg('Please upload a screenshot of your GCash receipt');
      return;
    }

    setState(() => _placing = true);
    try {
      // GCash: upload the receipt first, so the admin can verify the payment.
      var receiptUrl = '';
      if (isGcash) {
        final uploaded = await CloudinaryService.uploadImage(_receipt!);
        if (uploaded == null) {
          _msg('Receipt upload failed. Check your internet and try again.');
          return;
        }
        receiptUrl = uploaded;
      }

      final orderId = await OrderService().placeOrder(
        userId: user.uid,
        items: List.of(cart.items),
        subtotal: cart.subtotal,
        fullName: _nameCtrl.text.trim(),
        contactNumber: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        paymentMethod: _payment,
        gcashReference: isGcash ? _refCtrl.text.trim() : '',
        paymentProofUrl: receiptUrl,
      );
      await cart.clear();
      if (!mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
          title: const Text('Order placed!'),
          content: Text(
              'Your order ${AppOrder.numberFor(orderId)} has been placed. '
              '${isGcash ? 'The store will verify your GCash payment first. ' : ''}'
              'You can track it in My Orders.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) _msg('Could not place the order: $e');
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  /// Instructions and proof upload, shown only when GCash is selected.
  Widget _gcashSection(double total) {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('How to pay with GCash',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('1. Open GCash and send \u20B1${total.toStringAsFixed(2)} to:'),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(StoreConfig.gcashName,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(StoreConfig.gcashNumber),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copy number',
                  icon: const Icon(Icons.copy, size: 20),
                  onPressed: () {
                    Clipboard.setData(
                        const ClipboardData(text: StoreConfig.gcashNumber));
                    _msg('GCash number copied');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text('2. Enter the reference number from your GCash receipt:'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _refCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Reference Number',
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
            validator: (v) {
              final ref = (v ?? '').trim();
              if (!RegExp(r'^[A-Za-z0-9 ]{6,}$').hasMatch(ref)) {
                return 'Please enter the reference number from your receipt';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          const Text('3. Upload a screenshot of the receipt:'),
          const SizedBox(height: 6),
          InkWell(
            onTap: _placing ? null : _pickReceipt,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 160,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: _receipt == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.upload_file, size: 36, color: AppTheme.navy),
                        SizedBox(height: 6),
                        Text('Tap to upload the receipt'),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(_receipt!, fit: BoxFit.cover),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The store will check your payment before preparing your order. '
            'You may hide other personal details on the screenshot.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final theme = Theme.of(context);
    final total = cart.subtotal + OrderService.deliveryFee;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Delivery Information',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter your full name'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Number',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digits.length < 10) {
                    return 'Please enter a valid contact number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Delivery Address',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().length < 10)
                    ? 'Please enter your complete address'
                    : null,
              ),
              const SizedBox(height: 24),
              Text('Payment Method',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              RadioGroup<String>(
                groupValue: _payment,
                onChanged: (v) {
                  if (v != null) setState(() => _payment = v);
                },
                child: const Column(
                  children: [
                    RadioListTile<String>(
                      value: _cod,
                      contentPadding: EdgeInsets.zero,
                      title: Text('Cash on Delivery (COD)'),
                      subtitle: Text('Pay when your order arrives.'),
                    ),
                    RadioListTile<String>(
                      value: _gcash,
                      contentPadding: EdgeInsets.zero,
                      title: Text('GCash'),
                      subtitle: Text('Pay now and upload your receipt.'),
                    ),
                  ],
                ),
              ),
              if (_payment == _gcash) _gcashSection(total),
              const SizedBox(height: 16),
              Text('Order Summary',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      for (final i in cart.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                    '${i.name} (${i.size}, ${i.color}) x${i.quantity}'),
                              ),
                              Text('₱${i.total.toStringAsFixed(2)}'),
                            ],
                          ),
                        ),
                      const Divider(),
                      _row('Subtotal', cart.subtotal),
                      _row('Delivery Fee', OrderService.deliveryFee),
                      const SizedBox(height: 4),
                      _row('Total', total, bold: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: (_placing || cart.isEmpty) ? null : _placeOrder,
              child: _placing
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('Place Order • ₱${total.toStringAsFixed(2)}'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, double value, {bool bold = false}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: bold ? 16 : 14,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('₱${value.toStringAsFixed(2)}', style: style),
        ],
      ),
    );
  }
}