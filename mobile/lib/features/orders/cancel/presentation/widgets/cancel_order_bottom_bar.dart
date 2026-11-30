import 'package:flutter/material.dart';

import 'package:mobile/app/theme/typography.dart';

/// Bottom action bar shown when the order is pending cancellation.
/// Provides "Keep order" and "Cancel order" action buttons.
class CancelOrderBottomBar extends StatelessWidget {
  const CancelOrderBottomBar({
    super.key,
    required this.submitting,
    required this.canCancel,
    required this.onKeepOrder,
    required this.onCancelOrder,
  });

  final bool submitting;
  final bool canCancel;
  final VoidCallback onKeepOrder;
  final VoidCallback onCancelOrder;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEDE8DF), width: 1.0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48.0,
              child: OutlinedButton(
                key: const ValueKey('keep-order-button'),
                onPressed: submitting ? null : onKeepOrder,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF384B66), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: const Text(
                  'Keep order',
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: 15.0,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF19293E),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: SizedBox(
              height: 48.0,
              child: OutlinedButton(
                key: const ValueKey('submit-cancel-order-button'),
                onPressed: (submitting || !canCancel) ? null : onCancelOrder,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFFECDCA), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: submitting
                    ? const SizedBox(
                        width: 20.0,
                        height: 20.0,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.0,
                          color: Color(0xFFB42318),
                        ),
                      )
                    : const Text(
                        'Cancel order',
                        style: TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: 15.0,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB42318),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom action bar shown once cancellation is confirmed.
/// Provides the "Back to menu" action button.
class CancelOrderCancelledBar extends StatelessWidget {
  const CancelOrderCancelledBar({
    super.key,
    required this.onBackToMenu,
  });

  final VoidCallback onBackToMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEDE8DF), width: 1.0)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 48.0,
        child: FilledButton(
          key: const ValueKey('back-to-menu-button'),
          onPressed: onBackToMenu,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFA8562A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.0),
            ),
          ),
          child: const Text(
            'Back to menu',
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 16.0,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
