import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/presentation/today_page.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$brightness $scale separators stay outside group surfaces', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 4000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: brightness == Brightness.light
                ? PlanActTheme.light()
                : PlanActTheme.dark(),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: TodayPage(
                    commitments: const [],
                    scheduledDates: const {},
                    actionCenter: TodayActionCenter(
                      attention: [
                        for (final action in [
                          AttentionAction.determineOccurrenceStatus,
                          AttentionAction.reviewInbox,
                          AttentionAction.reconcilePayment,
                        ])
                          TodayActionItem(
                            id: action.name,
                            type: action == AttentionAction.reviewInbox
                                ? TodayActionItemType.inboxReview
                                : TodayActionItemType.financialReview,
                            title: 'مورد نیازمند رسیدگی',
                            subtitle: 'توضیح مورد',
                            urgency: 1,
                            attentionAction: action,
                          ),
                      ],
                      today: const [],
                      upcoming: const [],
                    ),
                    onAdd: () {},
                    onCommitmentTap: (_) {},
                    onCommitmentArchive: (_) {},
                    onReview: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final groups = find.byType(ExpansionTile);
        final separators = find.byType(Divider);
        expect(groups, findsNWidgets(3));
        expect(separators, findsNWidgets(2));

        void checkClearance() {
          for (var index = 0; index < 2; index++) {
            final previous = tester.getRect(groups.at(index));
            final next = tester.getRect(groups.at(index + 1));
            final separator = tester.getRect(separators.at(index));
            expect(
              separator.top - previous.bottom,
              greaterThanOrEqualTo(PlanActSpacing.sm),
            );
            expect(
              next.top - separator.bottom,
              greaterThanOrEqualTo(PlanActSpacing.sm),
            );
            expect(
              next.top - previous.bottom,
              greaterThanOrEqualTo(PlanActSpacing.lg),
            );
            expect(
              find.ancestor(
                of: separators.at(index),
                matching: find.byType(Card),
              ),
              findsNothing,
            );
          }
        }

        checkClearance();
        for (var index = 0; index < 3; index++) {
          final group = tester.widget<ExpansionTile>(groups.at(index));
          expect(group.shape, const Border());
          expect(group.collapsedShape, const Border());
          final header = find
              .descendant(of: groups.at(index), matching: find.byType(ListTile))
              .first;
          await tester.tap(header);
          await tester.pumpAndSettle();
          checkClearance();
          await tester.tap(header);
          await tester.pumpAndSettle();
          checkClearance();
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
