import 'package:flutter/material.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';

class ReviewOrderMetaCard extends StatelessWidget {
  const ReviewOrderMetaCard({
    super.key,
    required this.channel,
    required this.reference,
  });

  final MenuChannel channel;
  final String reference;

  String _paymentNote(MenuChannel channel) {
    switch (channel) {
      case MenuChannel.dineIn:
        return 'Guests pay after eating. Sending does not wait for payment.';
      case MenuChannel.takeaway:
        return 'Guests pay before eating or when claiming takeaway order.';
      case MenuChannel.grabFood:
      case MenuChannel.foodpanda:
        return 'Paid through delivery platform.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Info Banner
        Container(
          margin: const EdgeInsets.only(bottom: 14.0),
          padding: const EdgeInsets.symmetric(
            horizontal: 14.0,
            vertical: 12.0,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F1FC),
            borderRadius: BorderRadius.circular(10.0),
            border: Border.all(
              color: const Color(0xFFB9D7F9),
              width: 1.0,
            ),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.info_outline,
                color: Color(0xFF19293E),
                size: 20.0,
              ),
              SizedBox(width: 10.0),
              Expanded(
                child: Text(
                  'Not sent yet. Please review carefully before confirming.',
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: 14.0,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF19293E),
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Card 1: Channel & Reference Meta Card
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.0),
            border: Border.all(
              color: const Color(0xFFDDD6C9),
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Channel Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Channel',
                    style: TextStyle(
                      fontFamily: KkfcFonts.text,
                      fontSize: 15.0,
                      color: Color(0xFF586579),
                    ),
                  ),
                  Text(
                    channel.label,
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Table / Reference Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    channel == MenuChannel.dineIn ? 'Table' : 'Reference',
                    style: const TextStyle(
                      fontFamily: KkfcFonts.text,
                      fontSize: 15.0,
                      color: Color(0xFF586579),
                    ),
                  ),
                  Text(
                    reference,
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Payment Status Row
              Row(
                children: [
                  const Text(
                    'Payment status ',
                    style: TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDF1F5),
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 13.0,
                          color: Color(0xFF586579),
                        ),
                        const SizedBox(width: 4.0),
                        Text(
                          channel.isPlatform ? 'Paid' : 'Unpaid',
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF19293E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Text(
                _paymentNote(channel),
                style: const TextStyle(
                  fontFamily: KkfcFonts.text,
                  fontSize: 13.5,
                  color: Color(0xFF586579),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
