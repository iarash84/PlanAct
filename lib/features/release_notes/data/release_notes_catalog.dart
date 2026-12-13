import 'package:planact/features/release_notes/domain/release_notes.dart';

// Freeze this entry's shipped build number before preparing the next release.
const releaseNotesCatalog = <ReleaseNotes>[
  ReleaseNotes(
    build: ReleaseNotesBuild(
      version: '0.3.3',
      buildNumber: String.fromEnvironment(
        'PLANACT_RELEASE_NOTES_BUILD_NUMBER',
        defaultValue: '23',
      ),
    ),
    changes: [
      'ثبت مناسبت‌های شخصی سالانه یا یک‌باره با تاریخ شمسی و نمایش آن‌ها در امروز و تقویم.',
      'نمایش یادداشت‌های تاریخ‌دار در امروز و آیندهٔ نزدیک؛ ویرایش و حذف با تأیید از روی کارت یادداشت و مناسبت.',
      'جست‌وجوی مناسبت‌ها با عنوان، توضیحات یا نوع مناسبت و نمایش رنگ مشخص برای هر نوع.',
      'بهبود تأیید تاریخ و ساعت پیامک‌های بانکی و نمایش روشن‌تر موجودی زمان گزارش در کنار موجودی فعلی.',
      'دسترسی به بررسی و تأیید جداگانهٔ بازیابی تطبیق‌های موجودی از همان فرم تأیید پیامک، در صورت نیاز.',
      'متن‌های فارسی روشن‌تر و نمایش یک‌بارهٔ گزارش تغییرات پس از به‌روزرسانی.',
    ],
  ),
];
