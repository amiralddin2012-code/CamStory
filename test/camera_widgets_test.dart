import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:camstory/app/theme/app_theme.dart';
import 'package:camstory/presentation/camera/widgets/countdown_overlay.dart';
import 'package:camstory/presentation/camera/widgets/recording_indicator.dart';
import 'package:camstory/presentation/camera/widgets/resolution_selector.dart';

void main() {
  group('CamStory theme', () {
    test('dark theme uses the configured colors', () {
      expect(AppTheme.dark.brightness, Brightness.dark);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppTheme.bgPrimary);
      expect(AppTheme.dark.colorScheme.primary, AppTheme.accent);
    });
  });

  group('Camera widgets', () {
    testWidgets('countdown displays the current value', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: CountdownOverlay(value: 3)),
      );

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('recording indicator formats elapsed time', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RecordingIndicator(duration: Duration(minutes: 2, seconds: 9)),
        ),
      );

      expect(find.text('02:09'), findsOneWidget);
    });

    testWidgets('resolution selector reports the selected preset',
        (tester) async {
      ResolutionPreset? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResolutionSelector(
              current: ResolutionPreset.high,
              onChanged: (value) => selected = value,
            ),
          ),
        ),
      );

      await tester.tap(find.text('720p'));
      expect(selected, ResolutionPreset.medium);
    });
  });
}
