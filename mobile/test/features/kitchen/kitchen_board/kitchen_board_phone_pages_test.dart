import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_lane.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/repositories/kitchen_board_repository.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/seed/sample_kitchen_board_tickets.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/pages/kitchen_board_screen.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_phone_view.dart';

class _StubKitchenBoardRepository extends KitchenBoardRepository {
  _StubKitchenBoardRepository(this._tickets) : super(Dio());

  final List<KitchenBoardTicket> _tickets;

  @override
  Future<List<KitchenBoardTicket>> fetchTodaysTickets({
    DateTime? now,
    CancelToken? cancelToken,
  }) async => _tickets;

  @override
  Stream<List<KitchenBoardTicket>> watchTodaysTickets({
    DateTime? now,
    CancelToken? cancelToken,
  }) => Stream.value(_tickets);
}

Future<void> _pumpKitchenBoard(
  WidgetTester tester, {
  required Size size,
  List<KitchenBoardTicket>? tickets,
  UserRole role = UserRole.kitchenHead,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final repo = _StubKitchenBoardRepository(
    tickets ?? sampleKitchenBoardTickets,
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        kitchenBoardRepositoryProvider.overrideWithValue(repo),
        initialRoleProvider.overrideWithValue(role),
      ],
      child: MaterialApp(theme: counterTheme, home: const KitchenBoardScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('KitchenBoardPhoneView - Widget Tests', () {
    testWidgets(
      'WT-MOB-KITCHEN-PHONE-001 phone viewport splits KDS into swipeable pages with bottom status bar',
      (tester) async {
        await _pumpKitchenBoard(tester, size: const Size(390, 844));

        // Phone paged view and bottom bar are shown; horizontal multi-lane board is not
        expect(find.byType(KitchenBoardPhoneView), findsOneWidget);
        expect(
          find.byKey(const ValueKey('kitchen-board-phone-bottom-bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('kitchen-board-horizontal-scroll-view')),
          findsNothing,
        );

        // All tab is NOT present; every KDS lane tab is present
        expect(
          find.byKey(const ValueKey('kitchen-phone-tab-all')),
          findsNothing,
        );
        for (final lane in KitchenBoardLane.values) {
          expect(
            find.byKey(ValueKey('kitchen-phone-tab-${lane.name}')),
            findsOneWidget,
          );
        }

        // Default page (Queued) shows only Queued lane (T-016)
        expect(
          find.byKey(const ValueKey('kitchen-lane-queued')),
          findsOneWidget,
        );
        expect(find.text('T-016'), findsOneWidget);
        expect(find.text('T-015'), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-KITCHEN-PHONE-002 tapping bottom status tabs switches to that single lane page',
      (tester) async {
        await _pumpKitchenBoard(tester, size: const Size(390, 844));

        // Tap Preparing tab -> only Preparing lane (T-015) is shown
        final preparingTab = find.byKey(
          const ValueKey('kitchen-phone-tab-preparing'),
        );
        await tester.ensureVisible(preparingTab);
        await tester.tap(preparingTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kitchen-lane-preparing')),
          findsOneWidget,
        );
        expect(find.text('T-015'), findsOneWidget);
        expect(find.text('T-016'), findsNothing);
        expect(find.text('T-014'), findsNothing);

        // Tap Queued tab -> only Queued lane (T-016) is shown
        final queuedTab = find.byKey(
          const ValueKey('kitchen-phone-tab-queued'),
        );
        await tester.ensureVisible(queuedTab);
        await tester.tap(queuedTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kitchen-lane-queued')),
          findsOneWidget,
        );
        expect(find.text('T-016'), findsOneWidget);
        expect(find.text('T-015'), findsNothing);

        // Tap QC check tab (0 tickets) -> shows empty state for QC check
        final qcTab = find.byKey(const ValueKey('kitchen-phone-tab-qcCheck'));
        await tester.ensureVisible(qcTab);
        await tester.tap(qcTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kitchen-lane-qcCheck')),
          findsOneWidget,
        );
        expect(find.text('Nothing waiting for QC'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-KITCHEN-PHONE-003 swiping PageView advances between lane pages',
      (tester) async {
        await _pumpKitchenBoard(tester, size: const Size(390, 844));

        // Initially on Queued page -> swipe left once -> moves to Acknowledged page
        await tester.fling(
          find.byKey(const ValueKey('kitchen-board-phone-page-view')),
          const Offset(-300, 0),
          1000,
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kitchen-lane-acknowledged')),
          findsOneWidget,
        );
        expect(find.text('Nothing acknowledged'), findsOneWidget);

        // Swipe left again -> moves to Preparing page (T-015)
        await tester.fling(
          find.byKey(const ValueKey('kitchen-board-phone-page-view')),
          const Offset(-300, 0),
          1000,
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kitchen-lane-preparing')),
          findsOneWidget,
        );
        expect(find.text('T-015'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-KITCHEN-PHONE-004 tablet and wide viewports keep multi-column horizontal board',
      (tester) async {
        await _pumpKitchenBoard(tester, size: const Size(1024, 768));

        expect(find.byType(KitchenBoardPhoneView), findsNothing);
        expect(
          find.byKey(const ValueKey('kitchen-board-horizontal-scroll-view')),
          findsOneWidget,
        );
      },
    );
  });
}
