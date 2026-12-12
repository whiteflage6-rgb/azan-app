import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';

import '../theme.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_service.dart';
import 'settings_screen.dart';

/// تنسيق الوقت بنظام 12 ساعة (ص / م)
String fmtTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '${h.toString().padLeft(2, '0')}:$m ${t.hour < 12 ? 'ص' : 'م'}';
}

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  AppLocation? _loc;
  List<PrayerInfo> _day = [];
  PrayerInfo? _next;
  bool _loading = true;
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load(first: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _next == null || _busy) return;
      if (!_next!.time.isAfter(DateTime.now())) {
        _recalc(schedule: false);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

    Future<void> _load({bool first = false}) async {
    setState(() => _loading = true);
    try {
      if (first) await NotificationService.requestPermissions();
      _loc = await LocationService.get();
      await _recalc(schedule: true);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _recalc({required bool schedule}) async {
    final loc = _loc;
    if (loc == null) return;
    _busy = true;
    try {
      final day =
          await PrayerService.getDay(loc.lat, loc.lng, DateTime.now());
      final next = await PrayerService.next(loc.lat, loc.lng);
      if (mounted) {
        setState(() {
          _day = day;
          _next = next;
        });
      }
      if (schedule) {
        await NotificationService.scheduleAll(loc.lat, loc.lng);
      }
    } catch (_) {
    } finally {
      _busy = false;
    }
  }
  Future<void> _adjust(PrayerInfo p, int delta) async {
    await PrayerService.setOffset(p.key, p.offset + delta);
    await _recalc(schedule: true);
  }

  Future<void> _toggle(PrayerInfo p) async {
    await PrayerService.setAlarm(p.key, !p.alarmOn);
    await _recalc(schedule: true);
  }

  String _hijri() {
    HijriCalendar.setLocal('ar');
    final h = HijriCalendar.now();
    return '${h.hDay} ${h.longMonthName} ${h.hYear} هـ';
  }

  String _countdown() {
    final d = _next!.time.difference(DateTime.now());
    if (d.isNegative) return '00:00:00';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _header(),
          const SizedBox(height: 16),
          if (_loading && _next == null)
            const Padding(
              padding: EdgeInsets.all(60),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            if (_next != null) _nextCard(),
            const SizedBox(height: 20),
            const Text('مواقيت الصلاة وتعديل الدقائق',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('يمكنك إضافة أو إنقاص دقائق لكل صلاة',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 12),
            for (final p in _day) _prayerRow(p),
          ],
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('أوقات الصلاة الشامل',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.greenDark)),
              const SizedBox(height: 4),
              Text(
                '${_hijri()} • ${_loc?.name ?? ''}',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ).then((_) => _load()),
          icon: const Icon(Icons.settings, color: AppColors.green),
        ),
        IconButton.filled(
          onPressed: _loading ? null : () => _load(),
          style: IconButton.styleFrom(backgroundColor: AppColors.green),
          icon: const Icon(Icons.refresh, color: Colors.white),
        ),
      ],
    );
  }

  Widget _nextCard() {
    final n = _next!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.green, AppColors.greenDark],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('الصلاة القادمة',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
              const Spacer(),
              const Icon(Icons.location_on, color: Colors.white70, size: 16),
              const SizedBox(width: 4),
              Text(
                '${_loc?.name ?? ''}${_loc?.live == true ? ' (متزامن)' : ''}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(n.name,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold)),
              const Spacer(),
              Text(fmtTime(n.time),
                  style: const TextStyle(
                      color: Color(0xFFFFD66B),
                      fontSize: 34,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          Text('متبقي ${_countdown()}',
              style: const TextStyle(color: Colors.white70, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _prayerRow(PrayerInfo p) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              IconButton(
                onPressed: () => _toggle(p),
                icon: Icon(
                  p.alarmOn
                      ? Icons.notifications_active
                      : Icons.notifications_off,
                  color: p.alarmOn ? AppColors.green : Colors.grey,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    Text(p.note,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              ),
              Text(fmtTime(p.time),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              _smallBtn(Icons.remove, () => _adjust(p, -1)),
              SizedBox(
                width: 34,
                child: Text('${p.offset} د',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textMuted)),
              ),
              _smallBtn(Icons.add, () => _adjust(p, 1)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _smallBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 30,
        height: 30,
        decoration: const BoxDecoration(
          color: AppColors.greenLight,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: AppColors.greenDark),
      ),
    );
  }
}
