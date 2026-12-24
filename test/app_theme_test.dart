import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/app/theme/app_theme.dart';

void main() {
  group('CamStory theme catalog', () {
    test('provides five distinct accent palettes', () {
      expect(AppTheme.accents.keys, containsAll(['violet', 'blue', 'emerald', 'amber', 'rose']));
      expect(AppTheme.accents.values.toSet(), hasLength(5));
    });

    test('builds a dark Material 3 theme for every palette', () {
      for (final name in AppTheme.accents.keys) {
        final theme = AppTheme.forName(name);
        expect(theme.useMaterial3, isTrue);
        expect(theme.brightness, Brightness.dark);
        expect(theme.colorScheme.primary, AppTheme.accents[name]);
      }
    });

    test('falls back safely for an unknown theme name', () {
      final theme = AppTheme.forName('not-a-theme');
      expect(theme.colorScheme.primary, AppTheme.accents['violet']);
    });
  });
}
