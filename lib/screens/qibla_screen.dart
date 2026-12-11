import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../theme.dart';
import '../services/location_service.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  static const _kaabaLat = 21.4225;
  static const _kaabaLng = 39.8262;

  AppLocation? _loc;
  double _bearing = 0;
  double _km = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final loc = await LocationService.get();
    _loc = loc;
    _bearing = _calcBearing(loc.lat, loc.lng);
    _km = _calcDistance(loc.lat, loc.lng);
    if (mounted) setState(() => _loading = false);
  }

  double _rad(double d) => d * math.pi / 180;

  double _calcBearing(double lat, double lng) {
    final p1 = _rad(lat);
    final p2 = _rad(_kaabaLat);
    final dl = _rad(_kaabaLng - lng);
    final y = math.sin(dl) * math.cos(p2);
    final x = math.cos(p1) * math.sin(p2) -
        math.sin(p1) * math.cos(p2) * math.cos(dl);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  double _calcDistance(double lat, double lng) {
    const r = 6371.0;
    final dLat = _rad(_kaabaLat - lat);
    final dLng = _rad(_kaabaLng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(_kaabaLat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  String _dirName(double b) {
    const names = [
      'شمال',
      'شمال شرق',
      'شرق',
      'جنوب شرق',
      'جنوب',
      'جنوب غرب',
      'غرب',
      'شمال غرب',
    ];
    return names[((b + 22.5) % 360 ~/ 45)];
  }

  String _km2str(double km) {
    final s = km.round().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _header(),
        const SizedBox(height: 16),
        _infoCard(),
        const SizedBox(height: 20),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(60),
            child: Center(child: CircularProgressIndicator()),
          )
        else
                    StreamBuilder<CompassEvent>(
            stream: FlutterCompass.events,
            builder: (context, snap) {
              final h = snap.data?.heading;
              final hasSensor = h != null;
              final heading = hasSensor ? (h + 360) % 360 : 0.0;
              return _compass(heading, hasSensor);
            },
          ),
        const SizedBox(height: 20),
        _tipCard(),
        const SizedBox(height: 12),
        _bottomInfo(),
      ],
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('اتجاه القبلة',
                  style:
                      TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text('تحديد اتجاه الكعبة المشرفة • بوصلة رقمية',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ],
          ),
        ),
        IconButton.filled(
          onPressed: _loading ? null : _load,
          style: IconButton.styleFrom(backgroundColor: AppColors.greenLight),
          icon: const Icon(Icons.refresh, color: AppColors.green),
        ),
      ],
    );
  }

  Widget _infoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE9F2E9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: AppColors.green, size: 18),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'الموقع الحالي: ${_loc?.name ?? '...'}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  'أنت على بعد ${_km2str(_km)} كم من مكة المكرمة',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('زاوية القبلة:',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textMuted)),
                  Text('${_bearing.round()}°',
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold)),
                  Text(_dirName(_bearing),
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _compass(double heading, bool hasSensor) {
    final diff = ((_bearing - heading + 540) % 360) - 180;
    final aligned = hasSensor && diff.abs() < 3;

    return Column(
      children: [
        Icon(Icons.arrow_drop_down,
            size: 44, color: aligned ? AppColors.green : AppColors.gold),
        SizedBox(
          width: 290,
          height: 290,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // القرص الدوّار
              Transform.rotate(
                angle: -heading * math.pi / 180,
                child: SizedBox(
                  width: 290,
                  height: 290,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                              color: aligned
                                  ? AppColors.green
                                  : AppColors.gold,
                              width: 4),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x22000000),
                                blurRadius: 16,
                                offset: Offset(0, 6)),
                          ],
                        ),
                      ),
                      const Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text('شمال',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.gold)),
                          )),
                      const Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: EdgeInsets.only(right: 10),
                            child: Text('شرق',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.gold)),
                          )),
                      const Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text('جنوب',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.green)),
                          )),
                      const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.only(left: 10),
                            child: Text('غرب',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.green)),
                          )),
                      // علامة الكعبة على القرص
                      Transform.rotate(
                        angle: _bearing * math.pi / 180,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 34),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: Colors.black,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.mosque,
                                  color: Color(0xFFFFD66B), size: 22),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // الدائرة الوسطى
              Container(
                width: 170,
                height: 170,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFF1F7F1),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${_bearing.round()}°',
                        style: const TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                            color: AppColors.greenDark)),
                    const Text('اتجاه الكعبة المشرفة',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        !hasSensor
                            ? 'لا يوجد حساس بوصلة'
                            : aligned
                                ? 'أنت في اتجاه القبلة ✓'
                                : 'أدر الهاتف حتى تصل الكعبة للسهم',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 11,
                            color: aligned
                                ? AppColors.green
                                : AppColors.textMuted,
                            fontWeight: aligned
                                ? FontWeight.bold
                                : FontWeight.normal),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tipCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.goldLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0DDA8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: AppColors.gold, size: 18),
              SizedBox(width: 6),
              Text('نصيحة للمعايرة:',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: AppColors.gold)),
            ],
          ),
          SizedBox(height: 6),
          Text(
              'ضع الهاتف بشكل مسطح وحرّكه على شكل رقم (8) لضبط دقة البوصلة. وابتعد عن الأجسام المغناطيسية.',
              style: TextStyle(fontSize: 13, height: 1.5)),
        ],
      ),
    );
  }

  Widget _bottomInfo() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text('المدينة: ${_loc?.name ?? ''}',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          Text('الانحراف: ${_bearing.toStringAsFixed(1)}°',
              style: const TextStyle(fontSize: 12)),
          Text('القبلة: ${_dirName(_bearing)}',
              style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
