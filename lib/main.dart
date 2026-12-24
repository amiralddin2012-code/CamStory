import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/storage/app_storage.dart';
import 'app/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStorage.initialize();
  final preferences = await SharedPreferences.getInstance();
  AppTheme.themeName.value = preferences.getString('settings.theme') ?? 'violet';
  runApp(const ProviderScope(child: CamStoryApp()));
}
