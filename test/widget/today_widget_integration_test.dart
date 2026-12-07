import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_lock.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/quick_add/presentation/quick_add_sheet.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/today/data/android_today_widget.dart';

import '../fixtures/counted_commitment.dart';

class _Auth implements AppAuthenticator {
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<bool> authenticate() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  Map<String, Object>? hint;
  setUp(() async {
    calls.clear();
    hint = null;
    AndroidTodayWidget.supportedOverride = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidTodayWidget.channel, (call) async {
          calls.add(call);
          if (call.method == 'takeNavigation') {
            final result = hint;
            hint = null;
            return result;
          }
          return null;
        });
    await TodayWidgetRuntime.publisher.retire();
    calls.clear();
  });
  tearDown(() {
    AndroidTodayWidget.supportedOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidTodayWidget.channel, null);
  });

  Future<void> waitForPublication(WidgetTester tester, [int after = 0]) async {
    for (var i = 0; i < 200; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
      if (calls.where((c) => c.method == 'publish').length > after) return;
    }
    fail('Root Today refresh did not publish: $calls');
  }

  Future<void> waitForRoute(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
      if (finder.evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        return;
      }
    }
    fail('Widget navigation did not open $finder; calls: $calls');
  }

  Future<void> requestRefresh(WidgetTester tester) async {
    final completer = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          AndroidTodayWidget.channel.name,
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('refreshRequested'),
          ),
          (_) => completer.complete(),
        );
    for (var i = 0; i < 200 && !completer.isCompleted; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
    await completer.future;
  }

  Future<void> warm(WidgetTester tester) async {
    final completer = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          AndroidTodayWidget.channel.name,
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('navigationAvailable'),
          ),
          (_) => completer.complete(),
        );
    await tester.pumpAndSettle();
    await completer.future;
  }

  testWidgets(
    'root publishes durable Today; cold and warm navigation wait for unlock',
    (tester) async => tester.runAsync(() async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftCommitmentRepository(database);
      final plan = countedPlan(
        target: 1,
        statuses: [OccurrenceStatus.scheduled],
      );
      await repository.save(plan.commitment);
      await DriftCommitmentPlanRepository(database).save(plan);
      final lock = AppLockController(authenticator: _Auth())..lock();
      addTearDown(lock.dispose);
      hint = {'action': 'details', 'commitmentId': plan.commitment.id.value};
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: PlanActTheme.light(),
          home: HomeShell(
            repository: repository,
            appLockEnabled: true,
            appLockController: lock,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await waitForPublication(tester);
      expect(calls.where((c) => c.method == 'takeNavigation'), isEmpty);
      final private =
          calls.lastWhere((c) => c.method == 'publish').arguments as Map;
      expect(private['private'], isTrue);
      expect(private['rows'], isEmpty);
      await lock.unlock();
      await tester.pumpAndSettle();
      await waitForRoute(tester, find.byType(CommitmentDetailsPage));
      expect(find.byType(CommitmentDetailsPage), findsOneWidget);
      expect(hint, isNull);
      // Today is deferred while Details is retained; no draft is popped.
      final detailsElement = tester.element(find.byType(CommitmentDetailsPage));
      hint = {'action': 'today'};
      await warm(tester);
      expect(
        tester.element(find.byType(CommitmentDetailsPage)),
        same(detailsElement),
      );
      expect(ModalRoute.of(detailsElement)!.isCurrent, isTrue);
      // Re-lock while Details is retained: warm Quick Add must not open yet.
      lock.lock();
      hint = {'action': 'quickAdd'};
      final takes = calls.where((c) => c.method == 'takeNavigation').length;
      await warm(tester);
      expect(calls.where((c) => c.method == 'takeNavigation').length, takes);
      expect(find.byType(QuickAddSheet), findsNothing);
      await lock.unlock();
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsNothing);
      expect(hint, isNotNull);
      Navigator.of(detailsElement).pop();
      await tester.pumpAndSettle();
      await waitForRoute(tester, find.byType(QuickAddSheet));
      expect(find.byType(QuickAddSheet), findsOneWidget);
      final routeContext = tester.element(find.byType(QuickAddSheet));
      hint = {'action': 'attention'};
      await warm(tester);
      expect(tester.element(find.byType(QuickAddSheet)), same(routeContext));
      expect(ModalRoute.of(routeContext)!.isCurrent, isTrue);
      expect((await repository.list()).length, 1);
      Navigator.of(routeContext).pop();
      await tester.pumpAndSettle();
      expect(hint, isNull);
      expect((await repository.list()).length, 1);
      expect(
        (await DriftCommitmentPlanRepository(database)
                .findByCommitmentId(plan.commitment.id))!
            .occurrences
            .length,
        1,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'production setting readiness precedes public payload; refresh follows resume',
    (tester) async => tester.runAsync(() async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftCommitmentRepository(database);
      final plan = countedPlan(
        target: 1,
        statuses: [OccurrenceStatus.scheduled],
      );
      await repository.save(plan.commitment);
      await DriftCommitmentPlanRepository(database).save(plan);
      await tester.pumpWidget(PlanActApp(repository: repository));
      await tester.pumpAndSettle();
      await waitForPublication(tester);
      expect(calls.first.method, 'invalidate');
      final snapshot =
          calls.lastWhere((c) => c.method == 'publish').arguments as Map;
      expect(snapshot['private'], isFalse);
      expect(
        (snapshot['rows'] as List).single['commitmentId'],
        plan.commitment.id.value,
      );
      expect(snapshot['attentionCount'], 0);
      // A host update must repair a missing native cache through the same root
      // snapshot, even without a command or lifecycle transition.
      var publications = calls.where((c) => c.method == 'publish').length;
      await requestRefresh(tester);
      await waitForPublication(tester, publications);
      publications = calls.where((c) => c.method == 'publish').length;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await requestRefresh(tester);
      expect(calls.where((c) => c.method == 'publish').length, publications);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await waitForPublication(tester, publications);
      expect(
        calls.where((c) => c.method == 'publish').length,
        greaterThan(publications),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );
}
