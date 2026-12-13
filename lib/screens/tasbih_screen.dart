import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import '../theme.dart';

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  static const _adhkar = [
    'سبحان الله',
    'الحمد لله',
    'الله أكبر',
    'لا إله إلا الله',
    'أستغفر الله',
    'اللهم صل على محمد',
  ];

  int _selected = 0;
  int _count = 0;
  int _goal = 33;
  int _round = 1;
  int _todayTotal = 0;
  int _todayRounds = 0;
  bool _vibrate = true;
  bool _sound = true;
  SharedPreferences? _sp;
  final AudioPlayer _player = AudioPlayer();
  static const _vibChannel = MethodChannel('azan/vibrate');
  
  String get _today {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final sp = await SharedPreferences.getInstance();
    _sp = sp;
    // تصفير إحصائيات اليوم عند تغير التاريخ
    if (sp.getString('tasbih_date') != _today) {
      await sp.setString('tasbih_date', _today);
      await sp.setInt('tasbih_total', 0);
      await sp.setInt('tasbih_rounds', 0);
    }
    setState(() {
      _selected = sp.getInt('tasbih_selected') ?? 0;
      _goal = sp.getInt('tasbih_goal') ?? 33;
      _vibrate = sp.getBool('tasbih_vibrate') ?? true;
      _sound = sp.getBool('tasbih_sound') ?? true;
      _todayTotal = sp.getInt('tasbih_total') ?? 0;
      _todayRounds = sp.getInt('tasbih_rounds') ?? 0;
      _count = sp.getInt('tasbih_count_$_selected') ?? 0;
      _round = sp.getInt('tasbih_round_$_selected') ?? 1;
    });
  }

  Future<void> _save() async {
    final sp = _sp;
    if (sp == null) return;
    await sp.setInt('tasbih_selected', _selected);
    await sp.setInt('tasbih_goal', _goal);
    await sp.setBool('tasbih_vibrate', _vibrate);
    await sp.setBool('tasbih_sound', _sound);
    await sp.setInt('tasbih_total', _todayTotal);
    await sp.setInt('tasbih_rounds', _todayRounds);
    await sp.setInt('tasbih_count_$_selected', _count);
    await sp.setInt('tasbih_round_$_selected', _round);
  }

        void _tap() {
    bool roundDone = false;
    setState(() {
      _count++;
      _todayTotal++;
      if (_count >= _goal) {
        _count = 0;
        _round++;
        _todayRounds++;
        roundDone = true;
      }
    });
    if (_vibrate) {
      _buzz(roundDone ? 300 : 40);
    }
    if (_sound) {
      _playClick();
    }
    _save();
  }

  Future<void> _buzz(int ms) async {
    try {
      await _vibChannel.invokeMethod('vibrate', ms);
    } catch (_) {
      HapticFeedback.vibrate();
    }
  }

  Future<void> _playClick() async {
    try {
      await _player.stop();
      await _player.play(AssetSource('click.mp3'));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ الصوت: $e')),
      );
    }
  }
  
    void _selectDhikr(int i) {
    setState(() {
      _selected = i;
      _count = _sp?.getInt('tasbih_count_$i') ?? 0;
      _round = _sp?.getInt('tasbih_round_$i') ?? 1;
    });
    _save();
  }

  void _reset() {
    setState(() {
      _count = 0;
      _round = 1;
    });
    _save();
  }
  
  Future<void> _pickGoal() async {
    final options = [33, 99, 100, 500, 1000];
    final v = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('تحديد الهدف',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final o in options)
              ListTile(
                title: Text('$o', textAlign: TextAlign.center),
                selected: o == _goal,
                onTap: () => Navigator.pop(context, o),
              ),
          ],
        ),
      ),
    );
    if (v != null) {
      setState(() {
        _goal = v;
        _count = 0;
      });
      _save();
    }
  }

  void _toggleFeedback() {
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('اهتزاز / صوت'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('الاهتزاز'),
                value: _vibrate,
                onChanged: (v) {
                  setState(() => _vibrate = v);
                  setD(() {});
                  _save();
                },
              ),
              SwitchListTile(
                title: const Text('الصوت'),
                value: _sound,
                onChanged: (v) {
                  setState(() => _sound = v);
                  setD(() {});
                  _save();
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('تم')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _goal == 0 ? 0.0 : _count / _goal;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('السبحة الإلكترونية',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('تسبيح وذكر • عداد رقمي',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 18),
        const Text('اختر الذكر:',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _adhkar.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final sel = i == _selected;
              return ChoiceChip(
                label: Text(_adhkar[i]),
                selected: sel,
                showCheckmark: true,
                selectedColor: AppColors.green,
                backgroundColor: AppColors.greenLight,
                labelStyle: TextStyle(
                    color: sel ? Colors.white : AppColors.text),
                checkmarkColor: Colors.white,
                onSelected: (_) => _selectDhikr(i),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: GestureDetector(
            onTap: _tap,
            child: SizedBox(
              width: 280,
              height: 280,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    height: 280,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 12,
                      backgroundColor: AppColors.greenLight,
                      color: AppColors.gold,
                    ),
                  ),
                  Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border:
                          Border.all(color: AppColors.green, width: 2),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 16,
                            offset: Offset(0, 6)),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_adhkar[_selected],
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: AppColors.greenDark)),
                        Text('$_count',
                            style: const TextStyle(
                                fontSize: 72,
                                fontWeight: FontWeight.bold,
                                color: AppColors.gold)),
                        Text('الهدف: $_goal / الدورة: $_round',
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.text)),
                        const SizedBox(height: 4),
                        const Text('اضغط للتسبيح',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: _action(Icons.gps_fixed, 'تحديد الهدف', _pickGoal)),
            const SizedBox(width: 8),
            Expanded(
                child: _action(Icons.vibration, 'اهتزاز / صوت', _toggleFeedback)),
            const SizedBox(width: 8),
            Expanded(
                child: _action(Icons.refresh, 'إعادة ضبط', _reset,
                    color: AppColors.goldLight)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('إحصائيات اليوم',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('إجمالي التسبيحات: ',
                        style: const TextStyle(color: AppColors.textMuted)),
                    Text('$_todayTotal',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.greenDark,
                            fontSize: 18)),
                    const Spacer(),
                    const Text('المكتمل: ',
                        style: TextStyle(color: AppColors.textMuted)),
                    Text('$_todayRounds دورات',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.greenDark)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap,
      {Color color = AppColors.greenLight}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.greenDark),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
