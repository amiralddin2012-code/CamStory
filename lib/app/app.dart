import 'package:flutter/material.dart';

import '../presentation/camera/camera_screen.dart';
import 'theme/app_theme.dart';

class CamStoryApp extends StatelessWidget {
  const CamStoryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppTheme.themeName,
      builder: (context, themeName, _) => MaterialApp(
        title: 'CamStory',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.forName(themeName),
        themeMode: ThemeMode.dark,
        home: const CameraScreen(),
      ),
    );
  }
}
