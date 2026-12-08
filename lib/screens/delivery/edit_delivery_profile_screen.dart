import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/app_user.dart';
import '../../services/cloudinary_service.dart';
import '../../theme/app_theme.dart';

class EditDeliveryProfileScreen extends StatefulWidget {
  final AppUser user;
  final String? phone;
  final String? address;
  final String? photoUrl;

  const EditDeliveryProfileScreen({
    super.key,
    required this.user,
    this.phone,
    this.address,
    this.photoUrl,
  });

  @override
  State<EditDeliveryProfileScreen> createState() =>
      _EditDeliveryProfileScreenState();
}

class _EditDeliveryProfileScreenState extends State<EditDeliveryProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phone =
      TextEditingController(text: widget.phone ?? '');
  late final TextEditingController _address =
      TextEditingController(text: widget.address ?? '');

  XFile? _picked;
  bool _saving = false;

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      imageQuality: 80,
    );
    if (file != null) setState(() => _picked = file);
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickPhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickPhoto(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      String? photoUrl = widget.photoUrl;

      if (_picked != null) {
        final url = await CloudinaryService.uploadImage(File(_picked!.path));
        if (url == null || url.isEmpty) {
          throw Exception('Photo upload failed');
        }
        photoUrl = url;
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .set({
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'photoUrl': ?photoUrl,
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save profile. $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user.name.trim().isEmpty
        ? 'D'
        : widget.user.name.trim()[0].toUpperCase();

    ImageProvider? avatarImage;
    if (_picked != null) {
      avatarImage = FileImage(File(_picked!.path));
    } else if (widget.photoUrl != null && widget.photoUrl!.isNotEmpty) {
      avatarImage = NetworkImage(widget.photoUrl!);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 8),
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 54,
                    backgroundColor: AppTheme.navy,
                    backgroundImage: avatarImage,
                    child: avatarImage == null
                        ? Text(name,
                            style: const TextStyle(
                                fontSize: 38,
                                color: Colors.white,
                                fontWeight: FontWeight.w700))
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: AppTheme.navy,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _saving ? null : _showPhotoOptions,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.camera_alt,
                              size: 18, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              initialValue: widget.user.name,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.person_outline),
                helperText: 'Name can only be changed by the admin',
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                hintText: '09XX XXX XXXX',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                if (digits.isEmpty) return 'Please enter your phone number';
                if (digits.length < 10 || digits.length > 13) {
                  return 'Enter a valid phone number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _address,
              enabled: !_saving,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Address',
                prefixIcon: Icon(Icons.location_on_outlined),
                alignLabelWithHint: true,
              ),
              validator: (v) {
                if ((v ?? '').trim().length < 5) {
                  return 'Please enter your complete address';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  backgroundColor: AppTheme.navy,
                  foregroundColor: Colors.white,
                ),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}