import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer_service.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  static const _regularChannel = 'azan_regular_v2';
  static const _fajrChannel = 'azan_fajr_v2';
  static const _reminderChannel = 'reminders_v2';

  static const _daysAhead = 14;
  /// يحدد المنطقة الزمنية من فرق التوقيت الحالي للهاتف
  static void _setLocalZone() {
    final offset = DateTime.now().timeZoneOffset;
    final preferred = const [
      'Africa/Cairo',
      'Asia/Riyadh',
      'Asia/Dubai',
      'Asia/Kuwait',
      'Asia/Qatar',
      'Asia/Baghdad',
      'Asia/Amman',
      'Asia/Beirut',
      'Africa/Tripoli',
      'Africa/Khartoum',
      'Africa/Algiers',
      'Africa/Tunis',
      'Africa/Casablanca',
      'Europe/Istanbul',
      'Europe/London',
      'Europe/Berlin',
    ];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final name in preferred) {
      final loc = tz.getLocation(name);
      if (loc.timeZone(now).offset == offset.inMilliseconds) {
        tz.setLocalLocation(loc);
        return;
      }
    }
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  }
  static Future<void> init() async {
        tzdata.initializeTimeZones();
    _setLocalZone();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(const AndroidNotificationChannel(
      _regularChannel,
      'الأذان',
      description: 'أذان الظهر والعصر والمغرب والعشاء',
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('azan1'),
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));

    await android?.createNotificationChannel(const AndroidNotificationChannel(
      _fajrChannel,
      'أذان الفجر',
      description: 'أذان الفجر',
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('azan2'),
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));

    await android?.createNotificationChannel(const AndroidNotificationChannel(
      _reminderChannel,
      'المنبهات الدينية',
      description: 'أذكار وقيام الليل',
      importance: Importance.high,
      playSound: true,
    ));
  }

  /// يطلب أذونات الإشعارات والتنبيه الدقيق
    static Future<void> requestPermissions() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    try {
      await android?.requestNotificationsPermission();
    } catch (_) {}
    try {
      final can = await android?.canScheduleExactNotifications() ?? false;
      if (!can) await android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  static NotificationDetails _prayerDetails(String key) {
    final isFajr = key == 'fajr';
    return NotificationDetails(
      android: AndroidNotificationDetails(
        isFajr ? _fajrChannel : _regularChannel,
        isFajr ? 'أذان الفجر' : 'الأذان',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
            isFajr ? 'azan2' : 'azan1'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  /// يجدول أذان الأيام القادمة. يُستدعى كلما فُتح التطبيق أو تغيّرت الإعدادات.
    static Future<void> scheduleAll(double lat, double lng) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setDouble('last_lat', lat);
    await sp.setDouble('last_lng', lng);

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    bool exact = false;
    try {
      exact = await android?.canScheduleExactNotifications() ?? false;
    } catch (_) {}
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    for (int i = 0; i < 150; i++) {
      await _plugin.cancel(i);
    }

    final now = DateTime.now();
    for (int d = 0; d < _daysAhead; d++) {
      final date = now.add(Duration(days: d));
      final day = await PrayerService.getDay(lat, lng, date);

      for (int i = 0; i < day.length; i++) {
        final p = day[i];
        if (!p.alarmOn) continue;
        if (!p.time.isAfter(now)) continue;

        final body = p.key == 'sunrise'
            ? 'حان وقت الشروق'
            : 'حان الآن موعد أذان ${p.name}';

        try {
          await _plugin.zonedSchedule(
            d * 10 + i,
            p.name,
            body,
            tz.TZDateTime.from(p.time, tz.local),
            _prayerDetails(p.key),
            androidScheduleMode: mode,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } catch (_) {}
      }
    }
  }
  /// يجدول من آخر موقع محفوظ (للاستخدام عند تغيير الإعدادات)
  static Future<void> rescheduleFromSaved() async {
    final sp = await SharedPreferences.getInstance();
    final lat = sp.getDouble('last_lat');
    final lng = sp.getDouble('last_lng');
    if (lat != null && lng != null) {
      await scheduleAll(lat, lng);
    }
  }

  // ---------- المنبهات الدينية (يومية) ----------

  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required int hour,
    required int minute,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, hour, minute);
    if (!when.isAfter(now)) {
      when = when.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id,
      title,
      'تذكير يومي',
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _reminderChannel,
          'المنبهات الدينية',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancelReminder(int id) => _plugin.cancel(id);
    /// إشعار تجريبي لسماع صوت الأذان
    static Future<String> showTest(bool fajr) async {
    try {
      await _plugin.show(
        9000 + (fajr ? 1 : 0),
        fajr ? 'اختبار أذان الفجر' : 'اختبار الأذان',
        'هذا إشعار تجريبي',
        _prayerDetails(fajr ? 'fajr' : 'dhuhr'),
      );
      return 'ok';
    } catch (e) {
      return e.toString();
    }
  }
    /// اختبار جدولة: أذان بعد 30 ثانية
  static Future<String> scheduleTest() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final exact = await android?.canScheduleExactNotifications() ?? false;
      await _plugin.zonedSchedule(
        9100,
        'اختبار مجدول',
        'ظهر هذا الإشعار بعد 30 ثانية',
        tz.TZDateTime.now(tz.local).add(const Duration(seconds: 30)),
        _prayerDetails('dhuhr'),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      return exact ? 'مجدول بدقة' : 'مجدول بدون إذن الدقة (قد يتأخر)';
    } catch (e) {
      return 'خطأ: $e';
    }
  }
}
