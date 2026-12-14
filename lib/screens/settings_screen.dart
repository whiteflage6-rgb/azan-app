import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../services/notification_service.dart';
import '../services/prayer_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _method = 'egyptian';
  String _madhab = 'shafi';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _method = await PrayerService.getMethod();
    _madhab = await PrayerService.getMadhab();
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _setMethod(String v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('method', v);
    setState(() => _method = v);
    await NotificationService.rescheduleFromSaved();
  }

  Future<void> _setMadhab(String v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('madhab', v);
    setState(() => _madhab = v);
    await NotificationService.rescheduleFromSaved();
  }

    Future<void> _testAdhan(bool fajr) async {
    await NotificationService.requestPermissions();
    final r = await NotificationService.testAdhanScreen(fajr);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(r == 'ok' ? 'تم تشغيل الأذان' : 'خطأ: $r'),
        duration: const Duration(seconds: 8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('طريقة حساب المواقيت',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Card(
                  child: RadioGroup<String>(
                    groupValue: _method,
                    onChanged: (v) => _setMethod(v!),
                    child: Column(
                      children: [
                        for (final e in PrayerService.methods.entries)
                          RadioListTile<String>(
                            value: e.key,
                            title: Text(e.value),
                            activeColor: AppColors.green,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('المذهب (وقت العصر)',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Card(
                  child: RadioGroup<String>(
                    groupValue: _madhab,
                    onChanged: (v) => _setMadhab(v!),
                    child: const Column(
                      children: [
                        RadioListTile<String>(
                          value: 'shafi',
                          title: Text('الجمهور (شافعي / مالكي / حنبلي)'),
                          activeColor: AppColors.green,
                        ),
                        RadioListTile<String>(
                          value: 'hanafi',
                          title: Text('حنفي'),
                          activeColor: AppColors.green,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('اختبار صوت الأذان',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _testAdhan(false),
                        icon: const Icon(Icons.volume_up),
                        label: const Text('الأذان العادي'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _testAdhan(true),
                        icon: const Icon(Icons.wb_twilight),
                        label: const Text('أذان الفجر'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () async {
                    final r = await NotificationService.scheduleTest();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$r، أغلق التطبيق وانتظر'),
                        duration: const Duration(seconds: 8),
                      ),
                    );
                  },
                  icon: const Icon(Icons.timer),
                  label: const Text('اختبار أذان بعد 30 ثانية'),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.goldLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF0DDA8)),
                  ),
                  child: const Text(
                    'لضمان عمل الأذان والتطبيق مغلق: اسمح بالإشعارات والتنبيهات الدقيقة، واستثنِ التطبيق من توفير البطارية من إعدادات الهاتف.',
                    style: TextStyle(fontSize: 13, height: 1.5),
                  ),
                ),
              ],
            ),
    );
  }
}
