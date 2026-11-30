import 'package:flutter/material.dart';

import 'package:mobile/app/theme/typography.dart';

/// Error banner displayed when order cancellation fails or is rejected by server.
class CancelOrderErrorBanner extends StatelessWidget {
  const CancelOrderErrorBanner({
    super.key,
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3F2),
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: const Color(0xFFFDA29B)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontFamily: KkfcFonts.ibmPlexSans,
          fontSize: 13.0,
          color: Color(0xFFB42318),
        ),
      ),
    );
  }
}
