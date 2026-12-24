import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _timerKey = 'camera_countdown_seconds';
  int _countdownSeconds = 3;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _countdownSeconds = preferences.getInt(_timerKey) ?? 3;
      _loading = false;
    });
  }

  Future<void> _saveCountdown(int? value) async {
    if (value == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_timerKey, value);
    if (mounted) setState(() => _countdownSeconds = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D12),
      appBar: AppBar(title: const Text('Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'CAPTURE',
                  style: TextStyle(
                    color: Color(0xFF9B80FF),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Photo countdown',
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Choose the delay used by the timer button.',
                  style: TextStyle(color: Colors.white60),
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Off')),
                    ButtonSegment(value: 3, label: Text('3 sec')),
                    ButtonSegment(value: 5, label: Text('5 sec')),
                    ButtonSegment(value: 10, label: Text('10 sec')),
                  ],
                  selected: {_countdownSeconds},
                  onSelectionChanged: (values) =>
                      _saveCountdown(values.first),
                ),
                const SizedBox(height: 28),
                const Text(
                  'STORAGE',
                  style: TextStyle(
                    color: Color(0xFF9B80FF),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.folder_outlined),
                  title: Text('CamStory private media library'),
                  subtitle: Text(
                    'Captures are stored inside the app. They are not yet copied to the public system gallery.',
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'ABOUT',
                  style: TextStyle(
                    color: Color(0xFF9B80FF),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('CamStory Pro foundation'),
                  subtitle: Text('Camera, local media library and preferences'),
                ),
              ],
            ),
    );
  }
}
