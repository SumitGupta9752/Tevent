import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../data/vendor_request.dart';
import 'request_chat_screen.dart';

class RequestChatFromNotificationScreen extends StatelessWidget {
  const RequestChatFromNotificationScreen({
    super.key,
    required this.requestId,
    this.vendorDisplayName,
  });

  final String requestId;
  final String? vendorDisplayName;

  @override
  Widget build(BuildContext context) {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('Invalid request.')),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('requests')
          .doc(normalizedRequestId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final doc = snapshot.data;
        if (doc == null || !doc.exists) {
          return const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Request not found or already removed.'),
              ),
            ),
          );
        }

        final request = VendorRequest.fromDoc(doc);
        final resolvedDisplayName =
            (vendorDisplayName ?? '').trim().isNotEmpty
                ? vendorDisplayName!.trim()
                : request.vendorName.trim().isNotEmpty
                    ? request.vendorName
                    : 'Tevent';

        return RequestChatScreen(
          request: request,
          vendorDisplayName: resolvedDisplayName,
        );
      },
    );
  }
}
