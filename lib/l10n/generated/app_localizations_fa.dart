// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get bankReportReviewRequired =>
      'پیوند گزارش با تراکنش سازگار نیست. از سابقهٔ گزارش‌ها، اطلاعات گزارش و زمان آن را بررسی کنید؛ اگر تطبیق قبلی وابسته است، ابتدا وابستگی‌های آن را بازیابی کنید.';

  @override
  String get bankLinkMissing => 'تراکنش پیوندخورده پیدا نشد یا یکتا نیست.';

  @override
  String get bankLinkWrongAccount =>
      'تراکنش پیوندخورده متعلق به حساب دیگری است.';

  @override
  String get bankLinkAfterReport =>
      'زمان تراکنش پیوندخورده پس از زمان گزارش است.';

  @override
  String bankCurrentLedger(String amount) {
    return 'موجودی فعلی دفتر: $amount';
  }

  @override
  String bankSubsequentEffect(String count, String amount) {
    return 'اثر خالص $count ثبت پس از گزارش: $amount';
  }

  @override
  String bankPredictedCurrent(String amount) {
    return 'موجودی فعلی پیش‌بینی‌شده پس از تطبیق: $amount';
  }

  @override
  String get bankHistoricalReportHelp =>
      'این گزارش، موجودی بانک در زمان گذشته است، نه استعلام زنده. با وجود ثبت‌های بعدی، موجودی فعلی لزوماً با مبلغ گزارش برابر نیست.';

  @override
  String get bankSavedRefreshFailed =>
      'تغییر ثبت شد، اما تازه‌سازی نمایش انجام نشد. فقط تازه‌سازی را دوباره انجام دهید؛ ثبت تکرار نمی‌شود.';

  @override
  String get bankPeriodRetainedEffects =>
      'گزارش‌های قبلی از مقایسهٔ دورهٔ تازه کنار گذاشته می‌شوند، اما همهٔ تراکنش‌ها، اثر تطبیق‌های قبلی و سابقه‌ها باقی می‌مانند. دورهٔ تازه منتظر گزارش جدیدِ واجد شرایط می‌ماند؛ شروع دوره هیچ پولی را برنمی‌گرداند.';

  @override
  String releaseNotesTitle(String version) {
    return 'تغییرات نسخهٔ $version';
  }

  @override
  String get releaseNotesDismiss => 'متوجه شدم';

  @override
  String get releaseNotesLoadFailed =>
      'دریافت یا نمایش تغییرات نسخه انجام نشد؛ برای تلاش دوباره انتخاب کنید.';

  @override
  String get releaseNotesRememberFailed =>
      'گزارش نمایش داده شد، اما ثبت دیده‌شدن انجام نشد؛ ممکن است دوباره نمایش داده شود.';

  @override
  String get licensesTitle => 'مجوزهای نرم‌افزاری';

  @override
  String get licensesIntroduction =>
      'برای خواندن متن مجوز، نام برنامه یا کتابخانه را انتخاب کنید.';

  @override
  String get licensesLoading => 'در حال خواندن مجوزها…';

  @override
  String get licensesLoadError => 'خواندن مجوزها انجام نشد. دوباره تلاش کنید.';

  @override
  String get licensesEmpty => 'مجوزی برای نمایش وجود ندارد.';

  @override
  String get reportsMonthlyCashEmpty =>
      'در این بازه و با فیلترهای انتخاب‌شده، تراکنش درآمد یا هزینه‌ای وجود ندارد.';

  @override
  String get smsTransferApplyLocal => 'اعمال در بازبینی';

  @override
  String get smsTransferReceiptProposal =>
      'اجزای ناموجود تاریخ یا ساعت از زمان دریافت همین پیامک پیشنهاد شده‌اند.';

  @override
  String smsTransferDefaultUnitProposal(String unit) {
    return 'واحد پیشنهادی از پیش‌فرض برنامه: $unit';
  }

  @override
  String get relatedFinanceHistoricalContext => 'زمینهٔ تاریخی · فقط‌خواندنی';

  @override
  String get relatedTransactionsTitle => 'تراکنش‌های مرتبط';

  @override
  String get relatedCommitmentsTitle => 'تعهدهای مرتبط';

  @override
  String relatedFinanceHistoricalAssociation(String title) {
    return 'سابقهٔ ارتباط توصیفی: $title';
  }

  @override
  String get occurrenceAllocationSuggestion =>
      'پیشنهاد قابل ویرایش: ماندهٔ قابل تخصیص این تراکنش؛ با ذخیره تأیید می‌شود.';

  @override
  String get occurrenceAllocationOriginalShortcut =>
      'مبلغ کل این نوبت برابر مبلغ این تراکنش است';

  @override
  String get occurrenceAllocationChooseOutstanding =>
      'استفاده از ماندهٔ این نوبت';

  @override
  String get occurrenceAllocationCapacityDifference =>
      'ماندهٔ این نوبت کمتر از ماندهٔ تراکنش است؛ مبلغ پیشنهادی کاهش داده نشده است.';

  @override
  String get occurrenceAllocationSheetTitle => 'تخصیص به نوبت انتخاب‌شده';

  @override
  String get commitmentAssociationTitle => 'ارتباط توصیفی با تعهد';

  @override
  String get commitmentAssociationDisclaimer =>
      'این ارتباط فقط توضیح می‌دهد تراکنش مربوط به کدام تعهد است؛ تسویه یا تخصیص مبلغ نیست و باقی‌مانده را از بررسی امروز خارج نمی‌کند.';

  @override
  String get commitmentAssociationNone => 'هنوز ارتباط توصیفی ثبت نشده است.';

  @override
  String commitmentAssociationCurrent(String title) {
    return 'تعهد مرتبط: $title';
  }

  @override
  String get commitmentAssociationSelect => 'انتخاب تعهد برای ارتباط توصیفی';

  @override
  String get commitmentAssociationEmpty => 'تعهدی برای انتخاب وجود ندارد.';

  @override
  String get commitmentAssociationSave => 'ثبت ارتباط توصیفی';

  @override
  String get commitmentAssociationChange => 'تغییر ارتباط توصیفی';

  @override
  String get commitmentAssociationUnlink => 'قطع ارتباط توصیفی';

  @override
  String get commitmentAssociationSaveConfirm =>
      'ارتباط توصیفی با تعهد انتخاب‌شده ثبت شود؟ هیچ مبلغی تخصیص نمی‌یابد و وضعیت تسویه و بررسی باقی‌مانده تغییر نمی‌کند.';

  @override
  String get commitmentAssociationUnlinkConfirm =>
      'ارتباط توصیفی قطع شود؟ سابقه حفظ می‌شود؛ تخصیص‌های واقعی و تراکنش تغییر نمی‌کنند.';

  @override
  String get commitmentAssociationSaved =>
      'ارتباط توصیفی ذخیره شد؛ تسویه تغییری نکرد.';

  @override
  String get commitmentAssociationError =>
      'ارتباط ذخیره نشد. انتخاب شما حفظ شده است؛ دوباره تلاش کنید. اگر اطلاعات تغییر کرده، ابتدا بازخوانی کنید.';

  @override
  String get commitmentAssociationSettlementTitle => 'تخصیص واقعی مبلغ به نوبت';

  @override
  String get scheduleEditPattern => 'ویرایش الگو و پایان تکرار';

  @override
  String get scheduleEditFrequency => 'الگوی تکرار';

  @override
  String get scheduleEditInterval => 'فاصلهٔ تکرار (عدد مثبت)';

  @override
  String get scheduleEditEndDate => 'تاریخ پایان (شامل این روز)';

  @override
  String get scheduleEditTotalCount => 'تعداد کل نوبت‌های برنامه';

  @override
  String get scheduleEditAnchorsPreserved =>
      'تقویم مرجع و روز و ماه مبنای برنامه حفظ می‌شوند. تعداد نوبت، اعتبار جلسه نیست. تغییر مبهم یا جابه‌جایی سوابق محافظت‌شده پذیرفته نمی‌شود.';

  @override
  String get scheduleEditInvalid =>
      'فاصله و تعداد را با عدد مثبت وارد کنید؛ برای الگوی هفتگی روز و برای پایان تاریخی، تاریخ انتخاب کنید.';

  @override
  String get scheduleEditPreview => 'پیش‌نمایش تغییرات';

  @override
  String get scheduleEditConfirm => 'تأیید و ثبت تغییرات';

  @override
  String get scheduleEditPreviewFailed =>
      'پیش‌نمایش آماده نشد؛ ممکن است برنامه تغییر کرده باشد یا این ترکیب با حفظ سوابق ممکن نباشد. ورودی‌ها را بررسی و دوباره پیش‌نمایش بگیرید.';

  @override
  String get scheduleEditSaveFailed =>
      'تغییرات ثبت نشد. پیش‌نویس حفظ شده است؛ برنامه و ورودی‌ها را بررسی و دوباره تلاش کنید. برای تغییر الگو، پیش‌نمایش تازه لازم است.';

  @override
  String scheduleEditPreviewSummary(String boundary, String count) {
    return 'مرز اثر: $boundary؛ $count نوبت ثبت‌شده تغییر می‌کند. زمان‌های جدید در زیر آمده‌اند؛ هنوز چیزی ثبت نشده است.';
  }

  @override
  String get todayTransactionUnconfirmed => 'هنوز ثبت نشده';

  @override
  String get todayTransactionRemainder => 'مبلغ بدون ارتباط';

  @override
  String todayTransactionTotal(String amount) {
    return 'کل تراکنش: $amount';
  }

  @override
  String get todayTransactionDateNeedsReview =>
      'تاریخ تراکنش نیاز به بررسی دارد';

  @override
  String todayTransactionReviewedDate(String date) {
    return 'تاریخ بازبینی‌شده: $date';
  }

  @override
  String get sequentialReviewFinished => 'بررسی این نوبت تمام شد.';

  @override
  String get sequentialReviewFailed =>
      'تصمیم ثبت‌شده حفظ شد، اما بازکردن مورد بعدی ممکن نشد. فهرست را تازه کنید و دوباره ادامه دهید.';

  @override
  String sequentialReviewRemaining(String count) {
    return 'بررسی پیوسته؛ $count مورد بعد از این باقی مانده است. برای خروج، بازگشت یا لغو را بزنید.';
  }

  @override
  String get bankBalanceBackdatedBlocked =>
      'این ثبت بر بازهٔ تطبیق‌شده اثر دارد. ابتدا ثبت تطبیق حساب را از فهرست تراکنش‌ها برگشت دهید، سپس دوباره تلاش کنید.';

  @override
  String get bankBalanceStale =>
      'اطلاعات حساب تغییر کرده یا اطلاعات کافی نیست. صفحه را تازه کنید و دوباره بررسی کنید.';

  @override
  String get bankBalanceKnownFee => 'کارمزد مشخص بانک';

  @override
  String get bankBalanceUnknownAdjustment => 'تعدیل اختلاف نامعلوم حساب';

  @override
  String get bankBalanceReported => 'آخرین ماندهٔ گزارش‌شدهٔ بانک از پیامک';

  @override
  String get bankBalanceAmbiguous =>
      'گزارش ناقص یا مانده‌های هم‌زمان ناسازگارند؛ تطبیق امن ممکن نیست.';

  @override
  String get bankBalanceReconcile => 'مقایسه با موجودی بانک';

  @override
  String get bankBalanceLedgerAtReport => 'ماندهٔ دفتر تا زمان گزارش';

  @override
  String get bankBalanceDifference => 'اختلاف گزارش و دفتر';

  @override
  String get bankBalanceDisclosure =>
      'این گزارش تاریخی است، نه موجودی زندهٔ بانک. فقط با انتخاب دلیل و تأیید، یک ثبت جدید ایجاد می‌شود. برای ورود ثبت قدیمی‌تر باید ابتدا ثبت تطبیق را برگشت دهید.';

  @override
  String get bankBalanceConfirm => 'تأیید ثبت اختلاف';

  @override
  String get bankBalanceSaved =>
      'تطبیق حساب ثبت شد؛ برگشت از عملیات همان تراکنش در دسترس است.';

  @override
  String get bankBalanceFailure =>
      'ثبت تطبیق انجام نشد. اطلاعات را تازه کنید و دوباره تلاش کنید.';

  @override
  String get todayRelationshipViewAll => 'مشاهدهٔ همه در تعیین ارتباط';

  @override
  String todayRelationshipDate(String date) {
    return 'تاریخ تراکنش: $date';
  }

  @override
  String get todayInboxViewAll => 'مشاهدهٔ همه در صندوق بررسی';

  @override
  String reportsTransactionMetadata(String date, String type, String account) {
    return '$date · $type\n$account';
  }

  @override
  String reportsPagePosition(String page, String pages, String count) {
    return 'صفحهٔ $page از $pages · $count تراکنش';
  }

  @override
  String get settingsPaletteTitle => 'تم رنگی';

  @override
  String get settingsPaletteDescription =>
      'هر تم نسخهٔ روشن و تاریک هماهنگ دارد؛ حالت نمایش را جداگانه انتخاب کنید.';

  @override
  String get settingsPaletteOriginal => 'اصلی پلن‌اکت';

  @override
  String get settingsPaletteBlue => 'آبی آرام';

  @override
  String get settingsPalettePurple => 'بنفش ملایم';

  @override
  String get settingsPaletteEarth => 'خاکی گرم';

  @override
  String get settingsPaletteSaveError =>
      'ذخیرهٔ تم انجام نشد؛ تم قبلی حفظ شده است. دوباره انتخاب کنید.';

  @override
  String get settingsPaletteLoadError =>
      'خواندن تم ذخیره‌شده انجام نشد. دوباره تلاش کنید.';

  @override
  String get tagSelectionChoose => 'انتخاب برچسب‌ها';

  @override
  String get tagSelectionSearch => 'جست‌وجوی برچسب';

  @override
  String get tagSelectionEmpty => 'برچسبی پیدا نشد.';

  @override
  String tagSelectionRemaining(String count) {
    return 'و $count برچسب دیگر';
  }

  @override
  String tagSelectionCreate(String label) {
    return 'افزودن برچسب «$label»';
  }

  @override
  String get appLockAuthenticationReason =>
      'برای ورود به پلن‌اکت هویت خود را تأیید کنید.';

  @override
  String get appLockLockAndAuthenticateMessage =>
      'احراز هویت انجام نشد. برای تلاش دوباره دکمه را بزنید.';

  @override
  String get appLockLockAndAuthenticateMessage2 =>
      'احراز هویت در دسترس نیست. قفل دستگاه را بررسی و دوباره تلاش کنید.';

  @override
  String get appLockLockedTitle => 'پلن‌اکت قفل است';

  @override
  String get appLockContinuePrompt => 'برای ادامه، هویت خود را تأیید کنید.';

  @override
  String get appLockChecking => 'در حال بررسی…';

  @override
  String get appLockUnlock => 'باز کردن قفل';

  @override
  String get backupApplicationScopeStartMessage =>
      'دادهٔ واردشدهٔ تعطیلات قابل بررسی نیست؛ تقویم پایه نمایش داده می‌شود. دادهٔ قبلی حفظ شده است؛ برای بازیابی فایل با پشتیبانی تماس بگیرید.';

  @override
  String get backupApplicationScopeStartMessage2 =>
      'یادآوری‌ها ذخیره شده‌اند، اما مجوز اعلان یا زنگ دقیق فعال نیست. از تنظیمات یادآوری‌ها را فعال کنید.';

  @override
  String get backupApplicationScopeStartMessage3 =>
      'آماده‌سازی امن اطلاعات ممکن نشد. دوباره تلاش کنید.';

  @override
  String get backupApplicationScopeExclusiveMessage =>
      'عملیات پشتیبان‌گیری یا بازیابی با موفقیت انجام شد.';

  @override
  String get backupApplicationScopeExclusiveMessage2 =>
      'عملیات انجام نشد. فایل، فضای ذخیره‌سازی و کلید بازیابی (یا کلید نصب اصلی برای فایل قدیمی) را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get backupApplicationScopeBuildSemanticsLabel =>
      'در حال آماده‌سازی اطلاعات';

  @override
  String get backupApplicationScopeBuildChildren =>
      'بازیابی امن نیاز به تلاش دوباره دارد.';

  @override
  String get commonRetry => 'تلاش دوباره';

  @override
  String get planactAppLoadMoneyUnitMessage =>
      'خواندن واحد پول انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get planactAppLoadAppLockSettingMessage =>
      'خواندن تنظیمات قفل برنامه ممکن نشد. دوباره تلاش کنید.';

  @override
  String get appName => 'پلن‌اکت';

  @override
  String get planactAppMaintainSchedulesContent =>
      'زمان‌بندی ثبت شده است؛ هماهنگی یادآوری دوباره تلاش می‌شود.';

  @override
  String get planactAppMaintainSchedulesMessage =>
      'ادامهٔ زمان‌بندی یا هماهنگی یادآوری انجام نشد. با بازگشت به برنامه دوباره تلاش می‌شود.';

  @override
  String get planactAppRefreshMessage =>
      'بارگذاری اقدامات انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get planactAppOpenRelationshipMessage => 'ارتباط تراکنش ثبت شد.';

  @override
  String get planactAppOpenInboxTitle => 'صندوق ورودی';

  @override
  String get planactAppSaveCapturedCommitmentMessage =>
      'تعهد و برچسب‌ها ذخیره شدند؛ نمایش اطلاعات به‌روز نشد.';

  @override
  String get planactAppSaveCapturedCommitmentMessage2 =>
      'تعهد ذخیره شد؛ هماهنگ‌سازی یادآوری هنوز انجام نشده است. مجوزهای یادآوری را در تنظیمات بررسی کنید؛ با بازکردن دوباره برنامه، هماهنگ‌سازی تکرار می‌شود.';

  @override
  String get planactAppShowQuickFinancialEntryMessage =>
      'ابتدا یک حساب اضافه کنید.';

  @override
  String get planactAppSaveQuickFinancialEntryMessage => 'درآمد ثبت شد.';

  @override
  String get planactAppSaveQuickFinancialEntryMessage2 => 'هزینه ثبت شد.';

  @override
  String get planactAppSaveQuickFinancialEntryMessage3 =>
      'تراکنش و برچسب‌ها ذخیره شدند؛ نمایش اطلاعات به‌روز نشد.';

  @override
  String get planactAppShowQuickTransferMessage =>
      'برای انتقال، دست‌کم دو حساب فعال لازم است.';

  @override
  String get planactAppShowQuickTransferMessage2 => 'انتقال ثبت شد.';

  @override
  String get planactAppShowQuickTransferMessage3 =>
      'ثبت انتقال انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get planactAppShowCommitmentDetailsTitle => 'تکمیل تعهد';

  @override
  String get planactAppShowCommitmentDetailsTitle2 => 'توقف موقت';

  @override
  String get planactAppShowCommitmentDetailsTitle3 => 'ادامه';

  @override
  String get planactAppShowCommitmentDetailsTitle4 => 'لغو تعهد';

  @override
  String get planactAppShowCommitmentDetailsTitle5 => 'بایگانی';

  @override
  String get planactAppShowCommitmentDetailsTitle6 => 'بازگردانی از بایگانی';

  @override
  String get planactAppShowCommitmentDetailsTitle7 => 'جزئیات و ویرایش';

  @override
  String get planactAppApplyStatusContent =>
      'ذخیرهٔ وضعیت انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get planactAppRestoreCommitmentContent =>
      'تعهد از بایگانی بازگردانی شد.';

  @override
  String get planactAppRestoreCommitmentContent2 =>
      'بازگردانی تعهد انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get planactAppShowTimelineTitle => 'خط زمانی تعهدات باقی‌مانده';

  @override
  String get planactAppShowTimelineContent => 'تعهد باقی‌مانده‌ای وجود ندارد.';

  @override
  String get planactAppShowTimelineSubtitle => 'زمان‌بندی در دسترس نیست';

  @override
  String planactAppShowTimelineSubtitle2(String value1, String value2) {
    return '$value1 · $value2';
  }

  @override
  String get commitmentBrowseExpand => 'نمایش تمام‌صفحه';

  @override
  String get commitmentBrowseOpenError =>
      'نمایش جزئیات انجام نشد؛ برای تلاش دوباره تعهد را انتخاب کنید.';

  @override
  String get commitmentBrowseCollapse => 'نمایش کوچک‌تر';

  @override
  String get commonClose => 'بستن';

  @override
  String planactAppFormatDateMessage(
    String value1,
    String value2,
    String value3,
  ) {
    return '$value1 $value2، $value3';
  }

  @override
  String get planactAppArchiveCommitmentContent => 'تعهد بایگانی شد.';

  @override
  String get planactAppArchiveCommitmentContent2 =>
      'بایگانی انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get commonToday => 'امروز';

  @override
  String get navigationCalendar => 'تقویم';

  @override
  String get planactAppTitlesMessage => 'مدیریت مالی';

  @override
  String get navigationMore => 'بیشتر';

  @override
  String get planactAppBuildTooltip => 'گزینه‌های بیشتر';

  @override
  String get planactAppBuildTitle => 'افزودن تعهد';

  @override
  String get planactAppBuildTitle2 => 'خط زمانی تعهدات';

  @override
  String get planactAppBuildTitle3 => 'گزارش‌ها';

  @override
  String get commonQuickAdd => 'افزودن سریع';

  @override
  String get navigationFinance => 'مالی';

  @override
  String get planactAppConfirmLeaveTitle => 'تغییرات ذخیره نشده';

  @override
  String get planactAppConfirmLeaveContent =>
      'تغییرات ذخیره نشده‌اند. خارج می‌شوید؟';

  @override
  String get planactAppConfirmLeaveActions => 'ادامهٔ ویرایش';

  @override
  String get planactAppConfirmLeaveActions2 => 'خروج بدون ذخیره';

  @override
  String get planactAppSaveContent =>
      'ذخیرهٔ تغییرات انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get planactAppBuildTitle4 => 'جزئیات تعهد';

  @override
  String planactAppBuildChildren(String value1) {
    return 'وضعیت: $value1';
  }

  @override
  String planactAppBuildChildren2(String value1) {
    return 'نوع: $value1';
  }

  @override
  String get planactAppBuildLabelText => 'عنوان';

  @override
  String get planactAppBuildLabelText2 => 'توضیحات';

  @override
  String get planactAppBuildLabelText3 => 'اولویت';

  @override
  String get planactAppBuildChildren3 => 'نوبت‌ها';

  @override
  String get planactAppBuildContent =>
      'زمان ذخیره شد؛ هماهنگ‌سازی یادآوری در انتظار است.';

  @override
  String get planactAppBuildContent2 => 'زمان ذخیره شد؛ سوابق قبلی محفوظ است.';

  @override
  String get planactAppBuildContent3 =>
      'تغییر زمان انجام نشد. نوبت‌های گذشته، دستی یا تغییر تاریخ سری ماهانه و سالانه قابل ویرایش نیستند؛ نوبت را دوباره بررسی کنید.';

  @override
  String get planactAppBuildTitle5 => 'انتظار مالی نوبت‌ها';

  @override
  String get planactAppBuildChildren4 =>
      'برای هر نوبتِ این تعهد، مبلغ جداگانه و اختیاری ثبت کنید.';

  @override
  String get commonSave => 'ذخیره';

  @override
  String get planactAppDateLabelMessage => 'تاریخ نوبت مشخص نشده است';

  @override
  String get planactAppBuildSubtitle =>
      'برای ثبت یا ویرایش انتظار مالی باز کنید';

  @override
  String get planactAppCommitmentStatusActive => 'فعال';

  @override
  String get planactAppCommitmentStatusPaused => 'متوقف‌شده';

  @override
  String get planactAppCommitmentStatusCompleted => 'تکمیل‌شده';

  @override
  String get occurrenceCancelled => 'لغوشده';

  @override
  String get planactAppCommitmentStatusArchived => 'بایگانی‌شده';

  @override
  String get planactAppCommitmentKindOneOff => 'یک‌باره';

  @override
  String get planactAppCommitmentKindRecurring => 'تکرارشونده';

  @override
  String get planactAppCommitmentPriorityLow => 'کم';

  @override
  String get planactAppCommitmentPriorityNormal => 'عادی';

  @override
  String get planactAppCommitmentPriorityHigh => 'زیاد';

  @override
  String get planactAppCommitmentPriorityUrgent => 'فوری';

  @override
  String get planactAppBuildSubtitle2 =>
      'عملکرد، پرداخت‌ها و اعتبار با فیلتر تاریخ و هشتگ';

  @override
  String get planactAppBuildSubtitle3 =>
      'بررسی پیام‌های واردشده پیش از ثبت مالی';

  @override
  String get planactAppBuildTitle6 => 'تنظیمات';

  @override
  String get planactAppBuildSubtitle4 => 'نمایش، امنیت و مجوزهای برنامه';

  @override
  String get helpFaqPageTitle => 'راهنما و سوالات متداول';

  @override
  String get helpFaqPageSubtitle =>
      'پاسخ پرسش‌های رایج دربارهٔ قابلیت‌های پلن‌اکت';

  @override
  String get commitmentIdentityPaletteCommitmentColorTeal => 'سبزآبی';

  @override
  String get commitmentIdentityPaletteCommitmentColorBlue => 'آبی';

  @override
  String get commitmentIdentityPaletteCommitmentColorIndigo => 'نیلی';

  @override
  String get commitmentIdentityPaletteCommitmentColorViolet => 'بنفش';

  @override
  String get commitmentIdentityPaletteCommitmentColorRose => 'صورتی';

  @override
  String get commitmentIdentityPaletteCommitmentColorAmber => 'کهربایی';

  @override
  String get commitmentIdentityPaletteCommitmentColorOlive => 'زیتونی';

  @override
  String get commitmentIdentityPaletteCommitmentColorCyan => 'فیروزه‌ای';

  @override
  String get jalaliMonthFarvardin => 'فروردین';

  @override
  String get jalaliMonthOrdibehesht => 'اردیبهشت';

  @override
  String get jalaliMonthKhordad => 'خرداد';

  @override
  String get jalaliMonthTir => 'تیر';

  @override
  String get jalaliMonthMordad => 'مرداد';

  @override
  String get jalaliMonthShahrivar => 'شهریور';

  @override
  String get jalaliMonthMehr => 'مهر';

  @override
  String get jalaliMonthAban => 'آبان';

  @override
  String get jalaliMonthAzar => 'آذر';

  @override
  String get jalaliMonthDey => 'دی';

  @override
  String get jalaliMonthBahman => 'بهمن';

  @override
  String get jalaliMonthEsfand => 'اسفند';

  @override
  String get weekdaySaturday => 'شنبه';

  @override
  String get weekdaySunday => 'یکشنبه';

  @override
  String get weekdayMonday => 'دوشنبه';

  @override
  String get weekdayTuesday => 'سه‌شنبه';

  @override
  String get weekdayWednesday => 'چهارشنبه';

  @override
  String get weekdayThursday => 'پنجشنبه';

  @override
  String get weekdayFriday => 'جمعه';

  @override
  String get weekdayShortSaturday => 'ش';

  @override
  String get weekdayShortSunday => 'ی';

  @override
  String get weekdayShortMonday => 'د';

  @override
  String get weekdayShortTuesday => 'س';

  @override
  String get weekdayShortWednesday => 'چ';

  @override
  String get weekdayShortThursday => 'پ';

  @override
  String get weekdayShortFriday => 'ج';

  @override
  String persianDateFormatterDateMessage(
    String value1,
    String value2,
    String value3,
  ) {
    return '$value1، $value2 $value3';
  }

  @override
  String get commonTomorrow => 'فردا';

  @override
  String get commonYesterday => 'دیروز';

  @override
  String get currencyRial => 'ریال';

  @override
  String get currencyToman => 'تومان';

  @override
  String get commonCancel => 'انصراف';

  @override
  String get planactJalaliDatePickerCalendarHolidayKindWeekend =>
      'تعطیلی هفتگی';

  @override
  String get planactJalaliDatePickerKindLabelMessage => 'تعطیل رسمی';

  @override
  String get planactJalaliDatePickerCalendarHolidayKindSpecial => 'تعطیلی خاص';

  @override
  String get planactJalaliDatePickerBuildTooltip => 'ماه قبل';

  @override
  String get planactJalaliDatePickerBuildTooltip2 => 'ماه بعد';

  @override
  String get commonListSeparator => '، ';

  @override
  String get planactJalaliDatePickerBuildTitle => 'منبع و جزئیات تعطیلات';

  @override
  String planactJalaliDatePickerBuildChildren(
    String value1,
    String value2,
    String value3,
    String value4,
  ) {
    return '$value1\nمنبع: $value2\nنسخه: $value3\nمحدوده: $value4';
  }

  @override
  String get planactJalaliDatePickerBuildChildren2 =>
      'پوشش تعطیلات رسمی این سال کامل نیست؛ نبود نشانهٔ تعطیلی به معنی روز کاری قطعی نیست.';

  @override
  String get planactJalaliDatePickerBuildActions => 'تأیید تاریخ';

  @override
  String get actualUseCasesBuildExplanation =>
      'برای این برنامه هنوز نتیجه‌ای ثبت نشده است.';

  @override
  String get actualUseCasesActualOutcomeCompleted => 'برنامه انجام شد.';

  @override
  String get actualUseCasesActualOutcomeAttended => 'حضور ثبت شد.';

  @override
  String get actualUseCasesActualOutcomeCancelled => 'برنامه لغو شد.';

  @override
  String get actualUseCasesActualOutcomeMissed => 'برنامه از دست رفت.';

  @override
  String get actualUseCasesActualOutcomeNoShow => 'عدم حضور ثبت شد.';

  @override
  String get actualUseCasesActualOutcomePartial =>
      'برنامه به‌صورت ناقص انجام شد.';

  @override
  String get actualUseCasesActualOutcomeReopened =>
      'نتیجه بازگردانی شد؛ سابقهٔ قبلی محفوظ است.';

  @override
  String get localAiFallbackExplanation =>
      'هوش مصنوعی محلی در دسترس یا قابل اعتماد نبود؛ نتیجه قطعی‌پذیر استفاده شد.';

  @override
  String get localAiFallbackExplanation2 =>
      'هوش مصنوعی اختیاری خاموش است؛ نتیجه قطعی‌پذیر استفاده شد.';

  @override
  String get localAiEvaluateExplanation =>
      'خلاصه اختیاری روی دستگاه تولید شد؛ داده‌های قطعی‌پذیر همچنان مبنای نتیجه هستند.';

  @override
  String automationDetectExplanation(String value1, String value2) {
    return 'پرداخت‌های $value1گانه با فاصله تقریبی $value2 روز و مبلغ مشابه شناسایی شد.';
  }

  @override
  String get automationScoreMessage => 'واحد پول یکسان است';

  @override
  String get automationScoreMessage2 => 'مبلغ در محدوده قابل قبول است';

  @override
  String get automationScoreMessage3 => 'نام پذیرنده یکسان است';

  @override
  String get automationScoreMessage4 => 'تاریخ‌ها نزدیک هستند';

  @override
  String get automationSuggestExplanation =>
      'دسته‌بندی بر اساس تطبیق دقیق نام پذیرنده پیشنهاد شد؛ تأیید کاربر لازم است.';

  @override
  String get predictiveForecastMessage => 'نباید پیش از ابتدای بازه باشد.';

  @override
  String predictiveForecastExplanation(String value1, String value2) {
    return 'برآورد قطعی‌پذیر بر پایه $value1 پرداخت دوره‌ای با فاصله $value2 روز است.';
  }

  @override
  String predictiveAssessMessage(String value1) {
    return '$value1 مورد عقب‌افتاده وجود دارد';
  }

  @override
  String predictiveAssessMessage2(String value1) {
    return '$value1 مورد اخیر انجام نشده است';
  }

  @override
  String get predictiveAssessMessage3 => 'سررسید تا سه روز آینده است';

  @override
  String get predictiveAssessMessage4 => 'موجودی قابل تخصیص کافی نیست';

  @override
  String get predictiveDetectExplanation =>
      'مبلغ با میانه پرداخت‌های قبلی همین پذیرنده تفاوت معنادار دارد؛ فقط نیازمند بررسی کاربر است.';

  @override
  String get fileBackupActionsPathDialogTitle => 'ذخیره نسخه پشتیبان';

  @override
  String get fileBackupActionsResultDialogTitle => 'انتخاب نسخه پشتیبان';

  @override
  String get backupSettingsCardConfirmedTitle => 'بازیابی نسخه پشتیبان؟';

  @override
  String get backupSettingsCardConfirmedTitle2 => 'ذخیره نسخه پشتیبان؟';

  @override
  String get backupSettingsCardConfirmedContent =>
      'تمام اطلاعات فعلی با اطلاعات فایل جایگزین می‌شود. پیش از جایگزینی، نسخه ایمنی ساخته می‌شود. فایل جدید به کلید بازیابی خودش نیاز دارد؛ فایل قدیمی فقط با کلید نصب اصلی قابل بازیابی است.';

  @override
  String get backupSettingsCardConfirmedContent2 =>
      'این فایل حاوی اطلاعات شخصی و مالی رمزنگاری‌شده است؛ آن را در محل امن نگه دارید. متن خام پیامک‌ها صادر نمی‌شود. در مرحله بعد کلید مستقل این نسخه نمایش داده می‌شود؛ آن را جدا و امن نگه دارید.';

  @override
  String get backupSettingsCardConfirmedActions => 'تأیید بازیابی';

  @override
  String get backupSettingsCardConfirmedActions2 => 'تأیید ذخیره';

  @override
  String get backupSettingsCardRunContent => 'اطلاعات با موفقیت بازیابی شد.';

  @override
  String get backupSettingsCardRunContent2 => 'نسخه پشتیبان ذخیره شد.';

  @override
  String get backupSettingsCardRunMessage =>
      'عملیات انجام نشد. فایل، کلید بازیابی و فضای ذخیره‌سازی را بررسی کنید و دوباره تلاش کنید. فایل قدیمی به کلید نصب اصلی نیاز دارد.';

  @override
  String get backupSettingsCardBuildTitle => 'پشتیبان‌گیری و بازیابی';

  @override
  String get backupSettingsCardBuildSubtitle =>
      'نسخه رمزنگاری‌شده محلی؛ بدون متن خام پیامک';

  @override
  String get backupSettingsCardBuildSemanticsLabel =>
      'در حال پشتیبان‌گیری یا بازیابی';

  @override
  String get backupSettingsCardBuildTitle2 => 'بازیابی از فایل';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyTitle =>
      'کلید بازیابی این نسخه';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyChildren =>
      'این کلید را در محل امن و جدا از فایل پشتیبان نگه دارید. هر نسخه کلید تازه‌ای دارد. برای بازیابی روی نصب جدید فقط فایل و همین کلید لازم است. برنامه کلید را نگه نمی‌دارد.';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyChildren2 =>
      'اگر کلید گم شود، این نسخهٔ پشتیبان دیگر قابل بازیابی نیست.';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyOnPressed => 'کلید کپی شد.';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyOnPressed2 =>
      'کپی کلید انجام نشد. دوباره تلاش کنید.';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyLabel => 'کپی کلید';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyChildren3 =>
      'کلید حساس است؛ برنامه‌های دیگر ممکن است به کلیپ‌بورد دسترسی داشته باشند.';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyChildren4 =>
      'در حال کپی کلید…';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyTitle2 =>
      'کلید را جدا و امن نگه داشتم و خطر گم‌شدن آن را می‌پذیرم.';

  @override
  String get recoveryKeyDialogsConfirmRecoveryKeyActions =>
      'ادامه و ذخیره فایل';

  @override
  String get recoveryKeyDialogsRequestRecoveryKeyTitle => 'ورود کلید بازیابی';

  @override
  String get recoveryKeyDialogsRequestRecoveryKeyChildren =>
      'کلید همین فایل را وارد کنید. بدون کلید درست، اطلاعات فعلی جایگزین نمی‌شود.';

  @override
  String get recoveryKeyDialogsRequestRecoveryKeyLabelText => 'کلید بازیابی';

  @override
  String get recoveryKeyDialogsRequestRecoveryKeyOnPressed =>
      'کلید کامل و دقیق را وارد کنید.';

  @override
  String get recoveryKeyDialogsRequestRecoveryKeyActions =>
      'بازیابی با این کلید';

  @override
  String get recoveryKeyDialogsConfirmLegacyBackupTitle =>
      'نسخه قدیمی وابسته به نصب';

  @override
  String get recoveryKeyDialogsConfirmLegacyBackupContent =>
      'این فایل قالب ۱ است و فقط با کلید نصب اصلی بازیابی می‌شود. کلید بازیابی جدید برای آن کار نمی‌کند. پس از حذف نصب یا از دست رفتن دستگاه ممکن است قابل بازیابی نباشد. فایل قدیمی بازنویسی نمی‌شود.';

  @override
  String get recoveryKeyDialogsConfirmLegacyBackupActions =>
      'ادامه با کلید نصب اصلی';

  @override
  String get holidayPackageServiceLoadMessage =>
      'دادهٔ واردشدهٔ تعطیلات قابل بررسی نیست. دادهٔ قبلی حفظ شده است؛ برای بازیابی فایل با پشتیبانی تماس بگیرید.';

  @override
  String get holidayPackageServiceLoadVerifiedMessage =>
      'دادهٔ ذخیره‌شدهٔ تعطیلات معتبر نیست. بسته‌ها را از منبع مورد اعتماد دوباره وارد کنید.';

  @override
  String get holidayPackageServiceValidateReplacementMessage =>
      'امضای این بسته با ناشر مورد اعتماد شما یکسان نیست.';

  @override
  String get holidayPackageServiceValidateReplacementMessage2 =>
      'این نسخه یا نسخهٔ جدیدتر این سال قبلاً نصب شده است.';

  @override
  String get holidayPackageServiceInstallMessage =>
      'ورود بستهٔ دیگری در حال انجام است.';

  @override
  String get holidayPackageServiceInstallMessage2 =>
      'اعتماد به ناشر باید به‌صورت صریح تأیید شود.';

  @override
  String get fileHolidayPackageSourceResultDialogTitle =>
      'انتخاب بستهٔ تعطیلات';

  @override
  String get fileHolidayPackageSourcePickMessage =>
      'فایل انتخاب‌شده در دسترس نیست.';

  @override
  String get fileHolidayPackageSourcePickMessage2 =>
      'حجم بسته بیش از حد مجاز است.';

  @override
  String get sqliteHolidayPackageStoreSaveMessage =>
      'ناشر یا نسخهٔ بسته با دادهٔ ذخیره‌شده سازگار نیست.';

  @override
  String get sqliteHolidayPackageStoreSaveMessage2 =>
      'دادهٔ تعطیلات هم‌زمان تغییر کرده است؛ دوباره تلاش کنید.';

  @override
  String get sqliteHolidayPackageStoreSaveMessage3 =>
      'دادهٔ ذخیره‌شده معتبر نیست.';

  @override
  String get holidayDataPackageVerifyMessage =>
      'بسته معتبر نیست؛ امضا، ساختار یا پوشش کامل سال را بررسی کنید.';

  @override
  String get holidayProviderHolidaysForTitle => 'تعطیلی هفتگی (جمعه)';

  @override
  String get calendarCommitmentCardBuildChildren =>
      'جزئیات رخداد در دسترس نیست.';

  @override
  String calendarCommitmentCardBuildText(String value1) {
    return 'ساعت $value1';
  }

  @override
  String get calendarCommitmentCardBuildText2 => 'تمام‌روز (بدون ساعت)';

  @override
  String get calendarCommitmentCardRemindersMessage => 'بدون یادآوری';

  @override
  String calendarCommitmentCardRemindersMessage2(String value1) {
    return 'یادآوری: $value1';
  }

  @override
  String get calendarPageToggleLabel => 'ماه';

  @override
  String get calendarPageToggleLabel2 => 'هفته';

  @override
  String get calendarPageDateButtonLabel => 'رفتن به تاریخ';

  @override
  String get calendarPageBuildTooltip => 'هفته قبل';

  @override
  String get calendarPageBuildTooltip2 => 'هفته بعد';

  @override
  String get calendarPageBuildChildren =>
      'دادهٔ تعطیلات رسمی این سال کامل نیست؛ تعطیلات قمری نمایش داده نمی‌شوند. نبودن نشان تعطیلی به معنی روز کاری قطعی نیست.';

  @override
  String get calendarPageBuildChildren2 => 'در حال بارگذاری رخدادهای ماه…';

  @override
  String get calendarPageBuildChildren3 => 'بارگذاری رخدادهای ماه انجام نشد.';

  @override
  String get calendarPageBuildChildren4 => 'برای این ماه تعهدی ثبت نشده است.';

  @override
  String get calendarPageBuildLabel => 'نمایش فهرست روز انتخاب‌شده';

  @override
  String get calendarPageMarkerPainterText => 'تعهد';

  @override
  String get calendarPageHolidayHeightMessage => 'تعطیل';

  @override
  String get calendarPageBuildChildren5 => 'فهرست رخدادها هنوز در دسترس نیست.';

  @override
  String get calendarPageBuildChildren6 => 'برای این روز تعهدی ثبت نشده است.';

  @override
  String calendarPageHolidayLabelMessage(String value1) {
    return 'تعطیل رسمی: $value1';
  }

  @override
  String calendarPageCalendarHolidayKindSpecial(String value1, String value2) {
    return 'تعطیلی موردی ($value1): $value2';
  }

  @override
  String get calendarPageSelectionLabelMessage => '، انتخاب‌شده';

  @override
  String get calendarPageTodayLabelMessage => '، امروز';

  @override
  String calendarPageHolidayLabelMessage2(String value1) {
    return '، $value1';
  }

  @override
  String get calendarPageCountLabelMessage => 'بدون تعهد';

  @override
  String calendarPageCountLabelMessage2(String value1) {
    return '$value1 تعهد';
  }

  @override
  String calendarPageBuildLabel2(
    String value1,
    String value2,
    String value3,
    String value4,
    String value5,
    String value6,
  ) {
    return '$value1$value2$value3$value4، $value5، $value6، نمایش فهرست روز';
  }

  @override
  String get holidayPackageSettingsCardApprovedTitle => 'تأیید بستهٔ تعطیلات';

  @override
  String holidayPackageSettingsCardApprovedChildren(
    String value1,
    String value2,
  ) {
    return 'سال $value1 · نسخه $value2';
  }

  @override
  String holidayPackageSettingsCardApprovedChildren2(String value1) {
    return 'منبع: $value1';
  }

  @override
  String get holidayPackageSettingsCardApprovedChildren3 => 'اثر انگشت ناشر:';

  @override
  String get holidayPackageSettingsCardApprovedChildren4 =>
      'این ناشر هنوز مورد اعتماد شما نیست. اثر انگشت را از یک مسیر مستقل با ناشر بررسی کنید. تأیید، این کلید را برای بسته‌های بعدی مورد اعتماد قرار می‌دهد؛ امضا به معنی تأیید رسمی منبع نیست.';

  @override
  String get holidayPackageSettingsCardApprovedChildren5 =>
      'امضا با ناشر مورد اعتماد یکسان است. دادهٔ این سال جایگزین می‌شود.';

  @override
  String get holidayPackageSettingsCardApprovedChildren6 =>
      'رخدادها، یادآورها و سوابق شما تغییر نمی‌کنند. بسته‌ها در نسخهٔ پشتیبان شخصی نیستند؛ فایل اصلی را نگه دارید.';

  @override
  String get holidayPackageSettingsCardApprovedActions =>
      'تأیید ناشر و ورود بسته';

  @override
  String get holidayPackageSettingsCardApprovedActions2 => 'ورود بسته';

  @override
  String get holidayPackageSettingsCardImportMessage =>
      'بستهٔ تعطیلات ذخیره شد و بدون اینترنت در دسترس است.';

  @override
  String get holidayPackageSettingsCardImportMessage2 =>
      'ورود بسته انجام نشد. فایل و فضای ذخیره‌سازی را بررسی کنید؛ دادهٔ قبلی حفظ شده است.';

  @override
  String get holidayDataCoverageTitle => 'سال‌ها و منابع تعطیلات';

  @override
  String holidayDataCoveredYears(String years) {
    return 'سال‌های دارای پوشش کامل: $years';
  }

  @override
  String holidayDataYearOrigin(String year, String origin) {
    return 'سال $year؛ $origin';
  }

  @override
  String get holidayDataOriginBundled => 'همراه برنامه';

  @override
  String get holidayDataOriginImported => 'بستهٔ واردشده';

  @override
  String holidayDataRevision(String revision) {
    return 'بازبینی $revision';
  }

  @override
  String get holidayDataMissingCoverage =>
      'برای سال‌هایی که در این فهرست نیستند، پوشش کامل تعطیلات رسمی نداریم؛ نبود نشانهٔ تعطیلی به معنی روز کاری قطعی نیست.';

  @override
  String get holidayPackageSettingsCardBuildTitle => 'دادهٔ تعطیلات';

  @override
  String get holidayPackageSettingsCardBuildSubtitle =>
      'ورود سال‌های جدید بدون به‌روزرسانی برنامه';

  @override
  String holidayPackageSettingsCardBuildSubtitle2(String value1) {
    return 'بسته‌های نصب‌شده: $value1';
  }

  @override
  String get holidayPackageSettingsCardBuildSemanticsLabel =>
      'در حال بررسی و ذخیرهٔ بسته';

  @override
  String get holidayPackageSettingsCardBuildLabel => 'در حال ورود بسته…';

  @override
  String get holidayPackageSettingsCardBuildLabel2 => 'ورود بسته از فایل';

  @override
  String get plannedOccurrenceWidgetsBuildTitle => 'پیش‌نمایش برنامه';

  @override
  String get plannedOccurrenceWidgetsBuildSubtitle => 'پیش‌نمایش برنامه · ';

  @override
  String plannedOccurrenceWidgetsBuildSubtitle2(
    String value1,
    String value2,
    String value3,
  ) {
    return '$value1$value2 · $value3';
  }

  @override
  String get plannedOccurrenceWidgetsBuildTooltip => 'ثبت نوبت';

  @override
  String get plannedOccurrenceWidgetsConfirmedTitle => 'ثبت نوبت از پیش‌نمایش';

  @override
  String get plannedOccurrenceWidgetsConfirmedContent =>
      'این پیش‌نمایش هنوز نوبت ثبت‌شده نیست. با تأیید، نوبت و تنظیمات وابسته ثبت می‌شوند؛ نتیجه یا پرداختی ثبت نمی‌شود.';

  @override
  String get plannedOccurrenceWidgetsConfirmedActions => 'تأیید و ثبت نوبت';

  @override
  String get plannedOccurrenceWidgetsPrepareContent =>
      'نوبت ثبت شد؛ تازه‌سازی انجام نشد. دوباره فهرست را بارگذاری کنید.';

  @override
  String get plannedOccurrenceWidgetsPrepareContent2 =>
      'ثبت نوبت انجام نشد؛ برنامه ممکن است تغییر کرده باشد. فهرست را دوباره بررسی کنید.';

  @override
  String get plannedOccurrenceWidgetsPrepareContent3 =>
      'نوبت ثبت شد؛ هماهنگ‌سازی یادآوری در انتظار است.';

  @override
  String get plannedOccurrenceWidgetsPrepareContent4 => 'نوبت ثبت شد.';

  @override
  String get plannedOccurrenceWidgetsBuildChildren => 'تعداد نهایی: تعیین نشده';

  @override
  String plannedOccurrenceWidgetsBuildChildren2(String value1) {
    return 'تعداد کل برنامه: $value1 نوبت';
  }

  @override
  String get plannedOccurrenceWidgetsBuildChildren3 =>
      'پایان برنامه: تاریخ پایان تعیین نشده';

  @override
  String plannedOccurrenceWidgetsBuildChildren4(String value1) {
    return 'پایان برنامه: $value1';
  }

  @override
  String get plannedOccurrenceWidgetsBuildChildren5 =>
      'محدودهٔ نمایش، تعداد کل یا پایان برنامه را تغییر نمی‌دهد.';

  @override
  String get plannedOccurrenceWidgetsBuildTooltip2 => 'ماه قبل نوبت‌ها';

  @override
  String plannedOccurrenceWidgetsBuildChildren6(String value1) {
    return 'محدودهٔ نوبت‌ها: $value1';
  }

  @override
  String get plannedOccurrenceWidgetsBuildTooltip3 => 'ماه بعد نوبت‌ها';

  @override
  String get plannedOccurrenceWidgetsBuildChildren7 =>
      'بارگذاری نوبت‌ها انجام نشد.';

  @override
  String get plannedOccurrenceWidgetsBuildChildren8 =>
      'در این محدوده نوبتی وجود ندارد.';

  @override
  String get weekTimelineViewBuildSemanticsLabel => 'بارگذاری هفته';

  @override
  String get weekTimelineViewBuildChildren => 'بارگذاری هفته انجام نشد.';

  @override
  String get weekTimelineViewCardHeightMessage => '۲۳:۵۹';

  @override
  String get weekTimelineViewContentChildren =>
      'کارت‌ها زمان شروع را نشان می‌دهند؛ زمان پایان ثبت نشده است.';

  @override
  String get weekTimelineViewContentChildren2 =>
      'برای این هفته رخدادی ثبت نشده است.';

  @override
  String get weekTimelineViewContentChildren3 => 'تمام‌روز';

  @override
  String get weekTimelineViewContentChildren4 =>
      'دادهٔ تعطیلات کامل نیست؛ نبود نشان تعطیلی به معنی روز کاری قطعی نیست.';

  @override
  String weekTimelineViewPainterText(String value1) {
    return '$value1 · امروز';
  }

  @override
  String get weekTimelineViewAgendaDelegate => ' · امروز';

  @override
  String weekTimelineViewAgendaDelegate2(String value1, String value2) {
    return '$value1$value2';
  }

  @override
  String get weekTimelineViewAgendaEntriesMessage => 'رخدادی ثبت نشده است.';

  @override
  String get weekTimelineViewCardLabel => 'زمان پایان ثبت نشده';

  @override
  String weekTimelineViewCardLabel2(
    String value1,
    String value2,
    String value3,
    String value4,
  ) {
    return '$value1، $value2، $value3، $value4';
  }

  @override
  String get weekTimelineViewBuildLabel => 'زمان اکنون';

  @override
  String get quickCaptureSheetErrorMessage =>
      'تاریخ و زمان شروع را انتخاب کنید.';

  @override
  String get quickCaptureSheetSaveMessage =>
      'ثبت تعهد انجام نشد؛ اطلاعات شما حفظ شده است. دوباره تلاش کنید.';

  @override
  String get quickCaptureSheetBuildPrimaryLabel => 'ثبت تعهد';

  @override
  String get quickCaptureSheetBuildLabelText => 'عنوان تعهد';

  @override
  String get quickCaptureSheetBuildHintText => 'مثلاً کلاس زبان';

  @override
  String get quickCaptureSheetBuildChildren => 'زمان‌بندی';

  @override
  String get quickCaptureSheetBuildTitle => 'یادآور';

  @override
  String get quickCaptureSheetBuildSubtitle => 'بدون یادآور';

  @override
  String get quickCaptureSheetBuildTitle2 => 'اعتبار جلسات';

  @override
  String get quickCaptureSheetBuildSubtitle2 => 'بدون بستهٔ جلسه';

  @override
  String quickCaptureSheetBuildSubtitle3(String value1) {
    return '$value1 جلسه اعتبار';
  }

  @override
  String get quickCaptureSheetBuildTitle3 => 'اطلاعات مالی';

  @override
  String get quickCaptureSheetCommitmentFinancialMeaningNone =>
      'بدون انتظار مالی';

  @override
  String get quickCaptureSheetCommitmentFinancialMeaningPaymentRequired =>
      'پرداخت مورد انتظار';

  @override
  String get quickCaptureSheetCommitmentFinancialMeaningReceivable =>
      'دریافت مورد انتظار';

  @override
  String get quickCaptureSheetBuildTitle4 => 'جزئیات بیشتر';

  @override
  String get quickCaptureSheetBuildSubtitle4 =>
      'توضیحات، اولویت، رنگ و برچسب‌ها';

  @override
  String get quickCaptureSheetDetailFieldsLabelText => 'توضیحات (اختیاری)';

  @override
  String get quickCaptureSheetScheduleFieldsLabelText => 'نوع برنامه';

  @override
  String get quickCaptureSheetScheduleFieldsLabel => 'انتخاب تاریخ';

  @override
  String get quickCaptureSheetScheduleFieldsLabel2 => 'انتخاب زمان';

  @override
  String get quickCaptureSheetScheduleFieldsLabelText2 => 'تکرار';

  @override
  String get recurrenceDaily => 'روزانه';

  @override
  String get recurrenceWeekly => 'هفتگی';

  @override
  String get recurrenceMonthly => 'ماهانه';

  @override
  String get recurrenceYearly => 'سالانه';

  @override
  String get quickCaptureSheetScheduleFieldsLabelText3 => 'تقویم تکرار';

  @override
  String get quickCaptureSheetScheduleFieldsItems => 'شمسی';

  @override
  String get quickCaptureSheetScheduleFieldsItems2 => 'میلادی';

  @override
  String get quickCaptureSheetScheduleFieldsChildren =>
      'روز و ماه از تاریخ شروع در تقویم تکرار گرفته می‌شود. اگر روز در ماه مقصد وجود نداشته باشد، آخرین روز همان ماه انتخاب می‌شود؛ روز اصلی برای نوبت‌های بعد حفظ می‌شود. نمایش تاریخ‌ها همیشه شمسی است.';

  @override
  String get quickCaptureSheetScheduleFieldsLabelText4 => 'پایان تکرار';

  @override
  String get quickCaptureSheetScheduleFieldsItems3 => 'بدون پایان';

  @override
  String get quickCaptureSheetScheduleFieldsItems4 => 'تا تاریخ مشخص';

  @override
  String get quickCaptureSheetScheduleFieldsItems5 => 'تعداد مشخص';

  @override
  String get quickCaptureSheetScheduleFieldsChildren2 =>
      'نوبت‌های آینده در بازهٔ محدود ساخته می‌شوند و با بازکردن یا بازگشت به برنامه ادامه می‌یابند؛ تعداد ساخته‌شده به معنی پایان تکرار نیست.';

  @override
  String get quickCaptureSheetScheduleFieldsLabelText5 => 'تعداد نوبت‌ها';

  @override
  String get quickCaptureSheetScheduleFieldsLabel3 => 'انتخاب تاریخ پایان';

  @override
  String get quickCaptureSheetReminderPickerChildren => 'یادآوری‌های این تعهد';

  @override
  String get quickCaptureSheetReminderPickerChildren2 =>
      'می‌توانید چند یادآوری، پیش از زمان هر نوبت ثبت کنید.';

  @override
  String get quickCaptureSheetReminderPickerLabel => 'زمان دلخواه';

  @override
  String get quickCaptureSheetReminderPickerTooltip => 'حذف یادآوری';

  @override
  String quickCaptureSheetReminderLabelMessage(String value1) {
    return '$value1 روز قبل';
  }

  @override
  String quickCaptureSheetReminderLabelMessage2(String value1) {
    return '$value1 ساعت قبل';
  }

  @override
  String quickCaptureSheetReminderLabelMessage3(String value1) {
    return '$value1 دقیقه قبل';
  }

  @override
  String get quickCaptureSheetEntitlementFieldsLabelText => 'اعتبار جلسه';

  @override
  String get quickCaptureSheetEntitlementFieldsItems => 'بدون بسته';

  @override
  String get quickCaptureSheetEntitlementFieldsItems2 => 'تعداد ثابت جلسه';

  @override
  String get quickCaptureSheetEntitlementFieldsLabelText2 => 'تعداد جلسه';

  @override
  String get quickCaptureSheetEntitlementFieldsChildren =>
      'اعتبار جلسات مستقل از تعداد نوبت‌های زمان‌بندی‌شده است.';

  @override
  String quickCaptureSheetFinancialFieldsLabelText(String value1) {
    return 'مبلغ مورد انتظار به $value1';
  }

  @override
  String get quickCaptureSheetFinancialFieldsChildren =>
      'معنای مالی (فقط انتظار مالی، بدون ثبت خودکار تراکنش)';

  @override
  String get quickCaptureSheetFinancialFieldsLabel => 'ندارد';

  @override
  String get quickCaptureSheetFinancialFieldsLabel2 => 'پرداختی';

  @override
  String get quickCaptureSheetFinancialFieldsLabel3 => 'دریافتی';

  @override
  String get quickCaptureSheetSummaryChildren => 'خلاصهٔ تعهد';

  @override
  String quickCaptureSheetSummaryChildren2(String value1) {
    return 'شروع: $value1';
  }

  @override
  String quickCaptureSheetSummaryChildren3(String value1) {
    return 'ساعت: $value1';
  }

  @override
  String quickCaptureSheetSummaryChildren4(String value1) {
    return 'روزها: $value1';
  }

  @override
  String quickCaptureSheetSummaryChildren5(String value1) {
    return 'پایان: $value1';
  }

  @override
  String quickCaptureSheetSummaryChildren6(String value1) {
    return 'یادآور: $value1';
  }

  @override
  String get quickCaptureSheetCommitmentCategoryClassCourse => 'کلاس / دوره';

  @override
  String get quickCaptureSheetCommitmentCategoryAppointment => 'قرار / جلسه';

  @override
  String get quickCaptureSheetCommitmentCategoryPersonalRecurring =>
      'فعالیت شخصی تکرارشونده';

  @override
  String get quickCaptureSheetCommitmentCategorySubscription =>
      'اشتراک / خدمت پولی';

  @override
  String get quickCaptureSheetCommitmentCategoryOther => 'سایر';

  @override
  String get quickCaptureSheetBuildTitle5 => 'یادآوری دلخواه';

  @override
  String get quickCaptureSheetBuildLabelText2 => 'چند دقیقه قبل؟';

  @override
  String get quickCaptureSheetBuildHintText2 => 'مثلاً ۹۰';

  @override
  String get quickCaptureSheetBuildActions => 'افزودن';

  @override
  String get tagControlsLoadMessage =>
      'خواندن برچسب‌ها انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get tagControlsAddMessage => 'نام برچسب را وارد کنید.';

  @override
  String get tagControlsBuildChildren => 'برچسب‌ها (اختیاری)';

  @override
  String get tagControlsBuildChildren2 =>
      'برچسب‌ها همراه با ثبت نهایی ذخیره می‌شوند؛ انصراف تغییری ایجاد نمی‌کند.';

  @override
  String get tagControlsBuildLabelText => 'برچسب جدید';

  @override
  String get tagControlsBuildLabel => 'افزودن برچسب به پیش‌نویس';

  @override
  String get tagControlsBuildLabel2 => 'همهٔ برچسب‌ها';

  @override
  String get tagControlsMutateContent => 'برچسب‌ها به‌روز شدند.';

  @override
  String get tagControlsMutateMessage =>
      'تغییر ذخیره شد؛ نمایش اطلاعات به‌روز نشد. دوباره تلاش کنید.';

  @override
  String get tagControlsMutateMessage2 =>
      'تغییر برچسب انجام نشد؛ نام تکراری یا نامعتبر را بررسی و دوباره تلاش کنید.';

  @override
  String get tagControlsLabelTitle => 'تغییر نام برچسب';

  @override
  String get tagControlsLabelLabelText => 'نام برچسب';

  @override
  String get tagControlsConfirmedTitle => 'حذف برچسب از همهٔ موارد؟';

  @override
  String tagControlsConfirmedContent(String value1) {
    return 'برچسب $value1 و اتصال آن به همهٔ تعهدها و تراکنش‌ها حذف می‌شود. خود تعهدها و تراکنش‌ها باقی می‌مانند. این کار قابل بازگردانی نیست.';
  }

  @override
  String get tagControlsConfirmedActions => 'حذف از همهٔ موارد';

  @override
  String get tagControlsContentChildren => 'مدیریت برچسب‌ها';

  @override
  String get tagControlsContentChildren2 => 'برچسب‌های این مورد';

  @override
  String get tagControlsContentChildren3 =>
      'تغییر برچسب‌ها بلافاصله ذخیره می‌شود؛ نیازی به ذخیرهٔ فرم نیست.';

  @override
  String get tagControlsContentChildren4 =>
      'هنوز برچسبی ندارید؛ یک برچسب بسازید.';

  @override
  String get tagControlsContentTooltip => 'برداشتن از این مورد';

  @override
  String get tagControlsContentTooltip2 => 'افزودن به این مورد';

  @override
  String tagControlsContentTooltip3(String value1) {
    return 'تغییر نام $value1';
  }

  @override
  String tagControlsContentTooltip4(String value1) {
    return 'حذف سراسری $value1';
  }

  @override
  String get tagControlsContentLabel => 'ساخت برچسب';

  @override
  String get tagControlsContentLabel2 => 'ساخت و افزودن برچسب';

  @override
  String get commitmentTitleRequired => 'عنوان تعهد را وارد کنید.';

  @override
  String get commitmentDraftValidateForStepMessage =>
      'حداقل یک روز هفته را انتخاب کنید.';

  @override
  String get commitmentDraftValidateForStepMessage2 =>
      'تعداد جلسهٔ معتبر را وارد کنید.';

  @override
  String get commitmentDraftValidateForStepMessage3 =>
      'مبلغ مورد انتظار را وارد کنید.';

  @override
  String get commitmentDraftValidateForStepMessage4 =>
      'تعداد تکرار را وارد کنید.';

  @override
  String get commitmentDraftValidateForStepMessage5 =>
      'تاریخ پایان را انتخاب کنید.';

  @override
  String get commitmentDraftValidateForStepMessage6 =>
      'تعداد تکرار باید مثبت باشد.';

  @override
  String get commitmentDraftValidateForStepMessage7 =>
      'پایان برنامه نمی‌تواند قبل از شروع باشد.';

  @override
  String get commitmentDraftScheduleMessage => 'تاریخ انتخاب‌شده';

  @override
  String get commitmentDraftScheduleMessage2 => 'زمان انتخاب‌شده';

  @override
  String commitmentDraftScheduleMessage3(String value1) {
    return 'یک‌بار در $value1';
  }

  @override
  String get commitmentDraftScheduleMessage4 => 'تقویم میلادی';

  @override
  String get commitmentDraftScheduleMessage5 => 'تقویم شمسی';

  @override
  String get commitmentDraftRecurrenceTerminationEndDate =>
      'تا تاریخ پایان انتخاب‌شده';

  @override
  String commitmentDraftRecurrenceTerminationCount(String value1) {
    return '$value1 نوبت';
  }

  @override
  String commitmentDraftScheduleMessage6(
    String value1,
    String value2,
    String value3,
  ) {
    return 'تکرار $value1 · $value2 · $value3';
  }

  @override
  String get commitmentDraftEntitlementDraftUnlimited =>
      'بدون محدودیت تعداد جلسه';

  @override
  String commitmentDraftEntitlementDraftFixedUnits(String value1) {
    return '$value1 جلسه';
  }

  @override
  String get commitmentDraftEntitlementDraftValidUntil =>
      'معتبر تا تاریخ انتخاب‌شده';

  @override
  String commitmentDraftCommitmentFinancialMeaningPaymentRequired(
    String value1,
  ) {
    return '$value1 ریال';
  }

  @override
  String commitmentDraftCommitmentFinancialMeaningPaymentRequired2(
    String value1,
  ) {
    return 'نیازمند پرداخت ($value1)';
  }

  @override
  String commitmentDraftCommitmentFinancialMeaningReceivable(String value1) {
    return 'دارای دریافتی مورد انتظار ($value1)';
  }

  @override
  String get driftCommitmentCorrectionRepositoryConfirmMessage =>
      'اطلاعات تغییر کرده است؛ پیش‌نمایش را دوباره بررسی کنید.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage =>
      'یک اصلاح مستقل و دلیل آن را وارد کنید.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage2 =>
      'تعهد فعال و برنامهٔ ثبت‌شده لازم است.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage3 =>
      'اصلاح اعتبار معتبر نیست یا از اعتبار باقی‌مانده بیشتر است.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage4 =>
      'فقط تعداد برنامهٔ شمارشی قابل اصلاح است؛ تعداد جدید باید متفاوت و بین ۱ تا ۱۰۰۰ باشد.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage5 =>
      'این الگوی تکرار در اصلاح تعداد پشتیبانی نمی‌شود.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage6 =>
      'کاهش تعداد با نوبت گذشته، دستی، پرداخت یا مصرف ثبت‌شده سازگار نیست.';

  @override
  String get driftCommitmentCorrectionRepositoryPrepareMessage7 =>
      'افزایش تعداد نباید نوبت لغوشده را بازنویسی کند.';

  @override
  String get commitmentColorPickerBuildChildren => 'رنگ تعهد (اختیاری)';

  @override
  String get commitmentColorPickerBuildLabel => 'خودکار';

  @override
  String get commitmentColorPickerBuildChildren2 =>
      'رنگ فقط برای شناسایی تعهد است؛ وضعیت را تغییر نمی‌دهد.';

  @override
  String get commitmentCorrectionCardPreviewMessage => 'عدد معتبر وارد کنید.';

  @override
  String get commitmentCorrectionCardConfirmedTitle => 'پیش‌نمایش اصلاح';

  @override
  String get commitmentCorrectionCardConfirmedChildren =>
      'تعهد دارای سابقه است؛ سوابق محفوظ می‌مانند.';

  @override
  String get commitmentCorrectionCardConfirmedChildren2 =>
      'تعهد ثبت‌شده بدون سابقهٔ نتیجه؛ این اصلاح ثبت می‌شود.';

  @override
  String commitmentCorrectionCardConfirmedChildren3(
    String value1,
    String value2,
  ) {
    return 'تعداد برنامه: $value1 ← $value2';
  }

  @override
  String commitmentCorrectionCardConfirmedChildren4(String value1) {
    return 'نوبت آیندهٔ افزوده در بازهٔ تولید: $value1';
  }

  @override
  String commitmentCorrectionCardConfirmedChildren5(String value1) {
    return 'نوبت آیندهٔ لغوشده: $value1';
  }

  @override
  String commitmentCorrectionCardConfirmedChildren6(
    String value1,
    String value2,
  ) {
    return 'اعتبار باقی‌مانده: $value1 ← $value2';
  }

  @override
  String get commitmentCorrectionCardConfirmedChildren7 =>
      'فقط اعتبار بسته اصلاح می‌شود؛ برنامه و مصرف قبلی تغییر نمی‌کنند.';

  @override
  String get commitmentCorrectionCardConfirmedChildren8 =>
      'از فردا؛ الگوی تکرار و نوبت‌های محافظت‌شده تغییر نمی‌کنند. اعتبار بسته تغییر نمی‌کند.';

  @override
  String get commitmentCorrectionCardConfirmedChildren9 =>
      'هیچ سابقه‌ای حذف نمی‌شود. اصلاح بعدی نیاز به تأیید جداگانه دارد.';

  @override
  String get commitmentCorrectionCardConfirmedActions => 'تأیید اصلاح';

  @override
  String get commitmentCorrectionCardPreviewMessage2 =>
      'اصلاح ثبت شد؛ هماهنگ‌سازی یا بازخوانی در انتظار است. صفحه را دوباره باز کنید.';

  @override
  String get commitmentCorrectionCardPreviewMessage3 =>
      'اصلاح ثبت شد؛ سوابق قبلی محفوظ است.';

  @override
  String get commitmentCorrectionCardPreviewMessage4 =>
      'اصلاح انجام نشد؛ ورودی‌ها محفوظ است. دوباره تلاش کنید.';

  @override
  String get commitmentCorrectionCardBuildTitle =>
      'اصلاح تعداد برنامه یا اعتبار بسته';

  @override
  String get commitmentCorrectionCardBuildSubtitle =>
      'آزمایشی: اصلاح تعداد فقط برای برنامهٔ شمارشی و از فردا؛ اعتبار بسته مستقل است.';

  @override
  String get commitmentCorrectionCardBuildLabelText => 'نوع اصلاح';

  @override
  String get commitmentCorrectionCardBuildItems => 'تعداد نوبت‌های برنامه';

  @override
  String get commitmentCorrectionCardBuildItems2 =>
      'افزایش یا کاهش اعتبار بسته';

  @override
  String get commitmentCorrectionCardBuildLabelText2 =>
      'تغییر اعتبار (مثلاً ۲ یا ۲-)';

  @override
  String get commitmentCorrectionCardBuildLabelText3 => 'تعداد کل جدید برنامه';

  @override
  String get commitmentCorrectionCardBuildLabelText4 => 'دلیل اصلاح';

  @override
  String get commitmentCorrectionCardBuildBuilder => 'بازخوانی سوابق اصلاح';

  @override
  String get commitmentCorrectionCardBuildBuilder2 =>
      'اصلاح ثبت‌شده‌ای وجود ندارد.';

  @override
  String get commitmentCorrectionCardBuildTitle2 => 'سوابق اصلاح';

  @override
  String commitmentCorrectionCardBuildSubtitle2(
    String value1,
    String value2,
    String value3,
    String value4,
    String value5,
  ) {
    return '$value1\nتعداد: $value2 ← $value3\nاعتبار: $value4 ← $value5';
  }

  @override
  String get commitmentCorrectionCardBuildChildren => 'بررسی اثر اصلاح';

  @override
  String commitmentIdentityMarkerBuildLabel(String value1) {
    return 'رنگ تعهد: $value1';
  }

  @override
  String get accountIdentifiersCardErrorMessage =>
      'شماره کارت باید ۱۶ رقم باشد.';

  @override
  String get accountIdentifiersCardErrorMessage2 => 'شماره کارت معتبر نیست.';

  @override
  String get accountIdentifiersIbanErrorMessage =>
      'شبا باید IR و ۲۴ رقم داشته باشد.';

  @override
  String get accountIdentifiersIbanErrorMessage2 => 'شماره شبا معتبر نیست.';

  @override
  String get accountIdentifiersAccountErrorMessage =>
      'شماره حساب باید بین ۱ تا ۳۰ رقم باشد.';

  @override
  String get financeReportsKeyMessage => 'بدون دسته‌بندی';

  @override
  String get accountFormSheetSaveMessage =>
      'افزودن حساب انجام نشد؛ ورودی‌ها حفظ شدند. دوباره تلاش کنید.';

  @override
  String get accountFormSheetSaveMessage2 =>
      'ویرایش انجام نشد؛ ممکن است حساب تغییر کرده باشد. دوباره تلاش کنید یا فرم را ببندید و از نو باز کنید.';

  @override
  String get accountFormSheetBuildTitle => 'افزودن حساب';

  @override
  String get accountFormSheetBuildTitle2 => 'ویرایش حساب';

  @override
  String get accountFormSheetBuildLabelText => 'نام حساب';

  @override
  String get accountFormSheetBuildValidator => 'نام حساب را وارد کنید.';

  @override
  String get accountFormSheetBuildLabelText2 => 'نوع حساب';

  @override
  String get accountFormSheetBuildLabelText3 => 'موجودی اولیه (اختیاری)';

  @override
  String get accountFormSheetBuildValidator2 => 'موجودی اولیه معتبر نیست.';

  @override
  String get accountFormSheetBuildTitle3 => 'جزئیات حساب (اختیاری)';

  @override
  String get accountFormSheetBuildChildren =>
      'این اطلاعات فقط برای شناسایی حساب است؛ رمز، PIN یا CVV وارد نکنید.';

  @override
  String get accountFormSheetBuildLabelText4 => 'بانک (اختیاری)';

  @override
  String get commonNoSelection => 'بدون انتخاب';

  @override
  String get accountFormSheetBuildChildren2 => 'شماره کارت (اختیاری)';

  @override
  String get accountFormSheetBuildChildren3 => 'شماره شبا (اختیاری)';

  @override
  String get accountFormSheetBuildChildren4 => 'شماره حساب (اختیاری)';

  @override
  String get accountFormSheetIdentifierTooltip => 'نمایش';

  @override
  String get accountFormSheetIdentifierTooltip2 => 'پنهان کردن';

  @override
  String accountFormSheetIdentifierTooltip3(String value1, String value2) {
    return '$value1 $value2';
  }

  @override
  String get accountFormSheetFinancialAccountTypeBank => 'بانکی';

  @override
  String get accountFormSheetFinancialAccountTypeCash => 'نقدی';

  @override
  String get accountFormSheetFinancialAccountTypeDigitalWallet => 'کیف پول';

  @override
  String get accountFormSheetFinancialAccountTypeCredit => 'اعتباری';

  @override
  String get iranianBankAnsar => 'انصار';

  @override
  String get iranianBankMehrIran => 'مهر ایران';

  @override
  String get iranianBankToseeTaavon => 'توسعه تعاون';

  @override
  String get iranianBankSarmayeh => 'سرمایه';

  @override
  String get iranianBankToseeSaderat => 'توسعه صادرات';

  @override
  String get iranianBankPostBank => 'پست بانک';

  @override
  String get iranianBankKhavarmianeh => 'خاورمیانه';

  @override
  String get iranianBankHekmat => 'حکمت ایرانیان';

  @override
  String get iranianBankIranVenezuela => 'ایران و ونزوئلا';

  @override
  String get iranianBankResalat => 'رسالت';

  @override
  String get iranianBankMelal => 'ملل';

  @override
  String get iranianBankSanatMadan => 'صنعت و معدن';

  @override
  String accountIdentityIconBuildSemanticLabel(String value1) {
    return 'نشان بانک $value1';
  }

  @override
  String get accountInformationCardApprovedTitle => 'کپی اطلاعات حساب';

  @override
  String get accountInformationCardApprovedContent =>
      'این شناسه در کلیپ‌بورد دستگاه قرار می‌گیرد و ممکن است برنامه‌های دیگر یا همگام‌سازی دستگاه به آن دسترسی داشته باشند. ادامه می‌دهید؟';

  @override
  String get accountInformationCardApprovedActions => 'تأیید کپی';

  @override
  String get accountInformationCardCopyMessage =>
      'شناسه کپی شد؛ اطلاعات کلیپ‌بورد را پس از استفاده پاک کنید.';

  @override
  String get accountInformationCardCopyMessage2 =>
      'کپی انجام نشد؛ دوباره تلاش کنید.';

  @override
  String accountInformationCardBuildChildren(String value1) {
    return 'بانک $value1';
  }

  @override
  String get accountInformationCardBuildChildren2 => 'موجودی دفتر حساب';

  @override
  String get accountInformationCardBuildChildren3 => 'شماره کارت';

  @override
  String get accountInformationCardBuildChildren4 => 'شماره شبا';

  @override
  String get accountInformationCardBuildChildren5 => 'شماره حساب';

  @override
  String accountInformationCardIdentifierLabel(String value1) {
    return 'کپی $value1';
  }

  @override
  String get financePageBuildTitle => 'حساب‌های مالی';

  @override
  String get financePageRefreshMessage =>
      'بارگذاری اطلاعات مالی انجام نشد. دوباره تلاش کنید.';

  @override
  String get financePageFilterTagMessage =>
      'فیلتر برچسب انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get financePageAccountFormMessage => 'حساب افزوده شد.';

  @override
  String get financePageAccountFormMessage2 => 'اطلاعات حساب ذخیره شد.';

  @override
  String get financePageAccountFormMessage3 =>
      'حساب ذخیره شد؛ تازه‌سازی نمایش‌های مرتبط انجام نشد.';

  @override
  String get financePageResultTitle => 'ثبت درآمد / واریز';

  @override
  String get financePageResultTitle2 => 'ثبت هزینه';

  @override
  String get financePageResultPrimaryLabel => 'ثبت';

  @override
  String get financePageResultOnPrimary => 'حساب مالی را انتخاب کنید.';

  @override
  String get financePageResultOnPrimary2 => 'مبلغ معتبر وارد کنید.';

  @override
  String get financePageResultCategory => 'دریافت';

  @override
  String get commonGeneral => 'عمومی';

  @override
  String get financePageResultOnPrimary3 =>
      'ثبت تراکنش انجام نشد؛ اطلاعات شما حفظ شده است. دوباره تلاش کنید.';

  @override
  String financePageResultLabelText(String value1) {
    return 'مبلغ به $value1';
  }

  @override
  String get financePageResultLabelText2 => 'شرح درآمد';

  @override
  String get financePageResultLabelText3 => 'شرح هزینه';

  @override
  String get financePageRecordTransactionMessage => 'تراکنش ثبت شد.';

  @override
  String get financePageRecordTransactionMessage2 =>
      'ثبت تراکنش انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get financePageConfirmedTitle => 'حذف امن تراکنش';

  @override
  String get financePageConfirmedContent =>
      'این تراکنش از تاریخچه حذف نمی‌شود و با یک ثبت جبرانی خنثی می‌شود.';

  @override
  String get financePageConfirmedActions => 'تأیید';

  @override
  String get financePageVoidEntryMessage => 'تراکنش با ثبت جبرانی خنثی شد.';

  @override
  String get financePageVoidEntryMessage2 => 'حذف امن تراکنش انجام نشد.';

  @override
  String get financePageBuildSummaryChildren => 'جریان نقدی این داده‌ها';

  @override
  String financePageBuildSummaryChildren2(String value1) {
    return 'ورودی: $value1';
  }

  @override
  String financePageBuildSummaryChildren3(String value1) {
    return 'خروجی: $value1';
  }

  @override
  String financePageBuildSummaryChildren4(String value1) {
    return 'خالص: $value1';
  }

  @override
  String get financePageBuildSummaryChildren5 =>
      'این گزارش فقط بر اساس تراکنش‌های ثبت‌شده روی دستگاه است.';

  @override
  String get financePageBuildSummaryChildren6 =>
      'حساب‌هایی با واحد پول دیگر در این جمع لحاظ نشده‌اند.';

  @override
  String get financePageBuildFiltersHint => 'نوع';

  @override
  String get financePageBuildFiltersItems => 'همه تراکنش‌ها';

  @override
  String get financePageBuildFiltersItems2 => 'ورودی';

  @override
  String get financePageBuildFiltersItems3 => 'خروجی';

  @override
  String get financePeriodYearLabel => 'سال شمسی';

  @override
  String get financePeriodAllYears => 'همهٔ سال‌ها';

  @override
  String get financePeriodMonthLabel => 'ماه شمسی';

  @override
  String get financePeriodAllMonths => 'همهٔ ماه‌ها';

  @override
  String get financePeriodEmptyMessage => 'در این بازه تراکنشی پیدا نشد.';

  @override
  String get financeClearFilters => 'پاک‌کردن فیلترها';

  @override
  String get financePageBuildFiltersHint2 => 'دسته‌بندی';

  @override
  String get financePageBuildFiltersItems4 => 'همه دسته‌ها';

  @override
  String get financePageBuildChildren => 'اطلاعات مالی در دسترس نیست.';

  @override
  String get financePageBuildTitle2 =>
      'اطلاعات نمایش‌داده‌شده ممکن است قدیمی باشد.';

  @override
  String get financePageBuildChildren2 => 'حساب‌ها';

  @override
  String get financePageReorderAccounts => 'مرتب‌سازی حساب‌ها';

  @override
  String get financePageReorderAccountsDone => 'ترتیب حساب‌ها ذخیره شد.';

  @override
  String get financePageReorderAccountsError =>
      'ذخیرهٔ ترتیب حساب‌ها انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get financePageBuildTooltip => 'ثبت درآمد یا واریز';

  @override
  String get financePageBuildTitle3 => 'هنوز حسابی ثبت نشده است.';

  @override
  String get financePageBuildChildren3 => 'آخرین تراکنش‌ها';

  @override
  String get financePageBuildTitle4 => 'تراکنشی با این فیلترها پیدا نشد.';

  @override
  String get financePageBuildChildren4 => 'بدون شرح';

  @override
  String get financePageEntryOperationsTooltip => 'عملیات تراکنش';

  @override
  String get financePageEntryOperationsItemBuilder => 'تعیین ارتباط';

  @override
  String get financePageEntryOperationsItemBuilder2 => 'برچسب‌های تراکنش';

  @override
  String get financialAccountPickerLoadMessage =>
      'خواندن حساب‌ها انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get financialAccountPickerBuildChildren => 'در حال بارگذاری حساب‌ها…';

  @override
  String get financialAccountPickerBuildChildren2 =>
      'حساب فعال سازگار پیدا نشد. برای ثبت، حساب بسازید.';

  @override
  String get financialAccountPickerBuildLabelText => 'حساب مالی';

  @override
  String get financialAccountPickerBuildHintText => 'حساب را انتخاب کنید';

  @override
  String get financialAccountPickerBuildLabel => 'تازه‌سازی حساب‌ها';

  @override
  String get financialAccountPickerBuildLabel2 => 'ساخت حساب';

  @override
  String get financialExpectationEditorSaveMessage => 'مبلغ مثبت را وارد کنید.';

  @override
  String get financialExpectationEditorSaveMessage2 => 'انتظار مالی ذخیره شد.';

  @override
  String get financialExpectationEditorSaveMessage3 =>
      'ذخیرهٔ انتظار مالی انجام نشد.';

  @override
  String get financialExpectationEditorBuildTitle => 'انتظار مالی این نوبت';

  @override
  String get financialExpectationEditorBuildSubtitle =>
      'اختیاری؛ مستقل از انجام تعهد';

  @override
  String get financialExpectationEditorBuildLabelText => 'ارز، مانند IRR';

  @override
  String get financialExpectationEditorBuildLabelText2 => 'حساب (اختیاری)';

  @override
  String get financialExpectationEditorBuildItems => 'بدون حساب';

  @override
  String get financialExpectationEditorBuildChildren => 'در حال ذخیره…';

  @override
  String get financialExpectationEditorBuildChildren2 => 'ذخیرهٔ انتظار';

  @override
  String get transactionDirectionAccountEntryTypeIncome => 'واریز';

  @override
  String get transactionDirectionAccountEntryTypeExpense => 'برداشت';

  @override
  String get transactionDirectionAccountEntryTypeTransferIn => 'انتقال ورودی';

  @override
  String get transactionDirectionAccountEntryTypeTransferOut => 'انتقال خروجی';

  @override
  String get transactionDirectionAccountEntryTypeOpeningBalance =>
      'موجودی اولیه';

  @override
  String get transactionDirectionAccountEntryTypeAdjustment => 'اصلاح موجودی';

  @override
  String get transactionDirectionAccountEntryTypeRefund => 'بازپرداخت';

  @override
  String get transactionDirectionAccountEntryTypeReversal => 'ثبت جبرانی';

  @override
  String get transactionDirectionBuildSemanticLabel => 'خروجی از حساب';

  @override
  String get transactionDirectionBuildSemanticLabel2 => 'ورودی به حساب';

  @override
  String transactionDirectionBuildSemanticLabel3(String value1, String value2) {
    return '$value1؛ $value2';
  }

  @override
  String get androidSmsSourceMessage => 'شناسهٔ پیامک معتبر نیست.';

  @override
  String get androidSmsSourceMessage2 => 'متن پیامک معتبر نیست.';

  @override
  String get androidSmsSourceMessage3 => 'زمان پیامک معتبر نیست.';

  @override
  String get androidSmsSourceMessage4 => 'مبدأ پیامک معتبر نیست.';

  @override
  String get androidSmsSourceReadPageMessage => 'صفحهٔ پیامک معتبر نیست.';

  @override
  String get androidSmsSourceReadPageMessage2 => 'نشانگر پیامک معتبر نیست.';

  @override
  String get inboxReviewProjectionImportSourceSms => 'پیامک بانکی';

  @override
  String get inboxReviewProjectionImportSourceFile => 'فایل واردشده';

  @override
  String get inboxReviewProjectionImportSourceManual => 'ورود دستی';

  @override
  String get inboxReviewProjectionItemMessage =>
      'مبلغ و جهت تراکنش از متن پیامک بانکی تشخیص داده شد';

  @override
  String get inboxReviewProjectionItemMessage2 =>
      'مبلغ از متن پیامک تشخیص داده شد؛ جهت تراکنش قطعی نیست';

  @override
  String get inboxReviewProjectionItemMessage3 =>
      'اطلاعات واردشده نیاز به بررسی دستی دارد';

  @override
  String get inboxReviewProjectionItemMessage4 =>
      'نام پذیرنده از متن پیامک استخراج شد';

  @override
  String get inboxReviewProjectionItemMessage5 =>
      'تنها حساب فعال سازگار با واحد پول پیدا شد';

  @override
  String get inboxReviewProjectionItemMessage6 =>
      'حساب فعال سازگار برای ثبت پیدا نشد';

  @override
  String get inboxReviewProjectionItemMessage7 =>
      'چند حساب سازگار وجود دارد؛ حساب باید انتخاب شود';

  @override
  String get inboxReviewProjectionItemMessage8 =>
      'تراکنش دیگری با همین مبلغ و نوع قبلاً ثبت شده است';

  @override
  String get inboxReviewProjectionItemMessage9 =>
      'هشدار تکراری بودن بر اساس مبلغ و نوع تراکنش';

  @override
  String get inboxReviewProjectionItemMessage10 =>
      'شناسه پیگیری قبلاً در دفترکل دیده شده است';

  @override
  String get inboxReviewProjectionItemMessage11 =>
      'هشدار تکراری بودن بر اساس شناسه پیگیری';

  @override
  String get inboxUseCasesMessage => 'قالب پیامک قابل تشخیص نیست.';

  @override
  String get inboxUseCasesMessage2 => 'این پیامک قبلاً وارد شده است.';

  @override
  String get inboxUseCasesStageSmsMessage => 'متن یا شناسهٔ پیامک معتبر نیست.';

  @override
  String get inboxUseCasesEditMessage => 'پیشنهاد بررسی‌شده قابل ویرایش نیست.';

  @override
  String get inboxUseCasesEditMessage2 => 'اطلاعات واحد پیامک نباید حذف شود.';

  @override
  String get inboxUseCasesEditMessage3 =>
      'پیشنهاد تغییر کرده است؛ ابتدا بازخوانی کنید.';

  @override
  String get smsIngestionMessage => 'نسخهٔ ورود پیامک پشتیبانی نمی‌شود.';

  @override
  String get smsIngestionConsentMessage => 'بازهٔ پیامک معتبر نیست.';

  @override
  String get smsIngestionRunMessage => 'ابتدا بازهٔ پیامک را انتخاب کنید.';

  @override
  String get smsIngestionRunMessage2 => 'مجوز پیامک فعال نیست.';

  @override
  String get smsIngestionRunMessage3 => 'ترتیب صفحهٔ پیامک معتبر نیست.';

  @override
  String get driftInboxRepositoryReviewAtomicallyMessage =>
      'تغییر جدیدی ثبت شده است؛ ابتدا بازخوانی کنید.';

  @override
  String get driftInboxRepositoryReviewAtomicallyMessage2 =>
      'تراکنش تأییدشده را از بخش مالی اصلاح کنید.';

  @override
  String get driftInboxRepositoryConfirmAtomicallyMessage =>
      'نوع تراکنش در این مسیر پشتیبانی نمی‌شود.';

  @override
  String get driftInboxRepositoryConfirmAtomicallyMessage2 =>
      'واحد مبلغ پیامک را صریحاً انتخاب کنید.';

  @override
  String get driftInboxRepositorySaveSuggestionMessage =>
      'پیشنهاد بررسی‌شده قابل بازنویسی نیست.';

  @override
  String get driftInboxRepositorySaveSuggestionMessage2 =>
      'شناسه یا وضعیت پیشنهاد قابل تغییر نیست.';

  @override
  String get inboxValidateConfirmationMessage =>
      'ثبت انتقال از پیامک در این مسیر پشتیبانی نمی‌شود.';

  @override
  String get inboxValidateConfirmationMessage2 =>
      'نوع تراکنش را صریحاً انتخاب کنید.';

  @override
  String get inboxValidateConfirmationMessage3 =>
      'مبلغ معتبر و مثبت وارد کنید.';

  @override
  String get inboxValidateConfirmationMessage4 =>
      'مبلغ و واحد بررسی‌شده با هم سازگار نیستند.';

  @override
  String get inboxMessage => 'نسخهٔ اطلاعات پیامک پشتیبانی نمی‌شود.';

  @override
  String get smsCurrencyEvidenceCanonicalIrrMessage =>
      'مبلغ خارج از محدودهٔ مجاز است.';

  @override
  String get smsCurrencyEvidenceMessage =>
      'نسخهٔ اطلاعات واحد پیامک پشتیبانی نمی‌شود.';

  @override
  String get inboxPageInitStateOnError =>
      'دریافت پیامک قطع شد؛ برای همگام‌سازی دوباره تلاش کنید.';

  @override
  String get inboxPageReloadMessage => 'بارگذاری صف بررسی انجام نشد.';

  @override
  String get inboxPageSyncSmsMessage => 'خواندن پیامک‌ها انجام نشد.';

  @override
  String get inboxPageConsentTitle => 'دسترسی به پیامک‌های بانکی';

  @override
  String get inboxPageConsentContent =>
      'برای ورود پیامک‌های بانکی، دسترسی خواندن و دریافت پیامک لازم است. پیامک‌های مرتبط فقط روی دستگاه بررسی و در صف بررسی ثبت می‌شوند؛ تراکنش مالی بدون تأیید شما ثبت نمی‌شود. می‌توانید دسترسی را در تنظیمات دستگاه لغو کنید.';

  @override
  String get inboxPageConsentActions => 'فعلاً نه';

  @override
  String get inboxPageEnableSmsMessage =>
      'مجوز پیامک فعال نیست؛ تنظیمات برنامه را بررسی کنید.';

  @override
  String get inboxPageEnableSmsMessage2 =>
      'دسترسی پیامک داده نشد. برای فعال‌سازی دوباره تلاش کنید یا مجوز را در تنظیمات برنامه فعال کنید.';

  @override
  String get inboxPageEnableSmsMessage3 =>
      'درخواست مجوز پاسخ نداد. مجوز پیامک را از تنظیمات برنامه بررسی کنید.';

  @override
  String get inboxPageEnableSmsMessage4 =>
      'درخواست دسترسی انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get inboxPageConfirmContent =>
      'تراکنش ثبت شد؛ تازه‌سازی نمایش انجام نشد. دوباره تازه‌سازی کنید.';

  @override
  String get inboxPageRejectContent => 'پیشنهاد به صف بررسی برگشت.';

  @override
  String get inboxPageRejectContent2 =>
      'پیشنهاد رد شد؛ تراکنشی حذف یا ثبت نشد.';

  @override
  String get inboxPageRejectLabel => 'بازگردانی';

  @override
  String get inboxPageRejectContent3 =>
      'ذخیره انجام نشد؛ پیشنهاد حفظ شد. دوباره تلاش کنید.';

  @override
  String get inboxPageEditContent =>
      'ویرایش ذخیره شد؛ برای ثبت مالی تأیید نهایی لازم است.';

  @override
  String get inboxPageConfirmedTitle => 'رد کردن پیشنهادهای انتخاب‌شده؟';

  @override
  String inboxPageConfirmedContent(String value1) {
    return '$value1 پیشنهاد از همین صفحهٔ بارگذاری‌شده رد می‌شود؛ این انتخاب شامل همهٔ نتایج فیلتر نیست. تراکنش یا موجودی تغییر نمی‌کند. برای بازگردانی، از فیلتر «ردشده» هر پیشنهاد را بازگشایی کنید.';
  }

  @override
  String get inboxPageConfirmedActions => 'رد کردن انتخاب‌ها';

  @override
  String inboxPageBulkControlsChildren(String value1) {
    return 'انتخاب فقط در همین صفحهٔ بارگذاری‌شده · حداکثر $value1 پیشنهاد';
  }

  @override
  String inboxPageBulkControlsChildren2(String value1) {
    return 'انتخاب‌شده: $value1 · همهٔ نتایج فیلتر انتخاب نمی‌شوند.';
  }

  @override
  String get inboxPageBulkControlsChildren3 => 'انتخاب موارد همین صفحه';

  @override
  String get inboxPageBulkControlsChildren4 => 'پاک کردن انتخاب';

  @override
  String get inboxPageBulkControlsChildren5 => 'رد کردن گروهی';

  @override
  String inboxPageBulkControlsChildren6(String value1) {
    return 'صفحهٔ $value1';
  }

  @override
  String get commonPreviousPage => 'صفحهٔ قبل';

  @override
  String get commonNextPage => 'صفحهٔ بعد';

  @override
  String inboxManualPairPage(String value1) {
    return 'رفتن به صفحهٔ پیامک‌های قابل جفت‌کردن ($value1)';
  }

  @override
  String inboxPageBulkControlsChildren9(
    String value1,
    String value2,
    String value3,
    String value4,
  ) {
    return 'بررسی‌شده: $value1 از $value2 · ردشده: $value3 · ناموفق: $value4';
  }

  @override
  String get inboxPageBulkControlsChildren10 => 'در انتظار پایان مورد جاری';

  @override
  String get inboxPageBulkControlsChildren11 => 'توقف پس از مورد جاری';

  @override
  String get inboxPageBulkControlsChildren12 =>
      'عملیات پایان یافت؛ موارد انجام‌نشده تغییر نکردند. بازگردانی از فیلتر «ردشده» انجام می‌شود.';

  @override
  String get inboxPageBulkControlsChildren13 =>
      'برخی موارد ذخیره نشدند یا تغییر جدیدتری دارند. تلاش دوباره تصمیم جدیدتر را بازنویسی نمی‌کند؛ برای انتخاب دوباره بازخوانی کنید.';

  @override
  String get inboxPageBulkControlsChildren14 => 'تلاش دوباره برای موارد ناموفق';

  @override
  String get inboxPageBuildTitle => 'صف بررسی در دسترس نیست';

  @override
  String get inboxPageHeaderLabelText => 'وضعیت بررسی';

  @override
  String get inboxPageHeaderItems => 'نیازمند بررسی';

  @override
  String get inboxPageHeaderItems2 => 'ردشده';

  @override
  String get inboxPageHeaderItems3 => 'تأییدشده';

  @override
  String get inboxPageHeaderLabelText2 => 'بانک';

  @override
  String get inboxPageHeaderItems4 => 'همهٔ بانک‌ها';

  @override
  String get inboxPageHeaderItems5 => 'بانک نامشخص';

  @override
  String get inboxPageHeaderLabel => 'قدیمی‌ترین دریافت / ورود ابتدا';

  @override
  String get inboxPageHeaderLabel2 => 'جدیدترین دریافت / ورود ابتدا';

  @override
  String get inboxPageHeaderTitle => 'صف بررسی خالی است';

  @override
  String get inboxPageHeaderMessage =>
      'اطلاعات واردشده و پیشنهادهای مالی برای بررسی در اینجا نمایش داده می‌شوند.';

  @override
  String get inboxPageSaveMessage =>
      'این پیامک انتقال است؛ درآمد یا هزینه ثبت نمی‌شود. انتقال را در بخش مالی بین دو حساب ثبت کنید.';

  @override
  String get inboxPageSaveMessage2 =>
      'نوع تراکنش نامشخص است؛ در ویرایش پیشنهاد جهت را بررسی و انتخاب کنید.';

  @override
  String get inboxPageSaveMessage3 =>
      'طبقه‌بندی درآمد یا هزینه را صریحاً تأیید کنید.';

  @override
  String get inboxPageSaveMessage4 =>
      'زمان پیشنهادی را صریحاً تأیید کنید یا برای انتخاب تاریخ و ساعت به ویرایش بروید.';

  @override
  String get inboxPageSaveMessage5 =>
      'واحد مبلغ نامشخص است؛ به ویرایش پیشنهاد بروید و ریال یا تومان را انتخاب کنید.';

  @override
  String get inboxPageSaveMessage6 =>
      'ثبت انجام نشد؛ پیشنهاد و انتخاب شما حفظ شده‌اند. اعتبار حساب را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get inboxPageBuildTitle2 => 'تأیید پیشنهاد تراکنش';

  @override
  String get inboxPageBuildPrimaryLabel => 'تأیید نهایی';

  @override
  String get inboxPageBuildChildren =>
      'واحد مبلغ پیامک نامشخص است؛ ابتدا در ویرایش پیشنهاد واحد را انتخاب کنید.';

  @override
  String inboxPageBuildChildren2(String value1) {
    return 'زمان بررسی‌شده برای ثبت: $value1';
  }

  @override
  String get inboxPageBuildChildren3 =>
      'نوع تراکنش نامشخص است؛ ابتدا در ویرایش پیشنهاد بررسی کنید.';

  @override
  String get inboxPageBuildTitle3 => 'هزینه';

  @override
  String get inboxPageBuildTitle4 => 'درآمد';

  @override
  String inboxPageBuildTitle5(String value1) {
    return 'ثبت مالی به‌عنوان $value1 را تأیید می‌کنم.';
  }

  @override
  String get inboxPageBuildSubtitle =>
      'واریز و برداشت به‌تنهایی طبقه‌بندی مالی نیستند؛ انتقال بین حساب‌های خودتان را اینجا ثبت نکنید.';

  @override
  String get inboxPageBuildTitle6 =>
      'زمان پیشنهادی را برای ثبت تراکنش تأیید می‌کنم.';

  @override
  String get inboxPageBuildSubtitle2 =>
      'این زمان دریافت پیامک است، نه زمان استخراج‌شدهٔ تراکنش. برای تغییر تاریخ یا ساعت، به ویرایش بروید.';

  @override
  String get inboxPageBuildSubtitle3 =>
      'منشأ زمان ذخیره‌شده نامشخص است. برای تغییر تاریخ یا ساعت، به ویرایش بروید.';

  @override
  String get inboxPageBuildChildren4 => 'نیازمند انتخاب';

  @override
  String inboxPageBuildChildren5(String value1) {
    return 'حساب پیشنهادی: $value1؛ انتخاب نهایی با شماست.';
  }

  @override
  String get inboxPageBuildTitle7 => 'ورود پیامک بانکی';

  @override
  String get inboxPageBuildSubtitle4 =>
      'مجوز فعال است؛ بازهٔ خواندن پیامک را جداگانه انتخاب کنید.';

  @override
  String get inboxPageBuildSubtitle5 =>
      'دسترسی خواندن و دریافت پیامک فعال نیست؛ ورود خودکار انجام نمی‌شود.';

  @override
  String get inboxPageBuildSubtitle6 => 'وضعیت مجوز پیامک هنوز بررسی نشده است.';

  @override
  String get inboxPageBuildTooltip => 'بازخوانی';

  @override
  String get inboxPageBuildTrailing => 'فعال‌سازی';

  @override
  String inboxPageAmountMessage(String value1) {
    return '$value1 (واحد نامشخص)';
  }

  @override
  String get inboxPageBuildTitle8 => 'انتخاب برای رد گروهی';

  @override
  String get inboxPageBuildChildren6 => 'تاریخ دریافت پیامک: نامشخص';

  @override
  String inboxPageBuildChildren7(String value1) {
    return 'دریافت پیامک: $value1';
  }

  @override
  String inboxPageBuildChildren8(String value1) {
    return 'تاریخ استخراج‌شدهٔ تراکنش: $value1';
  }

  @override
  String get inboxPageBuildChildren9 =>
      'تاریخ تراکنش نامشخص؛ تاریخ دریافت برای ثبت پیشنهاد شده است.';

  @override
  String inboxPageBuildChildren10(String value1) {
    return 'زمان انتخاب‌شدهٔ شما: $value1';
  }

  @override
  String get inboxPageBuildChildren11 =>
      'تاریخ تراکنش و منشأ تاریخ ذخیره‌شده نامشخص است.';

  @override
  String get commonUnknown => 'نامشخص';

  @override
  String inboxPageBuildChildren12(String value1) {
    return 'بانک: $value1';
  }

  @override
  String inboxPageSmsSenderLabel(String value1) {
    return 'فرستنده پیامک: $value1';
  }

  @override
  String get inboxPageBuildChildren13 =>
      'واحد پیامک قدیمی نامشخص؛ مبلغ ذخیره‌شده بدون تغییر حفظ شده است.';

  @override
  String get inboxPageBuildChildren14 =>
      'واحد مبلغ نامشخص است؛ در ویرایش، ریال یا تومان را انتخاب کنید.';

  @override
  String get inboxPageBuildChildren15 => 'انتخاب شما';

  @override
  String get inboxPageBuildChildren16 => 'اطلاعات پیامک';

  @override
  String inboxPageBuildChildren17(String value1, String value2) {
    return 'واحد مبلغ: $value1؛ $value2';
  }

  @override
  String inboxPageBuildChildren18(String value1) {
    return 'حساب پیشنهادی: $value1';
  }

  @override
  String inboxPageBuildChildren19(String value1) {
    return 'هشدار: $value1';
  }

  @override
  String get inboxPageBuildLabel => 'بستن جزئیات';

  @override
  String get inboxPageBuildLabel2 => 'جزئیات پیشنهاد';

  @override
  String get inboxPageBuildChildren20 => 'مقادیر فعلی بررسی';

  @override
  String inboxPageBuildChildren21(String value1) {
    return 'مبلغ بررسی‌شده: $value1';
  }

  @override
  String inboxPageBuildChildren22(String value1) {
    return 'جهت بررسی‌شده: $value1';
  }

  @override
  String inboxPageBuildChildren23(String value1) {
    return 'شرح بررسی‌شده: $value1';
  }

  @override
  String inboxPageBuildChildren24(String value1) {
    return 'راهنمای حساب: $value1';
  }

  @override
  String inboxPageBuildChildren25(String value1) {
    return 'شناسه پیگیری: $value1';
  }

  @override
  String inboxPageBuildChildren26(String value1) {
    return 'زمان برای ثبت: $value1';
  }

  @override
  String get inboxPageBuildChildren27 => 'چرا این پیشنهاد؟';

  @override
  String get inboxPageBuildChildren28 =>
      'تأییدشده؛ برای اصلاح یا برگشت تراکنش به بخش مالی بروید. حذف از صندوق ممکن نیست.';

  @override
  String get inboxPageBuildLabel3 => 'بازگردانی به صف بررسی';

  @override
  String get inboxPageBuildLabel4 => 'تأیید و ثبت';

  @override
  String get inboxPageBuildLabel5 => 'ویرایش';

  @override
  String get inboxPageBuildLabel6 => 'رد کردن';

  @override
  String get inboxPageTransactionDirectionUnknown => 'نوع نامشخص';

  @override
  String smsReviewEditorDateLabelMessage(String value1) {
    return '$value1 (سال نامشخص)';
  }

  @override
  String get smsReviewEditorBuildChildren => 'اطلاعات اصلی پیامک (بدون تغییر)';

  @override
  String get smsReviewEditorBuildChildren2 =>
      'اطلاعات اصلی پیامک قدیمی در دسترس نیست.';

  @override
  String get smsReviewEditorBuildChildren3 => 'واحد نامشخص';

  @override
  String smsReviewEditorBuildChildren4(String value1) {
    return 'مبلغ اصلی: $value1';
  }

  @override
  String get smsReviewEditorBuildChildren5 => 'انتقال';

  @override
  String smsReviewEditorBuildChildren6(String value1) {
    return 'جهت پیامک: $value1';
  }

  @override
  String smsReviewEditorBuildChildren7(String value1) {
    return 'شرح اصلی: $value1';
  }

  @override
  String smsReviewEditorBuildChildren8(String value1) {
    return 'بانک اصلی: $value1';
  }

  @override
  String smsReviewEditorBuildChildren9(String value1) {
    return 'راهنمای حساب اصلی: $value1';
  }

  @override
  String smsReviewEditorBuildChildren10(String value1) {
    return 'پیگیری اصلی: $value1';
  }

  @override
  String smsReviewEditorBuildChildren11(String value1) {
    return 'تاریخ پیامک: $value1';
  }

  @override
  String smsReviewEditorBuildChildren12(String value1) {
    return 'ساعت پیامک: $value1';
  }

  @override
  String smsReviewEditorBuildChildren13(String value1) {
    return 'زمان دریافت پیامک: $value1';
  }

  @override
  String get smsReviewEditorSaveMessage =>
      'واحد مبلغ نامشخص است؛ ریال یا تومان را انتخاب کنید.';

  @override
  String get smsReviewEditorSaveMessage2 =>
      'مبلغ باید معتبر و بزرگ‌تر از صفر باشد.';

  @override
  String get smsReviewEditorSaveMessage3 =>
      'برای تغییر زمان تراکنش، تاریخ و ساعت را صریحاً انتخاب کنید.';

  @override
  String get smsReviewEditorSaveMessage4 =>
      'مبلغ پیامک باید در واحد انتخابی عدد صحیح باشد؛ برای باقی‌ماندهٔ ریالی، ریال را انتخاب کنید.';

  @override
  String get smsReviewEditorSaveMessage5 =>
      'ذخیره انجام نشد؛ مقادیر فرم حفظ شده‌اند. دوباره تلاش کنید.';

  @override
  String get smsReviewEditorBuildTitle => 'ویرایش پیشنهاد تراکنش';

  @override
  String get smsReviewEditorBuildPrimaryLabel => 'ذخیره و بررسی';

  @override
  String get smsReviewEditorBuildChildren14 =>
      'مقادیر بررسی‌شدهٔ شما؛ ذخیرهٔ ویرایش هنوز تراکنش مالی ثبت نمی‌کند.';

  @override
  String get smsReviewEditorBuildChildren15 => 'مبلغ (واحد انتخابی)';

  @override
  String get smsReviewEditorBuildLabelText => 'واحد مبلغ';

  @override
  String get smsReviewEditorBuildChildren16 =>
      'واحد پیامک قدیمی نامشخص است؛ مقدار ذخیره‌شده بازتفسیر نمی‌شود.';

  @override
  String get smsReviewEditorBuildChildren17 => 'پذیرنده یا شرح';

  @override
  String get smsReviewEditorBuildChildren18 => 'شناسه پیگیری';

  @override
  String get smsReviewEditorBuildChildren19 => 'نام بانک';

  @override
  String get smsReviewEditorBuildChildren20 => 'راهنمای حساب یا کارت';

  @override
  String get smsReviewEditorBuildLabelText2 => 'جهت پیامک';

  @override
  String get smsReviewEditorBuildChildren21 =>
      'واریز یا برداشت به‌تنهایی به معنی درآمد یا هزینه نیست؛ طبقه‌بندی مالی را پیش از تأیید نهایی بررسی کنید.';

  @override
  String get smsReviewEditorBuildChildren22 =>
      'اطلاعات پیامک نشان‌دهندهٔ انتقال است؛ ثبت درآمد یا هزینه مجاز نیست. انتقال را در بخش مالی بین دو حساب ثبت کنید.';

  @override
  String smsReviewEditorBuildChildren23(String value1) {
    return 'پیشنهاد زمان دریافت (نه زمان تراکنش): $value1';
  }

  @override
  String get smsReviewEditorBuildLabel => 'انتخاب تاریخ تراکنش (نامشخص)';

  @override
  String smsReviewEditorBuildLabel2(String value1) {
    return 'تاریخ تراکنش: $value1';
  }

  @override
  String get smsReviewEditorBuildLabel3 => 'انتخاب ساعت تراکنش (نامشخص)';

  @override
  String smsReviewEditorBuildLabel4(String value1) {
    return 'ساعت تراکنش: $value1';
  }

  @override
  String get smsReviewEditorResultConfirmText => 'تأیید ساعت';

  @override
  String get smsReviewEditorResultHelpText => 'انتخاب ساعت تراکنش';

  @override
  String get smsScanCardLoadMessage => 'بارگذاری وضعیت ورود پیامک انجام نشد.';

  @override
  String get smsScanCardDaysTitle => 'انتخاب بازهٔ ورود پیامک';

  @override
  String get smsScanCardDaysContent =>
      'مجوز پیامک اجازهٔ خواندن تاریخچه نیست. بازه را انتخاب کنید؛ بررسی فقط روی دستگاه است و ثبت مالی نیاز به تأیید شما دارد.';

  @override
  String get smsScanCardDaysActions => 'فقط پیامک‌های جدید از این لحظه';

  @override
  String get smsScanCardDaysActions2 => '۷ روز گذشته';

  @override
  String get smsScanCardDaysActions3 => '۳۰ روز گذشته';

  @override
  String get smsScanCardChooseMessage =>
      'ذخیرهٔ انتخاب انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get smsScanCardRunMessage =>
      'ورود متوقف شد؛ مجوز را بررسی و دوباره ادامه دهید. پیامک‌های ثبت‌شده حفظ شده‌اند.';

  @override
  String get smsScanCardBuildChildren => 'ورود پیامک با انتخاب شما';

  @override
  String smsScanCardBuildChildren2(String value1) {
    return 'فقط پیامک‌های جدید از $value1';
  }

  @override
  String smsScanCardBuildChildren3(String value1, String value2) {
    return 'از $value1 تا $value2';
  }

  @override
  String smsScanCardBuildChildren4(String value1) {
    return 'تعداد پیامک‌های بررسی‌شده: $value1';
  }

  @override
  String get smsScanCardBuildChildren5 =>
      'برخی پیامک‌ها قابل تشخیص نبودند؛ تراکنشی از آن‌ها ثبت نشد.';

  @override
  String get smsScanCardBuildChildren6 => 'بررسی بازه کامل شد.';

  @override
  String get smsScanCardBuildChildren7 => 'توقف ورود پیامک';

  @override
  String get smsScanCardBuildChildren8 => 'بررسی پیامک‌های جدید';

  @override
  String get smsScanCardBuildChildren9 => 'ادامه / تلاش دوباره';

  @override
  String get smsScanCardBuildChildren10 => 'انتخاب بازهٔ پیامک';

  @override
  String get quickAddSheetBuildSubtitle => 'ثبت سریع برداشت از یک حساب';

  @override
  String get quickAddSheetBuildSubtitle2 => 'ثبت سریع واریز به یک حساب';

  @override
  String get quickAddSheetBuildSubtitle3 => 'جابجایی بین حساب‌های خودتان';

  @override
  String get quickAddSheetBuildSubtitle4 =>
      'ثبت عنوان، زمان‌بندی و گزینه‌های اختیاری';

  @override
  String get quickAddSheetSubmitMessage =>
      'ثبت انجام نشد؛ اطلاعات و برچسب‌های شما حفظ شده است. دوباره تلاش کنید.';

  @override
  String get quickAddSheetBuildTitle => 'ثبت سریع درآمد';

  @override
  String get quickAddSheetBuildTitle2 => 'ثبت سریع هزینه';

  @override
  String get quickAddSheetBuildLabelText => 'حساب';

  @override
  String get quickAddSheetBuildLabelText2 => 'شرح درآمد (اختیاری)';

  @override
  String get quickAddSheetBuildLabelText3 => 'یادداشت (اختیاری)';

  @override
  String get quickAddSheetSubmitMessage2 =>
      'حساب مبدأ و مقصد باید متفاوت باشند.';

  @override
  String get quickAddSheetBuildTitle3 => 'ثبت سریع انتقال';

  @override
  String get quickAddSheetBuildPrimaryLabel => 'ثبت انتقال';

  @override
  String get quickAddSheetBuildLabelText4 => 'از حساب';

  @override
  String get quickAddSheetBuildLabelText5 => 'به حساب';

  @override
  String get reconciliationUseCasesPlannedVsActualExplanation =>
      'برای این تعهد پرداختی تطبیق داده نشده است.';

  @override
  String get reconciliationUseCasesPlannedVsActualExplanation2 =>
      'پرداخت کامل تطبیق داده شده است.';

  @override
  String get reconciliationUseCasesPlannedVsActualExplanation3 =>
      'پرداخت به‌صورت جزئی تطبیق داده شده است.';

  @override
  String get reconciliationScoreText => 'مبلغ یکسان است';

  @override
  String get reconciliationScoreText2 => 'اختلاف مبلغ در محدوده مجاز است';

  @override
  String get reconciliationScoreText3 => 'پرداخت جزئی است';

  @override
  String get reconciliationScoreText4 => 'اختلاف مبلغ زیاد است';

  @override
  String get reconciliationScoreText5 => 'جهت تراکنش درست است';

  @override
  String get reconciliationScoreText6 => 'جهت تراکنش نادرست است';

  @override
  String get reconciliationScoreText7 =>
      'حساب مورد انتظار و حساب تراکنش یکسان است';

  @override
  String get reconciliationScoreText8 => 'حساب تراکنش متفاوت است';

  @override
  String reconciliationScoreText9(String value1) {
    return '$value1 روز با تاریخ مورد انتظار فاصله دارد';
  }

  @override
  String get reconciliationScoreText10 => 'تاریخ تراکنش خارج از بازه بررسی است';

  @override
  String get relationshipQueuePageLoadMessage =>
      'بارگذاری صف انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get relationshipQueuePageApprovedTitle =>
      'تأیید مستقل بودن باقی‌مانده‌ها';

  @override
  String get relationshipQueuePageApprovedContent =>
      'انتخاب‌شده از صفحهٔ نمایش‌داده‌شده';

  @override
  String get relationshipQueuePageApprovedContent2 => 'ناموفق از انتخاب قبلی';

  @override
  String relationshipQueuePageApprovedContent3(String value1, String value2) {
    return '$value1 مورد $value2 به تعهدی مربوط نیستند؟\nاین انتخاب همهٔ نتایج فیلتر نیست. فقط باقی‌مانده‌ها مستقل ثبت می‌شوند؛ موجودی، تراکنش‌ها و ارتباط‌های قبلی تغییر نمی‌کنند.';
  }

  @override
  String get relationshipQueuePageApprovedActions => 'تأیید مستقل بودن';

  @override
  String get relationshipQueuePageConfirmMessage =>
      'تصمیم‌ها ذخیره شدند؛ به‌روزرسانی نمایش انجام نشد. بازخوانی کنید.';

  @override
  String get relationshipQueuePageReopenContent =>
      'بررسی ارتباط دوباره باز شد؛ تاریخچه و موجودی حفظ شدند.';

  @override
  String get relationshipQueuePageReopenMessage =>
      'بازگشایی انجام نشد یا نمایش به‌روز نشد؛ بازخوانی کنید و دوباره تلاش کنید.';

  @override
  String get relationshipQueuePageUndoReopenMessage =>
      'بازگردانی انجام نشد؛ ممکن است تصمیم یا ارتباط جدیدی ثبت شده باشد. بازخوانی کنید.';

  @override
  String get relationshipQueuePageBuildTitle => 'صف بررسی ارتباط تراکنش‌ها';

  @override
  String get relationshipQueuePageBuildChildren =>
      'فقط باقی‌ماندهٔ درآمدها و هزینه‌های برگشت‌نخورده بررسی می‌شود.';

  @override
  String get relationshipQueuePageBuildLabelText => 'جستجوی شرح تراکنش';

  @override
  String get relationshipQueuePageBuildLabel => 'همه';

  @override
  String get relationshipQueuePageBuildLabel2 => 'مستقل‌های بررسی‌شده';

  @override
  String relationshipQueuePageBuildChildren2(String value1, String value2) {
    return 'صفحهٔ $value1 · حداکثر $value2 مورد؛ انتخاب همهٔ نتایج نیست.';
  }

  @override
  String get relationshipQueuePageBuildChildren3 => 'انتخاب همین صفحه';

  @override
  String get relationshipQueuePageBuildChildren4 => 'پاک‌کردن انتخاب';

  @override
  String relationshipQueuePageBuildChildren5(String value1) {
    return 'مستقل ثبت کن ($value1)';
  }

  @override
  String relationshipQueuePageBuildChildren6(
    String value1,
    String value2,
    String value3,
  ) {
    return 'بررسی‌شده: $value1 · موفق: $value2 · ناموفق: $value3';
  }

  @override
  String get relationshipQueuePageBuildChildren7 =>
      'تلاش دوباره برای ناموفق‌ها';

  @override
  String get relationshipQueuePageBuildChildren8 =>
      'موردی در این صفحه برای بررسی وجود ندارد.';

  @override
  String get relationshipQueuePageBuildSemanticLabel => 'تراکنش بدون شرح';

  @override
  String relationshipQueuePageBuildSemanticLabel2(String value1) {
    return 'انتخاب $value1';
  }

  @override
  String get relationshipQueuePageBuildSubtitle => ' · مستقل';

  @override
  String relationshipQueuePageBuildSubtitle2(
    String value1,
    String value2,
    String value3,
  ) {
    return '$value1 · باقی‌مانده: $value2$value3';
  }

  @override
  String get relationshipQueuePageBuildChildren9 =>
      'ثبت انجام نشد؛ بازخوانی یا تلاش دوباره با تأیید لازم است.';

  @override
  String get relationshipQueuePageBuildChildren10 => 'بررسی تکی ارتباط';

  @override
  String get relationshipQueuePageBuildChildren11 => 'بازگشایی بررسی ارتباط';

  @override
  String get transactionRelationshipPageLoadMessage =>
      'بارگذاری تراکنش انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get transactionRelationshipPageSaveMessage =>
      'رخداد و مبلغ معتبر در محدودهٔ مبلغ باقی‌مانده را انتخاب کنید.';

  @override
  String get transactionRelationshipPageSaveMessage2 =>
      'ثبت ارتباط انجام نشد؛ انتخاب و مبلغ شما حفظ شده است. مبلغ باقی‌مانده را بازخوانی کنید و دوباره تلاش کنید.';

  @override
  String get transactionRelationshipPageDecideContent =>
      'باقی‌ماندهٔ تراکنش مستقل ثبت شد؛ ارتباط‌های قبلی حفظ شدند.';

  @override
  String get transactionRelationshipPageDecideContent2 =>
      'بررسی ارتباط دوباره باز شد؛ اکنون می‌توانید ارتباط ثبت کنید.';

  @override
  String get transactionRelationshipPageDecideMessage =>
      'ثبت تصمیم انجام نشد؛ انتخاب و مبلغ شما حفظ شده است. اطلاعات را بازخوانی کنید و دوباره تلاش کنید.';

  @override
  String get transactionRelationshipPageDateMessage => 'بدون تاریخ';

  @override
  String get transactionRelationshipPageBuildTitle => 'تعیین ارتباط تراکنش';

  @override
  String transactionRelationshipPageBuildChildren(String value1) {
    return 'مبلغ تراکنش: $value1';
  }

  @override
  String get transactionRelationshipPageBuildChildren2 => 'حساب در دسترس نیست';

  @override
  String transactionRelationshipPageBuildChildren3(String value1) {
    return 'حساب: $value1';
  }

  @override
  String transactionRelationshipPageBuildChildren4(String value1) {
    return 'باقی‌مانده برای ارتباط: $value1';
  }

  @override
  String get transactionRelationshipPageBuildChildren5 =>
      'بررسی‌شده: باقی‌ماندهٔ تراکنش به تعهدی مربوط نیست.';

  @override
  String get transactionRelationshipPageBuildChildren6 =>
      'برای ثبت ارتباط جدید، ابتدا بررسی را دوباره باز کنید. ارتباط‌های قبلی حفظ شده‌اند.';

  @override
  String get transactionRelationshipPageBuildChildren7 =>
      'اگر مبلغ باقی‌مانده مستقل است، آن را صریحاً تأیید کنید. این تصمیم ارتباط‌های قبلی، موجودی و تاریخچه را تغییر نمی‌دهد.';

  @override
  String get transactionRelationshipPageBuildChildren8 => 'به تعهدی مربوط نیست';

  @override
  String get transactionRelationshipPageBuildChildren9 => 'در حال ثبت…';

  @override
  String get transactionRelationshipPageBuildChildren10 =>
      'تعهد و نوبت مربوط را انتخاب کنید؛ هیچ نتیجه یا مبلغ مورد انتظاری تغییر نمی‌کند.';

  @override
  String get transactionRelationshipPageBuildLabelText => 'جستجوی تعهد';

  @override
  String get transactionRelationshipPageBuildChildren11 =>
      'هنوز رخدادی برای انتخاب ثبت نشده است.';

  @override
  String get transactionRelationshipPageBuildChildren12 =>
      'تعهدی با این عبارت پیدا نشد.';

  @override
  String get transactionRelationshipPageBuildSubtitle => ' · بایگانی‌شده';

  @override
  String transactionRelationshipPageBuildLabelText2(String value1) {
    return 'مبلغ تخصیص از این تراکنش ($value1)';
  }

  @override
  String get transactionRelationshipPageBuildChildren13 => 'تأیید ارتباط';

  @override
  String get transactionRelationshipPageBuildChildren14 =>
      'مبلغ این تراکنش به‌طور کامل مرتبط شده است.';

  @override
  String get reminderPlatformScheduleTitle => 'یادآوری پلن‌اکت';

  @override
  String get reminderPlatformScheduleBody =>
      'زمان انجام یک تعهد فرا رسیده است.';

  @override
  String get reminderPlatformScheduleAndroid => 'یادآوری‌ها';

  @override
  String get reminderPlatformScheduleChannelDescription =>
      'یادآوری تعهدهای پلن‌اکت';

  @override
  String occurrenceRemindersReminderRuleLabelMessage(
    String value1,
    String value2,
  ) {
    return '$value1، $value2';
  }

  @override
  String get occurrenceRemindersReminderRuleLabelMessage2 => 'هنگام شروع';

  @override
  String occurrenceRemindersValueMessage(String value1) {
    return '$value1 روز';
  }

  @override
  String occurrenceRemindersValueMessage2(String value1) {
    return '$value1 ساعت';
  }

  @override
  String occurrenceRemindersValueMessage3(String value1) {
    return '$value1 دقیقه';
  }

  @override
  String occurrenceRemindersValueMessage4(String value1) {
    return '$value1 ثانیه';
  }

  @override
  String get occurrenceRemindersReminderRuleLabelMessage3 => 'بعد';

  @override
  String get occurrenceRemindersReminderRuleLabelMessage4 => 'قبل';

  @override
  String occurrenceRemindersReminderRuleLabelMessage5(
    String value1,
    String value2,
  ) {
    return '$value1 $value2 از شروع';
  }

  @override
  String occurrenceRemindersOccurrenceLabelMessage(
    String value1,
    String value2,
  ) {
    return '$value1، ساعت $value2';
  }

  @override
  String occurrenceRemindersOccurrenceLabelMessage2(String value1) {
    return '$value1 (بدون ساعت)';
  }

  @override
  String get occurrenceRemindersEditContent =>
      'یادآوری‌ها ذخیره نشدند؛ وضعیت نوبت را بررسی و دوباره تلاش کنید.';

  @override
  String get occurrenceRemindersEditContent2 =>
      'یادآوری‌ها ذخیره شدند؛ هماهنگ‌سازی اعلان‌ها در انتظار است.';

  @override
  String get occurrenceRemindersEditContent3 => 'یادآوری‌ها ذخیره شدند.';

  @override
  String get occurrenceRemindersEditContent4 =>
      'یادآوری‌ها ذخیره شدند؛ برای تازه‌سازی نمایش دوباره وارد صفحه شوید.';

  @override
  String get occurrenceRemindersBuildLabel =>
      'بارگذاری یادآوری‌ها انجام نشد؛ تلاش دوباره';

  @override
  String occurrenceRemindersBuildTitle(String value1) {
    return 'یادآوری‌های $value1';
  }

  @override
  String get occurrenceRemindersBuildTooltip =>
      'برای ویرایش، ابتدا نتیجهٔ نوبت را بازگردانید';

  @override
  String get occurrenceRemindersBuildTooltip2 => 'ویرایش یادآوری‌ها';

  @override
  String get occurrenceRemindersBuildTitle2 => 'ویرایش یادآوری‌های این نوبت';

  @override
  String get occurrenceRemindersBuildChildren =>
      'تغییر فقط برای این نوبت ذخیره می‌شود؛ سابقهٔ اعلان‌ها محفوظ می‌ماند.';

  @override
  String get occurrenceRemindersBuildTooltip3 => 'حذف این یادآوری';

  @override
  String get occurrenceRemindersBuildChildren2 =>
      'حذف همهٔ یادآوری‌های این نوبت';

  @override
  String get occurrenceRemindersBuildLabelText => 'دقایق قبل از شروع (دلخواه)';

  @override
  String get occurrenceRemindersBuildOnPressed =>
      'تعداد دقیقه را صفر یا بیشتر وارد کنید.';

  @override
  String get occurrenceRemindersBuildChildren3 => 'افزودن یادآوری';

  @override
  String get occurrenceRemindersBuildChildren4 =>
      'این نوبت ساعت ندارد؛ افزودن یادآوری نسبی نیازمند انتخاب صریح ساعت است.';

  @override
  String get occurrenceRemindersBuildActions => 'ذخیرهٔ یادآوری‌ها';

  @override
  String get reminderPermissionsCardEnableMessage =>
      'مجوزها فعال شدند و یادآوری‌های آینده دوباره زمان‌بندی شدند.';

  @override
  String get reminderPermissionsCardEnableMessage2 =>
      'مجوز اعلان یا زنگ دقیق فعال نیست. یادآوری‌ها ذخیره شده‌اند؛ مجوزها را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get reminderPermissionsCardEnableMessage3 =>
      'فعال‌سازی یادآوری‌ها انجام نشد. اطلاعات شما محفوظ است؛ دوباره تلاش کنید.';

  @override
  String get reminderPermissionsCardBuildTitle => 'یادآوری‌های دستگاه';

  @override
  String get reminderPermissionsCardBuildSubtitle =>
      'برای نمایش به‌موقع یادآوری‌ها، اجازهٔ اعلان و زنگ دقیق لازم است. اگر تنظیمات اعلان دستگاه باز شد، اعلان‌های برنامه را فعال کنید و به برنامه برگردید تا یادآوری‌ها بازسازی شوند. ثبت و نگهداری تعهدها به این مجوزها وابسته نیست.';

  @override
  String get reminderPermissionsCardBuildLabel => 'در حال بررسی مجوزها';

  @override
  String get reminderPermissionsCardBuildLabel2 =>
      'فعال‌سازی و بازسازی یادآوری‌ها';

  @override
  String financialReportChartBuildChildren(String value1, String value2) {
    return 'کمینه: $value1؛ بیشینه: $value2؛ خط مبنا صفر است.';
  }

  @override
  String financialReportChartBuildChildren2(String value1) {
    return 'گروه‌ها از راست به چپ: $value1';
  }

  @override
  String get financialReportChartBuildChildren3 =>
      'زمان از راست به چپ؛ مقدار هر نقطه در جزئیات آمده است.';

  @override
  String get financialReportChartBuildChildren4 =>
      'جمع منفی ناشی از اصلاح در سهم دایره لحاظ نمی‌شود؛ مقدار دقیق در جزئیات است.';

  @override
  String get financialReportChartBuildChildren5 =>
      'سهم مثبت برای نمایش دایره وجود ندارد.';

  @override
  String get financialReportChartBuildChildren6 => 'همهٔ مقادیر صفر هستند.';

  @override
  String financialReportChartBuildChildren7(String value1) {
    return '؛ $value1٪';
  }

  @override
  String financialReportChartBuildChildren8(
    String value1,
    String value2,
    String value3,
    String value4,
  ) {
    return '$value1 · $value2: $value3$value4';
  }

  @override
  String get financialReportChartBuildTitle => 'مقادیر دقیق نمودار';

  @override
  String get commonClauseSeparator => '؛ ';

  @override
  String financialReportChartBuildChildren9(
    String value1,
    String value2,
    String value3,
  ) {
    return '$value1 $value2$value3';
  }

  @override
  String financialReportChartBuildChildren10(String value1, String value2) {
    return '$value1: $value2';
  }

  @override
  String get reportBarChartBuildChildren =>
      'مبدأ میله‌ها صفر است؛ مقدار منفی با علامت − مشخص شده است.';

  @override
  String get reportsPagePersonalReportKindOverview => 'مرور هفته و ماه';

  @override
  String get reportsPagePersonalReportKindPerformance =>
      'برنامه در برابر عملکرد';

  @override
  String get reportsPagePersonalReportKindAttention => 'موارد نیازمند پیگیری';

  @override
  String get reportsPagePersonalReportKindCashFlow => 'دخل‌وخرج';

  @override
  String get reportsPagePersonalReportKindSettlement =>
      'پرداخت‌های برنامه‌ریزی‌شده و واقعی';

  @override
  String get reportsPagePersonalReportKindPackages => 'وضعیت کلاس‌ها و بسته‌ها';

  @override
  String get reportsPagePersonalReportKindTopic => 'گزارش موضوعی و هشتگ';

  @override
  String get reportsPagePersonalReportKindUpcoming =>
      'برنامه و پرداخت‌های پیش‌رو';

  @override
  String get reportsPagePersonalReportKindChanges =>
      'جابه‌جایی و لغو برنامه‌ها';

  @override
  String get reportsPagePersonalReportKindAccounts => 'گردش و موجودی حساب‌ها';

  @override
  String get reportsPagePersonalReportKindRecurringFinance =>
      'هزینه‌های تکرارشونده و اقساط';

  @override
  String get reportsPageLoadMessage => 'گزارش بارگیری نشد؛ دوباره تلاش کنید.';

  @override
  String get reportsPagePickDateContent =>
      'بازه باید به‌ترتیب تاریخ و حداکثر ۳۶۶ روز باشد.';

  @override
  String get reportsPagePresetMessage => 'این هفته';

  @override
  String get reportsPagePresetMessage2 => 'ماه گذشته';

  @override
  String get reportsPagePresetMessage3 => '۳۰ روز آینده';

  @override
  String get reportsPageFiltersTitle => 'فیلترهای گزارش';

  @override
  String get reportsPageFiltersSubtitle => 'بدون جست‌وجو';

  @override
  String reportsPageFiltersSubtitle2(String value1, String value2) {
    return 'هشتگ‌ها: $value1؛ $value2';
  }

  @override
  String get reportsPageFiltersLabelText => 'جست‌وجو در عنوان و توضیحات';

  @override
  String get reportsPageFiltersChildren => 'روش انتخاب هشتگ';

  @override
  String get reportsPageFiltersChildren2 => 'حداقل یکی از هشتگ‌ها';

  @override
  String get reportsPageFiltersChildren3 => 'همهٔ هشتگ‌ها';

  @override
  String get reportsPageFiltersChildren4 => 'بدون هشتگ';

  @override
  String get reportsPageFiltersChildren5 => 'هنوز هشتگی ثبت نشده است.';

  @override
  String get reportsPageFiltersTitle2 => 'حذف هشتگ از نتایج';

  @override
  String reportsPageFiltersLabel(String value1) {
    return 'حذف $value1';
  }

  @override
  String get reportsPageFiltersChildren6 => 'دوره یا بسته';

  @override
  String reportsPageFiltersChildren7(String value1, String value2) {
    return '$value1 — $value2';
  }

  @override
  String get reportsPageFiltersChildren8 => 'نوع تعهد';

  @override
  String get reportsPageFiltersChildren9 => 'وضعیت نوبت';

  @override
  String get reportsPageFiltersChildren10 => 'واحد پول';

  @override
  String get reportsPageFiltersChildren11 => 'جهت مالی';

  @override
  String get reportsPageFiltersChildren12 => 'پرداخت';

  @override
  String get reportsPageFiltersChildren13 => 'منبع تراکنش';

  @override
  String get reportsPageFiltersChildren14 => 'دستی';

  @override
  String get reportsPageFiltersChildren15 => 'پیامک';

  @override
  String get reportsPageFiltersChildren16 => 'واردشده';

  @override
  String get reportsPageFiltersChildren17 => 'مبنای هشتگ تراکنش';

  @override
  String get reportsPageFiltersChildren18 => 'هشتگ خود تراکنش';

  @override
  String get reportsPageFiltersChildren19 => 'سهم تطبیق‌یافته با تعهد هشتگ‌دار';

  @override
  String get reportsPageFiltersChildren20 => 'وضعیت تسویه';

  @override
  String get reportsPageFiltersTitle3 => 'فیلتر بر اساس تاریخ اولیه';

  @override
  String get reportsPageFiltersChildren21 =>
      'پاک‌کردن فیلترها (تاریخ حفظ می‌شود)';

  @override
  String get reportsPageBuildTooltip => 'تازه‌کردن گزارش';

  @override
  String get reportsPageBuildLabelText => 'نوع گزارش';

  @override
  String get reportsPageBuildChildren => 'این ماه';

  @override
  String reportsPageBuildChildren2(String value1) {
    return 'از $value1';
  }

  @override
  String reportsPageBuildChildren3(String value1) {
    return 'تا $value1';
  }

  @override
  String get reportsPageBuildChildren4 =>
      'فقط داده‌های ثبت‌شده روی این دستگاه؛ پایان بازه شامل تمام روز است.';

  @override
  String reportsPageBuildChildren5(String value1, String value2) {
    return 'انتخاب: $value1؛ حذف: $value2';
  }

  @override
  String get reportsPageContentMessage =>
      'نتیجهٔ فعلی برای تاریخ نوبت‌های انتخاب‌شده؛ ثبت نتیجه، زمان واقعی انجام را مشخص نمی‌کند.';

  @override
  String get reportsPageContentTitle => 'توزیع وضعیت نوبت‌ها';

  @override
  String reportsPageContentMessage2(String value1, String value2) {
    return 'نوبت‌های ثبت‌شده: $value1؛ تعیین‌وضعیت‌شده: $value2';
  }

  @override
  String get reportsPageContentMessage3 =>
      'نوبت ثبت‌شده‌ای با این فیلترها وجود ندارد.';

  @override
  String get reportsPageContentMessage4 =>
      'انتقال، موجودی اولیه و تعدیل در دخل‌وخرج حساب نمی‌شوند؛ بازپرداخت در ورودی لحاظ می‌شود.';

  @override
  String get reportsPageContentMessage5 =>
      'فقط سهم تطبیق‌یافتهٔ تراکنش‌های معتبر؛ این نما گزارش کل گردش نقدی نیست.';

  @override
  String reportsPageContentMessage6(String value1) {
    return 'جریان نقدی — $value1';
  }

  @override
  String get reportsPageContentMessage7 => 'مقایسهٔ دخل‌وخرج';

  @override
  String get reportsPageContentMessage8 => 'خالص';

  @override
  String get reportsPageContentMessage9 =>
      'دریافت یا پرداختی با این فیلترها وجود ندارد.';

  @override
  String get reportsPageContentMessage10 => 'گروه‌بندی گردش';

  @override
  String get reportsPageContentMessage11 => 'روز';

  @override
  String get reportsPageContentMessage12 => 'ماه شمسی';

  @override
  String reportsPageContentMessage13(String value1) {
    return 'مقایسهٔ خالص گروه‌ها — $value1';
  }

  @override
  String reportsPageContentMessage14(String value1, String value2) {
    return '$value1؛ خالص: $value2';
  }

  @override
  String get reportsPageContentMessage15 => 'مقایسهٔ گردش گروه';

  @override
  String get reportsPageContentMessage16 =>
      'تسویه بر اساس سررسید نوبت و تطبیق‌های معتبر فعلی است؛ تاریخ پرداخت ممکن است خارج از بازه باشد.';

  @override
  String get reportsPageContentTitle2 => 'مبلغ تسویه‌شده و باقی‌ماندهٔ تعهدات';

  @override
  String get reportsPageContentLabels => 'تعهدات';

  @override
  String get reportsPageFinancialDueStateSettled => 'تسویه‌شده';

  @override
  String get reportsPageFinancialDueStatePartial => 'باقی‌ماندهٔ تسویهٔ جزئی';

  @override
  String get reportsPageFinancialDueStatePending => 'در انتظار';

  @override
  String get reportsPageFinancialDueStateOverdue => 'سررسیدگذشته';

  @override
  String get reportsPageFinancialDueStatePartial2 => 'تسویهٔ جزئی در انتظار';

  @override
  String reportsPageContentMessage17(String value1, String value2) {
    return '$value1: $value2 تعهد مالی';
  }

  @override
  String get reportsPageContentMessage18 => 'برنامه در برابر تسویه';

  @override
  String get reportsPageContentMessage19 => 'برنامه';

  @override
  String get reportsPageContentMessage20 => 'تطبیق';

  @override
  String get reportsPageContentMessage21 => 'باقی‌مانده';

  @override
  String reportsPageContentMessage22(
    String value1,
    String value2,
    String value3,
  ) {
    return 'برنامه: $value1؛ تطبیق: $value2؛ باقی‌مانده: $value3';
  }

  @override
  String reportsPageContentSubtitle(String value1) {
    return '\nمازاد: $value1';
  }

  @override
  String reportsPageContentSubtitle2(
    String value1,
    String value2,
    String value3,
    String value4,
    String value5,
  ) {
    return '$value1؛ $value2\nبرنامه: $value3؛ باقی‌مانده: $value4$value5';
  }

  @override
  String get reportsPageContentMessage23 =>
      'انتظار مالی ثبت‌شده‌ای با این فیلترها وجود ندارد.';

  @override
  String reportsPageContentMessage24(String value1) {
    return 'اعتبار دفتر تا پایان $value1؛ تعداد برنامه‌ریزی‌شده و حضور، معادل مصرف اعتبار نیست.';
  }

  @override
  String reportsPageContentMessage25(String value1, String value2) {
    return '$value1 — بسته از $value2';
  }

  @override
  String get reportsPageContentTitle3 => 'مقایسهٔ اعتبار دفتر';

  @override
  String get reportsPageContentData => 'اعتبار';

  @override
  String get reportsPageContentData2 => 'کسر دفتر';

  @override
  String reportsPageContentMessage26(String value1, String value2) {
    return 'اعتبار تنظیم‌شدهٔ بسته: $value1 $value2';
  }

  @override
  String reportsPageContentMessage27(
    String value1,
    String value2,
    String value3,
    String value4,
  ) {
    return 'اعتبار: $value1؛ کسر دفتر: $value2؛ باقی‌مانده: $value3 $value4';
  }

  @override
  String get reportsPageContentMessage28 =>
      'اعطای اعتبار در دفتر ثبت نشده است؛ باقی‌ماندهٔ قابل اتکا در دسترس نیست.';

  @override
  String get reportsPageContentMessage29 => 'تاریخ تعیین نشده';

  @override
  String reportsPageContentMessage30(String value1) {
    return 'اعتبار تا: $value1';
  }

  @override
  String get reportsPageContentMessage31 =>
      'تاریخ اعتبار گذشته است؛ باقی‌ماندهٔ دفتر به معنی امکان استفاده نیست.';

  @override
  String get reportsPageContentMessage32 => 'تعیین نشده';

  @override
  String get reportsPageContentMessage33 => 'ثبت نشده';

  @override
  String reportsPageContentMessage34(String value1, String value2) {
    return 'پایان برنامه: $value1؛ پایان واقعی: $value2';
  }

  @override
  String get reportsPageContentMessage35 =>
      'در این بازه تغییری در دفتر اعتبار ثبت نشده است.';

  @override
  String reportsPageContentSubtitle3(String value1) {
    return '؛ $value1';
  }

  @override
  String get reportsPageContentMessage36 =>
      'بسته‌ای با این فیلترها وجود ندارد.';

  @override
  String get reportsPageContentTitle4 => 'برنامهٔ ثبت‌شده و پیش‌نمایش';

  @override
  String get reportsPageContentData3 => 'نوبت ثبت‌شده';

  @override
  String get reportsPageContentData4 => 'پیش‌نمایش ذخیره‌نشده';

  @override
  String reportsPageContentMessage37(String value1) {
    return 'پیش‌نمایش ذخیره‌نشده: $value1';
  }

  @override
  String get reportsPageContentMessage38 =>
      'این نوبت‌ها هنوز ثبت نشده‌اند و در شمارش عملکرد، تسویه و مصرف اعتبار وارد نمی‌شوند.';

  @override
  String reportsPageContentSubtitle4(String value1) {
    return '$value1؛ پیش‌نمایش';
  }

  @override
  String get reportsPageContentMessage39 =>
      'جمع مالی بالا فقط انتظارات ثبت‌شده را شامل می‌شود؛ مبلغ نوبت‌های پیش‌نمایش در آن نیست.';

  @override
  String get reportsPageContentTitle5 =>
      'حجم موارد نیازمند پیگیری (گروه‌ها ممکن است هم‌پوشانی داشته باشند)';

  @override
  String get reportsPageContentData5 => 'نوبت نیازمند پیگیری';

  @override
  String get reportsPageContentData6 => 'تراکنش نیازمند تعیین ارتباط';

  @override
  String reportsPageContentMessage40(String value1) {
    return 'تراکنش‌های نیازمند تعیین ارتباط: $value1';
  }

  @override
  String get reportsPageContentTitle6 => 'تراکنش';

  @override
  String reportsPageContentSubtitle5(String value1, String value2) {
    return 'باقی‌مانده: $value1؛ $value2';
  }

  @override
  String get reportsPageContentMessage41 =>
      'موجودی از تمام دفتر حساب محاسبه می‌شود؛ هشتگ و جست‌وجو فقط ریز گردش را محدود می‌کنند. این موجودی الزاماً موجودی واقعی بانک نیست.';

  @override
  String get reportsPageContentMessage42 => 'تغییر موجودی از کل دفتر حساب';

  @override
  String get reportsPageContentMessage43 => 'ابتدای دوره';

  @override
  String get reportsPageContentMessage44 => 'خالص گردش کل دوره';

  @override
  String get reportsPageContentMessage45 => 'پایان دوره';

  @override
  String get reportsPageContentTitle7 => 'روند موجودی پایان روز از کل دفتر';

  @override
  String get reportsPageContentSeries => 'موجودی';

  @override
  String reportsPageContentMessage46(String value1) {
    return 'ابتدای دوره: $value1';
  }

  @override
  String reportsPageContentMessage47(String value1) {
    return 'خالص گردش کل دوره: $value1';
  }

  @override
  String reportsPageContentMessage48(String value1) {
    return 'پایان دوره: $value1';
  }

  @override
  String get reportsPageContentMessage49 =>
      'ریز گردش مطابق فیلترهای انتخاب‌شده:';

  @override
  String get reportsPageContentMessage50 => 'حسابی با این فیلترها وجود ندارد.';

  @override
  String reportsPageResultMessage(String value1, String value2) {
    return 'مقایسه با بازهٔ هم‌طول قبلی: $value1 تا $value2؛ همان فیلترها اعمال می‌شوند.';
  }

  @override
  String reportsPageCashChartsTitle(String value1) {
    return 'مقایسهٔ دوره‌ها — $value1';
  }

  @override
  String get reportsPageCashChartsLabels => 'دورهٔ قبلی';

  @override
  String get reportsPageCashChartsLabels2 => 'دورهٔ انتخاب‌شده';

  @override
  String reportsPageCashChartsTitle2(String value1) {
    return 'درآمد و هزینهٔ ماهانه — $value1';
  }

  @override
  String get reportsPrimaryTagMissing => 'بدون تگ اصلی';

  @override
  String get reportsPrimaryTagOther => 'سایر';

  @override
  String get reportsPrimaryTagDetails => 'جزئیات همهٔ تگ‌های اصلی';

  @override
  String get reportsPrimaryTagExplanation =>
      'گروه‌بندی فقط بر اساس تگ اصلیِ انتخاب‌شده است؛ تگ‌های مکمل گروه را تغییر نمی‌دهند. ده گروه مثبت بزرگ‌تر نمایش داده می‌شوند و سایر، جمع گروه‌های مثبت باقی‌مانده است. بدون تگ اصلی همیشه جداست. درصدها سهم مجموع گروه‌های مثبت‌اند، نه جمع خالص؛ صفر و منفی در جزئیات حفظ می‌شوند. در حالت تخصیص فقط سهم واقعی محاسبه می‌شود.';

  @override
  String get reportsTagCombinationUntagged => 'بدون برچسب';

  @override
  String get reportsTagCombinationExplanation =>
      'هر ترکیب برچسب یک گروه مستقل است؛ هر تراکنش فقط یک‌بار شمرده می‌شود. درصدها سهم از مجموع گروه‌های مثبت‌اند، نه جمع خالص درآمد یا هزینه. برچسب‌ها متعلق به خود تراکنش‌اند، حتی در حالت سهم تخصیص.';

  @override
  String get reportsPageCashChartsTitle3 => 'سهم منابع درآمد بر اساس تگ اصلی';

  @override
  String get reportsPageCashChartsTitle4 => 'سهم هزینه بر اساس تگ اصلی';

  @override
  String get reportsPageCashChartsSeries => 'مبلغ';

  @override
  String get reportsPageRecurringChartsMessage =>
      'تعهدهای صریحاً تکرارشونده؛ مبنا سررسید و تطبیق فعلی است، نه اصل بدهی یا تاریخ پرداخت. آینده فقط شامل انتظارهای مالی ثبت‌شده است.';

  @override
  String get reportsPageRecurringChartsTitle =>
      'روند هزینه‌های تکرارشونده و اقساط';

  @override
  String get reportsPageRecurringChartsSeries => 'تطبیق واقعی';

  @override
  String get reportsPageOccurrenceTileSubtitle =>
      '\nنتیجهٔ واقعی ثبت نشده است.';

  @override
  String reportsPageOccurrenceTileSubtitle2(String value1) {
    return '\nتاریخ اولیه: $value1';
  }

  @override
  String get reportsPageOccurrenceTileSubtitle3 => '؛ تعهد بایگانی‌شده';

  @override
  String reportsPageOccurrenceTileSubtitle4(
    String value1,
    String value2,
    String value3,
    String value4,
    String value5,
  ) {
    return '$value1؛ $value2$value3$value4$value5';
  }

  @override
  String reportsPageMovementTileSubtitle(
    String value1,
    String value2,
    String value3,
    String value4,
  ) {
    return '$value1؛ $value2؛ $value3\n$value4';
  }

  @override
  String get reportsPageReportSettlementStateUnpaid => 'تسویه نشده';

  @override
  String get reportsPageReportSettlementStatePartial => 'تسویهٔ جزئی';

  @override
  String get reportsPageReportSettlementStateSettled => 'تسویه شده';

  @override
  String get reportsPageReportSettlementStateOverpaid => 'تطبیق دارای مازاد';

  @override
  String get reportsPageEntitlementUnitTypeSession => 'جلسه';

  @override
  String get reportsPageEntitlementUnitTypeHour => 'ساعت';

  @override
  String get reportsPageEntitlementUnitTypeVisit => 'مراجعه';

  @override
  String get reportsPageEntitlementUnitTypeCredit => 'واحد اعتبار';

  @override
  String get reportsPageEntitlementEntryTypeGrant => 'اعطای اعتبار';

  @override
  String get reportsPageEntitlementEntryTypeConsume => 'مصرف';

  @override
  String get reportsPageEntitlementEntryTypeAdjustment => 'اصلاح اعتبار';

  @override
  String get reportsPageEntitlementEntryTypeExpire => 'انقضا';

  @override
  String get reportsPageEntitlementEntryTypeRefund => 'بازپرداخت اعتبار';

  @override
  String get occurrenceCompleted => 'انجام‌شده';

  @override
  String get reportsPageActualOutcomeAttended => 'حضور';

  @override
  String get reportsPageActualOutcomeCancelled => 'لغو';

  @override
  String get reportsPageActualOutcomeMissed => 'ازدست‌رفته';

  @override
  String get occurrenceSkipped => 'عدم حضور';

  @override
  String get reportsPageActualOutcomePartial => 'نتیجهٔ جزئی';

  @override
  String get reportsPageActualOutcomeReopened => 'بازگشایی‌شده';

  @override
  String get reportsPageAccountEntryTypeAdjustment => 'تعدیل';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel =>
      'انجام شد / حضور داشت';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence =>
      'این نوبت به‌عنوان انجام‌شده ثبت می‌شود.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel2 =>
      'لغو توسط ارائه‌دهنده';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence2 =>
      'اعتبار طبق سیاست ثبت می‌شود و جلسهٔ جبرانی لازم است.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence3 =>
      'اعتبار طبق سیاست لغو ارائه‌دهنده ثبت می‌شود.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel3 => 'لغو توسط من';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence4 =>
      'اثر لغو بر اعتبار به زمان اعلام و سیاست جلسه بستگی دارد.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence5 =>
      'اثر عدم حضور بر اعتبار طبق سیاست جلسه ثبت می‌شود.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel4 =>
      'جابه‌جایی زمان';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence6 =>
      'زمان این نوبت تغییر می‌کند و یادآوری‌ها باید بازسازی شوند.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel5 =>
      'بازگردانی / بازگشایی';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence7 =>
      'این نوبت دوباره برای اقدام در دسترس قرار می‌گیرد.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel6 =>
      'ساخت جلسهٔ جبرانی';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence8 =>
      'جلسهٔ جبرانی بدون حذف سابقه ساخته می‌شود.';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsLabel7 =>
      'بازگردانی نتیجه';

  @override
  String get occurrenceActionsAvailableOccurrenceActionsConsequence9 =>
      'نتیجهٔ قبلی محفوظ می‌ماند و بازگشایی ثبت می‌شود. پرداخت و اعتبار جلسه تغییر نمی‌کند.';

  @override
  String get editScheduleDialogBuildTitle => 'ویرایش زمان نوبت';

  @override
  String get editScheduleDialogBuildLabelText => 'دامنهٔ تغییر';

  @override
  String get editScheduleDialogBuildItems => 'فقط این نوبت';

  @override
  String get editScheduleDialogBuildItems2 => 'این نوبت و نوبت‌های بعد';

  @override
  String get editScheduleDialogBuildItems3 => 'نوبت‌های آیندهٔ دورهٔ فعال';

  @override
  String get editScheduleDialogBuildChildren =>
      'سوابق انجام‌شده و نوبت‌های دستی تغییر نمی‌کنند. پرداخت و اعتبار جلسه نیز تغییر نمی‌کند.';

  @override
  String get editScheduleDialogBuildActions => 'ذخیرهٔ زمان';

  @override
  String get occurrenceActionRowSelectedTitle => 'ثبت نتیجهٔ نوبت';

  @override
  String get occurrenceActionRowSelectedChildren => 'حضور داشتم';

  @override
  String get occurrenceActionRowSelectedChildren2 => 'لغو شد';

  @override
  String get occurrenceActionRowSelectedChildren3 => 'بخشی انجام شد';

  @override
  String occurrenceActionRowConfirmedContent(String value1) {
    return '$value1\nپرداخت و اعتبار جلسه تغییر نمی‌کند.';
  }

  @override
  String get occurrenceActionRowConfirmedActions => 'بازگشت';

  @override
  String get occurrenceActionRowPerformContent => 'وضعیت نوبت ثبت شد.';

  @override
  String get occurrenceActionRowPerformContent2 =>
      'وضعیت نوبت ثبت شد؛ هماهنگ‌سازی یادآوری هنوز انجام نشده است.';

  @override
  String get occurrenceActionRowPerformContent3 =>
      'ثبت وضعیت نوبت انجام نشد؛ دوباره تلاش کنید.';

  @override
  String get occurrenceActionRowShowHistoryTitle => 'سابقهٔ نتیجهٔ نوبت';

  @override
  String get occurrenceActionRowShowHistoryBuilder =>
      'خواندن سابقه انجام نشد؛ دوباره باز کنید.';

  @override
  String get occurrenceActionRowShowHistoryBuilder2 =>
      'هنوز نتیجه‌ای ثبت نشده است.';

  @override
  String get occurrenceActionRowActualOutcomeAttended => 'حضور ثبت شد';

  @override
  String get occurrenceActionRowActualOutcomeMissed => 'از دست رفت';

  @override
  String get occurrenceActionRowActualOutcomeReopened =>
      'بازگشایی؛ نتیجهٔ قبلی محفوظ است';

  @override
  String get occurrenceActionRowLabelMessage => 'نوبت برنامه‌ریزی‌شده';

  @override
  String occurrenceActionRowBuildSubtitle(String value1) {
    return '$value1 — مشاهدهٔ سابقه';
  }

  @override
  String get occurrenceActionRowBuildTooltip => 'اقدامات نوبت';

  @override
  String get occurrenceScheduled => 'برنامه‌ریزی‌شده';

  @override
  String get occurrenceDue => 'موعد رسیده';

  @override
  String get occurrenceRescheduled => 'جابه‌جا شده';

  @override
  String get occurrenceOverdue => 'عقب‌افتاده';

  @override
  String get occurrenceDeferred => 'موکول شده';

  @override
  String get occurrencePendingDecision => 'نیازمند تصمیم';

  @override
  String get settingsAboutApp => 'درباره پلن‌اکت';

  @override
  String get aboutPageBuildSemanticLabel => 'نشان پلن‌اکت';

  @override
  String get aboutPageBuildChildren =>
      'دستیار شخصی فارسی برای مدیریت تعهدها، برنامه‌ها و امور مالی روزمره؛ با تقویم شمسی و امکانات اصلی آفلاین.';

  @override
  String get aboutPageBuildTitle => 'از برنامه تا واقعیت';

  @override
  String get aboutPageBuildText =>
      'چه چیزی قرار بود اتفاق بیفتد؟ در واقعیت چه اتفاقی افتاد؟ اکنون چه چیزی نیاز به توجه دارد؟\nپلن‌اکت برنامه‌ریزی، زمان‌بندی، یادآوری، اقدام، ثبت نتیجه و تطبیق پرداخت‌ها را به هم پیوند می‌دهد تا بتوانید برنامه و عملکرد واقعی خود را کنار هم ببینید.';

  @override
  String get aboutPageBuildTitle2 => 'بخش‌های برنامه';

  @override
  String get aboutPageBuildText2 =>
      'امروز: مرور کارهای پیش رو و موارد نیازمند توجه.\nتعهدها و تقویم: ثبت برنامه‌های یک‌باره و تکرارشونده، نمایش نوبت‌ها و ثبت نتیجهٔ آن‌ها.\nاعتبار جلسات: پیگیری اعتبار و مصرف جلسات بسته‌ها، جدا از زمان‌بندی.\nمالی: حساب‌ها، درآمد، هزینه، انتقال بین حساب‌ها و ارتباط پرداخت‌ها با تعهدها.\nگزارش‌ها: مرور برنامه و عملکرد، پرداخت‌ها و گردش مالی در بازهٔ انتخابی.\nصندوق ورودی: بررسی و تأیید پیشنهادهای استخراج‌شده از پیامک‌های بانکی.';

  @override
  String get aboutPageBuildTitle3 => 'حریم خصوصی و دسترسی‌ها';

  @override
  String get aboutPageBuildText3 =>
      'اطلاعات شخصی و مالی به‌صورت پیش‌فرض روی دستگاه شما نگهداری می‌شود. استفاده از امکانات اصلی به حساب ابری یا اینترنت نیاز ندارد.\nخواندن پیامک‌های بانکی با اجازهٔ شما و انتخاب محدودهٔ ورود انجام می‌شود؛ پیشنهادها پیش از ثبت مالی نیاز به بررسی و تأیید دارند.\nبرای دریافت یادآوری، دسترسی اعلان‌ها و تنظیمات دستگاه را بررسی کنید. قفل برنامه را می‌توانید در تنظیمات فعال کنید؛ دسترسی آن به امکانات احراز هویت دستگاه وابسته است.';

  @override
  String get aboutPageBuildText4 =>
      'از منوی «بیشتر» می‌توانید پشتیبان رمزگذاری‌شده تهیه کنید یا اطلاعات را بازیابی کنید. پشتیبان‌گیری با اقدام شما انجام می‌شود؛ نگهداری محلی به‌تنهایی جای پشتیبان را نمی‌گیرد.\nفایل پشتیبان و کلید بازیابی آن را جداگانه و در جای امن نگه دارید. برای بازیابی پشتیبان جدید روی دستگاه دیگر، هر دو لازم‌اند؛ بدون کلید، بازیابی ممکن نیست. فایل و کلید را در اختیار دیگران نگذارید.';

  @override
  String get aboutPageBuildTitle4 => 'وضعیت توسعه';

  @override
  String get aboutPageBuildText5 =>
      'پلن‌اکت در حال توسعه است. وجود یک قابلیت در برنامه به معنی تکمیل همهٔ بررسی‌های انتشار نیست؛ یادآوری‌ها، بازیابی روی دستگاه جدید و دسترسی‌های بومی همچنان به بررسی روی دستگاه نیاز دارند.';

  @override
  String get aboutPageBuildChildren2 => 'نسخهٔ نصب‌شده';

  @override
  String get aboutPageBuildChildren3 => 'خواندن اطلاعات نسخه انجام نشد.';

  @override
  String get aboutPageBuildChildren4 => 'در حال خواندن اطلاعات نسخه…';

  @override
  String aboutPageBuildChildren5(String value1, String value2) {
    return 'نسخه: $value1\nشمارهٔ ساخت: $value2';
  }

  @override
  String get aboutPageBuildTitle5 => 'سازنده و مجوز';

  @override
  String get aboutPageBuildText6 =>
      'حقوق اثر: Iarash، ۲۰۲۶\nمجوز پلن‌اکت: PolyForm Noncommercial 1.0.0\nاین مجوز دارای محدودیت استفادهٔ تجاری است. شرایط کامل مجوز برنامه و مجوز کتابخانه‌های به‌کاررفته را در بخش زیر بخوانید.';

  @override
  String get aboutPageBuildLabel => 'مشاهدهٔ مجوزها';

  @override
  String get appLockSettingsCardChangeMessage => 'قفل برنامه فعال شد.';

  @override
  String get appLockSettingsCardChangeMessage2 => 'قفل برنامه غیرفعال شد.';

  @override
  String get appLockSettingsCardChangeMessage3 =>
      'تغییر قفل انجام نشد. احراز هویت و قفل دستگاه را بررسی و دوباره تلاش کنید.';

  @override
  String get appLockSettingsCardBuildTitle => 'قفل برنامه';

  @override
  String get appLockSettingsCardBuildSubtitle => 'در حال تأیید و ذخیره…';

  @override
  String get appLockSettingsCardBuildSubtitle2 =>
      'ورود و بازگشت به برنامه با اثر انگشت یا رمز قفل دستگاه؛ تغییر این گزینه نیز نیازمند تأیید هویت است.';

  @override
  String get moneyUnitSettingsCardSelectMessage =>
      'ذخیرهٔ واحد پول انجام نشد؛ دوباره انتخاب کنید.';

  @override
  String get moneyUnitSettingsCardBuildChildren => 'واحد نمایش و ورود پول';

  @override
  String get moneyUnitSettingsCardBuildChildren2 =>
      'مبالغ ایرانی با این واحد نمایش داده می‌شوند؛ مبالغ ذخیره‌شده تغییر نمی‌کنند. واحد هر فرم هنگام باز شدن مشخص می‌شود.';

  @override
  String get settingsAppearance => 'حالت نمایش';

  @override
  String get settingsAppearanceDescription =>
      'انتخاب حالت روشن، تاریک یا هماهنگ با دستگاه';

  @override
  String get settingsMorningReminderTitle => 'یادآوری صبحگاهی';

  @override
  String get settingsMorningReminderDescription =>
      'پس از اولین بازکردن قفل گوشی در بازهٔ صبح، اگر برای امروز یادآوری فعالی وجود داشته باشد، یک اعلان نمایش داده می‌شود.';

  @override
  String get settingsMorningReminderStart => 'شروع بازهٔ صبح';

  @override
  String get settingsMorningReminderEnd => 'پایان بازهٔ صبح';

  @override
  String get settingsMorningReminderDisabled => 'یادآوری صبحگاهی غیرفعال است.';

  @override
  String get settingsMorningReminderSaveError =>
      'تنظیم یادآوری صبحگاهی ذخیره نشد؛ دوباره تلاش کنید.';

  @override
  String get settingsBackground => 'تصویر پس‌زمینه';

  @override
  String get settingsBackgroundDescription =>
      'تصویر انتخابی پشت محتوای صفحه‌ها نمایش داده می‌شود؛ کارت‌ها و نوارها ظاهر فعلی را حفظ می‌کنند.';

  @override
  String get settingsBackgroundNone => 'بدون تصویر';

  @override
  String get settingsBackgroundBotanical => 'برگ‌های آرام';

  @override
  String get settingsBackgroundPersianWaves => 'موج ایرانی';

  @override
  String get settingsBackgroundMistyMountains => 'مه کوهستان';

  @override
  String get settingsBackgroundSilkDunes => 'کویر ابریشمی';

  @override
  String get settingsBackgroundIndigoGarden => 'باغ نیلی';

  @override
  String get settingsBackgroundQuietDawn => 'سپیدهٔ آرام';

  @override
  String get settingsBackgroundNightWaves => 'موج شب';

  @override
  String get settingsBackgroundLoadError => 'بارگیری تنظیم پس‌زمینه انجام نشد.';

  @override
  String get settingsBackgroundSaveError =>
      'ذخیرهٔ پس‌زمینه انجام نشد؛ دوباره انتخاب کنید.';

  @override
  String get settingsThemeSystem => 'دستگاه';

  @override
  String get settingsThemeLight => 'روشن';

  @override
  String get settingsThemeDark => 'تاریک';

  @override
  String get settingsSecurity => 'امنیت';

  @override
  String get settingsAbout => 'درباره';

  @override
  String get settingsPageBuildSubtitle =>
      'معرفی برنامه، نسخه، حریم خصوصی و مجوزها';

  @override
  String get attentionEngineAttentionActionDetermineOccurrenceStatus =>
      'تعیین وضعیت';

  @override
  String get attentionEngineAttentionActionReconcilePayment => 'تطبیق پرداخت';

  @override
  String get attentionEngineAttentionActionReviewExpectedIncoming =>
      'بررسی دریافت';

  @override
  String get attentionEngineAttentionActionReviewInbox => 'بازبینی تراکنش';

  @override
  String get attentionEngineAttentionActionResolveReconciliation => 'حل مغایرت';

  @override
  String get attentionEngineActionLabelMessage => 'اقدام';

  @override
  String get attentionEngineBuildActionCenterSubtitle =>
      'این نوبت عقب‌افتاده است؛ وضعیت آن را ثبت کنید.';

  @override
  String get attentionEngineBuildActionCenterSubtitle2 =>
      'امروز؛ اقدام بعدی را انتخاب کنید.';

  @override
  String get attentionEngineBuildActionCenterSubtitle3 =>
      'در روزهای آینده؛ برای آن آماده شوید.';

  @override
  String get attentionEngineBuildExplanation =>
      'این تعهد سررسید شده و هنوز تکمیل نشده است.';

  @override
  String get attentionEngineBuildExplanation2 =>
      'پرداخت مورد انتظار سررسید شده و هنوز کامل تطبیق داده نشده است.';

  @override
  String get attentionEngineBuildExplanation3 =>
      'پرداخت مورد انتظار امروز سررسید می‌شود و هنوز کامل تطبیق داده نشده است.';

  @override
  String get attentionEngineBuildExplanation4 =>
      'دریافت مورد انتظار سررسید شده و هنوز با تراکنش تطبیق داده نشده است.';

  @override
  String get attentionEngineInboxTitle => 'تراکنش واردشده';

  @override
  String get attentionEngineInboxExplanation =>
      'یک تراکنش بانکی نیاز به بررسی دارد.';

  @override
  String get attentionEngineBuildTitle => 'تراکنش نیازمند بررسی';

  @override
  String get attentionEngineBuildExplanation5 =>
      'مبلغ باقی‌ماندهٔ این تراکنش نیازمند تعیین ارتباط است.';

  @override
  String get todayPageContentChildren => 'چه چیزی نیاز به توجه دارد؟';

  @override
  String get todayPageContentTitle => 'آینده نزدیک';

  @override
  String todayPageBuildMessage(String value1) {
    return '$value1 مورد برای رسیدگی وجود دارد.';
  }

  @override
  String todayPageBuildMessage2(String value1, String value2) {
    return '$value1 مورد برای رسیدگی؛ $value2 مورد فوری است.';
  }

  @override
  String todayPageBuildSubtitle(String value1) {
    return '$value1 مورد';
  }

  @override
  String get todayPageBuildMessage3 =>
      'همه‌چیز مرتب است؛ موردی نیاز به توجه ندارد.';

  @override
  String get todayPageBuildLabel => 'ثبت تعهد جدید';

  @override
  String get commitmentHistoryTitle => 'تاریخچه و بایگانی تعهدها';

  @override
  String get undoAction => 'بازگردانی';

  @override
  String get undoStatusAction => 'بازگردانی آخرین تغییر وضعیت';

  @override
  String get undoScheduleAction => 'بازگردانی آخرین تغییر زمان‌بندی';

  @override
  String get undoConfirmTitle => 'تأیید بازگردانی';

  @override
  String get undoConfirmMessage =>
      'آخرین تغییر ثبت‌شده بازگردانی می‌شود؛ سابقه محفوظ می‌ماند. اگر تغییر جدیدتری ثبت شده باشد، بازگردانی انجام نمی‌شود.';

  @override
  String get undoSuccess => 'تغییر بازگردانی شد؛ سابقه محفوظ است.';

  @override
  String get undoConflict =>
      'عملیات انجام نشد؛ ممکن است داده یا سابقه تغییر کرده باشد. بازخوانی کنید و دوباره تلاش کنید.';

  @override
  String get undoStateSaved => 'تغییر ثبت شد.';

  @override
  String get undoRefreshPending =>
      'تغییر ثبت شد؛ بازخوانی صفحه انجام نشد. دوباره بازخوانی کنید.';

  @override
  String get financeCorrectAction => 'اصلاح تراکنش';

  @override
  String get financeCancelTransferMessage =>
      'دو سمت انتقال و کارمزد ثبت‌شدهٔ آن با ثبت‌های جبرانی خنثی می‌شوند. سابقه حذف نمی‌شود. ادامه می‌دهید؟';

  @override
  String financeCorrectAccountEffects(
    String originalAccount,
    String reversalEffect,
    String selectedAccount,
    String correctedEffect,
  ) {
    return 'اثر خنثی‌کردن تراکنش قبلی بر ماندهٔ «$originalAccount»: $reversalEffect\nاثر تراکنش اصلاح‌شده بر ماندهٔ «$selectedAccount»: $correctedEffect\nاین عملیات اصلاح ثبت است، نه انتقال وجه.';
  }

  @override
  String get financeCorrectMessage =>
      'اثر مالی تراکنش قبلی با ثبت برگشت خنثی و نسخهٔ اصلاح‌شده جداگانه ثبت می‌شود. برچسب‌ها و دسته‌بندی روی نسخهٔ اصلاح‌شده هم حفظ می‌شوند و شرح مطابق فرم ثبت می‌شود؛ سابقهٔ قبلی دست‌نخورده می‌ماند. ارتباط‌های مالی و منشأ پیامکی خودکار منتقل نمی‌شوند.';

  @override
  String get financeArchivedAccountAction => 'بایگانی حساب';

  @override
  String get financeRestoreAccountAction => 'بازگردانی حساب';

  @override
  String get financeArchiveAccountMessage =>
      'حساب بایگانی می‌شود؛ موجودی و سابقهٔ مالی حفظ می‌شوند و حساب بعداً قابل بازگردانی است.';

  @override
  String get financeShowArchivedAccounts => 'نمایش حساب‌های بایگانی‌شده';

  @override
  String get financeShowArchivedAccountsDescription =>
      'حساب‌های بایگانی‌شده در صفحه مالی نمایش داده شوند؛ انتخاب برای ثبت جدید همچنان فقط از حساب‌های فعال است.';

  @override
  String get financeDeleteAccountAction => 'حذف حساب';

  @override
  String get financeDeleteAccountMessage =>
      'حذف حساب دائمی است و بازگردانی ندارد. فقط حساب بدون سابقه و ارجاع مالی حذف می‌شود. ادامه می‌دهید؟';

  @override
  String get financeDeleteAccountSuccess => 'حساب حذف شد.';

  @override
  String get financeDeleteAccountUnavailable =>
      'این حساب سابقه یا ارجاع مالی دارد؛ برای حفظ تاریخچه آن را بایگانی کنید.';

  @override
  String get matchHistoryTitle => 'ارتباط‌های ثبت‌شده';

  @override
  String get matchRemoveAction => 'قطع ارتباط';

  @override
  String get matchCorrectAction => 'اصلاح ارتباط';

  @override
  String get matchRemoveMessage =>
      'این ارتباط قطع می‌شود و مبلغ آن دوباره قابل بررسی خواهد بود. موجودی حساب تغییر نمی‌کند و سابقه محفوظ می‌ماند.';

  @override
  String get matchHistoryResolved => 'سابقهٔ ارتباط قطع‌شده یا اصلاح‌شده';

  @override
  String get matchTargetLabel => 'نوبت مرتبط';

  @override
  String get matchAmountLabel => 'مبلغ تخصیص';

  @override
  String get matchCorrectMessage =>
      'مبلغ و مقصد تخصیص را اصلاح کنید؛ ارتباط قبلی در سابقه می‌ماند و موجودی حساب تغییر نمی‌کند.';

  @override
  String get legacyArchiveRestoreMessage =>
      'اگر وضعیت پیش از بایگانی ثبت شده باشد، همان وضعیت بازمی‌گردد. تعهدهای قدیمی بدون این سابقه به «فعال» بازگردانی می‌شوند. ادامه می‌دهید؟';

  @override
  String get actualReopenMessage =>
      'نتیجه بازگشایی می‌شود و سابقه می‌ماند. این عملیات مبلغ، ارتباط مالی یا اعتبار مصرف‌شده را برنمی‌گرداند.';

  @override
  String inboxDefaultUnitProposalAmount(String amount, String unit) {
    return '$amount $unit (پیشنهاد پیش‌فرض برنامه)';
  }

  @override
  String inboxDefaultUnitAmount(String amount, String unit) {
    return '$amount $unit';
  }

  @override
  String get inboxDefaultUnitConfirmationNotice =>
      'واحد پیامک مشخص نیست؛ واحد پیش‌فرض برنامه پیشنهاد شده است. تأیید نهایی، مبلغ را با واحد انتخابی ثبت می‌کند.';

  @override
  String get inboxDefaultUnitEditorNotice =>
      'واحد پیامک مشخص نیست؛ واحد پیش‌فرض برنامه پیشنهاد شده است. ذخیره، مبلغ را با واحد انتخابی ثبت می‌کند.';

  @override
  String get inboxDefaultUnitReviewNotice =>
      'واحد پیامک نامشخص است؛ واحد پیش‌فرض برنامه هنگام تأیید قابل تغییر است.';

  @override
  String get inboxCurrencyAlreadyResolved => 'واحد مبلغ قبلاً مشخص شده است.';

  @override
  String get smsAutomaticTitle => 'دریافت خودکار پیامک‌های جدید';

  @override
  String get smsAutomaticDescription =>
      'با فعال‌سازی، فقط پیامک‌های دریافتی از همین لحظه هنگام بازشدن یا بازگشت به برنامه، دریافت پیامک و کشیدن صفحه به پایین بررسی می‌شوند. ثبت مالی با تأیید شماست. هنگام بسته‌بودن برنامه دریافت انجام نمی‌شود.';

  @override
  String get smsAutomaticSyncFailed =>
      'بررسی پیامک‌های جدید کامل نشد؛ در صندوق بررسی دوباره تلاش کنید.';

  @override
  String get smsAutomaticPermissionRequired =>
      'برای دریافت پیامک‌های جدید، دسترسی پیامک را در صندوق بررسی فعال کنید.';

  @override
  String get smsAutomaticSettingFailed =>
      'تنظیم دریافت خودکار ذخیره نشد؛ دوباره تلاش کنید.';

  @override
  String get smsPermissionHelpTitle => 'راهنمای دسترسی پیامک در تنظیمات گوشی';

  @override
  String get smsPermissionHelpBody =>
      'اگر گوشی پیام «دسترسی برنامه به پیامک رد شد» یا «تنظیمات محدودشده» نشان می‌دهد، ممکن است دسترسی به‌دلیل روش نصب یا سیاست امنیتی گوشی محدود شده باشد.\n\n۱. تنظیمات همین برنامه (App info) را باز کنید.\n۲. فقط اگر به برنامه و منبع نصب آن اعتماد دارید، گزینهٔ «اجازهٔ تنظیمات محدودشده» (Allow restricted settings) را فعال کنید. در بعضی گوشی‌ها این گزینه در منوی سه‌نقطه و در شیائومی/پوکو ممکن است در پایین صفحه باشد.\n۳. سپس در «مجوزها» (App permissions)، «پیامک» (SMS) را روی «مجاز» (Allow) بگذارید و به برنامه برگردید.\n\nاگر این گزینه وجود ندارد، مجوز پیامک را در همان بخش مجوزها بررسی کنید یا به برنامه برگردید و دوباره درخواست دهید. محدودیت سازمانی یا گوشی ممکن است مانع باشد؛ برنامه نمی‌تواند آن را خودکار بردارد. سایر بخش‌ها و ورود دستی بدون این مجوز در دسترس‌اند. فعال‌شدن مجوز به‌تنهایی تاریخچه را وارد یا دریافت خودکار را روشن نمی‌کند.';

  @override
  String get smsPermissionOpenSettings => 'بازکردن تنظیمات همین برنامه';

  @override
  String get smsPermissionNotGranted =>
      'دسترسی پیامک فعال نشد. می‌توانید دوباره درخواست دهید یا راهنمای تنظیمات گوشی را دنبال کنید.';

  @override
  String get smsPermissionRequestFailed =>
      'درخواست دسترسی پیامک کامل نشد. وضعیت را تازه کنید، دوباره تلاش کنید یا تنظیمات همین برنامه را بررسی کنید.';

  @override
  String get smsPermissionSettingsFailed =>
      'تنظیمات باز نشد؛ دوباره تلاش کنید یا از تنظیمات گوشی، برنامه‌ها، پلن‌اکت وارد شوید.';

  @override
  String get inboxCurrencyRevisionRequired =>
      'برای انتخاب واحد، ابتدا پیشنهاد را بازخوانی کنید.';

  @override
  String get reminderDeliveryLabel => 'روش یادآوری';

  @override
  String get reminderDeliveryNotification => 'اعلان';

  @override
  String get reminderDeliveryAlarm => 'آلارم';

  @override
  String get reminderAlarmHelp =>
      'آلارم تا دو دقیقه زنگ می‌زند و قطع یا تعویق آن به معنی انجام تعهد نیست. به مجوز اعلان و آلارم دقیق نیاز دارد؛ برای فعال‌سازی یا تلاش دوباره به تنظیمات یادآورها بروید.';

  @override
  String get reminderAlarmTitle => 'آلارم پلن‌اکت';

  @override
  String get reminderAlarmBody =>
      'زمان یادآوری رسیده است. قطع زنگ به معنی انجام تعهد نیست.';

  @override
  String get reminderAlarmStop => 'قطع';

  @override
  String get reminderAlarmSnooze => 'تعویق ۱۰ دقیقه';

  @override
  String get reminderAlarmChannel => 'آلارم‌های تعهد';

  @override
  String get reminderAlarmChannelDescription =>
      'زنگ یادآورهای انتخاب‌شده؛ کنترل صدا از تنظیمات آلارم دستگاه است.';

  @override
  String get reminderAlarmRetry =>
      'اجرای آلارم ممکن نشد؛ مجوزها و تنظیمات یادآور را بررسی کنید.';

  @override
  String get calendarNoteLabel => 'یادداشت';

  @override
  String get calendarNoteColorLabel => 'رنگ یادداشت';

  @override
  String get calendarNoteColorHint =>
      'یادداشت در تقویم با این رنگ نمایش داده می‌شود.';

  @override
  String get calendarNoteAddSubtitle => 'عنوان و توضیحات روی تقویم، بدون اعلان';

  @override
  String get calendarNoteCreateTitle => 'افزودن یادداشت';

  @override
  String get calendarNoteDelete => 'حذف یادداشت';

  @override
  String get calendarNoteDeleted => 'یادداشت حذف شد.';

  @override
  String get calendarNoteDeleteConfirm =>
      'این یادداشت از امروز، تقویم و جست‌وجو حذف می‌شود. امکان بازگردانی در برنامه ندارد. حذف شود؟';

  @override
  String get calendarNoteDeleteFailed => 'یادداشت حذف نشد. دوباره تلاش کنید.';

  @override
  String get calendarNoteEditTitle => 'ویرایش یادداشت';

  @override
  String get calendarNoteTitleField => 'عنوان';

  @override
  String get calendarNoteDescriptionField => 'توضیحات (اختیاری)';

  @override
  String get calendarNoteChooseDate => 'انتخاب تاریخ';

  @override
  String get calendarNoteTitleRequired => 'عنوان یادداشت را وارد کنید.';

  @override
  String get calendarNoteDateRequired => 'تاریخ یادداشت را انتخاب کنید.';

  @override
  String get calendarNoteSaveFailed => 'یادداشت ذخیره نشد. دوباره تلاش کنید.';

  @override
  String get calendarNoteStale =>
      'این یادداشت تغییر کرده است. فرم را ببندید و دوباره باز کنید.';

  @override
  String get calendarNoteNoDelivery =>
      'این یادداشت فقط روی تقویم نمایش داده می‌شود و یادآور، آلارم یا اعلان ندارد.';

  @override
  String get calendarNoteSaved => 'یادداشت ذخیره شد.';

  @override
  String get searchTitle => 'جست‌وجو';

  @override
  String get searchFieldLabel => 'عبارت جست‌وجو';

  @override
  String get searchAll => 'همه';

  @override
  String get searchCommitments => 'تعهدات';

  @override
  String get searchTransactions => 'تراکنش‌ها';

  @override
  String get searchNotes => 'یادداشت‌ها';

  @override
  String get searchAccounts => 'حساب‌ها';

  @override
  String get searchClear => 'پاک‌کردن عبارت جست‌وجو';

  @override
  String get searchRefresh => 'تازه‌سازی نتایج';

  @override
  String get searchGuidance =>
      'برای جست‌وجو در عنوان، توضیحات، دسته و برچسب تعهدات و تراکنش‌ها، یادداشت‌ها و نام حساب‌ها، عبارتی بنویسید. موارد بایگانی‌شده هم جست‌وجو می‌شوند.';

  @override
  String get searchNoResults =>
      'موردی پیدا نشد. عبارت دیگری بنویسید یا فیلتر «همه» را انتخاب کنید.';

  @override
  String get searchReadError =>
      'خواندن اطلاعات جست‌وجو انجام نشد. دوباره تلاش کنید.';

  @override
  String get searchOpenError =>
      'بازکردن مورد انجام نشد. نتایج را تازه کنید و دوباره آن را انتخاب کنید.';

  @override
  String get searchCancelled => 'لغوشده';

  @override
  String searchResultCount(String count) {
    return '$count نتیجه';
  }

  @override
  String get searchFinancialReadOnly =>
      'این جزئیات فقط برای مشاهده است. مدیریت تراکنش از بخش مالی انجام می‌شود.';

  @override
  String get progressOutcomesTitle => 'پیشرفت انجام نوبت‌ها';

  @override
  String get progressPaymentsTitle => 'پیشرفت پرداخت‌ها';

  @override
  String progressTotal(String count) {
    return 'از مجموع $count نوبت';
  }

  @override
  String progressPaymentSummary(String paid, String unsettled) {
    return '$paid٪ تسویه‌شده، $unsettled٪ بدون تسویهٔ تأییدشده';
  }

  @override
  String get progressCompleted => 'انجام‌شده';

  @override
  String get progressPaid => 'پرداخت‌شده';

  @override
  String get progressPartPaid => 'پرداخت جزئی';

  @override
  String get progressCancelled => 'لغوشده';

  @override
  String get progressSkipped => 'انجام‌نشده';

  @override
  String get progressRemaining => 'باقی‌مانده';

  @override
  String get progressUnpaid => 'پرداخت‌نشده';

  @override
  String get progressUnknownPayment => 'وضعیت پرداخت نامشخص';

  @override
  String progressLegend(String label, String count, String percent) {
    return '$label: $count نوبت ($percent٪)';
  }

  @override
  String get progressCountBasis =>
      'مبنای نمودار تعداد نوبت‌های برنامه است، نه اعتبار جلسات. نوبت‌های بدون نتیجهٔ ثبت‌شده هم در باقی‌مانده هستند.';

  @override
  String get progressPaymentBasis =>
      'مبنای پرداخت، تطبیق‌های مالی تأییدشده است. درصدها بر اساس تعداد نوبت‌ها هستند، نه مبلغ؛ پرداخت جزئی تسویهٔ کامل نیست.';

  @override
  String get progressLoading => 'در حال خواندن پیشرفت تعهد';

  @override
  String get progressReadError =>
      'پیشرفت به‌روز نشد. دوباره تلاش کنید؛ نمودار قبلی ممکن است قدیمی باشد.';

  @override
  String get progressAmbiguous =>
      'تاریخچهٔ نوبت‌ها با تعداد فعلی برنامه هم‌خوان نیست؛ درصد قابل اتکا نیست. نوبت‌ها و سابقهٔ جابه‌جایی یا جایگزینی را بررسی کنید.';

  @override
  String progressExcludedCancellations(String count) {
    return '$count لغو خارج از تعداد فعلی، در تاریخچه حفظ شده و در نمودار شمرده نمی‌شود.';
  }

  @override
  String get checklistTitle => 'فهرست کارها';

  @override
  String get checklistScope =>
      'این فهرست متعلق به کل تعهد است. تیک‌زدن کارها وضعیت تعهد، نوبت‌ها یا پرداخت را تغییر نمی‌دهد.';

  @override
  String get checklistDraftScope =>
      'کارها همراه با تعهد ذخیره می‌شوند و هنوز انجام‌شده نیستند.';

  @override
  String get checklistAddHint => 'افزودن یک کار';

  @override
  String get checklistPreviewMore => 'موارد بیشتر';

  @override
  String get checklistAdd => 'افزودن کار';

  @override
  String get commitmentEdit => 'ویرایش تعهد';

  @override
  String get detailsShow => 'نمایش جزئیات';

  @override
  String get detailsHide => 'بستن جزئیات';

  @override
  String get checklistEdit => 'ویرایش کار';

  @override
  String get checklistItemTitle => 'عنوان کار';

  @override
  String get checklistEmptyTitle => 'عنوان کار را وارد کنید.';

  @override
  String get checklistSaveError =>
      'تغییر ذخیره نشد؛ ممکن است فهرست یا وضعیت تعهد تغییر کرده باشد. پیش‌نویس را نگه دارید و پس از بستن، فهرست را دوباره بخوانید.';

  @override
  String get checklistReadError =>
      'فهرست به‌روز نشد. تغییر ذخیره‌شده از بین نرفته است؛ دوباره تلاش کنید.';

  @override
  String get checklistReadOnly =>
      'فهرست این تعهد فقط خواندنی است. برای تغییر کارها، ابتدا وضعیت تعهد را از اقدام‌های آن تغییر دهید.';

  @override
  String checklistProgress(String checked, String total) {
    return '$checked از $total کار انجام شده';
  }

  @override
  String get checklistEmpty =>
      'هنوز کاری اضافه نشده است؛ مثلاً موارد لیست خرید را اینجا ثبت کنید.';

  @override
  String get checklistActions => 'اقدام‌های این کار';

  @override
  String get checklistRemove => 'کنار گذاشتن کار';

  @override
  String get checklistRemoveConfirm =>
      'این کار از فهرست جاری کنار گذاشته شود؟ سابقه و امکان بازگرداندن آن حفظ می‌شود.';

  @override
  String get checklistRemoved => 'کارهای کنارگذاشته‌شده';

  @override
  String get checklistRestore => 'بازگرداندن کار';

  @override
  String calendarNoteDaySummary(String count, String titles) {
    return '$count یادداشت: $titles';
  }

  @override
  String get financeArchivedAccountsSaveError =>
      'تنظیم نمایش حساب‌ها ذخیره نشد. دوباره تلاش کنید.';

  @override
  String get financeDeleteAccountFailed =>
      'حساب حذف نشد. ممکن است سابقه یا ارجاع مالی داشته باشد؛ دوباره تلاش کنید یا آن را بایگانی کنید.';

  @override
  String get inboxOptionalTags => 'برچسب‌ها · اختیاری';

  @override
  String get inboxAddTag => 'افزودن برچسب';

  @override
  String get inboxAllTags => 'همهٔ برچسب‌ها';

  @override
  String get smsControlsTitle => 'پیامک‌های بانکی';

  @override
  String get smsSetupOpen => 'راه‌اندازی پیامک';

  @override
  String get smsSetupDescription =>
      'بازهٔ نخست را انتخاب کنید. بررسی دستی پیام‌های جدید از لحظهٔ شروع فعال می‌شود؛ دریافت خودکار انتخابی جداگانه است و ثبت مالی همچنان به تأیید شما نیاز دارد.';

  @override
  String get smsSetupStart => 'شروع';

  @override
  String get smsManualActivationTitle => 'فعال‌سازی بررسی دستی';

  @override
  String get smsManualActivationBody =>
      'رضایت قبلی فقط برای بازهٔ گذشته بوده است. با تأیید، بررسی دستی پیامک‌های جدید از همین لحظه فعال می‌شود؛ تاریخچه و انتخاب خودکار تغییر نمی‌کنند.';

  @override
  String get smsManualActivate => 'فعال‌سازی از اکنون';

  @override
  String get smsCheckNewMessages => 'بررسی پیامک‌های جدید';

  @override
  String get smsCheckingMessages => 'در حال بررسی پیامک‌ها…';

  @override
  String get smsNoNewSuggestions => 'پیشنهاد تازه‌ای پیدا نشد.';

  @override
  String smsNewSuggestionsCount(String count) {
    return '$count پیشنهاد تازه برای بررسی';
  }

  @override
  String get smsOlderMessages => 'پیام‌های قدیمی‌تر';

  @override
  String financeTransactionPageRange(
    String start,
    String end,
    String total,
    String page,
    String pages,
  ) {
    return 'تراکنش $start تا $end از $total؛ صفحهٔ $page از $pages';
  }

  @override
  String get calendarVisibilityTitle => 'تقویم';

  @override
  String get calendarVisibilityItems => 'موارد نمایان';

  @override
  String get calendarVisibilityDescription =>
      'این انتخاب فقط نمایش ماه و هفته را تغییر می‌دهد؛ داده‌ها حذف نمی‌شوند. تعطیلات مستقل‌اند.';

  @override
  String get calendarVisibilityCommitments => 'تعهدها';

  @override
  String get calendarVisibilityNotes => 'یادداشت‌ها';

  @override
  String get calendarVisibilityIncome => 'درآمد';

  @override
  String get calendarVisibilityExpense => 'هزینه';

  @override
  String get calendarVisibilityTransfers => 'انتقال بین حساب‌های خود';

  @override
  String get calendarVisibilityError =>
      'تنظیم نمایش تقویم ذخیره نشد؛ دوباره تلاش کنید.';

  @override
  String get calendarVisibilityLoadError =>
      'تنظیم نمایش تقویم خوانده نشد. دوباره تلاش کنید.';

  @override
  String get calendarVisibilityFiltered =>
      'نمایش تقویم محدود است؛ همهٔ داده‌ها نمایش داده نمی‌شوند.';

  @override
  String get calendarTransactionIncome => 'درآمد ثبت‌شده';

  @override
  String get calendarTransactionExpense => 'هزینهٔ ثبت‌شده';

  @override
  String get calendarTransactionTransfer => 'انتقال ثبت‌شده بین حساب‌های خود';

  @override
  String get calendarTransactionReversed => 'برگشت‌خورده؛ فقط تاریخچه';

  @override
  String get financeAccountsTitle => 'حساب‌ها';

  @override
  String get financeAccountsSearch => 'جست‌وجوی نام یا بانک حساب';

  @override
  String get financeAccountsArchived => 'بایگانی‌شده';

  @override
  String get financeAccountsNoResults => 'حسابی برای نمایش وجود ندارد.';

  @override
  String get financeAccountsAll => 'همهٔ حساب‌ها';

  @override
  String get financeAccountsFilter => 'حساب تراکنش‌ها';

  @override
  String get financeAccountTransactions => 'مشاهدهٔ تراکنش‌های این حساب';

  @override
  String financeAccountsCount(String count) {
    return '$count حساب';
  }

  @override
  String get financeTransactionAccountUnavailable =>
      'اطلاعات حساب در دسترس نیست';

  @override
  String get quickFinancialCurrentDate => 'تاریخ: روز ثبت نهایی';

  @override
  String get quickFinancialCurrentTime => 'ساعت: زمان ثبت نهایی';

  @override
  String get quickFinancialLessOptions => 'گزینه‌های کمتر';

  @override
  String get quickFinancialResetTime => 'استفاده از تاریخ و ساعت ثبت نهایی';

  @override
  String get smsDetectionTitle => 'تراکنش تازه برای بازبینی';

  @override
  String get smsDetectionBody => 'پیش از فراموشی، تراکنش تازه را بررسی کنید.';

  @override
  String get smsDetectionMultiple =>
      'چند تراکنش تازه دارید؛ پیش از فراموشی آن‌ها را در صندوق بررسی کنید.';

  @override
  String get smsDetectionEnabled => 'اعلان تشخیص تراکنش پیامکی';

  @override
  String get smsDetectionPrivacy =>
      'اعلان فقط دعوت به بازبینی است؛ دریافت فوری تضمین نمی‌شود. صفحهٔ قفل اطلاعات مالی نشان نمی‌دهد.';

  @override
  String get smsDetectionAmounts => 'نمایش مبلغ در اعلان بازشده';

  @override
  String get smsDetectionFailure =>
      'اعلان به‌روز نشد. دوباره تلاش کنید؛ دریافت پیامک ادامه دارد.';

  @override
  String smsDetectionAmountBody(String amount, String invitation) {
    return '$amount ریال — $invitation';
  }

  @override
  String get bankEvidenceReview => 'بررسی گزارش موجودی';

  @override
  String get bankEvidenceMissing =>
      'گزارش مانده‌ای برای این حساب ثبت نشده است.';

  @override
  String get bankEvidenceIncomplete =>
      'گزارش موجودی ناقص است؛ مبلغ، واحد مستقل و زمان کامل را بررسی کنید.';

  @override
  String get bankEvidenceInactive => 'گزارش موجودی بی‌اعتبار شده است';

  @override
  String get bankEvidenceActive => 'گزارش موجودی معتبر است';

  @override
  String get bankEvidenceDisclosure =>
      'این تغییر فقط گزارش موجودی را بررسی می‌کند؛ تراکنش و ماندهٔ دفتر تغییر نمی‌کنند. حساب، مبلغ، واحد و زمان گزارش را صریحاً بررسی کنید. گزارش اصلی و تاریخچه حفظ می‌شوند.';

  @override
  String get bankEvidenceDependency =>
      'این تغییر به تطبیق‌های قبلی حساب وابسته است. «بررسی تطبیق‌های قبلی» را باز کنید و اثر لغو آن‌ها را پیش از تأیید ببینید. پس از بازیابی، تأیید این فرم را خودتان دوباره انجام دهید؛ هیچ تأییدی خودکار تکرار نمی‌شود.';

  @override
  String get bankEvidenceAmount => 'مبلغ مانده در واحد منبع';

  @override
  String get bankEvidenceUnknownUnit => 'واحد نامعلوم';

  @override
  String get bankEvidenceDate => 'انتخاب تاریخ و زمان گزارش';

  @override
  String get bankEvidenceClearTime => 'زمان گزارش نامعلوم است';

  @override
  String get bankEvidenceSaved =>
      'بررسی گزارش موجودی ذخیره شد؛ دفتر مالی تغییر نکرد.';

  @override
  String get bankEvidenceConfirm => 'تأیید بررسی گزارش موجودی';

  @override
  String get bankRecoveryTitle => 'لغو تطبیق‌های قبلی';

  @override
  String get bankRecoveryDisclosure =>
      'این صفحه فقط پیش‌نمایش است. با تأیید نهایی، همهٔ تطبیق‌های فعال حساب‌های زیر از جدیدترین گزارش به قدیمی‌ترین با ثبت جبرانی لغو می‌شوند. اصل سوابق، گزارش‌ها، ممیزی، برچسب‌ها و تخصیص‌ها حفظ می‌شوند. این کار گزارش را ذخیره یا پیامک را تأیید نمی‌کند؛ پیش‌نویس حفظ می‌شود و پس از بازگشت باید صریحاً دوباره برای ثبت تلاش کنید.';

  @override
  String get bankRecoveryDone =>
      'تطبیق‌های قبلی لغو شدند. پیش‌نویس حفظ شده است؛ برای ادامه دوباره بررسی و تأیید کنید.';

  @override
  String get bankRecoveryEmpty => 'تطبیق فعالی برای لغو وجود ندارد.';

  @override
  String get bankRecoverySource => 'شناسهٔ گزارش موجودی';

  @override
  String get bankRecoveryEntry => 'شناسهٔ ثبت تطبیق';

  @override
  String get helpAccountsTitle => 'حساب‌ها و موجودی';

  @override
  String get helpAccountsManageQuestion =>
      'چگونه حساب‌ها و تراکنش‌های هر حساب را مدیریت کنم؟';

  @override
  String get helpAccountsManageAnswer =>
      'در مالی ← حساب‌ها، حساب بسازید، نام یا بانک را جست‌وجو کنید و ترتیب حساب‌ها را تغییر دهید. دکمهٔ تراکنش‌ها روی کارت، ثبت‌های همان حساب را نشان می‌دهد؛ مداد اطلاعات حساب را ویرایش می‌کند و منو گزینه‌های بایگانی، بازگردانی یا حذف را دارد. حذف برای حساب بدون سابقه است؛ حساب دارای سابقه را بایگانی کنید. بایگانی تاریخچه را پاک نمی‌کند. با روشن‌کردن نمایش حساب‌های بایگانی‌شده می‌توانید آن‌ها را دوباره ببینید.';

  @override
  String get helpAccountsPrivacyQuestion =>
      'شماره کارت، شبا و شماره حساب چگونه محافظت می‌شوند؟';

  @override
  String get helpAccountsPrivacyAnswer =>
      'این شناسه‌ها اختیاری‌اند و روی کارت پوشانده می‌شوند. نمایش و کپی هر شناسه اقدام جداگانه می‌خواهد؛ کپی پس از هشدار حریم خصوصی انجام می‌شود. با رفتن برنامه به پس‌زمینه، شناسهٔ آشکارشده دوباره پوشانده می‌شود. پوشاندن به معنی رمزگذاری یا کنترل کلیپ‌بورد نیست. رمز، پین و CVV را وارد نکنید.';

  @override
  String get helpAccountsBalanceQuestion =>
      'تفاوت موجودی دفتر با گزارش موجودی بانک چیست؟';

  @override
  String get helpAccountsBalanceAnswer =>
      'موجودی دفتر از ثبت‌های مالی حساب محاسبه می‌شود؛ گزارش بانک اطلاعات مستقلی دارد و دفتر را خودکار عوض نمی‌کند. پس از تأیید پیامک، گزارش کامل همراه همان ثبت ذخیره می‌شود و تأیید دوباره لازم ندارد. تازه‌ترین گزارش معتبر بر اساس زمان واقعی منبع انتخاب می‌شود، نه دریافت یا تأیید پیامک؛ گزارش قدیمی‌تر جای جدیدتر را نمی‌گیرد. گزارش‌های هم‌زمان با مبلغ یکسان پس از تبدیل دقیق واحد با هم سازگارند؛ مبلغ‌های متفاوت در تازه‌ترین زمان، زمان نامعلوم یا واحد نامعلوم نباید حدس زده شوند.';

  @override
  String get helpAccountsReviewQuestion =>
      'بررسی گزارش موجودی چه چیزی را تغییر می‌دهد؟';

  @override
  String get helpAccountsReviewAnswer =>
      'در مالی ← حساب‌ها، منوی حساب ← «تاریخچهٔ گزارش‌های موجودی» را باز کنید و برای گزارش مورد نظر، «بررسی گزارش موجودی» را بزنید. گزارش‌ها از تازه‌ترین زمان منبع، ابتدا ۲۰ مورد و سپس با «نمایش گزارش‌های بیشتر» نشان داده می‌شوند؛ بی‌زمان‌ها پس از زمان‌های معلوم‌اند. حساب، مبلغ، واحد و تاریخ و ساعت را بررسی کنید. واحد معلوم مستقل از تنظیم ریال یا تومان حفظ می‌شود؛ برای واحد نامعلوم، پیشنهاد قابل تغییر تنظیمات تا پایان فرم ثابت است و فقط تأیید نهایی آن را ذخیره می‌کند. بررسی، بی‌اعتبارکردن یا معتبرکردن دوباره، فقط اطلاعات و تاریخچهٔ گزارش را تغییر می‌دهد؛ تراکنش یا موجودی دفتر تغییر نمی‌کند. گزارش اصلی حفظ می‌شود و بستن بدون تأیید چیزی ثبت نمی‌کند.';

  @override
  String get helpAccountsReconcileQuestion =>
      'مقایسه با موجودی بانک چگونه انجام می‌شود؟';

  @override
  String get helpAccountsReconcileAnswer =>
      'از مالی ← حساب‌ها، مقایسه با موجودی بانک را باز کنید. موجودی دفتر و بانک در زمان گزارش تاریخی مقایسه می‌شوند و کمتر یا بیشتر بودن بانک مشخص است؛ این موجودی زنده نیست. اگر تراکنشی جا افتاده یا اشتباه است، آن را در مالی ثبت یا اصلاح کنید و دوباره مقایسه کنید؛ این انتخاب تعدیل نمی‌سازد. برای کارمزد مشخص، ثبت کارمزد و برای اختلاف نامعلوم، ثبت تعدیل موجودی را صریحاً تأیید کنید. گزارش ناقص یا مبهم اجازهٔ ثبت اختلاف نمی‌دهد.';

  @override
  String get helpAccountsRecoveryQuestion =>
      'لغو تطبیق‌های قبلی چه زمانی لازم است؟';

  @override
  String get helpAccountsRecoveryAnswer =>
      'وقتی بررسی گزارش یا ثبت تراکنش قدیمی به تطبیق فعال وابسته است، بررسی تطبیق‌های قبلی فقط پیش‌نمایش را باز می‌کند. حساب‌های درگیر، تعداد تطبیق‌ها و خالص اثر لغو هر حساب را بررسی کنید. تنها با تأیید نهاییِ دارای تعداد، تطبیق‌های فعال از جدیدترین گزارش به قدیمی‌ترین با ثبت جبرانی لغو می‌شوند؛ اصل سوابق و ممیزی، برچسب‌ها و تخصیص‌ها حفظ می‌شوند. گزارش یا پیامک خودکار ذخیره نمی‌شود؛ پیش‌نویس را پس از بازگشت صریحاً دوباره ثبت کنید. انصراف تغییری نمی‌دهد و خطا نیازمند پیش‌نمایش و تأیید تازه است.';

  @override
  String get transactionCorrected => 'اصلاح‌شده';

  @override
  String get transactionCorrectionReversal => 'برگشت بابت اصلاح';

  @override
  String get transactionCorrectionReversalHelp =>
      'این ثبت اثر تراکنش قبلی را خنثی می‌کند و پرداخت مستقلی نیست.';

  @override
  String get transactionReplacement => 'ثبت اصلاحی — جایگزین تراکنش قبلی';

  @override
  String get transactionReplacementHelp =>
      'این ثبت، تراکنش مالی معتبرِ جایگزین است.';

  @override
  String get transactionCancellationReversal => 'برگشت بابت لغو';

  @override
  String get transactionCancellationReversalHelp =>
      'این ثبت اثر تراکنش لغوشده را خنثی می‌کند و پرداخت مستقلی نیست.';

  @override
  String get transactionReversedHistory =>
      'برگشت‌خورده — فقط سابقه؛ ثبت جاری نیست';

  @override
  String get transactionUnknownReversal => 'برگشت ثبت قبلی';

  @override
  String get transactionHistoryOpen => 'مشاهدهٔ ثبت‌های مرتبط';

  @override
  String get transactionHistoryTitle => 'زنجیرهٔ ثبت‌های مرتبط';

  @override
  String get transactionHistoryOriginal => 'ثبت اولیه';

  @override
  String get financeShowCorrectionHistory => 'نمایش سوابق اصلاح تراکنش‌ها';

  @override
  String get financeShowCorrectionHistoryDescription =>
      'نمایش نسخه‌های قبلی و برگشت‌های بابت اصلاح در فهرست مالی؛ مانده و گزارش‌ها تغییر نمی‌کنند.';

  @override
  String get financeCorrectionHistorySaveError =>
      'تنظیم ذخیره نشد؛ مقدار قبلی حفظ شد. برای تلاش دوباره کلید را بزنید.';

  @override
  String get bankBalanceComparisonHelp =>
      'موجودی دفتر را با گزارش تاریخی بانک در همان زمان مقایسه کنید؛ این موجودی زنده نیست.';

  @override
  String get bankBalanceReason => 'علت اختلاف را انتخاب کنید';

  @override
  String get bankBalanceMissingTransaction =>
      'تراکنشی جا افتاده یا اشتباه ثبت شده';

  @override
  String get bankBalanceTransactionGuidance =>
      'تراکنش جاافتاده را در مالی ثبت کنید یا تراکنش اشتباه را از عملیات همان تراکنش اصلاح کنید؛ سپس دوباره مقایسه کنید. این انتخاب هیچ تعدیلی ثبت نمی‌کند.';

  @override
  String get bankBalanceRegisterFee => 'ثبت کارمزد';

  @override
  String get bankBalanceRegisterAdjustment => 'ثبت تعدیل موجودی';

  @override
  String get bankBalanceEqual => 'موجودی بانک و دفتر در زمان گزارش برابر است.';

  @override
  String get bankBalanceAlreadyReconciled =>
      'تطبیق فعال وجود دارد؛ برای تغییر گزارش یا ثبت مؤثر بر گذشته، ابتدا تطبیق‌های قبلی را بررسی کنید.';

  @override
  String get bankRecoveryReview => 'بررسی تطبیق‌های قبلی';

  @override
  String get bankRecoveryRetry => 'دریافت دوبارهٔ پیش‌نمایش';

  @override
  String bankBalanceBankLower(String amount) {
    return 'موجودی بانک $amount کمتر از دفتر است.';
  }

  @override
  String bankBalanceBankHigher(String amount) {
    return 'موجودی بانک $amount بیشتر از دفتر است.';
  }

  @override
  String bankRecoveryConfirmCount(String count) {
    return 'لغو $count تطبیق قبلی';
  }

  @override
  String bankRecoveryAccountSummary(
    String account,
    String count,
    String amount,
  ) {
    return '$account؛ $count تطبیق؛ خالص تغییر موجودی: $amount';
  }

  @override
  String get helpFaqGettingStartedTitle => 'شروع کار';

  @override
  String get helpFaqPurposeQuestion => 'پلن‌اکت برای چه کاری است؟';

  @override
  String get helpFaqPurposeAnswer =>
      'پلن‌اکت کمک می‌کند بدانید چه کاری قرار بوده انجام شود، چه اتفاقی افتاده و چه چیزی به پیگیری نیاز دارد. تعهدها، نوبت‌ها، یادآوری‌ها و ثبت‌های مالی را کنار هم نگه می‌دارد؛ انجام کار و پرداخت را یکی نمی‌داند. قابلیت‌های اصلی محلی و آفلاین‌اند و داده‌های اصلی روی دستگاه شما نگهداری می‌شوند.';

  @override
  String get helpFaqStartQuestion => 'از کجا شروع کنم؟';

  @override
  String get helpFaqStartAnswer =>
      'از دکمهٔ + یا گزینهٔ «افزودن تعهد» در منوی کناری شروع کنید. عنوان و زمان‌بندی را مشخص کنید و گزینه‌های اختیاری را در همان فرم باز کنید. پس از ذخیره، نوبت‌ها را در امروز، تقویم یا جزئیات تعهد پیگیری کنید.';

  @override
  String get helpFaqConceptsQuestion => 'تفاوت تعهد، برنامه و رخداد چیست؟';

  @override
  String get helpFaqConceptsAnswer =>
      'تعهد همان مفهوم اصلی است؛ برنامهٔ تکرارشونده یا یک‌باره تعیین می‌کند قرار است چه زمانی رخ بدهد و رخداد همان نوبت یا جلسهٔ خاصی است که از آن برنامه ساخته می‌شود. این جداسازی باعث می‌شود تغییرات در برنامه، تاریخچهٔ قبلی را به‌صورت ناخواسته بازنویسی نکند.';

  @override
  String get helpFaqCommitmentsTitle => 'تعهدها و زمان‌بندی';

  @override
  String get helpFaqCreateQuestion => 'چگونه یک تعهد جدید بسازم؟';

  @override
  String get helpFaqCreateAnswer =>
      'از دکمهٔ + یا «افزودن تعهد» در منوی کناری استفاده کنید؛ مسیر «بیشتر» هم در دسترس است. عنوان و زمان‌بندی را وارد کنید و در صورت نیاز بخش‌های اختیاری مانند یادآوری را باز کنید. تاریخ و ساعت را آگاهانه انتخاب کنید؛ فهرست کارها را پس از ساخت از اقدام‌ها یا جزئیات تعهد مدیریت کنید.';

  @override
  String get helpFaqRecurrenceQuestion =>
      'چگونه یک برنامهٔ تکرارشونده ایجاد کنم؟';

  @override
  String get helpFaqRecurrenceAnswer =>
      'در بخش زمان‌بندی فرم، الگوی تکرار روزانه، هفتگی، ماهانه یا سالانه و پایان مورد نظر را تنظیم کنید. تعداد نوبت یا تاریخ پایان با بازهٔ آماده‌سازی نوبت‌ها فرق دارد؛ همهٔ نوبت‌های دوردست از ابتدا ثبت نمی‌شوند. تعداد نوبت، اعتبار جلسه یا پرداخت نیست.';

  @override
  String get helpFaqHistoryQuestion =>
      'آیا تغییر برنامه، تاریخچهٔ قبلی را تغییر می‌دهد؟';

  @override
  String get helpFaqHistoryAnswer =>
      'تغییر زمان‌بندی نباید سوابق انجام‌شده یا لغوشده را بازنویسی کند. فقط از دامنهٔ تغییری استفاده کنید که فرم موجود صریحاً پشتیبانی می‌کند؛ اگر نوع تکرار یا پایان برنامه قابل ویرایش نیست، آن را با تغییر دیگری دور نزنید. بازگشایی یک نوبت نیز سابقهٔ نتیجهٔ قبلی را پاک نمی‌کند.';

  @override
  String get helpFaqCreditQuestion => 'تفاوت زمان‌بندی با اعتبار جلسات چیست؟';

  @override
  String get helpFaqCreditAnswer =>
      'زمان‌بندی می‌گوید نوبت‌ها چه زمانی و چند بار باشند؛ اعتبار جلسات حق مصرف یک بسته است. تعداد تکرار به‌تنهایی اعتبار ایجاد نمی‌کند. فرم عمومی افزودن تعهد اکنون مسیر ساخت بستهٔ اعتبار جلسات ندارد؛ آن را با تعداد نوبت اشتباه نگیرید.';

  @override
  String get helpFaqOutcomeQuestion =>
      'چگونه یک رخداد را تکمیل، لغو یا جابه‌جا کنم؟';

  @override
  String get helpFaqOutcomeAnswer =>
      'از جزئیات تعهد یا اقدام‌های نوبت، انجام، حضور، لغو یا تغییر زمان را انتخاب کنید. برای انجام یا حضور عادی، در فرم یادداشت اختیاری «ذخیره» را بزنید؛ همان اقدام نتیجه را ثبت می‌کند و تأیید دوم ندارد. سایر نتیجه‌ها تأیید مربوط به خود را دارند. سابقه حفظ می‌شود و یادآوری‌های آینده هماهنگ می‌شوند؛ اعلان غیرضروری نوبت انجام‌شده یا لغوشده نباید فعال بماند. هنگام ذخیره منتظر نتیجه بمانید؛ در خطا پیش‌نویس برای تلاش مجدد حفظ می‌شود. بازگشایی نوبت برگشت خودکار پول یا اعتبار نیست.';

  @override
  String get helpFaqCreateAccountQuestion => 'چگونه حساب مالی بسازم؟';

  @override
  String get helpFaqCreateAccountAnswer =>
      'از مالی ← حساب‌ها یا گزینهٔ «حساب‌ها» در منوی کناری، حساب اضافه کنید. نام و نوع حساب را مشخص کنید؛ شناسه‌های کارت، شبا و شماره حساب اختیاری‌اند. ثبت درآمد، هزینه و انتقال را پس از ساخت حساب از مسیر مالی انجام دهید.';

  @override
  String get helpFaqTransferQuestion =>
      'تفاوت درآمد، هزینه و انتقال بین حساب‌ها چیست؟';

  @override
  String get helpFaqTransferAnswer =>
      'درآمد و هزینه‌ها ثبت‌های مالی مستقیم هستند؛ انتقال بین حساب‌ها یک عملیات داخلی است که از درآمد و هزینه جدا می‌ماند و به‌عنوان جابه‌جایی بین دو حساب نگهداری می‌شود.';

  @override
  String get helpFaqPaymentQuestion =>
      'چرا تکمیل یک رخداد به‌تنهایی به معنی پرداخت‌شدن آن نیست؟';

  @override
  String get helpFaqPaymentAnswer =>
      'انجام‌شدن یک نوبت با لغوشدن آن فرق دارد و هیچ‌کدام به‌تنهایی پرداخت را ثابت نمی‌کند. پرداخت واقعی باید به‌صورت تراکنش ثبت شود و ارتباط مبلغ با تعهد یا نوبت، جداگانه تأیید شود؛ پرداخت جزئی نیز با تسویهٔ کامل فرق دارد.';

  @override
  String get helpFaqMoneyQuestion => 'مبالغ چگونه ذخیره و نمایش داده می‌شوند؟';

  @override
  String get helpFaqMoneyAnswer =>
      'از تنظیمات، واحد نمایش و ورود مبلغ را ریال یا تومان انتخاب کنید؛ پیش‌فرض ریال است. این انتخاب تبدیل ارز نیست و مبالغ قبلی را تغییر نمی‌دهد. فرم باز، واحد نمایش‌داده‌شدهٔ خود را تا بسته‌شدن حفظ می‌کند. مبالغ ایرانی جدید با دقت عدد صحیح ریال ذخیره و با رقم فارسی و جداکنندهٔ سه‌رقمی نمایش داده می‌شوند؛ ماندهٔ یک‌دهم تومان گرد نمی‌شود.';

  @override
  String get helpFaqInboxTitle => 'صندوق ورودی و پیامک';

  @override
  String get helpFaqSmsConsentQuestion =>
      'پیامک بانکی چگونه وارد صندوق ورودی می‌شود؟';

  @override
  String get helpFaqSmsConsentAnswer =>
      'از صندوق ورودی، راه‌اندازی پیامک را باز کنید. دسترسی گوشی به‌تنهایی رضایت خواندن نیست: بازهٔ ۷ روز، ۳۰ روز یا از همین حالا را صریحاً انتخاب کنید. دریافت خودکار انتخاب جداگانه و ابتدا خاموش است. دکمهٔ بررسی دستی و کشیدن صندوق ورودی برای تازه‌سازی، در محدودهٔ رضایت دستی کار می‌کنند؛ خاموش‌بودن دریافت خودکار مانع بررسی دستی نیست. هیچ تراکنشی بدون تأیید شما ثبت نمی‌شود.';

  @override
  String get helpFaqSmsConfirmQuestion =>
      'چرا پیشنهاد پیامک قبل از ثبت مالی نیاز به تأیید دارد؟';

  @override
  String get helpFaqSmsConfirmAnswer =>
      'مبلغ، جهت، حساب پیشنهادی، واحد و تاریخ و ساعت تراکنش را بررسی کنید؛ حساب پیشنهادی به معنی شناسایی قطعی نیست. کارت پیامک زمان دریافت را جدا از زمان استخراج‌شده یا انتخاب‌شدهٔ تراکنش نشان می‌دهد. زمان دریافت را زمان واقعی تراکنش فرض نکنید؛ تاریخ یا ساعت ناقص و هشدار تکراری‌بودن را پیش از ثبت بررسی کنید. جزئیات و اطلاعات اصلی قابل بازکردن‌اند. هشتگ‌های اختیاری نیز پیش‌نویس‌اند و همراه تأیید نهایی ثبت می‌شوند، نه با بازکردن فرم. پیامک دارای نشانهٔ انتقال را به‌عنوان درآمد یا هزینه تأیید نکنید.';

  @override
  String get helpFaqSmsUnitQuestion =>
      'اگر واحد مبلغ ریال یا تومان نامشخص باشد چه کار کنم؟';

  @override
  String get helpFaqSmsUnitAnswer =>
      'اگر واحد پیامک نامعلوم باشد، فرم بررسی واحد تنظیمات را به‌صورت پیشنهادی و قابل تغییر نشان می‌دهد و آن را برای همان فرم نگه می‌دارد. واحد شناسایی‌شده یا قبلاً بررسی‌شده تغییر نمی‌کند. مبلغ و واحد را بررسی و سپس تأیید نهایی کنید؛ بازکردن فرم یا انصراف، پیشنهاد واحد را ذخیره نمی‌کند.';

  @override
  String get helpFaqSmsRejectQuestion =>
      'آیا رد کردن پیشنهاد پیامک، تراکنشی را حذف می‌کند؟';

  @override
  String get helpFaqSmsRejectAnswer =>
      'نه. فقط پیشنهاد تأییدنشده را رد می‌کنید و می‌توانید همان مورد را دوباره برای بررسی باز کنید. تراکنش تأییدشده از صندوق ورودی حذف یا برگردانده نمی‌شود؛ برای اصلاح یا لغو آن از مسیر مالی استفاده کنید.';

  @override
  String get helpFaqReminderSetupQuestion =>
      'چگونه برای یک رخداد یادآوری تنظیم کنم؟';

  @override
  String get helpFaqReminderSetupAnswer =>
      'در فرم تعهد، بخش یادآوری را باز و گزینهٔ زمانی موجود را انتخاب کنید؛ ویرایش یادآوری نوبت نیز از اقدام‌های مربوط در دسترس است. اعلان معمولی با هشدار زنگ‌دار اختیاری اندروید فرق دارد و ممکن است به دسترسی گوشی نیاز داشته باشد. توقف یا تعویق هشدار، نوبت را انجام‌شده نمی‌کند.';

  @override
  String get helpFaqReminderCleanupQuestion =>
      'چرا بعد از تکمیل یا لغو رخداد، یادآوری فعال باقی نمی‌ماند؟';

  @override
  String get helpFaqReminderCleanupAnswer =>
      'پس از انجام یا لغو نوبت، قصد یادآوری آینده با وضعیت تازه هماهنگ می‌شود تا اعلان اضافی ارسال نشود؛ سابقهٔ نوبت و یادآوری پاک نمی‌شود. تغییر زمان هم نیازمند هماهنگی یادآوری‌های آینده است. محدودیت مجوز یا تحویل گوشی می‌تواند نیاز به بررسی و تلاش مجدد داشته باشد.';

  @override
  String get helpFaqDeliveryQuestion => 'تفاوت ثبت رخداد با ارسال اعلان چیست؟';

  @override
  String get helpFaqDeliveryAnswer =>
      'ذخیرهٔ تعهد یا تغییر وضعیت، ثبت داده در برنامه است؛ ارسال اعلان یا هشدار مرحلهٔ جداگانه‌ای روی گوشی است. خطای تحویل اعلان لزوماً به معنی شکست ذخیره نیست. ابتدا نتیجهٔ ذخیره را بررسی کنید و برای رفع مشکل اعلان، دسترسی و تنظیمات یادآوری را بررسی کنید؛ ثبت تکراری نسازید.';

  @override
  String get helpFaqBackupTitle => 'پشتیبان‌گیری و حریم خصوصی';

  @override
  String get helpFaqStorageQuestion => 'اطلاعات من کجا نگهداری می‌شود؟';

  @override
  String get helpFaqStorageAnswer =>
      'داده‌های اصلی برنامه به‌صورت محلی روی دستگاه شما نگهداری می‌شوند و برای استفادهٔ اصلی نیاز به اینترنت یا سرویس ابری نیست. با نسخه‌برداری و بازیابی محلی هم می‌توانید از داده‌ها محافظت کنید.';

  @override
  String get helpFaqOfflineQuestion =>
      'آیا برای استفاده از قابلیت‌های اصلی اینترنت یا حساب ابری لازم است؟';

  @override
  String get helpFaqOfflineAnswer =>
      'خیر. استفادهٔ اصلی پلن‌اکت آفلاین است و برای برنامه‌ریزی، تعهد، یادآوری، مالی و دسترسی به داده‌های محلی نیاز به اینترنت یا حساب ابری ندارید.';

  @override
  String get helpFaqBackupQuestion => 'چگونه پشتیبان تهیه و بازیابی کنم؟';

  @override
  String get helpFaqBackupAnswer =>
      'از بخش پشتیبان‌گیری، فایل رمزگذاری‌شده بسازید. هر خروجی جدید کلید بازیابی مستقل دارد؛ هشدارها را بخوانید، کلید را جداگانه نگه دارید و سپس فایل را ذخیره کنید. برای بازیابی، فایل و کلید همان خروجی لازم است؛ اعتبار و سازگاری پیش از جایگزینی بررسی می‌شود. نسخه‌های قدیمی با قالب وابسته به کلید نصب، به همان کلید نصب قبلی نیاز دارند.';

  @override
  String get helpFaqRecoveryKeyQuestion =>
      'چرا فایل پشتیبان و کلید بازیابی باید جداگانه نگهداری شوند؟';

  @override
  String get helpFaqRecoveryKeyAnswer =>
      'کلید امکان بازکردن فایل رمزگذاری‌شده را می‌دهد؛ آن را کنار فایل نگه ندارید و در جای امن جداگانه حفظ کنید. اگر کلید همان خروجی را از دست بدهید، برنامه نمی‌تواند آن را بازیابی کند. داشتن فایل به‌تنهایی کافی نیست؛ هر خروجی جدید کلید جداگانهٔ خود را دارد.';

  @override
  String get helpFaqCorrectionQuestion =>
      'تفاوت ویرایش شرح با اصلاح یا لغو تراکنش چیست؟';

  @override
  String get helpFaqCorrectionAnswer =>
      'اگر فقط شرح درآمد یا هزینه را تغییر دهید، همان تراکنش با حفظ مبلغ، حساب، هشتگ‌ها و ارتباط‌ها به‌روزرسانی می‌شود و سابقهٔ ویرایش شرح می‌ماند. تغییر اطلاعات مالی تأیید اصلاح دارد: اصل با ثبت برگشت خنثی و جایگزین ساخته می‌شود. می‌توانید حساب فعال دیگری با همان ارز انتخاب کنید؛ اثر اصل در حساب قبلی برگشت می‌خورد و جایگزین در حساب انتخابی ثبت می‌شود، نه به شکل انتقال. هشتگ‌ها و دستهٔ نسخهٔ جاری حفظ می‌شوند مگر دسته را عوض کنید؛ تخصیص پرداخت، تصمیم بررسی ارتباط و منشأ پیامک خودکار به جایگزین منتقل نمی‌شوند. لغو نیز ثبت برگشت است، نه پاک‌کردن تاریخچه.';

  @override
  String get helpFaqCorrectionHistoryQuestion =>
      'چرا نسخه‌های قبلی تراکنش اصلاح‌شده را در مالی نمی‌بینم؟';

  @override
  String get helpFaqCorrectionHistoryAnswer =>
      'گزینهٔ «نمایش سوابق اصلاح تراکنش‌ها» در تنظیمات پیش‌فرض خاموش است؛ فهرست مالی نسخهٔ جاریِ لغونشده را نشان می‌دهد و سوابق اثبات‌شدهٔ اصلاح را پنهان می‌کند. آن را برای دیدن نسخه‌های قبلی و برگشت‌های اصلاح روشن کنید؛ سوابق مرتبط از مسیر خود رکورد هم در دسترس‌اند. لغو نسخهٔ نهایی، نسخهٔ قدیمی را برنمی‌گرداند. موجودی، گزارش‌ها و تقویم از این فیلتر تغییر نمی‌کنند.';

  @override
  String get helpFaqRelationshipQuestion =>
      'تعیین ارتباط تراکنش با تطبیق پرداخت چه فرقی دارد؟';

  @override
  String get helpFaqRelationshipAnswer =>
      'در مالی، «تعیین ارتباط» برای تخصیص مبلغ به نوبت یا بررسی مستقل‌بودن مانده است. تخصیص می‌تواند جزئی باشد و از ماندهٔ تراکنش و ظرفیت مالی نوبت بیشتر نمی‌شود. اگر نوبت مبلغ مورد انتظار ندارد، می‌توانید کل همان نوبت را جداگانه بررسی و صریحاً تأیید کنید؛ پیشنهاد مبلغ کل از اصل تراکنش است، نه مانده، و با مبلغ تخصیص فرق دارد. فقط تأیید صریح مستقل‌بودن، مانده را از صف بررسی خارج می‌کند. ارتباط‌های توصیفی قدیمی فقط سابقهٔ خواندنی‌اند؛ ساخت، تغییر یا قطع آن‌ها دیگر در رابط موجود نیست و پرداخت محسوب نمی‌شوند. بازکردن یا بستن صفحه تصمیم نیست؛ بازگشایی بررسی پول یا تخصیص قبلی را برنمی‌گرداند.';

  @override
  String get helpFaqSmsNotificationQuestion =>
      'اعلان تشخیص پیامک با دریافت خودکار چه فرقی دارد؟';

  @override
  String get helpFaqSmsNotificationAnswer =>
      'اعلان تشخیص پیامک انتخابی جدا از مجوز و رضایت خواندن پیامک است. روشن‌کردن آن به معنی اجازهٔ ثبت مالی نیست؛ با لمس اعلان، پیشنهادهای باقی‌مانده را در صندوق ورودی و در صورت نیاز پس از بازکردن قفل برنامه بررسی می‌کنید. اعلان صفحهٔ قفل عمومی است و هیچ تأیید یا رد مالی از خود اعلان انجام نمی‌شود. تحویل پس‌زمینه تابع محدودیت‌های اندروید است و در توقف اجباری تضمین نمی‌شود.';

  @override
  String get helpFaqCalendarVisibilityQuestion =>
      'چرا تراکنش‌ها در تقویم دیده نمی‌شوند؟';

  @override
  String get helpFaqCalendarVisibilityAnswer =>
      'در تنظیمات ← تقویم، تعهدها و یادداشت‌ها پیش‌فرض روشن و درآمد، هزینه و انتقال بین حساب‌ها پیش‌فرض خاموش‌اند. دستهٔ مورد نظر را روشن کنید تا در ماه و هفته نمایش داده شود. تاریخ تراکنش ثبت‌شده ملاک است، نه زمان دریافت یا تأیید پیامک. پنهان‌کردن فقط نمایش را عوض می‌کند و پول، نوبت و یادآوری را تغییر نمی‌دهد.';

  @override
  String get helpFaqNotesChecklistQuestion =>
      'تفاوت یادداشت تقویم با فهرست کارهای تعهد چیست؟';

  @override
  String get helpFaqNotesChecklistAnswer =>
      'از افزودن سریع می‌توانید یادداشت مستقل با تاریخ شمسی بسازید؛ یادداشت تعهد، یادآوری یا اثر مالی ایجاد نمی‌کند. فهرست کارها متعلق به خود تعهد است و میان نوبت‌ها مشترک می‌ماند. تیک‌زدن همهٔ کارها به‌تنهایی نوبت را انجام‌شده نمی‌کند، پرداخت ثبت نمی‌کند و اعتبار جلسه مصرف نمی‌کند.';

  @override
  String get helpFaqCyclesQuestion =>
      'چگونه دورهٔ فعلی تعهد را تمام و دورهٔ بعد را شروع کنم؟';

  @override
  String get helpFaqCyclesAnswer =>
      'در جزئیات تعهد، دورهٔ مورد نظر را انتخاب کنید. برای پایان دورهٔ فعال باید نوبت‌های ثبت‌شده تعیین‌وضعیت شده باشند و تاریخ واقعی پایان را صریحاً انتخاب کنید. سپس می‌توانید دورهٔ بعد را جداگانه زیر همان تعهد بسازید؛ دورهٔ تازه نباید با سابقهٔ قبلی هم‌پوشانی داشته باشد. پول، اعتبار، نتیجه‌ها و قواعد یادآوری خودکار به دورهٔ جدید منتقل نمی‌شوند. دورهٔ پایان‌یافته فقط خواندنی است و بایگانی یا بازگردانی تعهد آن را فعال نمی‌کند.';

  @override
  String get helpFaqEvidenceQuestion =>
      'یادداشت نتیجه با توضیحات تکمیلی چه فرقی دارد؟';

  @override
  String get helpFaqEvidenceAnswer =>
      'یادداشت نتیجه هنگام ثبت همان نتیجه نگه داشته می‌شود. توضیحات تکمیلی از بخش توضیحات تکمیلی نتیجه ایجاد، ویرایش یا کنار گذاشته می‌شود و تاریخچهٔ نسخه‌هایش باقی می‌ماند. تا وقتی دوره فعال است، توضیحات تکمیلی نتیجه‌های قبلی، حتی پس از بازگشایی نوبت یا توقف و بایگانی تعهد، قابل مدیریت‌اند؛ دورهٔ پایان‌یافته فقط خواندنی است. بازگشایی نوبت توضیحات تکمیلی را به نتیجهٔ تازه منتقل یا حذف نمی‌کند. توضیحات تکمیلی به‌تنهایی وضعیت، پرداخت یا اعتبار را تغییر نمی‌دهد.';

  @override
  String get helpFaqSmsTransferQuestion =>
      'دو پیامک انتقال بین حساب‌های خودم را چگونه ثبت کنم؟';

  @override
  String get helpFaqSmsTransferAnswer =>
      'در صندوق ورودی، پیشنهاد انتقال یا در صورت وجود پیامک مقابل، «بررسی انتقال» را باز کنید و دو پیامک برداشت و واریز را انتخاب کنید. مبلغ دقیق دو سمت پس از تعیین واحد باید برابر باشد؛ حساب مبدأ و مقصد را خودتان از دو حساب فعال، متفاوت و هم‌ارز انتخاب کنید. مبلغ، واحد و زمان هر سمت قابل بررسی است. اجزای معتبر زمان و انتخاب قبلی حفظ می‌شوند؛ فقط اجزای مفقود از زمان دریافت همان پیامک پیشنهاد می‌شوند و واحد نامعلوم از تنظیمات پیشنهاد می‌شود. منشأ پیشنهاد را بررسی کنید؛ تأیید نهایی همان مقادیر نمایش‌داده‌شده را می‌پذیرد و ویرایش یا تأیید جداگانه لازم نیست. تا آن لحظه ویرایش‌ها محلی‌اند و انصراف چیزی ذخیره نمی‌کند. ثبت نهایی یک انتقال است، نه درآمد و هزینه؛ کارمزد از اختلاف مبلغ حدس زده نمی‌شود. خطا پیش‌نویس را نگه می‌دارد؛ اگر داده تغییر کرده، صریحاً تازه‌سازی و دوباره بررسی کنید.';

  @override
  String get helpFaqSmsCounterpartQuestion =>
      'چرا پیامک مقابل انتقال پیشنهاد نمی‌شود؟';

  @override
  String get helpFaqSmsCounterpartAnswer =>
      'پیشنهاد خودکار فقط برای دو پیامک بدون ابهام با جهت مخالف، مبلغ دقیق برابر، واحد معلوم، اطلاعات کامل و یکتای دو حساب متفاوت و فاصلهٔ زمان واقعی منبع حداکثر ۱۰ دقیقه ساخته می‌شود؛ زمان دریافت جای زمان منبع نیست. پیشنهاد خودکار هم ثبت مالی نیست و تأیید شما را می‌خواهد. انتخاب دستی می‌تواند پیامک دیررس، با مبلغ متفاوت یا واحد و زمان حل‌نشده را برای بررسی نشان دهد؛ پیش از ثبت باید مبلغ دو سمت برابر و اطلاعات لازم روشن شوند. «بررسی انتقال» در کارت عادی فقط وقتی پیامک مقابل در پیشنهادهای بارگذاری‌شده وجود دارد دیده می‌شود. رد پیشنهادِ جفت‌شدن با رد خود پیامک فرق دارد.';

  @override
  String get helpFaqReportsQuestion =>
      'گزارش برچسب‌ها و نقشهٔ سالانه چه چیزی را نشان می‌دهند؟';

  @override
  String get helpFaqReportsAnswer =>
      'از «بیشتر ← گزارش‌ها» وارد شوید. بازهٔ پیش‌فرض سال شمسی جاری است؛ ارزها جدا و فیلترها بر نتیجه اعمال می‌شوند. گزارش درآمد و هزینه مبلغ برچسب‌های مستقیم تراکنش را با میله‌های مستقل نشان می‌دهد، نه سهم درصدی یا برچسب اصلی. پنج گروه مثبت با بیشترین مبلغ ابتدا و بقیه جداگانه در بخش بازشونده‌اند؛ بدون برچسب جداست و صفر و منفی حذف نمی‌شوند. یک تراکنش می‌تواند در چند برچسب باشد، پس ردیف‌ها جمع‌پذیر نیستند؛ جمع کل یکتای تراکنش‌ها جدا نشان داده می‌شود. برگشت‌ها در تاریخ خودشان با برچسب‌های اصل محاسبه می‌شوند. نقشهٔ سالانه تعداد رکوردهای مالیِ فیلترشده را در تاریخ تراکنش نشان می‌دهد، نه مبلغ، زمان ثبت در برنامه یا میزان استفاده؛ انتقال بین حساب‌های خود در شمارش آن نیست. روز آینده، بیرون بازه و بدون رکورد یک معنی ندارند.';

  @override
  String get helpFaqTemporalQuestion =>
      'در تحلیل زمانی، «بازهٔ ماه» و میانگین روزانه یعنی چه؟';

  @override
  String get helpFaqTemporalAnswer =>
      'در بخش تحلیل زمانی گزارش‌ها، درآمد و هزینهٔ هر ارز را بر اساس روز هفته، بازهٔ ماه، روز ماه، ماه و فصل بررسی کنید. «بازهٔ ماه» چهار بخش روزهای ۱ تا ۷، ۸ تا ۱۴، ۱۵ تا ۲۱ و ۲۲ تا پایان ماه است، نه هفته‌های تقویمی. روزهای گذشتهٔ داخل بازه تا دیروز، حتی روزهای بدون تراکنش، در میانگین روزانه حساب می‌شوند؛ روز ناموجود نمونه ندارد. دورهٔ ناقص و تعداد روز مشاهده‌شده مشخص‌اند. میانگین روزانه با جمع مبلغ فرق دارد و مقایسه با سایر روزها فقط با مبنای مثبت معنا دارد. نبود رکورد، کامل‌بودن پیامک‌ها یا منابع را ثابت نمی‌کند.';

  @override
  String get helpFaqCloudQuestion =>
      'آیا پشتیبان ابری یا همگام‌سازی بین دستگاه‌ها در دسترس است؟';

  @override
  String get helpFaqCloudAnswer =>
      'پشتیبان‌گیری و بازیابی دستیِ فایل رمزگذاری‌شده همچنان در دسترس است. در Android می‌توانید با رضایت صریح، حساب شخصی Google را برای پشتیبان رمزگذاری‌شدهٔ فوری یا زمان‌بندی‌شده در Google Drive متصل کنید؛ کلید بازیابی را جداگانه و امن نگه دارید. OneDrive و همگام‌سازی چنددستگاهی ارائه نمی‌شوند.';

  @override
  String get helpFaqCalendarTitle => 'تقویم و فهرست کارها';

  @override
  String get cycleSelect => 'دورهٔ انتخابی';

  @override
  String get cycleCreate => 'ایجاد دورهٔ بعدی';

  @override
  String get cycleFinish => 'پایان دوره';

  @override
  String get cycleFinishConfirm =>
      'همهٔ نوبت‌های ثبت‌شده باید تعیین تکلیف شده باشند. پایان این دوره سابقه، اعتبار یا بدهی را به دورهٔ بعد منتقل نمی‌کند. دورهٔ پایان‌یافته فقط خواندنی خواهد بود.';

  @override
  String get cycleReadOnly => 'این دوره تاریخی و فقط خواندنی است.';

  @override
  String get cycleInactiveOwner => 'برای عملیات دوره، تعهد باید فعال باشد.';

  @override
  String get cycleFailure =>
      'عملیات انجام نشد؛ وضعیت دوره یا تاریخ‌ها را بررسی کنید. در صورت تغییر هم‌زمان، فرم را ببندید و دوباره باز کنید.';

  @override
  String get cycleLoadError => 'دوره‌ها بارگذاری نشدند. دوباره تلاش کنید.';

  @override
  String get cycleActive => 'دورهٔ فعال';

  @override
  String get cycleHistorical => 'دورهٔ تاریخی';

  @override
  String get cycleNoTransfer =>
      'برنامهٔ تازه برای همین تعهد؛ بدون انتقال اعتبار یا بدهی و بدون تغییر مشخصات مشترک.';

  @override
  String get actualTextConfirmTitle => 'تأیید ثبت';

  @override
  String get actualTextConfirmMessage =>
      'این تغییر ثبت شود؟ نتیجه و سوابق قبلی حفظ می‌شوند.';

  @override
  String get actualTextDiscardMessage =>
      'این متن کنار گذاشته شود؟ متن اصلی و همهٔ نسخه‌ها در سوابق باقی می‌مانند.';

  @override
  String get actualOptionalNote => 'یادداشت نتیجه (اختیاری)';

  @override
  String get actualTextLabel => 'توضیحات تکمیلی نتیجه';

  @override
  String get actualTextLatest => 'آخرین متن ثبت‌شده؛ پیش‌نویس شما حفظ شده است';

  @override
  String get actualTextSaveError =>
      'ذخیره نشد. پیش‌نویس حفظ شده است؛ اگر سابقه تغییر کرده، آخرین نسخه را بخوانید و دوباره ذخیره کنید.';

  @override
  String get actualTextReload => 'خواندن آخرین نسخه';

  @override
  String get actualTextDiscard => 'کنار گذاشتن متن';

  @override
  String get actualTextAdd => 'افزودن توضیحات تکمیلی';

  @override
  String get actualTextEdit => 'ویرایش توضیحات تکمیلی';

  @override
  String get actualTextRefreshError =>
      'متن ثبت شد؛ تازه‌سازی صفحه انجام نشد. دوباره صفحه را باز کنید.';

  @override
  String get actualTextHistoryRetry => 'تلاش دوباره برای خواندن سوابق';

  @override
  String get actualTextDiscarded => 'متن کنارگذاشته‌شده';

  @override
  String get actualTextRevisions => 'نسخه‌های ثبت‌شده';

  @override
  String get actualTextOriginal => 'متن اولیه';

  @override
  String get relationshipFilters => 'فیلترهای هدف';

  @override
  String get relationshipSearch => 'جستجوی عنوان، شرح یا برچسب';

  @override
  String get relationshipFrom => 'از تاریخ';

  @override
  String get relationshipTo => 'تا تاریخ';

  @override
  String get relationshipMinimum => 'حداقل مانده';

  @override
  String get relationshipMaximum => 'حداکثر مانده';

  @override
  String get relationshipOccurrenceStatus => 'وضعیت رخداد';

  @override
  String get relationshipCommitmentStatus => 'وضعیت تعهد';

  @override
  String get relationshipCycle => 'دوره';

  @override
  String get relationshipAll => 'همه';

  @override
  String get relationshipSort => 'مرتب‌سازی';

  @override
  String get relationshipDateAscending => 'تاریخ: قدیمی‌تر';

  @override
  String get relationshipDateDescending => 'تاریخ: جدیدتر';

  @override
  String get relationshipAmountAscending => 'مانده: کمتر';

  @override
  String get relationshipAmountDescending => 'مانده: بیشتر';

  @override
  String get relationshipSelected => 'هدف انتخاب‌شده';

  @override
  String get relationshipExpected => 'مبلغ مورد انتظار';

  @override
  String get relationshipAllocated => 'تخصیص‌یافته';

  @override
  String get relationshipOutstanding => 'ماندهٔ مورد انتظار';

  @override
  String get relationshipTargetError =>
      'هدف‌ها بارگذاری نشدند. دوباره تلاش کنید.';

  @override
  String get relationshipInvalidRange => 'بازهٔ تاریخ یا مبلغ معتبر نیست.';

  @override
  String get relationshipClearFilters => 'پاک‌کردن فیلترها';

  @override
  String get relationshipApplyFilters => 'اعمال فیلترها';

  @override
  String relationshipPageSummary(String page, String pages, String total) {
    return 'صفحهٔ $page از $pages · $total هدف';
  }

  @override
  String get occurrenceAllocationMissingTitle =>
      'اطلاعات مالی این رخداد ثبت نشده است';

  @override
  String get occurrenceAllocationSuggestedIncome =>
      'جهت پیشنهادی بر اساس تراکنش: درآمد';

  @override
  String get occurrenceAllocationSuggestedExpense =>
      'جهت پیشنهادی بر اساس تراکنش: هزینه';

  @override
  String get occurrenceAllocationScope =>
      'مبلغ کل فقط برای همین رخداد ثبت می‌شود؛ مبلغ تخصیص بخشی از آن است و جداگانه وارد می‌شود.';

  @override
  String occurrenceAllocationTotal(String unit) {
    return 'مبلغ کل این رخداد ($unit)';
  }

  @override
  String get occurrenceAllocationTotalConfirmation =>
      'مبلغ کل مورد انتظار این رخداد را، جدا از مبلغ تخصیص، تأیید می‌کنم.';

  @override
  String get occurrenceAllocationConfirm => 'ثبت اطلاعات مالی و ارتباط';

  @override
  String get occurrenceAllocationTotalHelper =>
      'پیشنهاد اولیه، مبلغ اصلی تراکنش است، نه ماندهٔ آن؛ می‌توانید آن را ویرایش کنید. این کل می‌تواند بیشتر از مبلغ تراکنش باشد و با چند تراکنش تسویه شود؛ با مبلغ تخصیص یکی نیست و به تأیید شما نیاز دارد.';

  @override
  String get occurrenceAllocationAmountHelper =>
      'بخشی از مبلغ همین تراکنش را که می‌خواهید به این رخداد اختصاص دهید، جداگانه وارد کنید؛ تأیید مبلغ کل جای این ورودی را نمی‌گیرد.';

  @override
  String get occurrenceAllocationAmountRequired =>
      'مبلغ تخصیص از این تراکنش را وارد کنید.';

  @override
  String get occurrenceAllocationAmountInvalid =>
      'برای مبلغ تخصیص، عدد معتبر و بزرگ‌تر از صفر وارد کنید.';

  @override
  String get occurrenceAllocationAmountOverCapacity =>
      'مبلغ تخصیص از ماندهٔ تراکنش یا رخداد بیشتر است؛ مبلغ تخصیص را کاهش دهید.';

  @override
  String get occurrenceAllocationTotalRequired =>
      'مبلغ کل مثبت را جداگانه وارد و تأیید کنید.';

  @override
  String get occurrenceAllocationErrorStale =>
      'اطلاعات تغییر کرده است. پیش‌نویس حفظ شد؛ بازخوانی کنید و دوباره تأیید کنید.';

  @override
  String get occurrenceAllocationErrorMissing =>
      'تراکنش یا رخداد در دسترس نیست. پیش‌نویس حفظ شد؛ بازخوانی کنید.';

  @override
  String get occurrenceAllocationErrorAmbiguous =>
      'اطلاعات مالی این رخداد مبهم است؛ امکان ثبت ارتباط وجود ندارد.';

  @override
  String get occurrenceAllocationErrorCurrency =>
      'واحد پول تراکنش و اطلاعات مالی رخداد سازگار نیست.';

  @override
  String get occurrenceAllocationErrorCapacity =>
      'مبلغ تخصیص از ماندهٔ تراکنش یا رخداد بیشتر است. پیش‌نویس حفظ شد؛ بازخوانی کنید.';

  @override
  String get occurrenceAllocationErrorInactive =>
      'رخداد، دوره، تعهد یا حساب دیگر برای این ثبت فعال نیست.';

  @override
  String get occurrenceAllocationErrorStorage =>
      'ذخیره نشد. پیش‌نویس حفظ شد؛ بازخوانی کنید و دوباره تأیید کنید.';

  @override
  String get relatedFinanceTitle => 'ارتباط‌های مالی موجود';

  @override
  String get relatedFinanceLoadError =>
      'ارتباط‌های مالی خوانده نشد؛ دوباره تلاش کنید.';

  @override
  String get relatedFinanceEmpty => 'هنوز ارتباط مالی ثبت نشده است.';

  @override
  String relatedFinanceTotal(String value) {
    return 'مبلغ کل تراکنش: $value';
  }

  @override
  String get relatedFinanceIncome => 'جهت تراکنش: درآمد';

  @override
  String get relatedFinanceExpense => 'جهت تراکنش: هزینه';

  @override
  String get relatedFinanceUnknownAccount => 'حساب این سابقه مشخص نیست';

  @override
  String get relatedFinanceReversed =>
      'تراکنش برگشت خورده؛ این ارتباط تسویهٔ فعال نیست';

  @override
  String relatedFinanceArchived(String value) {
    return '$value (تعهد بایگانی‌شده)';
  }

  @override
  String relatedFinanceDescriptive(String value) {
    return 'ارتباط توصیفی، بدون سهم تسویه: $value';
  }

  @override
  String get relatedFinanceUnknownDestination => 'مقصد این سابقه مشخص نیست';

  @override
  String relatedFinanceShare(String value) {
    return 'سهم تخصیص این رخداد: $value';
  }

  @override
  String relatedFinanceOccurrence(String value) {
    return 'شناسهٔ رخداد: $value';
  }

  @override
  String get relatedFinanceActive => 'تخصیص فعال';

  @override
  String get relatedFinanceCorrected => 'سابقهٔ تخصیص اصلاح‌شده';

  @override
  String get relatedFinanceCancelled => 'سابقهٔ تخصیص لغوشده';

  @override
  String get relatedFinanceOpenTransaction => 'بازکردن جزئیات تراکنش';

  @override
  String get relatedFinanceReadOnly =>
      'ارتباط‌های این تراکنش برگشت‌خورده فقط خواندنی هستند.';

  @override
  String get relationshipBadgeDescriptive => 'تعهد مرتبط';

  @override
  String get relationshipBadgeAllocation => 'تخصیص به نوبت';

  @override
  String get relationshipBadgeBoth => 'ارتباط‌ها';

  @override
  String get relationshipBadgeHistory => 'سابقهٔ ارتباط';

  @override
  String get relationshipBadgeTransaction => 'تراکنش مرتبط';

  @override
  String relationshipBadgeTransactionCount(String count) {
    return '$count تراکنش مرتبط';
  }

  @override
  String get bankBalanceHistory => 'تاریخچهٔ گزارش‌های موجودی';

  @override
  String get calendarCycleProgressTitle => 'پیشرفت فعلی دوره';

  @override
  String calendarCycleProgressStart(String date) {
    return 'دوره با شروع $date';
  }

  @override
  String get smsTransferInvalid =>
      'برای انتقال، دو پیامک با جهت مخالف، مبلغ و واحد دقیق برابر، زمان مشخص و دو حساب متفاوت لازم است.';

  @override
  String get smsTransferStale =>
      'اطلاعات پیامک یا حساب تغییر کرده است؛ تازه‌سازی کنید و دوباره بررسی کنید.';

  @override
  String get smsTransferTitle => 'انتقال بین حساب‌های خود';

  @override
  String get smsTransferReview => 'بررسی انتقال';

  @override
  String get smsTransferConfirm => 'تأیید و ثبت انتقال';

  @override
  String get smsTransferDismiss => 'این دو مربوط نیستند';

  @override
  String get smsTransferManual => 'انتخاب پیامک مقابل برای انتقال';

  @override
  String get smsTransferFrom => 'از حساب';

  @override
  String get smsTransferTo => 'به حساب';

  @override
  String get smsTransferNoFee =>
      'مبلغ دو پیامک باید دقیقاً برابر باشد. کارمزد مستقل است و در این انتقال ثبت نمی‌شود.';

  @override
  String get smsTransferSaved => 'انتقال ثبت شد.';

  @override
  String get smsTransferRetry =>
      'ثبت انجام نشد؛ پیش‌نویس حفظ شد. اطلاعات را تازه‌سازی و دوباره بررسی کنید.';

  @override
  String get smsTransferSourceMessage => 'پیامک آغازکنندهٔ بررسی';

  @override
  String get smsTransferCounterpart => 'پیامک مقابل';

  @override
  String smsTransferKnownUnit(String unit) {
    return 'واحد مشخص در اطلاعات پیامک یا بازبینی قبلی: $unit';
  }

  @override
  String get smsTransferNoCounterpart =>
      'پیامک تأییدنشده‌ای با جهت مخالف و مبلغ مثبت و برابر پیدا نشد. به صندوق برگردید و مبلغ و واحد پیامک‌ها را بررسی یا ویرایش کنید، یا پس از دریافت پیامک مقابل دوباره تلاش کنید.';

  @override
  String get smsTransferResolvedRequired =>
      'ابتدا واحد و زمان واقعی هر دو پیامک را در ویرایش بررسی و ذخیره کنید. زمان دریافت جای زمان منبع نیست.';

  @override
  String get smsTransferRefresh => 'تازه‌سازی اطلاعات برای بررسی دوباره';

  @override
  String get temporalTitle => 'الگوی زمانی درآمد و هزینه';

  @override
  String get temporalWeekday => 'روز هفته';

  @override
  String get temporalWeekOfMonth => 'بازهٔ ماه';

  @override
  String get temporalDayOfMonth => 'روز ماه';

  @override
  String get temporalMonth => 'ماه سال';

  @override
  String get temporalSeason => 'فصل';

  @override
  String get temporalSpring => 'بهار';

  @override
  String get temporalSummer => 'تابستان';

  @override
  String get temporalAutumn => 'پاییز';

  @override
  String get temporalWinter => 'زمستان';

  @override
  String get temporalRangeHelp =>
      'بازه حداکثر پنج سال شمسی است. فقط روزهای پایان‌یافته تا دیروز محاسبه می‌شوند؛ این محدودیت به معنی کامل بودن ثبت‌ها نیست.';

  @override
  String get temporalTruncated =>
      'پایان بازه برای محاسبه به دیروز محدود شده است.';

  @override
  String get temporalZeroDays =>
      'این بازه هنوز روز پایان‌یافته‌ای ندارد؛ میانگین و رتبه قابل محاسبه نیست.';

  @override
  String get temporalNoCurrency => 'حساب یا ارز قابل گزارش یافت نشد.';

  @override
  String get temporalRangeError =>
      'بازه باید مرتب و کوتاه‌تر از پنج سال شمسی باشد.';

  @override
  String get temporalExactHelp =>
      'کسرها دقیق‌اند و گرد نمی‌شوند. رتبه بر پایهٔ میانگین روزانه است؛ مبنا میانگین سایر روزهای همین بازه است. روز بدون ثبت نیز در مخرج حساب می‌شود؛ صفر به معنی کامل بودن داده نیست.';

  @override
  String get temporalTotal => 'مجموع';

  @override
  String get temporalDaily => 'میانگین روزانه';

  @override
  String get temporalPeriodAverage => 'میانگین هر دوره';

  @override
  String get temporalBaseline => 'میانگین سایر روزها';

  @override
  String get temporalRatio => 'نسبت به مبنا';

  @override
  String get temporalRank => 'رتبه';

  @override
  String get temporalDays => 'روزهای نمونه';

  @override
  String get temporalPeriods => 'دوره‌های نمونه';

  @override
  String get temporalPartial => 'دوره‌های ناقص';

  @override
  String get temporalTransactions => 'تعداد ثبت‌های مؤثر';

  @override
  String get temporalReversals => 'ثبت‌های برگشت';

  @override
  String get temporalUnavailable => 'قابل محاسبه نیست';

  @override
  String get temporalApply => 'محاسبه با این فیلترها';

  @override
  String get temporalChart => 'نمودار میانگین روزانه';

  @override
  String get temporalTable => 'جدول دقیق و نمونه‌ها';

  @override
  String temporalValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String temporalNumbered(String label, String number) {
    return '$label $number';
  }

  @override
  String get reportsActivityTitle => 'تعداد رکوردهای مالی بر اساس تاریخ تراکنش';

  @override
  String get reportsActivityBasis =>
      'درآمد، هزینه و برگشت هرکدام یک رکورد؛ انتقال‌ها شمرده نمی‌شوند. تاریخ تراکنش، زمان استفاده از برنامه نیست. صفر فقط یعنی در دادهٔ فیلترشده رکوردی نیست؛ کامل‌بودن منبع معلوم نیست.';

  @override
  String get reportsActivityEmpty => 'بدون رکورد در دادهٔ فیلترشده';

  @override
  String get reportsActivityFuture => 'روز آینده';

  @override
  String get reportsActivityOutside => 'بیرون بازهٔ گزارش؛ داده بررسی نشده';

  @override
  String reportsActivityCount(String count) {
    return '$count رکورد مالی';
  }

  @override
  String get reportsActivitySelect => 'جزئیات روزانهٔ رکوردهای مالی';

  @override
  String get reportsActivityPrevious => 'سال پیشین';

  @override
  String get reportsActivityNext => 'سال بعدی';

  @override
  String get reportsOutcomeBasis =>
      'سهم وضعیت‌ها از نوبت‌های ثبت‌شدهٔ همین گزارش؛ نه پیشرفت کل دوره یا اعتبار جلسات. درصدها به پایین گرد شده‌اند.';

  @override
  String get reportsActivityLess => 'رکورد کمتر';

  @override
  String get reportsActivityMore => 'رکورد بیشتر';

  @override
  String get reportsCurrentYear => 'امسال';

  @override
  String get temporalWeekHelp =>
      'بازه‌های ماه: روزهای ۱ تا ۷، ۸ تا ۱۴، ۱۵ تا ۲۱ و ۲۲ تا پایان ماه. همهٔ روزهای بازه تا دیروز، حتی بدون تراکنش، محاسبه می‌شوند. دورهٔ جاری یا بریده‌شده ناقص است؛ مقایسه بر میانگین روزانهٔ دقیق است.';

  @override
  String temporalMonthPosition(String from, String to) {
    return 'روزهای $from تا $to';
  }

  @override
  String get temporalMonthEnd => 'پایان ماه';

  @override
  String get primaryReportTagTitle => 'برچسب اصلی گزارش (اختیاری)';

  @override
  String get primaryReportTagHelp =>
      'فقط یکی از برچسب‌های موجودِ انتخاب‌شده را برای گزارش اصلی تعیین کنید؛ برچسب‌های دیگر حفظ می‌شوند.';

  @override
  String get primaryReportTagNone => 'بدون برچسب اصلی';

  @override
  String get reportsDirectTagExpense => 'هزینه‌ها به تفکیک برچسب';

  @override
  String get reportsDirectTagIncome => 'درآمدها به تفکیک برچسب';

  @override
  String get reportsDirectTagOverlap =>
      'تراکنش‌های چندبرچسبی در چند ردیف دیده می‌شوند؛ مبلغ ردیف‌ها قابل جمع‌زدن نیست.';

  @override
  String get reportsDirectTagTotal => 'جمع کل بدون دوباره‌شماری';

  @override
  String get reportsDirectTagRemaining => 'نمایش بقیهٔ برچسب‌ها';

  @override
  String get bankBalanceHistoryMore => 'نمایش گزارش‌های بیشتر';

  @override
  String get financeAccountActions => 'عملیات حساب';

  @override
  String inboxPendingActionLabel(String count) {
    return 'صندوق ورودی، $count پیامک در انتظار بررسی';
  }

  @override
  String inboxPendingCountOverflow(String count) {
    return '$count+';
  }

  @override
  String get todayWidgetName => 'ابزارک امروز پلن‌اکت';

  @override
  String get todayWidgetSchedule => 'برنامهٔ امروز';

  @override
  String get todayWidgetToday => 'امروز';

  @override
  String get todayWidgetQuickAdd => 'افزودن سریع';

  @override
  String get todayWidgetStale => 'اطلاعات نیاز به تازه‌سازی دارد';

  @override
  String get todayWidgetUnknown => 'تعداد موارد نیازمند توجه مشخص نیست';

  @override
  String get todayWidgetCount => '%1\$s مورد نیازمند توجه';

  @override
  String get todayWidgetOpenToUpdate =>
      'برای دیدن وضعیت تازه، برنامه را باز کنید';

  @override
  String get todayWidgetPrivate => 'برای دیدن برنامه، قفل برنامه را باز کنید';

  @override
  String get todayWidgetNoRows => 'در آخرین بررسی، رخدادی برای امروز نبود';

  @override
  String get todayWidgetSnapshot => 'برای دیدن رخدادها، ابزارک را بزرگ‌تر کنید';

  @override
  String get todayWidgetPreviousCount => 'آخرین بررسی: %1\$s مورد نیازمند توجه';

  @override
  String get todayWidgetRows => 'رخدادهای امروز در آخرین بررسی';

  @override
  String get smsBalanceTitle => 'گزارش موجودی بانک (مستقل از دفتر)';

  @override
  String get smsBalanceAcceptance =>
      'تأیید نهایی، مانده و پیشنهادهای نمایان زیر را نیز ذخیره می‌کند؛ دفتر مالی مستقل می‌ماند.';

  @override
  String get smsBalanceUnitProposal =>
      'واحد مانده در پیامک مشخص نیست؛ پیشنهاد از تنظیمات برنامه است و قابل تغییر است.';

  @override
  String get smsBalanceReceiptProposal =>
      'زمان دریافت فقط پیشنهاد ثبت مالی است، نه زمان واقعی گزارش بانک؛ تا انتخاب صریح زمان واقعی، اطلاعات گزارش موجودی ناقص می‌ماند.';

  @override
  String get smsBalanceActualTime => 'انتخاب تاریخ و ساعت واقعی گزارش بانک';

  @override
  String smsBalanceAmount(String amount, String unit) {
    return 'مانده: $amount $unit';
  }

  @override
  String get smsBalanceSourceTime => 'زمان استخراج‌شده از پیامک';

  @override
  String get smsBalanceReviewerTime => 'زمان واقعی انتخاب‌شده توسط شما';

  @override
  String get bankPeriodStart => 'شروع دورهٔ جدید مقایسهٔ موجودی';

  @override
  String get bankPeriodDisclosure =>
      'گزارش‌ها و پیشنهادهای موجود از مقایسهٔ جدید کنار گذاشته می‌شوند، اما همهٔ سوابق حفظ می‌شوند. موجودی دفتر و تطبیق‌های قبلی تغییر نمی‌کنند. فقط گزارش تازه با زمان واقعی پس از آخرین زمان شناخته‌شده وارد مقایسه می‌شود؛ گزارش تازهٔ ناقص همچنان نیاز به بررسی دارد.';

  @override
  String get bankPeriodConfirm => 'تأیید شروع دورهٔ جدید';

  @override
  String get bankPeriodSaved => 'دورهٔ جدید مقایسه شروع شد.';

  @override
  String get bankPeriodWaiting =>
      'در انتظار گزارش تازه برای این دوره؛ زمان شروع دوره، زمان گزارش بانک نیست.';

  @override
  String get bankPeriodExcluded => 'سابقهٔ خارج از دورهٔ فعلی مقایسه';

  @override
  String get bankComparisonReadOnly =>
      'این مقایسه بر پایهٔ پیامک‌ها و سوابق ذخیره‌شده است، نه دسترسی زنده به بانک. گزارش بانک با ماندهٔ دفتر تا همان زمان مقایسه می‌شود؛ تراکنش‌های پس از آن می‌توانند موجودی فعلی دفتر را تغییر دهند.';

  @override
  String get settingsSeasonalIconsTitle => 'آیکون مناسبتی';

  @override
  String get settingsSeasonalIconsDescription =>
      'آیکون برنامه در مناسبت‌ها تغییر می‌کند؛ با خاموش‌کردن، آیکون اصلی برمی‌گردد. نمایش تغییر ممکن است با تأخیر باشد.';

  @override
  String get settingsSeasonalIconsLoadError =>
      'خواندن تنظیم آیکون مناسبتی انجام نشد. دوباره تلاش کنید.';

  @override
  String get settingsSeasonalIconsSaveError =>
      'ذخیرهٔ تنظیم انجام نشد؛ انتخاب قبلی حفظ شده است. دوباره تلاش کنید.';

  @override
  String get settingsSeasonalIconsApplyError =>
      'تنظیم ذخیره شده است، اما اعمال آیکون انجام نشد. برای اعمال دوباره تلاش کنید.';

  @override
  String get personalOccasionLabel => 'مناسبت شخصی';

  @override
  String get personalOccasionAddSubtitle =>
      'تولد، سالگرد و روزهای به‌یادماندنی';

  @override
  String get personalOccasionBirthday => 'تولد';

  @override
  String get personalOccasionWedding => 'ازدواج';

  @override
  String get personalOccasionAcquaintance => 'آشنایی';

  @override
  String get personalOccasionDeath => 'درگذشت';

  @override
  String get personalOccasionOther => 'سایر';

  @override
  String get personalOccasionUnknownYear => 'سال مبدأ نامعلوم';

  @override
  String get personalOccasionAnnual => 'تکرار سالانه';

  @override
  String get personalOccasionAnnualHint => 'هر سال در همین روز جلالی';

  @override
  String get personalOccasionOnce => 'فقط یک‌بار در سال مشخص‌شده';

  @override
  String get personalOccasionAllDay => 'تمام‌روز';

  @override
  String get personalOccasionRequired =>
      'عنوان، ماه و روز را مشخص کنید؛ برای مناسبت یک‌باره سال مبدأ لازم است.';

  @override
  String get personalOccasionInvalidDate =>
      'تاریخ جلالی معتبر نیست؛ روز، ماه و سال را بررسی کنید.';

  @override
  String get personalOccasionStale =>
      'این مناسبت تغییر کرده یا حذف شده است؛ فرم را ببندید و از تقویم دوباره باز کنید.';

  @override
  String get personalOccasionSaveFailed =>
      'ذخیره انجام نشد. پیش‌نویس شما حفظ شده است؛ دوباره تلاش کنید.';

  @override
  String get personalOccasionCreate => 'افزودن مناسبت شخصی';

  @override
  String get personalOccasionEdit => 'ویرایش مناسبت';

  @override
  String get personalOccasionType => 'نوع مناسبت';

  @override
  String get personalOccasionJalaliDate => 'تاریخ جلالی مناسبت';

  @override
  String get personalOccasionMonth => 'ماه';

  @override
  String get personalOccasionDay => 'روز';

  @override
  String get personalOccasionOriginalYear => 'سال مبدأ';

  @override
  String get personalOccasionYearHint =>
      'اختیاری؛ اگر سال را نمی‌دانید، خالی بگذارید.';

  @override
  String get personalOccasionYearRequired =>
      'برای مناسبت یک‌باره، سال واقعی لازم است.';

  @override
  String get personalOccasionNoEffects =>
      'این مناسبت تعهد، یادآور، پرداخت یا اعتبار جلسه ایجاد نمی‌کند.';

  @override
  String get personalOccasionSaved => 'مناسبت ذخیره شد.';

  @override
  String get personalOccasionDeleted => 'مناسبت حذف شد.';

  @override
  String get personalOccasionDelete => 'حذف مناسبت';

  @override
  String get personalOccasionDeleteConfirm =>
      'این مناسبت از امروز و تقویم حذف می‌شود؛ اگر سالانه باشد، همهٔ تکرارهای سالانهٔ آن نیز حذف می‌شوند. امکان بازگردانی در برنامه ندارد. حذف شود؟';

  @override
  String get personalOccasionVisibility => 'مناسبت‌های شخصی';

  @override
  String get searchOccasions => 'مناسبت‌ها';

  @override
  String get cloudForegroundTitle => 'Google Drive؛ مرور و بازیابی';

  @override
  String get cloudForegroundStale =>
      'این تأیید دیگر معتبر نیست. در همین صفحه دوباره اقدام و تأیید کنید.';

  @override
  String get cloudForegroundFailed =>
      'عملیات کامل نشد. اتصال، مجوز حساب و کلید بازیابی را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get cloudForegroundConnectExplanation =>
      'فقط حساب شخصی Google پشتیبانی می‌شود. اتصال، اجازهٔ ارسال پشتیبان یا فعال‌سازی زمان‌بندی نیست.';

  @override
  String get cloudForegroundAttestation => 'این حساب شخصی من است';

  @override
  String get cloudForegroundConnect => 'اتصال حساب شخصی';

  @override
  String get cloudForegroundRestore => 'بررسی و بازیابی این نسخه';

  @override
  String get cloudForegroundReplaceWarning =>
      'نسخه با کلید شما باز و اعتبارسنجی شد. بازیابی، داده‌های فعلی برنامه را جایگزین می‌کند و پیش از جایگزینی یک نسخهٔ ایمنی محلی نگه می‌دارد. ارسال ابری متوقف می‌ماند. ادامه می‌دهید؟';

  @override
  String get cloudForegroundReplace => 'تأیید جایگزینی داده‌ها';

  @override
  String get cloudForegroundRestored => 'بازیابی انجام شد.';

  @override
  String get cloudForegroundUnavailable =>
      'در این نسخه فقط اتصال، مرور و بازیابی صریح در دسترس است. ارسال و زمان‌بندی تا تکمیل دسترسی امن به کلید و پذیرش کار بومی در دسترس نیستند.';

  @override
  String get cloudForegroundScope =>
      'نسخه‌های رمزگذاری‌شدهٔ اطلاعاتتان را در Google Drive نگه دارید و هر زمان لازم بود آن‌ها را بازیابی کنید.';

  @override
  String get cloudForegroundRequiresConnection =>
      'برای استفاده از این امکانات، ابتدا حساب شخصی Google خود را متصل کنید.';

  @override
  String get cloudForegroundBackupSection => 'پشتیبان‌گیری';

  @override
  String get cloudForegroundKeySection => 'کلید بازیابی';

  @override
  String get cloudForegroundVersionsSection => 'نسخه‌های پشتیبان';

  @override
  String get cloudForegroundConnected =>
      'حساب شخصی Google متصل است؛ ارسال تا فعال‌سازی صریح غیرفعال است.';

  @override
  String get cloudForegroundDisconnected => 'حساب Google متصل نیست.';

  @override
  String get cloudForegroundBrowse => 'دریافت دوبارهٔ فهرست نسخه‌ها';

  @override
  String get cloudForegroundDisconnect => 'قطع اتصال';

  @override
  String get cloudForegroundDisconnectExplanation =>
      'اتصال این حساب قطع می‌شود؛ کلید و نسخه‌های ذخیره‌شده در فضای ابری حذف نمی‌شوند.';

  @override
  String get cloudForegroundUntrustedList =>
      'هر نسخه پیش از جایگزینی اطلاعات برنامه، با کلید شما بررسی می‌شود.';

  @override
  String get cloudForegroundRecoveryKey => 'کلید بازیابی ابری همین نسخه';

  @override
  String get cloudForegroundEmpty => 'نسخه‌ای برای این حساب پیدا نشد.';

  @override
  String get cloudForegroundCandidate => 'شناسهٔ نسخهٔ تأییدنشده';

  @override
  String get cloudForegroundCollection => 'شناسهٔ مجموعه';

  @override
  String get cloudForegroundOpen => 'مرور و بازیابی از Google Drive';

  @override
  String get cloudForegroundNotReady =>
      'مسیر امن ابری آماده نشد. برنامه را دوباره باز کنید؛ پشتیبان دستی همچنان در دسترس است.';

  @override
  String get cloudForegroundScheduleDisabled =>
      'زمان‌بندی پشتیبان ابری غیرفعال است.';

  @override
  String cloudForegroundScheduleEnabled(String schedule) {
    return 'زمان‌بندی پشتیبان ابری فعال است: $schedule.';
  }

  @override
  String cloudForegroundLastSuccess(String time) {
    return 'آخرین نسخهٔ تأییدشده: $time';
  }

  @override
  String cloudForegroundLastAttempt(String time) {
    return 'آخرین تلاش: $time';
  }

  @override
  String get cloudForegroundNeverRun => 'ثبت‌نشده';

  @override
  String get cloudForegroundActivate => 'فعال‌سازی پشتیبان زمان‌بندی‌شده';

  @override
  String get cloudForegroundActivateExplanation =>
      'هر اجرا یک تصویر کامل و پالایش‌شده از داده‌ها می‌سازد و آن را رمزگذاری‌شده در پوشهٔ خصوصی برنامه در Google Drive می‌فرستد. زمان‌بندی تقریبی سیستم‌عامل است و ساعت دقیق تضمین نمی‌شود. اتصال به‌تنهایی اجازهٔ ارسال نمی‌دهد.';

  @override
  String get cloudForegroundUnmeteredOnly => 'فقط روی شبکهٔ بدون هزینه';

  @override
  String get cloudForegroundUnmeteredHint =>
      'ارسال فقط وقتی سیستم‌عامل شبکه را بدون‌هزینه بداند انجام می‌شود؛ شبکه‌های دارای هزینه مانند بعضی نقاط اتصال همراه خارج می‌مانند.';

  @override
  String get cloudForegroundSeparateStorage =>
      'کلید بازیابی را جداگانه و امن نگه می‌دارم';

  @override
  String get cloudForegroundSeparateStorageHint =>
      'حذف برنامه، پاک‌کردن داده یا از دست رفتن گوشی می‌تواند کلید محلی را از بین ببرد؛ حساب ابری کلید را بازیابی نمی‌کند.';

  @override
  String get cloudForegroundContinue => 'ادامه';

  @override
  String get cloudForegroundKeyCreated => 'کلید بازیابی ابری ساخته شد';

  @override
  String get cloudForegroundKeyExisting => 'کلید بازیابی ابری این نصب';

  @override
  String get cloudForegroundKeyWarning =>
      'این کلید را فقط همین‌جا می‌بینید. آن را در جای امن جداگانه نگه دارید؛ بدون آن نسخه‌های رمزگذاری‌شده قابل بازیابی نیستند.';

  @override
  String get cloudForegroundKeyCopied =>
      'کلید کپی شد؛ تاریخچهٔ کلیپ‌بورد بیرون از کنترل برنامه است.';

  @override
  String get cloudForegroundKeyStored => 'ذخیره کردم';

  @override
  String get cloudForegroundShowKey => 'نمایش کلید';

  @override
  String get cloudForegroundRunNow => 'همین حالا پشتیبان بگیر';

  @override
  String get cloudForegroundStop => 'توقف زمان‌بندی';

  @override
  String get cloudForegroundActivated =>
      'زمان‌بندی پشتیبان ابری فعال شد؛ نخستین اجرا در اولین فرصت منطبق با شرایط انجام می‌شود.';
}
