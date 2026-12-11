import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrayerInfo {
  final String key;
  final String name;
  final String note;
  final DateTime time;
  final int offset;
  final bool alarmOn;

  PrayerInfo({
    required this.key,
    required this.name,
    required this.note,
    required this.time,
    required this.offset,
    required this.alarmOn,
  });
}

class PrayerService {
  static const keys = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

  static const names = {
    'fajr': 'الفجر',
    'sunrise': 'الشروق (الضحى)',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
  };

  static const notes = {
    'fajr': 'بداية اليوم المبارك',
    'sunrise': 'وقت إشراق الشمس',
    'dhuhr': 'صلاة المنتصف',
    'asr': 'الصلاة الوسطى',
    'maghrib': 'وقت الإفطار',
    'isha': 'صلاة الليل',
  };

  // طرق الحساب المتاحة
  static const methods = {
    'egyptian': 'الهيئة المصرية',
    'umm_al_qura': 'أم القرى',
    'muslim_world_league': 'رابطة العالم الإسلامي',
    'karachi': 'كراتشي',
    'north_america': 'أمريكا الشمالية',
    'dubai': 'دبي',
    'kuwait': 'الكويت',
    'qatar': 'قطر',
  };

  static CalculationParameters _params(String method, String madhab) {
    CalculationParameters p;
    switch (method) {
      case 'umm_al_qura':
        p = CalculationMethod.umm_al_qura.getParameters();
        break;
      case 'muslim_world_league':
        p = CalculationMethod.muslim_world_league.getParameters();
        break;
      case 'karachi':
        p = CalculationMethod.karachi.getParameters();
        break;
      case 'north_america':
        p = CalculationMethod.north_america.getParameters();
        break;
      case 'dubai':
        p = CalculationMethod.dubai.getParameters();
        break;
      case 'kuwait':
        p = CalculationMethod.kuwait.getParameters();
        break;
      case 'qatar':
        p = CalculationMethod.qatar.getParameters();
        break;
      default:
        p = CalculationMethod.egyptian.getParameters();
    }
    p.madhab = madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
    return p;
  }

  static Future<String> getMethod() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getString('method') ?? 'egyptian';
  }

  static Future<String> getMadhab() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getString('madhab') ?? 'shafi';
  }

  static Future<int> getOffset(String key) async {
    final sp = await SharedPreferences.getInstance();
    return sp.getInt('offset_$key') ?? 0;
  }

  static Future<void> setOffset(String key, int value) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('offset_$key', value);
  }

  static Future<bool> getAlarm(String key) async {
    final sp = await SharedPreferences.getInstance();
    // الشروق مطفأ افتراضيًا
    return sp.getBool('alarm_$key') ?? (key != 'sunrise');
  }

  static Future<void> setAlarm(String key, bool value) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('alarm_$key', value);
  }

  /// يرجع مواقيت يوم محدد مع تعديل الدقائق
  static Future<List<PrayerInfo>> getDay(
      double lat, double lng, DateTime date) async {
    final method = await getMethod();
    final madhab = await getMadhab();
    final coords = Coordinates(lat, lng);
    final comps = DateComponents(date.year, date.month, date.day);
    final times = PrayerTimes(coords, comps, _params(method, madhab));

    final base = {
      'fajr': times.fajr,
      'sunrise': times.sunrise,
      'dhuhr': times.dhuhr,
      'asr': times.asr,
      'maghrib': times.maghrib,
      'isha': times.isha,
    };

    final list = <PrayerInfo>[];
    for (final k in keys) {
      final off = await getOffset(k);
      final alarm = await getAlarm(k);
      list.add(PrayerInfo(
        key: k,
        name: names[k]!,
        note: notes[k]!,
        time: base[k]!.toLocal().add(Duration(minutes: off)),
        offset: off,
        alarmOn: alarm,
      ));
    }
    return list;
  }

  /// الصلاة القادمة (أو فجر الغد إن انتهت صلوات اليوم)
  static Future<PrayerInfo> next(double lat, double lng) async {
    final now = DateTime.now();
    final today = await getDay(lat, lng, now);
    for (final p in today) {
      if (p.key != 'sunrise' && p.time.isAfter(now)) return p;
    }
    final tomorrow = await getDay(lat, lng, now.add(const Duration(days: 1)));
    return tomorrow.first;
  }
}
