import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../services/location_service.dart';
import '../services/prayer_service.dart';
import 'prayer_screen.dart' show fmtTime;
import 'settings_screen.dart';

class _FastDay {
  final String label;
  final DateTime imsak;
  final DateTime fajr;
  final DateTime maghrib;
  _FastDay(this.label, this.imsak, this.fajr, this.maghrib);
}

class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  static const _weekdays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  // الإمساك قبل الفجر بعشر دقائق
  static const _imsakGap = 10;

  List<_FastDay> _days = [];
  bool _loading = true;
  bool _monThu = false;
  bool _white = false;
  bool _ashura = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _hijriDate(DateTime d) {
    HijriCalendar.setLocal('ar');
    final h = HijriCalendar.fromDate(d);
    return '${h.hDay} ${h.longMonthName}';
  }

  String _hijriFull(DateTime d) {
    HijriCalendar.setLocal('ar');
    final h = HijriCalendar.fromDate(d);
    return '${h.hDay} ${h.longMonthName} ${h.hYear} هـ';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final sp = await SharedPreferences.getInstance();
    _monThu = sp.getBool('fast_mon_thu') ?? false;
    _white = sp.getBool('fast_white') ?? false;
    _ashura = sp.getBool('fast_ashura') ?? false;

    final loc = await LocationService.get();
    final now = DateTime.now();
    final list = <_FastDay>[];

    for (int i = 0; i < 31; i++) {
      final date = now.add(Duration(days: i));
      final day = await PrayerService.getDay(loc.lat, loc.lng, date);
      final fajr = day.firstWhere((p) => p.key == 'fajr').time;
      final maghrib = day.firstWhere((p) => p.key == 'maghrib').time;
      final imsak = fajr.subtract(const Duration(minutes: _imsakGap));
      final label =
          '${_weekdays[date.weekday - 1]} ${_hijriDate(date)}';
      list.add(_FastDay(label, imsak, fajr, maghrib));
    }

    _days = list;
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setBool(String key, bool v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(key, v);
  }

  String _remaining(_FastDay today) {
    final now = DateTime.now();
    if (now.isBefore(today.imsak)) {
      return _fmtDur(today.imsak.difference(now), 'باقي على الإمساك');
    }
    if (now.isBefore(today.maghrib)) {
      return _fmtDur(today.maghrib.difference(now), 'باقي على الإفطار');
    }
    if (_days.length > 1) {
      return _fmtDur(_days[1].imsak.difference(now), 'باقي على الإمساك');
    }
    return '';
  }

  String _fmtDur(Duration d, String prefix) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return '$prefix: $h ساعة و $m دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _header(now),
          const SizedBox(height: 16),
          if (_loading && _days.isEmpty)
            const Padding(
              padding: EdgeInsets.all(60),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            _todayCard(now),
            const SizedBox(height: 20),
            const Text('توصيات الصيام المستحبة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _recSwitch(
              icon: Icons.nightlight_round,
              title: 'صيام يومي الاثنين والخميس',
              sub: 'سُنّة نبوية مؤكدة تُرفع فيها الأعمال إلى الله',
              value: _monThu,
              onChanged: (v) {
                setState(() => _monThu = v);
                _setBool('fast_mon_thu', v);
              },
            ),
            _recCheck(
              icon: Icons.calendar_today,
              title: 'صيام الأيام البيض',
              sub: '13 و14 و15 من كل شهر هجري',
              value: _white,
              onChanged: (v) {
                setState(() => _white = v);
                _setBool('fast_white', v);
              },
            ),
            _recCheck(
              icon: Icons.star_border,
              title: 'صيام يوم عاشوراء وتاسوعاء',
              sub: 'تاسع وعاشر المحرم، يكفّر السنة الماضية',
              value: _ashura,
              onChanged: (v) {
                setState(() => _ashura = v);
                _setBool('fast_ashura', v);
              },
            ),
            const SizedBox(height: 20),
            Text('إمساكية شهر ${_monthName(now)}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _table(),
          ],
        ],
      ),
    );
  }

  String _monthName(DateTime d) {
    HijriCalendar.setLocal('ar');
    final h = HijriCalendar.fromDate(d);
    return '${h.longMonthName} ${h.hYear} هـ';
  }

  Widget _header(DateTime now) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('الصيام والإمساكية',
                  style:
                      TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(_hijriFull(now),
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textMuted)),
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
          onPressed: _loading ? null : _load,
          style: IconButton.styleFrom(backgroundColor: AppColors.greenLight),
          icon: const Icon(Icons.refresh, color: AppColors.green),
        ),
      ],
    );
  }

  Widget _todayCard(DateTime now) {
    if (_days.isEmpty) return const SizedBox();
    final t = _days.first;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.greenDark, AppColors.green, AppColors.gold],
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
        ),
      ),
      child: Column(
        children: [
          const Text('موعد الإمساك والإفطار اليوم',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _timeBlock(Icons.wb_twilight, 'الإمساك', fmtTime(t.imsak)),
              _timeBlock(Icons.nightlight_round, 'الإفطار',
                  fmtTime(t.maghrib)),
            ],
          ),
          const Divider(color: Colors.white24, height: 28),
          Text(_remaining(t),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('اليوم: ${_weekdays[now.weekday - 1]} • ${_hijriDate(now)}',
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _timeBlock(IconData icon, String label, String time) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFFFD66B), size: 22),
        const SizedBox(width: 6),
        Text('$label: ',
            style: const TextStyle(color: Colors.white, fontSize: 14)),
        Text(time,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _recIcon(IconData icon) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.greenLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: AppColors.green),
    );
  }

  Widget _recText(String title, String sub) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(sub,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textMuted, height: 1.4)),
        ],
      ),
    );
  }

  Widget _recSwitch({
    required IconData icon,
    required String title,
    required String sub,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _recIcon(icon),
              const SizedBox(width: 12),
              _recText(title, sub),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recCheck({
    required IconData icon,
    required String title,
    required String sub,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _recIcon(icon),
              const SizedBox(width: 12),
              _recText(title, sub),
              Checkbox(
                value: value,
                activeColor: AppColors.green,
                onChanged: (v) => onChanged(v ?? false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _table() {
    const head = TextStyle(
        fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.text);
    const cell = TextStyle(fontSize: 13);

    Widget row(String a, String b, String c, String d,
        {bool header = false, bool highlight = false}) {
      final style = header ? head : cell;
      return Container(
        color: header
            ? AppColors.greenLight
            : highlight
                ? AppColors.goldLight
                : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Expanded(flex: 4, child: Text(a, style: style)),
            Expanded(flex: 3, child: Text(b, style: style)),
            Expanded(flex: 3, child: Text(c, style: style)),
            Expanded(flex: 3, child: Text(d, style: style)),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          row('اليوم / التاريخ هجري', 'الإمساك', 'الفجر', 'المغرب (الإفطار)',
              header: true),
          for (int i = 0; i < _days.length; i++) ...[
            const Divider(height: 1, color: AppColors.border),
            row(
              _days[i].label,
              fmtTime(_days[i].imsak),
              fmtTime(_days[i].fajr),
              fmtTime(_days[i].maghrib),
              highlight: i == 0,
            ),
          ],
        ],
      ),
    );
  }
}
