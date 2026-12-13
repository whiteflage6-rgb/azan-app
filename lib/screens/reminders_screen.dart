import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../services/notification_service.dart';
import 'settings_screen.dart';

class Reminder {
  final int id;
  String title;
  int hour;
  int minute;
  bool enabled;

  Reminder({
    required this.id,
    required this.title,
    required this.hour,
    required this.minute,
    this.enabled = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
      };

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        id: j['id'],
        title: j['title'],
        hour: j['hour'],
        minute: j['minute'],
        enabled: j['enabled'] ?? false,
      );

  String get timeText =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  static const _prefKey = 'reminders_list';
  static const _nextIdKey = 'reminders_next_id';

  List<Reminder> _items = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_prefKey);
    if (raw == null) {
      // المنبهات المقترحة (معرفاتها من 1000)
      _items = [
        Reminder(id: 1000, title: 'أذكار الصباح', hour: 6, minute: 0),
        Reminder(id: 1001, title: 'أذكار المساء', hour: 17, minute: 0),
        Reminder(id: 1002, title: 'قراءة سورة الملك', hour: 21, minute: 0),
        Reminder(id: 1003, title: 'قيام الليل', hour: 3, minute: 0),
        Reminder(id: 1004, title: 'الاستغفار والتهجد', hour: 4, minute: 30),
      ];
      await sp.setInt(_nextIdKey, 1005);
      await _save();
    } else {
      final list = jsonDecode(raw) as List;
      _items = list
          .map((e) => Reminder.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
        _prefKey, jsonEncode(_items.map((e) => e.toJson()).toList()));
  }

  Future<void> _toggle(Reminder r, bool value) async {
    setState(() => r.enabled = value);
    await _save();
    try {
      if (value) {
        await NotificationService.requestPermissions();
        await NotificationService.scheduleReminder(
          id: r.id,
          title: r.title,
          hour: r.hour,
          minute: r.minute,
        );
      } else {
        await NotificationService.cancelReminder(r.id);
      }
    } catch (_) {}
  }
    Future<void> _delete(Reminder r) async {
    setState(() => _items.removeWhere((e) => e.id == r.id));
    try {
      await NotificationService.cancelReminder(r.id);
    } catch (_) {}
    await _save();
  }

  Future<void> _add() async {
    final controller = TextEditingController();
    TimeOfDay time = const TimeOfDay(hour: 8, minute: 0);

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('إضافة منبه'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'اسم المنبه',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final t = await showTimePicker(
                      context: ctx, initialTime: time);
                  if (t != null) setD(() => time = t);
                },
                icon: const Icon(Icons.access_time),
                label: Text(
                    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('إضافة')),
          ],
        ),
      ),
    );

    if (ok != true || controller.text.trim().isEmpty) return;

    final sp = await SharedPreferences.getInstance();
    final id = sp.getInt(_nextIdKey) ?? 2000;
    await sp.setInt(_nextIdKey, id + 1);

    final r = Reminder(
      id: id,
      title: controller.text.trim(),
      hour: time.hour,
      minute: time.minute,
      enabled: true,
    );
    setState(() => _items.add(r));
    await _save();
    try {
      await NotificationService.requestPermissions();
      await NotificationService.scheduleReminder(
        id: r.id,
        title: r.title,
        hour: r.hour,
        minute: r.minute,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('المنبهات والأذكار المقترحة',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ElevatedButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('إضافة منبه'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.goldLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFF0DDA8)),
          ),
          child: const Text(
            'منبهات مقترحة غير مفعلة افتراضياً. يمكنك تفعيل ما تحب أو إضافة منبهات مخصصة لوردك اليومي.',
            style: TextStyle(fontSize: 13, height: 1.5),
          ),
        ),
        const SizedBox(height: 14),
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          for (final r in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F4F4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.notifications,
                            color: AppColors.gold),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.title,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold)),
                            Text('${r.timeText} • يومي',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      Switch(
                        value: r.enabled,
                        onChanged: (v) => _toggle(r, v),
                      ),
                      IconButton(
                        onPressed: () => _delete(r),
                        icon: const Icon(Icons.delete_outline,
                            color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
