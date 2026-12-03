import 'package:flutter/material.dart';
import 'package:mobile/app/theme/typography.dart';

class CancelOrderConfirmedCard extends StatelessWidget {
  const CancelOrderConfirmedCard({
    super.key,
    required this.orderCode,
    required this.ticketNumber,
  });

  final String orderCode;
  final String ticketNumber;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: const Color(0xFFA3D9B5), width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44.0,
            height: 44.0,
            decoration: const BoxDecoration(
              color: Color(0xFFE8F7EE),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check,
              color: Color(0xFF166B3A),
              size: 24.0,
            ),
          ),
          const SizedBox(height: 16.0),
          const Text(
            'Order cancelled',
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 22.0,
              fontWeight: FontWeight.w700,
              color: Color(0xFF19293E),
            ),
          ),
          const SizedBox(height: 12.0),
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: 14.0,
                color: Color(0xFF586579),
                height: 1.4,
              ),
              children: [
                const TextSpan(text: 'Order '),
                TextSpan(
                  text: orderCode,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF19293E),
                  ),
                ),
                const TextSpan(text: ' and kitchen ticket '),
                TextSpan(
                  text: ticketNumber,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF19293E),
                  ),
                ),
                const TextSpan(text: ' are cancelled.'),
              ],
            ),
          ),
          const SizedBox(height: 12.0),
          const Text(
            'No refund or stock change was made.',
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 14.0,
              color: Color(0xFF586579),
            ),
          ),
        ],
      ),
    );
  }
}
