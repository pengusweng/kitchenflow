import 'package:flutter/material.dart';
import 'package:mobile/app/theme/typography.dart';

class CancelOrderInfoCard extends StatelessWidget {
  const CancelOrderInfoCard({
    super.key,
    required this.orderCode,
    required this.ticketNumber,
    required this.kitchenStage,
  });

  final String orderCode;
  final String ticketNumber;
  final String kitchenStage;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: const Color(0xFFDDD6C9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Order',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 14.0,
                  color: Color(0xFF586579),
                ),
              ),
              Text(
                orderCode,
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 14.0,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF19293E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Kitchen ticket',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 14.0,
                  color: Color(0xFF586579),
                ),
              ),
              Text(
                ticketNumber,
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 14.0,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF19293E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          const Text(
            'Kitchen stage',
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 14.0,
              color: Color(0xFF586579),
            ),
          ),
          const SizedBox(height: 6.0),
          Text(
            kitchenStage,
            style: const TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 14.0,
              fontWeight: FontWeight.w700,
              color: Color(0xFF19293E),
            ),
          ),
        ],
      ),
    );
  }
}
