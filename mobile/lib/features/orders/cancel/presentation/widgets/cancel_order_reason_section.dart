import 'package:flutter/material.dart';
import 'package:mobile/app/theme/typography.dart';

class CancelOrderReasonSection extends StatelessWidget {
  const CancelOrderReasonSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hasError,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final borderColor = hasError
        ? const Color(0xFFD92D20)
        : focusNode.hasFocus
        ? const Color(0xFF2E90FA)
        : const Color(0xFFDDD6C9);

    final borderWidth = hasError || focusNode.hasFocus ? 1.5 : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Reason for cancelling',
          style: TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: 14.0,
            fontWeight: FontWeight.w700,
            color: Color(0xFF19293E),
          ),
        ),
        const SizedBox(height: 8.0),
        TextField(
          controller: controller,
          focusNode: focusNode,
          minLines: 3,
          maxLines: 4,
          maxLength: 280,
          buildCounter: (
            context, {
            required currentLength,
            required isFocused,
            maxLength,
          }) => null,
          style: const TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: 14.0,
            color: Color(0xFF19293E),
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            hintText: 'For example: guest changed their mind',
            hintStyle: const TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 14.0,
              color: Color(0xFF98A2B3),
            ),
            contentPadding: const EdgeInsets.all(12.0),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: BorderSide(color: borderColor, width: borderWidth),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: BorderSide(color: borderColor, width: borderWidth),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: BorderSide(color: borderColor, width: borderWidth),
            ),
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          '${controller.text.length}/280 characters',
          style: const TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: 12.0,
            color: Color(0xFF667085),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6.0),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: const [
              Icon(
                Icons.warning_amber_rounded,
                size: 16.0,
                color: Color(0xFFD92D20),
              ),
              SizedBox(width: 6.0),
              Expanded(
                child: Text(
                  'Enter a reason for cancelling (up to 280 characters).',
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: 13.0,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFD92D20),
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12.0),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Padding(
              padding: EdgeInsets.only(top: 2.0),
              child: Icon(
                Icons.info_outline,
                size: 16.0,
                color: Color(0xFF667085),
              ),
            ),
            SizedBox(width: 6.0),
            Expanded(
              child: Text(
                'Cancelling does not refund a payment or change stock.',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 13.0,
                  color: Color(0xFF586579),
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
