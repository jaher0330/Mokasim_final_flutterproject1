import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/order_model.dart';
import '../../services/cloudinary_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/status_badge.dart';

class ConfirmDeliveryScreen extends StatefulWidget {
  final AppOrder order;
  const ConfirmDeliveryScreen({super.key, required this.order});

  @override
  State<ConfirmDeliveryScreen> createState() => _ConfirmDeliveryScreenState();
}

class _ConfirmDeliveryScreenState extends State<ConfirmDeliveryScreen> {
  bool _paymentReceived = false;
  bool _busy = false;
  File? _photo;

  // A proof photo is always required. For Cash on Delivery the staff must
  // also confirm that the money was collected.
  bool get _canConfirm =>
      !_busy &&
      _photo != null &&
      (!widget.order.isCod || _paymentReceived);

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked != null) setState(() => _photo = File(picked.path));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the camera or gallery: $e')),
      );
    }
  }

  Future<void> _confirm() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final order = widget.order;
    setState(() => _busy = true);
    try {
      // 1. Upload the proof photo to Cloudinary.
      final url = await CloudinaryService.uploadImage(_photo!);
      if (url == null) {
        messenger.showSnackBar(const SnackBar(
          content: Text('Photo upload failed. Check your internet and try again.'),
        ));
        if (mounted) setState(() => _busy = false);
        return;
      }

      // 2. Mark the order as Delivered and save the photo link with it.
      await OrderService().confirmDelivered(
        order.id,
        paymentReceived: order.isCod ? _paymentReceived : order.paymentReceived,
        proofImageUrl: url,
      );
      messenger.showSnackBar(
        SnackBar(content: Text('${order.orderNumber} marked as Delivered')),
      );
      // Go back past the details screen to the deliveries list.
      var popped = 0;
      navigator.popUntil((_) => popped++ >= 2);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not confirm the delivery: $e')),
      );
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _photoSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Proof of delivery',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: AppTheme.navy)),
          const SizedBox(height: 2),
          Text('Take a photo of the delivered order. This is required.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 200,
              width: double.infinity,
              color: AppTheme.softBlue,
              child: _photo == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_outlined,
                            size: 40, color: AppTheme.navy),
                        SizedBox(height: 6),
                        Text('No photo yet'),
                      ],
                    )
                  : Image.file(_photo!, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(_photo == null ? 'Take Photo' : 'Retake'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: AppTheme.navy,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _busy ? null : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: AppTheme.navy,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm Delivery')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Order ${order.orderNumber}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    StatusBadge(order.status),
                  ],
                ),
                const SizedBox(height: 6),
                Text(order.fullName),
                Text(order.address,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(height: 8),
                Text(peso(order.total),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: AppTheme.navy)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _photoSection(),
          if (order.isCod) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: CheckboxListTile(
                value: _paymentReceived,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _paymentReceived = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppTheme.navy,
                title: const Text('Payment received (Cash on Delivery)'),
                subtitle: Text('Collect ${peso(order.total)} from the customer.'),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: _canConfirm ? _confirm : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.navy,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Confirm Delivered'),
              ),
              const SizedBox(height: 8),
              Text(
                'The customer will see the status as Delivered.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}