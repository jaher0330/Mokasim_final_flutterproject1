import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone app with [phone] ready to dial.
Future<void> callNumber(BuildContext context, String phone) async {
  final messenger = ScaffoldMessenger.of(context);
  final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (cleaned.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(content: Text('This order has no phone number.')),
    );
    return;
  }
  try {
    final ok = await launchUrl(Uri(scheme: 'tel', path: cleaned));
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the phone app.')),
      );
    }
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open the phone app.')),
    );
  }
}