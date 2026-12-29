import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/l10n/generated/app_localizations.dart';
import 'package:planact/l10n/generated/app_localizations_fa.dart';

import '../../tool/generate_persian_copy.dart' as generator;

void main() {
  final catalog = jsonDecode(
    File('lib/l10n/app_fa.arb').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('evidence copy uses familiar contextual Persian terms', () {
    final unfamiliar = RegExp(
      r'(^|[^\u0600-\u06ff])(شاهد|شواهد)(?=$|[^\u0600-\u06ff])',
    );
    for (final entry in catalog.entries) {
      if (entry.key.startsWith('@')) continue;
      expect(
        unfamiliar.hasMatch(entry.value as String),
        isFalse,
        reason: entry.key,
      );
    }
    final copy = AppLocalizationsFa();
    expect(copy.actualTextLabel, 'توضیحات تکمیلی نتیجه');
    expect(copy.actualTextAdd, 'افزودن توضیحات تکمیلی');
    expect(copy.actualTextEdit, 'ویرایش توضیحات تکمیلی');
    expect(copy.inboxPageBuildChildren16, 'اطلاعات پیامک');
    expect(
      copy.smsReviewEditorBuildChildren,
      'اطلاعات اصلی پیامک (بدون تغییر)',
    );
    expect(copy.smsBalanceTitle, 'گزارش موجودی بانک (مستقل از دفتر)');
    expect(
      copy.helpFaqEvidenceQuestion,
      'یادداشت نتیجه با توضیحات تکمیلی چه فرقی دارد؟',
    );
    expect(
      copy.helpFaqEvidenceAnswer,
      contains('تاریخچهٔ نسخه‌هایش باقی می‌ماند'),
    );
    expect(copy.todayInboxViewAll, 'مشاهدهٔ همه در صندوق بررسی');
    expect(PersianCopy.inboxMessage, copy.inboxMessage);
    expect(
      PersianCopy.smsCurrencyEvidenceMessage,
      copy.smsCurrencyEvidenceMessage,
    );
  });

  test('catalog keys are unique and translator descriptions are English', () {
    final source = File('lib/l10n/app_fa.arb').readAsStringSync();
    // Check before decoding: JSON maps otherwise silently discard repeated keys.
    final keys = RegExp(
      r'^  "([^"\n]+)":',
      multiLine: true,
    ).allMatches(source).map((match) => match.group(1)!).toList();
    expect(keys.toSet().length, keys.length);
    final persian = RegExp(r'[\u0600-\u06ff]');
    final messagesByText = <String, List<String>>{};
    for (final entry in catalog.entries) {
      if (entry.key.startsWith('@')) continue;
      messagesByText
          .putIfAbsent(entry.value as String, () => [])
          .add(entry.key);
      final metadata = catalog['@${entry.key}'] as Map<String, dynamic>;
      final description = metadata['description'] as String;
      expect(description.trim(), isNotEmpty, reason: entry.key);
      expect(persian.hasMatch(description), isFalse, reason: entry.key);
      final placeholders = metadata['placeholders'] as Map<String, dynamic>?;
      for (final placeholder in (placeholders ?? {}).entries) {
        final description = (placeholder.value as Map)['description'];
        if (description == null) continue;
        expect(description, isA<String>(), reason: placeholder.key);
        expect(persian.hasMatch(description as String), isFalse);
      }
    }
    for (final group in messagesByText.values.where(
      (keys) => keys.length > 1,
    )) {
      for (final key in group) {
        final metadata = catalog['@$key'] as Map;
        final reason = metadata['x-planact-distinct-context'];
        expect(reason, isA<String>(), reason: 'Unreviewed duplicate: $group');
        expect((reason as String).trim(), isNotEmpty, reason: key);
        expect(persian.hasMatch(reason), isFalse, reason: key);
      }
    }
  });

  test('widget labels retain explicit app and native translation contexts', () {
    final copy = AppLocalizationsFa();
    expect(copy.commonToday, 'امروز');
    expect(copy.todayWidgetToday, copy.commonToday);
    expect(PersianCopy.commonToday, copy.commonToday);
    expect(copy.commonQuickAdd, 'افزودن سریع');
    expect(copy.todayWidgetQuickAdd, copy.commonQuickAdd);
    for (final key in [
      'commonToday',
      'todayWidgetToday',
      'commonQuickAdd',
      'todayWidgetQuickAdd',
    ]) {
      final metadata = catalog['@$key'] as Map;
      expect(
        metadata['x-planact-distinct-context'],
        allOf(contains('in-app'), contains('native home-widget')),
        reason: key,
      );
    }
    for (final key in ['commonToday', 'commonQuickAdd']) {
      expect(
        (catalog['@$key'] as Map)['x-planact-introduced'],
        isNull,
        reason: 'Existing shared copy must remain in the migration baseline',
      );
    }
    expect(
      (catalog['@todayWidgetToday'] as Map)['x-planact-android-resource'],
      'today_widget_today',
    );
    expect(
      (catalog['@todayWidgetQuickAdd'] as Map)['x-planact-android-resource'],
      'today_widget_quick_add',
    );
  });

  test(
    'occasion duplicate labels retain their distinct translation contexts',
    () {
      final copy = AppLocalizationsFa();
      expect(copy.personalOccasionMonth, copy.calendarPageToggleLabel);
      expect(copy.personalOccasionDay, copy.reportsPageContentMessage11);
      expect(
        copy.personalOccasionAllDay,
        copy.weekTimelineViewContentChildren3,
      );
      expect(
        copy.personalOccasionOther,
        copy.quickCaptureSheetCommitmentCategoryOther,
      );
      expect(copy.personalOccasionOther, copy.reportsPrimaryTagOther);
      for (final key in [
        'calendarPageToggleLabel',
        'reportsPageContentMessage11',
        'weekTimelineViewContentChildren3',
        'quickCaptureSheetCommitmentCategoryOther',
      ]) {
        expect(
          (catalog['@$key'] as Map)['x-planact-introduced'],
          isNull,
          reason: 'Existing copy must remain in the migration baseline: $key',
        );
      }
    },
  );

  test('background gallery copy is separate from migrated templates', () {
    final copy = AppLocalizationsFa();
    final messages = {
      'settingsBackgroundMistyMountains': copy.settingsBackgroundMistyMountains,
      'settingsBackgroundSilkDunes': copy.settingsBackgroundSilkDunes,
      'settingsBackgroundIndigoGarden': copy.settingsBackgroundIndigoGarden,
      'settingsBackgroundQuietDawn': copy.settingsBackgroundQuietDawn,
    };
    expect(messages.values.toSet(), hasLength(4));
    for (final entry in messages.entries) {
      expect(catalog[entry.key], entry.value);
      expect(
        (catalog['@${entry.key}'] as Map)['x-planact-introduced'],
        'background-gallery-2026-12-07',
      );
    }
  });

  test('shared pagination messages preserve the existing Persian labels', () {
    final copy = AppLocalizationsFa();
    expect(copy.commonPreviousPage, 'صفحهٔ قبل');
    expect(copy.commonNextPage, 'صفحهٔ بعد');
    expect(PersianCopy.commonPreviousPage, copy.commonPreviousPage);
    expect(PersianCopy.commonNextPage, copy.commonNextPage);
    for (final key in ['commonPreviousPage', 'commonNextPage']) {
      expect((catalog['@$key'] as Map)['x-planact-default'], isTrue);
    }
  });

  test('inline occurrence allocation separates total, direction and typed failures', () {
    final copy = AppLocalizationsFa();
    expect(copy.occurrenceAllocationConfirm, 'ثبت اطلاعات مالی و ارتباط');
    expect(copy.occurrenceAllocationTotal('ریال'), 'مبلغ کل این رخداد (ریال)');
    expect(copy.occurrenceAllocationSuggestedIncome, contains('درآمد'));
    expect(copy.occurrenceAllocationSuggestedExpense, contains('هزینه'));
    expect(
      copy.occurrenceAllocationTotalConfirmation,
      contains('جدا از مبلغ تخصیص'),
    );
    expect(
      copy.transactionRelationshipPageBuildLabelText2('ریال'),
      'مبلغ تخصیص از این تراکنش (ریال)',
    );
    expect(copy.occurrenceAllocationTotalHelper, contains('چند تراکنش'));
    expect(copy.occurrenceAllocationAmountHelper, contains('جداگانه'));
    final inputErrors = [
      copy.occurrenceAllocationAmountRequired,
      copy.occurrenceAllocationAmountInvalid,
      copy.occurrenceAllocationAmountOverCapacity,
    ];
    expect(inputErrors.toSet(), hasLength(3));
    for (final message in inputErrors) {
      expect(message, isNot(contains('بازخوانی')));
    }
    final errors = [
      copy.occurrenceAllocationErrorStale,
      copy.occurrenceAllocationErrorMissing,
      copy.occurrenceAllocationErrorAmbiguous,
      copy.occurrenceAllocationErrorCurrency,
      copy.occurrenceAllocationErrorCapacity,
      copy.occurrenceAllocationErrorInactive,
      copy.occurrenceAllocationErrorStorage,
    ];
    expect(errors.toSet(), hasLength(7));
    for (final key in catalog.keys.where(
      (key) => key.startsWith('occurrenceAllocation'),
    )) {
      final metadata = catalog['@$key'] as Map;
      expect(
        metadata['x-planact-introduced'],
        'occurrence-allocation-2026-11-28',
      );
      expect(metadata['description'], isNotEmpty);
    }
  });

  test('Persian remains the only exposed locale and template', () {
    expect(AppLocalizations.supportedLocales.map((l) => l.languageCode), [
      'fa',
    ]);
    expect(catalog['@@locale'], 'fa');
    final copy = AppLocalizationsFa();
    expect(copy.commonSave, 'ذخیره');
    expect(copy.commonCancel, 'انصراف');
    expect(copy.commonRetry, 'تلاش دوباره');
    expect(
      copy.appLockAuthenticationReason,
      'برای ورود به پلن‌اکت هویت خود را تأیید کنید.',
    );
    expect(copy.commitmentTitleRequired, 'عنوان تعهد را وارد کنید.');
    expect(copy.occurrenceCancelled, 'لغوشده');
    expect(copy.commonToday, 'امروز');
    expect(copy.holidayDataCoverageTitle, 'سال‌ها و منابع تعطیلات');
    expect(
      copy.holidayPackageSettingsCardBuildSubtitle,
      'ورود سال‌های جدید بدون به‌روزرسانی برنامه',
    );
    expect(
      copy.holidayDataYearOrigin('۱۴۰۷', copy.holidayDataOriginImported),
      'سال ۱۴۰۷؛ بستهٔ واردشده',
    );
    expect(copy.commitmentBrowseExpand, 'نمایش تمام‌صفحه');
    expect(copy.commitmentBrowseCollapse, 'نمایش کوچک‌تر');
    expect(
      copy.commitmentBrowseOpenError,
      'نمایش جزئیات انجام نشد؛ برای تلاش دوباره تعهد را انتخاب کنید.',
    );
  });

  test(
    'default resource generation is reproducible and framework independent',
    () {
      final expected = generator.render(catalog);
      expect(
        File('lib/core/localization/persian_copy.g.dart')
            .readAsStringSync()
            .replaceAll('\r\n', '\n'),
        expected,
      );
      expect(expected, isNot(contains('import ')));
      final native = File(
        'android/app/src/main/res/values/planact_alarm_strings.xml',
      ).readAsStringSync().replaceAll('\r\n', '\n');
      expect(native, generator.renderAndroid(catalog));
      expect(native, contains('تعویق ۱۰ دقیقه'));
      expect(PersianCopy.commitmentTitleRequired, 'عنوان تعهد را وارد کنید.');
      expect(PersianDateFormatter.monthNames, [
        'فروردین',
        'اردیبهشت',
        'خرداد',
        'تیر',
        'مرداد',
        'شهریور',
        'مهر',
        'آبان',
        'آذر',
        'دی',
        'بهمن',
        'اسفند',
      ]);
      expect(PersianDateFormatter.compactWeekdayNames, [
        'ش',
        'ی',
        'د',
        'س',
        'چ',
        'پ',
        'ج',
      ]);
      expect(PersianMoneyText.amount(-1234567, 'IRR'), '-۱,۲۳۴,۵۶۷ ریال');
    },
  );

  test('Today preview additions are separate from the migration baseline', () {
    final copy = AppLocalizationsFa();
    expect(copy.todayTransactionUnconfirmed, 'هنوز ثبت نشده');
    expect(copy.todayTransactionRemainder, 'مبلغ بدون ارتباط');
    expect(copy.todayTransactionTotal('۱۰۰ ریال'), 'کل تراکنش: ۱۰۰ ریال');
    expect(
      copy.todayTransactionDateNeedsReview,
      'تاریخ تراکنش نیاز به بررسی دارد',
    );
    expect(
      copy.todayTransactionReviewedDate('۱۴۰۵/۰۸/۳۰'),
      'تاریخ بازبینی‌شده: ۱۴۰۵/۰۸/۳۰',
    );
    for (final key in [
      'todayTransactionUnconfirmed',
      'todayTransactionRemainder',
      'todayTransactionTotal',
      'todayTransactionDateNeedsReview',
      'todayTransactionReviewedDate',
    ]) {
      expect(
        (catalog['@$key'] as Map)['x-planact-introduced'],
        'today-transaction-preview-2026-11-21',
        reason: key,
      );
    }
  });

  test('all migrated Persian templates preserve the pre-migration copy', () {
    // Frozen from the original source expressions before their replacement,
    // including punctuation and placeholder order. Intentional copy changes
    // must update this baseline with explicit review, not regenerate it in CI.
    // Post-migration message groups are explicitly marked and are not part of
    // the frozen pre-migration source. All catalog metadata is still checked.
    final templates =
        catalog.entries
            .where((entry) => !entry.key.startsWith('@'))
            .where(
              (entry) =>
                  !const {
                    'undo-2026-10-14',
                    'inbox-default-2026-10-14',
                    'sms-sync-2026-10-14',
                    'sms-permission-2026-10-14',
                    'interaction-2026-10-14',
                    'alarm-2026-10-14',
                    'holiday-data-2026-10-14',
                    'calendar-note-2026-10-14',
                    'calendar-note-delete-2026-12-13',
                    'personal-occasions-2026-12-12',
                    'checklist-2026-10-14',
                    'checklist-2026-10-18',
                    'search-2026-10-14',
                    'counted-progress-2026-10-14',
                    'compact-tags-2026-11-08',
                    'inbox-tags-2026-11-08',
                    'theme-presets-2026-11-09',
                    'background-gallery-2026-12-07',
                    'reports-cards-2026-11-10',
                    'today-relationship-preview-2026-11-11',
                    'today-inbox-preview-2026-11-11',
                    'finance-pagination-2026-11-11',
                    'bank-balance-2026-11-11',
                    'bank-evidence-review-2026-11-16',
                    'bank-recovery-2026-11-16',
                    'bank-usability-2026-11-21',
                    'calendar-visibility-2026-11-14',
                    'transaction-account-correction-2026-11-14',
                    'finance-account-management-2026-11-14',
                    'quick-financial-options-2026-11-16',
                    'sms-detection-2026-11-16',
                    'sequential-review-2026-11-17',
                    'account-help-2026-11-18',
                    'transaction-correction-clarity-2026-11-21',
                    'finance-correction-history-2026-11-21',
                    'today-transaction-preview-2026-11-21',
                    'help-faq-refresh-2026-11-21',
                    'help-faq-refresh-2026-12-05',
                    'commitment-cycles-2026-11-24',
                    'schedule-edit-2026-11-24',
                    'occasion-search-2026-12-13',
                    'release-notes-2026-12-13',
                    'commitment-association-2026-11-24',
                    'actual-text-evidence-job06',
                    'occurrence-allocation-2026-11-28',
                    'relationship-targets-2026-11-28',
                    'financial-relationships-2026-11-28',
                    'relationship-history-2026-11-29',
                    'finance-period-2026-11-29',
                    'reports-2026-12-01',
                    'monthly-horizontal-2026-12-06',
                    'inbox-top-bar-2026-12-06',
                    'today-widget-2026-12-06',
                    'licenses-page-2026-12-07',
                    'sms-balance-acceptance-2026-12-08',
                    'bank-comparison-period-2026-12-08',
                    'seasonal-icons-2026-12-08',
                    'cloud-foreground-redesign-2026-12-20',
                    'bank-history-2026-12-05',
                    'sms-transfer-review-2026-12-05',
                    'bank-history-2026-11-29',
                    'calendar-progress-2026-11-29',
                    'sms-transfer-2026-11-29',
                    'sms-transfer-manual-2026-12-29',
                  }.contains(
                    (catalog['@${entry.key}']
                        as Map<String, dynamic>)['x-planact-introduced'],
                  ),
            )
            // Keep the frozen migration baseline; the approved allocation label
            // replacement is asserted explicitly above, not folded into its hash.
            .map(
              (entry) =>
                  const <String, String>{
                    'bankBalanceAmbiguous': 'زمان نامعلوم یا برابر است؛ تعیین آخرین مانده و تطبیق امن ممکن نیست.',
                    'reportsPageCashChartsTitle3':
                        'سهم منابع درآمد بر اساس دسته',
                    'reportsPageCashChartsTitle4': 'سهم دسته‌های هزینه',
                    'transactionRelationshipPageBuildLabelText2':
                        'مبلغ ارتباط به {value1}',
                  }[entry.key] ??
                  entry.value as String,
            )
            .toSet()
            .toList()
          ..sort();
    expect(
      sha256.convert(utf8.encode(templates.join('\n'))).toString(),
      // Reviewed baseline for the current Persian catalog, including the
      // approved help/FAQ and contextual evidence terminology (2026-12-12),
      // cloud activation status wording (2026-12-16), and the user-focused
      // cloud scope and restore-validation wording (2026-12-20).
      'a43aa4203971d8a42ac162c280dd788195a51d56059dc70e0bff03f0cc4beeb3',
    );
    for (final entry in catalog.entries.where((e) => !e.key.startsWith('@'))) {
      final metadata = catalog['@${entry.key}'] as Map<String, dynamic>;
      expect(metadata['description'], isA<String>(), reason: entry.key);
      final referenced = RegExp(r'\{([a-zA-Z][a-zA-Z0-9]*)\}')
          .allMatches(entry.value as String)
          .map((m) => m.group(1))
          .toSet();
      final placeholders = metadata['placeholders'] as Map<String, dynamic>?;
      expect(referenced, (placeholders?.keys ?? []).toSet(), reason: entry.key);
    }
  });

  test('approved bank and report copy replacements remain explicit', () {
    expect(
      catalog['bankBalanceAmbiguous'],
      'گزارش ناقص یا مانده‌های هم‌زمان ناسازگارند؛ تطبیق امن ممکن نیست.',
    );
    expect(
      catalog['reportsPageCashChartsTitle3'],
      'سهم منابع درآمد بر اساس تگ اصلی',
    );
    expect(catalog['reportsPageCashChartsTitle4'], 'سهم هزینه بر اساس تگ اصلی');
  });

  test('new feature copy has explicit introduction metadata', () {
    final groups = {
      'personal-occasions-2026-12-12': {
        'personalOccasionLabel',
        'personalOccasionAddSubtitle',
        'personalOccasionBirthday',
        'personalOccasionWedding',
        'personalOccasionAcquaintance',
        'personalOccasionDeath',
        'personalOccasionOther',
        'personalOccasionUnknownYear',
        'personalOccasionAnnual',
        'personalOccasionAnnualHint',
        'personalOccasionOnce',
        'personalOccasionAllDay',
        'personalOccasionRequired',
        'personalOccasionInvalidDate',
        'personalOccasionStale',
        'personalOccasionSaveFailed',
        'personalOccasionCreate',
        'personalOccasionEdit',
        'personalOccasionType',
        'personalOccasionJalaliDate',
        'personalOccasionMonth',
        'personalOccasionDay',
        'personalOccasionOriginalYear',
        'personalOccasionYearHint',
        'personalOccasionYearRequired',
        'personalOccasionNoEffects',
        'personalOccasionSaved',
        'personalOccasionDeleted',
        'personalOccasionDelete',
        'personalOccasionDeleteConfirm',
        'personalOccasionVisibility',
      },
      'sms-balance-acceptance-2026-12-08': {
        'smsBalanceTitle',
        'smsBalanceAcceptance',
        'smsBalanceUnitProposal',
        'smsBalanceReceiptProposal',
        'smsBalanceActualTime',
        'smsBalanceAmount',
        'smsBalanceSourceTime',
        'smsBalanceReviewerTime',
      },
      'bank-comparison-period-2026-12-08': {
        'bankPeriodStart',
        'bankPeriodDisclosure',
        'bankPeriodConfirm',
        'bankPeriodSaved',
        'bankPeriodWaiting',
        'bankPeriodExcluded',
        'bankComparisonReadOnly',
      },
      'bank-history-2026-12-05': {
        'bankBalanceHistoryMore',
        'financeAccountActions',
      },
      'sms-transfer-review-2026-12-05': {
        'smsTransferReceiptProposal',
        'smsTransferDefaultUnitProposal',
        'smsTransferSourceMessage',
        'smsTransferApplyLocal',
      },
      'sms-transfer-manual-2026-12-29': {
        'inboxManualPairPage',
        'smsTransferKnownUnit',
      },
      'today-widget-2026-12-06': {
        'todayWidgetName',
        'todayWidgetSchedule',
        'todayWidgetToday',
        'todayWidgetQuickAdd',
        'todayWidgetStale',
        'todayWidgetUnknown',
        'todayWidgetCount',
        'todayWidgetOpenToUpdate',
        'todayWidgetPrivate',
        'todayWidgetNoRows',
        'todayWidgetSnapshot',
        'todayWidgetPreviousCount',
        'todayWidgetRows',
      },
      'licenses-page-2026-12-07': {
        'licensesTitle',
        'licensesIntroduction',
        'licensesLoading',
        'licensesLoadError',
        'licensesEmpty',
      },
      'monthly-horizontal-2026-12-06': {'reportsMonthlyCashEmpty'},
      'relationship-history-2026-11-29': {
        'relatedTransactionsTitle',
        'relatedCommitmentsTitle',
        'relatedFinanceHistoricalAssociation',
      },
      'finance-period-2026-11-29': {
        'financePeriodYearLabel',
        'financePeriodAllYears',
        'financePeriodMonthLabel',
        'financePeriodAllMonths',
        'financePeriodEmptyMessage',
        'financeClearFilters',
      },
      'reports-2026-12-01': {
        'reportsPrimaryTagMissing',
        'reportsPrimaryTagOther',
        'reportsPrimaryTagDetails',
        'reportsPrimaryTagExplanation',
        'reportsTagCombinationUntagged',
        'reportsTagCombinationExplanation',
        'temporalTitle',
        'temporalWeekday',
        'temporalWeekOfMonth',
        'temporalDayOfMonth',
        'temporalMonth',
        'temporalSeason',
        'temporalSpring',
        'temporalSummer',
        'temporalAutumn',
        'temporalWinter',
        'temporalRangeHelp',
        'temporalTruncated',
        'temporalZeroDays',
        'temporalNoCurrency',
        'temporalRangeError',
        'temporalExactHelp',
        'temporalTotal',
        'temporalDaily',
        'temporalPeriodAverage',
        'temporalBaseline',
        'temporalRatio',
        'temporalRank',
        'temporalDays',
        'temporalPeriods',
        'temporalPartial',
        'temporalTransactions',
        'temporalReversals',
        'temporalUnavailable',
        'temporalApply',
        'temporalChart',
        'temporalTable',
        'temporalValue',
        'temporalNumbered',
        'reportsActivityTitle',
        'reportsActivityBasis',
        'reportsActivityEmpty',
        'reportsActivityFuture',
        'reportsActivityOutside',
        'reportsActivityCount',
        'reportsActivitySelect',
        'reportsActivityPrevious',
        'reportsActivityNext',
        'reportsOutcomeBasis',
        'reportsActivityLess',
        'reportsActivityMore',
        'reportsCurrentYear',
        'temporalWeekHelp',
        'temporalMonthPosition',
        'temporalMonthEnd',
        'primaryReportTagTitle',
        'primaryReportTagHelp',
        'primaryReportTagNone',
        'reportsDirectTagExpense',
        'reportsDirectTagIncome',
        'reportsDirectTagOverlap',
        'reportsDirectTagTotal',
        'reportsDirectTagRemaining',
      },
      'bank-history-2026-11-29': {'bankBalanceHistory'},
      'seasonal-icons-2026-12-08': {
        'settingsSeasonalIconsTitle',
        'settingsSeasonalIconsDescription',
        'settingsSeasonalIconsLoadError',
        'settingsSeasonalIconsSaveError',
        'settingsSeasonalIconsApplyError',
      },
      'calendar-progress-2026-11-29': {
        'calendarCycleProgressTitle',
        'calendarCycleProgressStart',
      },
      'sms-transfer-2026-11-29': {
        'smsTransferInvalid',
        'smsTransferStale',
        'smsTransferTitle',
        'smsTransferReview',
        'smsTransferConfirm',
        'smsTransferDismiss',
        'smsTransferManual',
        'smsTransferFrom',
        'smsTransferTo',
        'smsTransferNoFee',
        'smsTransferSaved',
        'smsTransferRetry',
        'smsTransferCounterpart',
        'smsTransferNoCounterpart',
        'smsTransferResolvedRequired',
        'smsTransferRefresh',
      },

      'actual-text-evidence-job06': {
        'actualTextConfirmTitle',
        'actualTextConfirmMessage',
        'actualTextDiscardMessage',
        'actualOptionalNote',
        'actualTextLabel',
        'actualTextLatest',
        'actualTextSaveError',
        'actualTextReload',
        'actualTextDiscard',
        'actualTextAdd',
        'actualTextEdit',
        'actualTextRefreshError',
        'actualTextHistoryRetry',
        'actualTextDiscarded',
        'actualTextRevisions',
        'actualTextOriginal',
      },
      'commitment-association-2026-11-24': {
        'commitmentAssociationTitle',
        'commitmentAssociationDisclaimer',
        'commitmentAssociationNone',
        'commitmentAssociationCurrent',
        'commitmentAssociationSelect',
        'commitmentAssociationEmpty',
        'commitmentAssociationSave',
        'commitmentAssociationChange',
        'commitmentAssociationUnlink',
        'commitmentAssociationSaveConfirm',
        'commitmentAssociationUnlinkConfirm',
        'commitmentAssociationSaved',
        'commitmentAssociationError',
        'commitmentAssociationSettlementTitle',
      },
      'finance-correction-history-2026-11-21': {
        'financeShowCorrectionHistory',
        'financeShowCorrectionHistoryDescription',
        'financeCorrectionHistorySaveError',
      },
      'bank-recovery-2026-11-16': {
        'bankRecoveryTitle',
        'bankRecoveryDisclosure',
        'bankRecoveryDone',
        'bankRecoveryEmpty',
        'bankRecoverySource',
        'bankRecoveryEntry',
      },
      'quick-financial-options-2026-11-16': {
        'quickFinancialCurrentDate',
        'quickFinancialCurrentTime',
        'quickFinancialLessOptions',
        'quickFinancialResetTime',
      },
      'sms-detection-2026-11-16': {
        'smsDetectionTitle',
        'smsDetectionBody',
        'smsDetectionMultiple',
        'smsDetectionEnabled',
        'smsDetectionPrivacy',
        'smsDetectionAmounts',
        'smsDetectionFailure',
        'smsDetectionAmountBody',
      },
      'calendar-visibility-2026-11-14': {
        'calendarVisibilityTitle',
        'calendarVisibilityItems',
        'calendarVisibilityDescription',
        'calendarVisibilityCommitments',
        'calendarVisibilityNotes',
        'calendarVisibilityIncome',
        'calendarVisibilityExpense',
        'calendarVisibilityTransfers',
        'calendarVisibilityError',
        'calendarVisibilityLoadError',
        'calendarVisibilityFiltered',
        'calendarTransactionIncome',
        'calendarTransactionExpense',
        'calendarTransactionTransfer',
        'calendarTransactionReversed',
      },
      'transaction-account-correction-2026-11-14': {
        'financeCorrectAccountEffects',
      },
      'finance-account-management-2026-11-14': {
        'financeAccountsTitle',
        'financeAccountsSearch',
        'financeAccountsArchived',
        'financeAccountsNoResults',
        'financeAccountsAll',
        'financeAccountsFilter',
        'financeAccountTransactions',
        'financeAccountsCount',
        'financeTransactionAccountUnavailable',
      },
    };
    for (final group in groups.entries) {
      final markedKeys = catalog.entries
          .where(
            (entry) =>
                entry.key.startsWith('@') &&
                entry.value is Map &&
                (entry.value as Map)['x-planact-introduced'] == group.key,
          )
          .map((entry) => entry.key);
      expect(
        markedKeys,
        unorderedEquals(group.value.map((key) => '@$key')),
        reason: group.key,
      );
      for (final key in group.value) {
        expect(catalog[key], isA<String>(), reason: key);
      }
    }
    expect((catalog['@financeCorrectAccountEffects'] as Map)['placeholders'], {
      'originalAccount': {'type': 'String'},
      'reversalEffect': {'type': 'String'},
      'selectedAccount': {'type': 'String'},
      'correctedEffect': {'type': 'String'},
    });
  });

  test('finance pagination copy is separate from migrated templates', () {
    final messages = {
      'financeTransactionPageRange':
          'تراکنش {start} تا {end} از {total}؛ صفحهٔ {page} از {pages}',
    };
    final markedKeys = catalog.keys.where(
      (key) =>
          key.startsWith('@') &&
          catalog[key] is Map &&
          (catalog[key] as Map)['x-planact-introduced'] ==
              'finance-pagination-2026-11-11',
    );
    expect(markedKeys, unorderedEquals(messages.keys.map((key) => '@$key')));
    for (final entry in messages.entries) {
      expect(catalog[entry.key], entry.value, reason: entry.key);
    }
  });

  test('Today preview copy is explicitly separate from migrated templates', () {
    final groups = {
      'today-relationship-preview-2026-11-11': {
        'todayRelationshipViewAll': 'مشاهدهٔ همه در تعیین ارتباط',
        'todayRelationshipDate': 'تاریخ تراکنش: {date}',
      },
      'today-inbox-preview-2026-11-11': {
        'todayInboxViewAll': 'مشاهدهٔ همه در صندوق بررسی',
      },
    };
    for (final group in groups.entries) {
      final markedKeys = catalog.keys.where(
        (key) =>
            key.startsWith('@') &&
            catalog[key] is Map &&
            (catalog[key] as Map)['x-planact-introduced'] == group.key,
      );
      expect(
        markedKeys,
        unorderedEquals(group.value.keys.map((key) => '@$key')),
      );
      for (final entry in group.value.entries) {
        expect(catalog[entry.key], entry.value, reason: entry.key);
      }
    }
  });

  test('compact tag copy is explicitly separate from migrated templates', () {
    final messages = {
      'tagSelectionChoose': 'انتخاب برچسب‌ها',
      'tagSelectionSearch': 'جست‌وجوی برچسب',
      'tagSelectionEmpty': 'برچسبی پیدا نشد.',
      'tagSelectionRemaining': 'و {count} برچسب دیگر',
      'tagSelectionCreate': 'افزودن برچسب «{label}»',
    };
    final markedKeys = catalog.keys.where(
      (key) =>
          key.startsWith('@') &&
          catalog[key] is Map &&
          (catalog[key] as Map)['x-planact-introduced'] ==
              'compact-tags-2026-11-08',
    );
    expect(markedKeys, unorderedEquals(messages.keys.map((key) => '@$key')));
    for (final entry in messages.entries) {
      expect(catalog[entry.key], entry.value, reason: entry.key);
    }
  });

  test('report card copy is explicitly separate from migrated templates', () {
    final messages = {
      'reportsTransactionMetadata': '{date} · {type}\n{account}',
      'reportsPagePosition': 'صفحهٔ {page} از {pages} · {count} تراکنش',
    };
    final markedKeys = catalog.keys.where(
      (key) =>
          key.startsWith('@') &&
          catalog[key] is Map &&
          (catalog[key] as Map)['x-planact-introduced'] ==
              'reports-cards-2026-11-10',
    );
    expect(markedKeys, unorderedEquals(messages.keys.map((key) => '@$key')));
    for (final entry in messages.entries) {
      expect(catalog[entry.key], entry.value, reason: entry.key);
    }
  });

  test('theme preset copy is explicitly separate from migrated templates', () {
    final messages = {
      'settingsPaletteTitle': 'تم رنگی',
      'settingsPaletteDescription': 'هر تم نسخهٔ روشن و تاریک هماهنگ دارد؛ حالت نمایش را جداگانه انتخاب کنید.',
      'settingsPaletteOriginal': 'اصلی پلن‌اکت',
      'settingsPaletteBlue': 'آبی آرام',
      'settingsPalettePurple': 'بنفش ملایم',
      'settingsPaletteEarth': 'خاکی گرم',
      'settingsPaletteSaveError':
          'ذخیرهٔ تم انجام نشد؛ تم قبلی حفظ شده است. دوباره انتخاب کنید.',
      'settingsPaletteLoadError':
          'خواندن تم ذخیره‌شده انجام نشد. دوباره تلاش کنید.',
    };
    final markedKeys = catalog.keys.where(
      (key) =>
          key.startsWith('@') &&
          catalog[key] is Map &&
          (catalog[key] as Map)['x-planact-introduced'] ==
              'theme-presets-2026-11-09',
    );
    expect(markedKeys, unorderedEquals(messages.keys.map((key) => '@$key')));
    for (final entry in messages.entries) {
      expect(catalog[entry.key], entry.value, reason: entry.key);
    }
  });

  test(
    'default generator preserves literal dollars, quotes and placeholders',
    () {
      final source = generator.render({
        'plain': 'سلام؛ "متن" و \$literal',
        '@plain': {'x-planact-default': true},
        'message': 'مبلغ {amount}؛ نام {name}',
        '@message': {
          'x-planact-default': true,
          'placeholders': {
            'amount': {'type': 'String'},
            'name': {'type': 'String'},
          },
        },
      });
      expect(source, contains(r'\$literal'));
      expect(source, contains('String amount, String name'));
      expect(source, contains(r'${amount}'));
      expect(source, contains(r'${name}'));
      expect(
        () => generator.render({
          'message': '{count, plural, one {جلسه} other {جلسات}}',
          '@message': {
            'x-planact-default': true,
            'placeholders': {
              'count': {'type': 'int'},
            },
          },
        }),
        throwsFormatException,
      );
    },
  );
}
