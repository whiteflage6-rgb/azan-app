import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocation {
  final double lat;
  final double lng;
  final String name;
  final bool live;

  AppLocation({
    required this.lat,
    required this.lng,
    required this.name,
    required this.live,
  });
}

class LocationService {
  // القاهرة، مصر (الموقع الافتراضي)
  static const _defaultLat = 30.0444;
  static const _defaultLng = 31.2357;
  static const _defaultName = 'القاهرة، مصر';

  /// يحاول تحديد الموقع الحالي، وإلا يرجع آخر موقع محفوظ أو القاهرة
  static Future<AppLocation> get() async {
    final sp = await SharedPreferences.getInstance();

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return _saved(sp);

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return _saved(sp);
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );

      await sp.setDouble('loc_lat', pos.latitude);
      await sp.setDouble('loc_lng', pos.longitude);

      final name = _nearestCity(pos.latitude, pos.longitude) ??
          sp.getString('loc_name') ??
          'موقعك الحالي';
      await sp.setString('loc_name', name);

      return AppLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        name: name,
        live: true,
      );
    } catch (_) {
      return _saved(sp);
    }
  }

  static AppLocation _saved(SharedPreferences sp) {
    final lat = sp.getDouble('loc_lat');
    final lng = sp.getDouble('loc_lng');
    if (lat != null && lng != null) {
      return AppLocation(
        lat: lat,
        lng: lng,
        name: sp.getString('loc_name') ?? 'آخر موقع محفوظ',
        live: false,
      );
    }
    return AppLocation(
      lat: _defaultLat,
      lng: _defaultLng,
      name: _defaultName,
      live: false,
    );
  }

  // أقرب مدينة من قائمة مدن شائعة (إن كانت ضمن 60 كم)
  static const _cities = [
    ['القاهرة، مصر', 30.0444, 31.2357],
    ['الإسكندرية، مصر', 31.2001, 29.9187],
    ['الجيزة، مصر', 30.0131, 31.2089],
    ['المنصورة، مصر', 31.0409, 31.3785],
    ['طنطا، مصر', 30.7865, 31.0004],
    ['أسيوط، مصر', 27.1809, 31.1837],
    ['الأقصر، مصر', 25.6872, 32.6396],
    ['أسوان، مصر', 24.0889, 32.8998],
    ['بورسعيد، مصر', 31.2653, 32.3019],
    ['السويس، مصر', 29.9668, 32.5498],
    ['مكة المكرمة، السعودية', 21.3891, 39.8579],
    ['المدينة المنورة، السعودية', 24.5247, 39.5692],
    ['الرياض، السعودية', 24.7136, 46.6753],
    ['جدة، السعودية', 21.4858, 39.1925],
    ['الدمام، السعودية', 26.4207, 50.0888],
    ['دبي، الإمارات', 25.2048, 55.2708],
    ['أبوظبي، الإمارات', 24.4539, 54.3773],
    ['الكويت، الكويت', 29.3759, 47.9774],
    ['الدوحة، قطر', 25.2854, 51.5310],
    ['المنامة، البحرين', 26.2285, 50.5860],
    ['مسقط، عُمان', 23.5880, 58.3829],
    ['عمّان، الأردن', 31.9454, 35.9284],
    ['بيروت، لبنان', 33.8938, 35.5018],
    ['دمشق، سوريا', 33.5138, 36.2765],
    ['بغداد، العراق', 33.3152, 44.3661],
    ['الخرطوم، السودان', 15.5007, 32.5599],
    ['طرابلس، ليبيا', 32.8872, 13.1913],
    ['تونس، تونس', 36.8065, 10.1815],
    ['الجزائر، الجزائر', 36.7538, 3.0588],
    ['الرباط، المغرب', 34.0209, -6.8416],
    ['الدار البيضاء، المغرب', 33.5731, -7.5898],
    ['إسطنبول، تركيا', 41.0082, 28.9784],
    ['لندن، بريطانيا', 51.5072, -0.1276],
  ];

  static String? _nearestCity(double lat, double lng) {
    String? best;
    double bestDist = 60000; // 60 كم بالأمتار
    for (final c in _cities) {
      final d = Geolocator.distanceBetween(
          lat, lng, c[1] as double, c[2] as double);
      if (d < bestDist) {
        bestDist = d;
        best = c[0] as String;
      }
    }
    return best;
  }
}
