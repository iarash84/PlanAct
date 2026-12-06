import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_colors.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/theme_preset.dart';
import 'package:planact/features/today/application/today_widget.dart';
import 'package:planact/features/today/presentation/today_widget_appearance.dart';

void main() {
  test('every native palette uses actual shared app roles in both modes', () {
    for (final preset in ThemePreset.values) {
      for (final mode in ThemeMode.values) {
        final appearance = TodayWidgetAppearance.project(preset, mode);
        expect(appearance['mode'], mode.name);
        for (final brightness in Brightness.values) {
          final colors = appearance[brightness.name] as Map<String, int>;
          final scheme = PlanActColors.scheme(brightness, preset: preset);
          final status = brightness == Brightness.dark
              ? PlanActStatusColors.dark
              : PlanActStatusColors.light;
          expect(colors['surface'], scheme.surface.toARGB32());
          expect(colors['card'], scheme.surfaceContainer.toARGB32());
          expect(colors['primary'], scheme.primary.toARGB32());
          expect(colors['onPrimary'], scheme.onPrimary.toARGB32());
          expect(
            colors['primaryContainer'],
            scheme.primaryContainer.toARGB32(),
          );
          expect(
            colors['onPrimaryContainer'],
            scheme.onPrimaryContainer.toARGB32(),
          );
          expect(colors['text'], scheme.onSurface.toARGB32());
          expect(colors['muted'], scheme.onSurfaceVariant.toARGB32());
          expect(colors['attention'], status.attention.toARGB32());
          expect(
            colors['attentionContainer'],
            status.attentionContainer.toARGB32(),
          );
          expect(colors.values.every((color) => color >> 24 == 255), isTrue);
        }
      }
    }
  });

  test(
    'appearance cannot bypass private row stripping or alter cache time/count',
    () {
      final now = DateTime(2026, 12, 6, 10);
      final appearance = TodayWidgetAppearance.project(
        ThemePreset.purple,
        ThemeMode.dark,
      );
      final snapshot = TodayWidgetSnapshot(
        date: now,
        generatedAt: now,
        attentionCount: 123,
        private: true,
        rows: [
          {'commitmentId': 'c', 'title': 'private', 'subtitle': ''},
        ],
        appearance: appearance,
      ).toMap();
      expect(snapshot['appearance'], appearance);
      expect(snapshot['rows'], isEmpty);
      expect(snapshot['attentionCount'], 123);
      expect(snapshot['generatedAt'], now.millisecondsSinceEpoch);
    },
  );

  test(
    'native layout keeps RTL, scalable text, targets and a bounded row group',
    () {
      final xml = File('android/app/src/main/res/layout/today_widget.xml')
          .readAsStringSync();
      expect(xml, contains('android:layoutDirection="rtl"'));
      expect(xml, isNot(contains('autoSizeTextType')));
      expect(xml, isNot(contains('scaleX')));
      expect(RegExp(r'widget_row_[123]"').allMatches(xml).length, 3);
      for (final id in [
        'widget_header',
        'widget_quick_add',
        'widget_count',
        'widget_row_1',
        'widget_row_2',
        'widget_row_3',
      ]) {
        final start = xml.indexOf('android:id="@+id/$id"');
        final end = xml.indexOf('>', start);
        final minHeight = RegExp(r'android:minHeight="(\d+)dp"')
            .firstMatch(xml.substring(start, end));
        expect(minHeight, isNotNull, reason: id);
        expect(
          int.parse(minHeight!.group(1)!),
          greaterThanOrEqualTo(48),
          reason: id,
        );
      }
      expect(
        xml,
        contains('android:contentDescription="@string/today_widget_quick_add"'),
      );
      expect(xml, contains('@drawable/today_widget_card'));
      expect(xml, contains('@drawable/today_widget_attention'));
      expect(xml, contains('@drawable/today_widget_button'));
      expect(xml, contains('@drawable/today_widget_marker'));
      expect(xml, contains('@drawable/today_widget_calendar'));
      expect(xml, contains('@drawable/today_widget_attention_icon'));
    },
  );
}
