import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _grid = true;
  bool _haptics = true;
  bool _saveOriginal = false;
  String _language = 'العربية';
  String _theme = 'violet';
  String _photoQuality = 'الأعلى المتاح';
  String _videoQuality = '1080p';
  int _timer = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _grid = prefs.getBool('settings.grid') ?? true;
      _haptics = prefs.getBool('settings.haptics') ?? true;
      _saveOriginal = prefs.getBool('settings.saveOriginal') ?? false;
      _language = prefs.getString('settings.language') ?? 'العربية';
      _theme = prefs.getString('settings.theme') ?? 'violet';
      AppTheme.themeName.value = _theme;
      _photoQuality = prefs.getString('settings.photoQuality') ?? 'الأعلى المتاح';
      _videoQuality = prefs.getString('settings.videoQuality') ?? '1080p';
      _timer = prefs.getInt('settings.timer') ?? 0;
      _loading = false;
    });
  }

  Future<void> _save(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is String) await prefs.setString(key, value);
    if (value is int) await prefs.setInt(key, value);
  }

  Future<void> _open(String value) async {
    final uri = Uri.parse(value);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح الرابط على هذا الجهاز')),
      );
    }
  }

  Widget _section(String title, IconData icon, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
              children: [
                _section('الكاميرا والتصوير', Icons.camera_alt_outlined, [
                  SwitchListTile(
                    value: _grid,
                    title: const Text('خطوط الشبكة'),
                    subtitle: const Text('مساعدة على ضبط التكوين داخل المعاينة'),
                    onChanged: (v) { setState(() => _grid = v); _save('settings.grid', v); },
                  ),
                  ListTile(
                    title: const Text('المؤقت التنازلي'),
                    trailing: DropdownButton<int>(
                      value: _timer,
                      items: const [0, 3, 5, 10].map((v) => DropdownMenuItem(value: v, child: Text(v == 0 ? 'إيقاف' : '$v ثوانٍ'))).toList(),
                      onChanged: (v) { if (v != null) { setState(() => _timer = v); _save('settings.timer', v); } },
                    ),
                  ),
                  SwitchListTile(
                    value: _haptics,
                    title: const Text('الاهتزاز عند الالتقاط'),
                    onChanged: (v) { setState(() => _haptics = v); _save('settings.haptics', v); },
                  ),
                ]),
                _section('الصور والفيديو', Icons.video_settings_outlined, [
                  ListTile(
                    title: const Text('جودة الصور'),
                    subtitle: const Text('تُستخدم أعلى دقة تدعمها الكاميرا'),
                    trailing: DropdownButton<String>(
                      value: _photoQuality,
                      items: const ['الأعلى المتاح', 'عالية', 'متوسطة'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) { if (v != null) { setState(() => _photoQuality = v); _save('settings.photoQuality', v); } },
                    ),
                  ),
                  ListTile(
                    title: const Text('جودة الفيديو'),
                    trailing: DropdownButton<String>(
                      value: _videoQuality,
                      items: const ['720p', '1080p', '1440p', 'Max'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) { if (v != null) { setState(() => _videoQuality = v); _save('settings.videoQuality', v); } },
                    ),
                  ),
                  SwitchListTile(
                    value: _saveOriginal,
                    title: const Text('الاحتفاظ بنسخة أصلية من الصور'),
                    subtitle: const Text('بالإضافة إلى النسخة المعالجة بالمؤثرات'),
                    onChanged: (v) { setState(() => _saveOriginal = v); _save('settings.saveOriginal', v); },
                  ),
                ]),
                _section('اللغة والمظهر', Icons.translate, [
                  ListTile(
                    title: const Text('لون واجهة التطبيق'),
                    subtitle: const Text('اختر لون الهوية الرئيسي'),
                    trailing: DropdownButton<String>(
                      value: _theme,
                      items: const [
                        DropdownMenuItem(value: 'violet', child: Text('بنفسجي')),
                        DropdownMenuItem(value: 'blue', child: Text('أزرق')),
                        DropdownMenuItem(value: 'emerald', child: Text('زمردي')),
                        DropdownMenuItem(value: 'amber', child: Text('ذهبي')),
                        DropdownMenuItem(value: 'rose', child: Text('وردي')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _theme = v);
                          AppTheme.themeName.value = v;
                          _save('settings.theme', v);
                        }
                      },
                    ),
                  ),
                  ListTile(
                    title: const Text('لغة التطبيق'),
                    trailing: DropdownButton<String>(
                      value: _language,
                      items: const ['العربية', 'English'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) { if (v != null) { setState(() => _language = v); _save('settings.language', v); } },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text('اختيار اللغة يُحفظ حالياً؛ تعريب جميع الشاشات سيُستكمل ضمن مرحلة الترجمة.', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  ),
                ]),
                _section('التواصل والدعم', Icons.favorite_border, [
                  ListTile(
                    leading: const Icon(Icons.feedback_outlined),
                    title: const Text('الملاحظات والاقتراحات'),
                    subtitle: const Text('أرسل رأيك أو بلّغ عن مشكلة'),
                    onTap: () => _open('mailto:pointtech91@gmail.com?subject=CamStory%20Feedback'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.coffee_outlined),
                    title: const Text('ادعمنا - اشترِ لي قهوة'),
                    onTap: () => _open('https://www.buymeacoffee.com/'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.thumb_up_alt_outlined),
                    title: const Text('أعجبك التطبيق؟'),
                    subtitle: const Text('قيّم CamStory على Google Play عند توفر صفحة النشر'),
                    onTap: () => _open('https://play.google.com/store/apps/details?id=app.camstory.camera'),
                  ),
                ]),
                _section('حول التطبيق', Icons.info_outline, [
                  const ListTile(
                    title: Text('CamStory Pro'),
                    subtitle: Text('كاميرا إبداعية للصور والفيديو والقوالب والمؤثرات.'),
                  ),
                  const ListTile(
                    title: Text('إصدار التطبيق'),
                    subtitle: Text('1.0.0 • Android 9+ • iOS 13+'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.code),
                    title: const Text('المستودع والمصدر'),
                    onTap: () => _open('https://github.com/amiralddin2012-code/CamStory'),
                  ),
                ]),
              ],
            ),
    );
  }
}
