import 'dart:async';
import 'dart:io';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SakinaPrayerProfile {
  final double lat, lon;
  final String method;
  final bool hanafi;
  final String label;
  const _SakinaPrayerProfile(this.lat, this.lon, this.method, this.hanafi, [this.label = 'موقعي الحالي']);

  static Future<_SakinaPrayerProfile?> load() async {
    final p = await SharedPreferences.getInstance();
    final lat = p.getDouble('sakina_prayer_lat');
    final lon = p.getDouble('sakina_prayer_lon');
    if (lat == null || lon == null) return null;
    return _SakinaPrayerProfile(lat, lon,
        p.getString('sakina_prayer_method') ?? 'mwl',
        p.getBool('sakina_prayer_hanafi') ?? false,
        p.getString('sakina_prayer_label') ?? 'موقعي الحالي');
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('sakina_prayer_lat', lat);
    await p.setDouble('sakina_prayer_lon', lon);
    await p.setDouble('lat', lat);
    await p.setDouble('lon', lon);
    await p.setString('city', label);
    await p.setString('sakina_prayer_method', method);
    await p.setBool('sakina_prayer_hanafi', hanafi);
    await p.setString('sakina_prayer_label', label);
  }

  _SakinaPrayerProfile copy({String? method, bool? hanafi}) =>
      _SakinaPrayerProfile(lat, lon, method ?? this.method, hanafi ?? this.hanafi, label);
}

class _SakinaPrayerTimes {
  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha;
  const _SakinaPrayerTimes(this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha);
  List<MapEntry<String, DateTime>> get all => [
    MapEntry('الفجر', fajr), MapEntry('الشروق', sunrise), MapEntry('الظهر', dhuhr),
    MapEntry('العصر', asr), MapEntry('المغرب', maghrib), MapEntry('العشاء', isha),
  ];
}

class _SakinaPrayerCalc {
  static CalculationParameters _params(_SakinaPrayerProfile p) {
    final v = switch (p.method) {
      'umm' => CalculationMethodParameters.ummAlQura(),
      'egypt' => CalculationMethodParameters.egyptian(),
      'karachi' => CalculationMethodParameters.karachi(),
      'gulf' => CalculationMethodParameters.gulfRegion(),
      'singapore' => CalculationMethodParameters.singapore(),
      'northAmerica' => CalculationMethodParameters.northAmerica(),
      'turkiye' => CalculationMethodParameters.turkiye(),
      'indonesia' => CalculationMethodParameters.indonesian(),
      'france' => CalculationMethodParameters.france(),
      'dubai' => CalculationMethodParameters.dubai(),
      'algeria' => CalculationMethodParameters.algerian(),
      'qatar' => CalculationMethodParameters.qatar(),
      'kuwait' => CalculationMethodParameters.kuwait(),
      'morocco' => CalculationMethodParameters.morocco(),
      'tunisia' => CalculationMethodParameters.tunisia(),
      'russia' => CalculationMethodParameters.russia(),
      _ => CalculationMethodParameters.muslimWorldLeague(),
    };
    final c = Coordinates(p.lat, p.lon);
    v.madhab = p.hanafi ? Madhab.hanafi : Madhab.shafi;
    v.highLatitudeRule = HighLatitudeRule.recommended(c);
    return v;
  }

  static _SakinaPrayerTimes forDate(_SakinaPrayerProfile p, DateTime date) {
    final c = Coordinates(p.lat, p.lon);
    final t = PrayerTimes(
      coordinates: c,
      date: DateTime(date.year, date.month, date.day),
      calculationParameters: _params(p),
      precision: false,
    );
    // adhan_dart returns UTC DateTime values; toLocal() applies the phone timezone.
    return _SakinaPrayerTimes(t.fajr.toLocal(), t.sunrise.toLocal(), t.dhuhr.toLocal(),
        t.asr.toLocal(), t.maghrib.toLocal(), t.isha.toLocal());
  }

  static MapEntry<String, DateTime> next(_SakinaPrayerProfile p, DateTime now) {
    for (final e in forDate(p, now).all.where((e) => e.key != 'الشروق')) {
      if (!e.value.isBefore(now)) return e;
    }
    return MapEntry('الفجر', forDate(p, now.add(const Duration(days: 1))).fajr);
  }

  static String fmt(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
  }

  static String left(DateTime t, DateTime now) {
    final d = t.difference(now);
    if (d.inHours == 0) return 'باقي ${d.inMinutes} دقيقة';
    return 'باقي ${d.inHours} ساعة و${d.inMinutes.remainder(60)} دقيقة';
  }
}



/// Schedules full offline adhan playback using Android's native AlarmManager
/// and a foreground media-playback service. The Dart layer refreshes a rolling
/// 30-day window whenever the app opens or prayer settings/location change.
class PrayerAdhanScheduler {
  static const MethodChannel _channel = MethodChannel('com.abdulaziz.sakinah/adhan');
  static const String enabledKey = 'sakina_adhan_enabled';
  static const Map<String, String> prayerLabels = {
    'fajr': 'الفجر',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
  };

  static Future<File> audioFile() async {
    final root = await getApplicationSupportDirectory();
    return File(root.path + '/audio/adhan.ogg');
  }

  static Future<bool> hasOfflineAudio() async {
    final file = await audioFile();
    return await file.exists() && await file.length() > 1024;
  }

  static Future<bool> canScheduleExactAlarms() async {
    return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ?? false;
  }

  static Future<void> cancel() async {
    await _channel.invokeMethod<void>('cancelAdhan');
  }

  static Future<int> scheduleNow() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(enabledKey) ?? false)) {
      await cancel();
      return 0;
    }

    final profile = await _SakinaPrayerProfile.load();
    if (profile == null) {
      throw Exception('حدد موقعك أولاً من صفحة مواقيت الصلاة.');
    }
    final file = await audioFile();
    if (!await file.exists() || await file.length() <= 1024) {
      throw Exception('نزّل ملف الأذان أولاً من صفحة «الأذان الكامل».');
    }
    if (!await canScheduleExactAlarms()) {
      throw Exception('اسمح لسكينة بإذن «المنبهات والتذكيرات» حتى يعمل الأذان في وقته.');
    }

    final now = DateTime.now();
    final alarms = <Map<String, Object>>[];
    for (var offset = 0; offset < 30; offset++) {
      final date = DateTime(now.year, now.month, now.day + offset);
      final times = _SakinaPrayerCalc.forDate(profile, date);
      final entries = <MapEntry<String, DateTime>>[
        MapEntry('fajr', times.fajr),
        MapEntry('dhuhr', times.dhuhr),
        MapEntry('asr', times.asr),
        MapEntry('maghrib', times.maghrib),
        MapEntry('isha', times.isha),
      ];
      for (var index = 0; index < entries.length; index++) {
        final entry = entries[index];
        if (!(prefs.getBool('sakina_adhan_' + entry.key) ?? true)) continue;
        final prayerTime = entry.value;
        if (!prayerTime.isAfter(now.add(const Duration(seconds: 20)))) continue;
        final id = date.year * 100000 + date.month * 1000 + date.day * 10 + index;
        alarms.add({
          'id': id,
          'label': prayerLabels[entry.key]!,
          'atMillis': prayerTime.millisecondsSinceEpoch,
          'year': prayerTime.year,
          'month': prayerTime.month,
          'day': prayerTime.day,
          'hour': prayerTime.hour,
          'minute': prayerTime.minute,
        });
      }
    }

    final scheduled = await _channel.invokeMethod<int>('scheduleAdhan', {
      'audioPath': file.path,
      'alarms': alarms,
    });
    return scheduled ?? alarms.length;
  }

  /// Called after first frame so MethodChannel plugins/native handlers are ready.
  /// Refreshes the rolling schedule only when the user previously enabled it.
  static Future<void> refreshIfEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(enabledKey) ?? false)) return;
      if (!await canScheduleExactAlarms()) return;
      await scheduleNow();
    } catch (_) {
      // Settings page reports actionable permission, profile, or audio errors.
    }
  }
}

class PrayerAdhanSettingsPage extends StatefulWidget {
  const PrayerAdhanSettingsPage({super.key});

  @override
  State<PrayerAdhanSettingsPage> createState() => _PrayerAdhanSettingsPageState();
}

class _PrayerAdhanSettingsPageState extends State<PrayerAdhanSettingsPage>
    with WidgetsBindingObserver {
  bool _enabled = false;
  bool _audioReady = false;
  bool _exactAllowed = false;
  bool _busy = false;
  String _status = 'نزّل ملف الأذان مرة واحدة، ثم فعّل التنبيهات.';
  final Map<String, bool> _prayerEnabled = {
    for (final key in PrayerAdhanScheduler.prayerLabels.keys) key: true,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(refreshSchedule: true);
    }
  }

  Future<void> _load({bool refreshSchedule = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final audioReady = await PrayerAdhanScheduler.hasOfflineAudio();
    var exactAllowed = false;
    try {
      exactAllowed = await PrayerAdhanScheduler.canScheduleExactAlarms();
    } catch (_) {
      // Native scheduling is Android-only; keep the settings page usable elsewhere.
    }
    if (!mounted) return;
    setState(() {
      _enabled = prefs.getBool(PrayerAdhanScheduler.enabledKey) ?? false;
      _audioReady = audioReady;
      _exactAllowed = exactAllowed;
      for (final key in _prayerEnabled.keys) {
        _prayerEnabled[key] = prefs.getBool('sakina_adhan_' + key) ?? true;
      }
    });
    if (refreshSchedule && _enabled && _audioReady && _exactAllowed) {
      await _schedule();
    }
  }

  Future<void> _setEnabled(bool value) async {
    if (value && !await PrayerAdhanScheduler.hasOfflineAudio()) {
      setState(() {
        _audioReady = false;
        _status = 'نزّل الأذان أولاً من «المزيد» ثم «الأذان الكامل».';
      });
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PrayerAdhanScheduler.enabledKey, value);
    if (!mounted) return;
    setState(() {
      _enabled = value;
      _status = value ? 'جارٍ تجهيز أوقات الأذان...' : 'تم إيقاف الأذان التلقائي.';
    });
    if (value) {
      await _schedule(requestPermissions: true);
    } else {
      try {
        await PrayerAdhanScheduler.cancel();
      } catch (error) {
        if (mounted) setState(() => _status = 'تعذر إلغاء الجدولة: $error');
      }
    }
  }

  Future<void> _setPrayer(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sakina_adhan_' + key, value);
    if (!mounted) return;
    setState(() => _prayerEnabled[key] = value);
    if (_enabled) await _schedule();
  }

  Future<void> _requestExactPermission() async {
    try {
      await PrayerAdhanScheduler._channel.invokeMethod<void>('requestExactAlarmPermission');
      if (mounted) {
        setState(() => _status =
            'افتح إذن «المنبهات والتذكيرات» لسكينة، ثم ارجع إلى هذه الصفحة.');
      }
    } catch (error) {
      if (mounted) setState(() => _status = 'تعذر فتح إعداد الإذن: $error');
    }
  }

  Future<void> _schedule({bool requestPermissions = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (requestPermissions) {
        await PrayerAdhanScheduler._channel.invokeMethod<bool>(
          'requestNotificationPermission',
        );
      }
      final exact = await PrayerAdhanScheduler.canScheduleExactAlarms();
      if (!exact) {
        if (requestPermissions) await _requestExactPermission();
        if (mounted) {
          setState(() {
            _exactAllowed = false;
            _status = 'يلزم إذن «المنبهات والتذكيرات» لضمان تشغيل الأذان في وقته.';
          });
        }
        return;
      }
      final count = await PrayerAdhanScheduler.scheduleNow();
      if (mounted) {
        setState(() {
          _exactAllowed = true;
          _status = count == 0
              ? 'لا توجد صلوات مفعّلة في الفترة القادمة.'
              : 'تم ضبط $count موعداً للأذان خلال الثلاثين يوماً القادمة، دون الحاجة إلى الإنترنت.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _status = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تنبيهات الأذان')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.notifications_active_rounded, color: Color(0xFFD6B56D), size: 30),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'الأذان التلقائي دون إنترنت',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'يشغّل سكينة الأذان الكامل من الملف المحفوظ على الهاتف عند دخول وقت كل صلاة، حتى عندما يكون التطبيق مغلقاً.',
                    style: TextStyle(color: Colors.white70, height: 1.7),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تفعيل الأذان التلقائي'),
                    subtitle: Text(_audioReady ? 'ملف الأذان محفوظ على الجهاز' : 'يلزم تنزيل ملف الأذان أولاً'),
                    value: _enabled,
                    onChanged: _busy ? null : _setEnabled,
                  ),
                  if (!_audioReady)
                    const Text(
                      'افتح «المزيد» ← «الأذان الكامل» ونزّل التسجيل مرة واحدة.',
                      style: TextStyle(color: Color(0xFFD6B56D), height: 1.6),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('اختيار الصلوات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                ),
                for (final entry in PrayerAdhanScheduler.prayerLabels.entries)
                  SwitchListTile(
                    value: _prayerEnabled[entry.key] ?? true,
                    onChanged: _enabled && !_busy
                        ? (value) => _setPrayer(entry.key, value)
                        : null,
                    title: Text(entry.value),
                    secondary: const Icon(Icons.mosque_outlined, color: Color(0xFFD6B56D)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إذن أندرويد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(
                    _exactAllowed
                        ? 'إذن المنبهات الدقيقة مفعّل.'
                        : 'يحتاج التطبيق إلى إذن «المنبهات والتذكيرات» حتى يستطيع بدء الأذان في موعده أثناء وضع السكون.',
                    style: const TextStyle(color: Colors.white70, height: 1.6),
                  ),
                  if (!_exactAllowed) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _requestExactPermission,
                      icon: const Icon(Icons.alarm_on_rounded),
                      label: const Text('فتح إعداد إذن المنبهات'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'ملاحظة: بعض الهواتف قد تفرض قيوداً إضافية لتوفير البطارية. راجع إعدادات البطارية لسكينة عند ملاحظة تأخر الأذان.',
                    style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.6),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy || !_enabled ? null : () => _schedule(),
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync_rounded),
            label: const Text('تحديث جدول الأذان'),
          ),
          if (_status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(_status, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9BDDB5), height: 1.7)),
            ),
        ],
      ),
    );
  }
}

class GlobalPrayerPage extends StatefulWidget {
  const GlobalPrayerPage({super.key});
  @override State<GlobalPrayerPage> createState() => _GlobalPrayerPageState();
}

class _GlobalPrayerPageState extends State<GlobalPrayerPage> {
  _SakinaPrayerProfile? _profile;
  bool _busy = true;
  String? _error;
  Timer? _timer;

  static const methods = <String, String>{
    'mwl':'رابطة العالم الإسلامي', 'umm':'أم القرى – مكة',
    'egypt':'الهيئة المصرية العامة للمساحة', 'karachi':'جامعة العلوم الإسلامية – كراتشي',
    'gulf':'تقويم الخليج', 'singapore':'سنغافورة وماليزيا وإندونيسيا',
    'northAmerica':'ISNA – أمريكا الشمالية', 'turkiye':'تقويم تركيا',
    'indonesia':'وزارة الشؤون الدينية – إندونيسيا',
    'france':'اتحاد المنظمات الإسلامية – فرنسا', 'dubai':'تقويم دبي',
    'algeria':'وزارة الشؤون الدينية – الجزائر', 'qatar':'تقويم قطر',
    'kuwait':'تقويم الكويت', 'morocco':'وزارة الأوقاف – المغرب',
    'tunisia':'وزارة الشؤون الدينية – تونس', 'russia':'الإدارة الدينية لمسلمي روسيا',
  };

  @override void initState() {
    super.initState();
    _initialize();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) { if (mounted) setState(() {}); });
  }

  Future<void> _initialize() async {
    final saved = await _SakinaPrayerProfile.load();
    if (!mounted) return;
    if (saved != null) {
      setState(() { _profile = saved; _busy = false; });
    } else {
      await _locate();
    }
  }

  Future<void> _locate() async {
    setState(() { _busy = true; _error = null; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw Exception('فعّل خدمة الموقع GPS ثم أعد المحاولة.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) throw Exception('لم تسمح للتطبيق باستخدام الموقع.');
      if (permission == LocationPermission.deniedForever) throw Exception('إذن الموقع مرفوض نهائياً. افتح إعدادات التطبيق واسمح بالموقع.');
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
      );
      final old = await _SakinaPrayerProfile.load();
      final profile = _SakinaPrayerProfile(pos.latitude, pos.longitude, old?.method ?? 'mwl', old?.hanafi ?? false, 'موقعي الحالي');
      await profile.save();
      await PrayerAdhanScheduler.refreshIfEnabled();
      if (mounted) setState(() { _profile = profile; _busy = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString().replaceFirst('Exception: ', ''); _busy = false; });
    }
  }

  Future<void> _manualLocation() async {
    final latController = TextEditingController(text: _profile?.lat.toString() ?? '');
    final lonController = TextEditingController(text: _profile?.lon.toString() ?? '');
    final labelController = TextEditingController(text: _profile?.label == 'موقعي الحالي' ? '' : (_profile?.label ?? ''));
    String? validationError;
    try {
      final value = await showDialog<Map<String, Object>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
          title: const Text('تحديد الموقع يدوياً'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: labelController, textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'اسم المدينة أو المكان (اختياري)')),
            const SizedBox(height: 8),
            TextField(controller: latController, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'خط العرض Latitude')),
            const SizedBox(height: 8),
            TextField(controller: lonController, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'خط الطول Longitude')),
            if (validationError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(validationError!, style: const TextStyle(color: Colors.redAccent))),
            const SizedBox(height: 5),
            const Text('اكتب إحداثيات المكان المطلوب. استخدم أرقاماً عشرية، ويمكنك نسخها من الخرائط.',
              style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.5)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(onPressed: () {
              final lat = double.tryParse(latController.text.trim());
              final lon = double.tryParse(lonController.text.trim());
              if (lat == null || lon == null || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
                setDialogState(() => validationError = 'تحقق من الإحداثيات: خط العرض بين -90 و90 وخط الطول بين -180 و180.');
                return;
              }
              Navigator.pop(dialogContext, <String, Object>{
                'lat': lat, 'lon': lon,
                'label': labelController.text.trim().isEmpty ? 'موقع يدوي' : labelController.text.trim(),
              });
            }, child: const Text('حفظ الموقع')),
          ],
        )),
      );
      if (value == null) return;
      final old = _profile;
      final profile = _SakinaPrayerProfile(
        value['lat'] as double,
        value['lon'] as double,
        old?.method ?? 'mwl',
        old?.hanafi ?? false,
        value['label'] as String,
      );
      await profile.save();
      await PrayerAdhanScheduler.refreshIfEnabled();
      if (mounted) setState(() { _profile = profile; _error = null; });
    } finally {
      latController.dispose();
      lonController.dispose();
      labelController.dispose();
    }
  }

  Future<void> _save(_SakinaPrayerProfile p) async {
    await p.save();
    await PrayerAdhanScheduler.refreshIfEnabled();
    if (mounted) setState(() => _profile = p);
  }

  @override void dispose() { _timer?.cancel(); super.dispose(); }

  @override Widget build(BuildContext context) {
    if (_busy) return const Center(child: Padding(
      padding: EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(), SizedBox(height: 14), Text('يتم تحديد موقعك وتجهيز المواقيت...', textAlign: TextAlign.center),
      ]),
    ));
    final p = _profile;
    if (p == null) return Center(child: Padding(
      padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.location_searching_rounded, size: 52, color: Color(0xFF62D394)),
        const SizedBox(height: 12),
        const Text('نحتاج إلى موقعك لحساب مواقيت الصلاة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19), textAlign: TextAlign.center),
        const SizedBox(height: 8), Text(_error ?? 'يُستخدم الموقع لحساب المواقيت على جهازك.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: _locate, icon: const Icon(Icons.my_location), label: const Text('تحديد موقعي تلقائياً')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _manualLocation, icon: const Icon(Icons.edit_location_alt_outlined), label: const Text('إدخال الإحداثيات يدوياً')),
      ]),
    ));

    final now = DateTime.now();
    final today = _SakinaPrayerCalc.forDate(p, now);
    final next = _SakinaPrayerCalc.next(p, now);
    return ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, 28 + MediaQuery.of(context).padding.bottom), children: [
      Row(children: [
        const Expanded(child: Text('مواقيت الصلاة', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: Color(0xFF62D394)))),
        IconButton(onPressed: _locate, tooltip: 'تحديث الموقع تلقائياً', icon: const Icon(Icons.my_location_rounded)),
        IconButton(onPressed: _manualLocation, tooltip: 'إدخال موقع يدوياً', icon: const Icon(Icons.edit_location_alt_outlined)),
      ]),
      Text('${p.label} · ${p.lat.toStringAsFixed(3)}, ${p.lon.toStringAsFixed(3)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF0C3928), Color(0xFF10251B)]),
        borderRadius: BorderRadius.circular(21), border: Border.all(color: const Color(0xFFD6B56D).withValues(alpha: .4))),
        child: Row(children: [
          const Icon(Icons.mosque_rounded, size: 34, color: Color(0xFFD6B56D)), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('الصلاة القادمة', style: TextStyle(color: Colors.white70, fontSize: 12)),
            Text(next.key, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            Text(_SakinaPrayerCalc.left(next.value, now), style: const TextStyle(color: Color(0xFF9BDDB5))),
          ])),
          Text(_SakinaPrayerCalc.fmt(next.value), style: const TextStyle(color: Color(0xFFD6B56D), fontSize: 19, fontWeight: FontWeight.w900)),
        ]),
      ),
      const SizedBox(height: 18), const Text('مواقيت اليوم', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      for (final e in today.all) Card(child: ListTile(
        leading: CircleAvatar(backgroundColor: const Color(0xFF102817), child: Icon(e.key == 'الشروق' ? Icons.wb_sunny_outlined : Icons.access_time,
          color: e.key == 'الشروق' ? const Color(0xFFD6B56D) : const Color(0xFF62D394))),
        title: Text(e.key), trailing: Text(_SakinaPrayerCalc.fmt(e.value), style: const TextStyle(color: Color(0xFF62D394), fontWeight: FontWeight.w900, fontSize: 17)),
      )),
      const SizedBox(height: 14), const Text('طريقة الحساب', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
      const SizedBox(height: 7), DropdownButtonFormField<String>(
        value: p.method, isExpanded: true, dropdownColor: const Color(0xFF101512), decoration: const InputDecoration(border: OutlineInputBorder()),
        items: [for (final e in methods.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: (v) { if (v != null) _save(p.copy(method: v)); },
      ),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('طريقة العصر الحنفية'),
        subtitle: const Text('إيقافها يحسب العصر وفق الشافعي والمالكي والحنبلي'), value: p.hanafi,
        onChanged: (v) => _save(p.copy(hanafi: v))),
      const Text('الحساب فلكي ومحلي ولا يحتاج إلى الإنترنت بعد تحديد الموقع. تعرض النتائج وفق المنطقة الزمنية المضبوطة في الهاتف؛ تأكد من مطابقتها لموقعك، وقارن المواقيت بتقويم المسجد أو الجهة الرسمية في بلدك.',
        style: TextStyle(color: Colors.white60, height: 1.7, fontSize: 12)),
    ]);
  }
}

class GlobalPrayerCountdownCard extends StatefulWidget {
  const GlobalPrayerCountdownCard({super.key});
  @override State<GlobalPrayerCountdownCard> createState() => _GlobalPrayerCountdownCardState();
}

class _GlobalPrayerCountdownCardState extends State<GlobalPrayerCountdownCard> {
  _SakinaPrayerProfile? _profile;
  Timer? _timer;
  @override void initState() {
    super.initState(); _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) { if (mounted) setState(() {}); });
  }
  Future<void> _load() async {
    var p = await _SakinaPrayerProfile.load();
    // Ask for location permission on the first home-screen visit, so the
    // prayer card can populate automatically without a manual city entry.
    if (p == null) {
      try {
        if (await Geolocator.isLocationServiceEnabled()) {
          var permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
            final position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
            );
            p = _SakinaPrayerProfile(position.latitude, position.longitude, 'mwl', false);
            await p.save();
            await PrayerAdhanScheduler.refreshIfEnabled();
          }
        }
      } catch (_) {
        // The prayer page offers a clear retry action if location is unavailable.
      }
    }
    if (mounted) setState(() => _profile = p);
  }
  @override void dispose() { _timer?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final p = _profile; final now = DateTime.now();
    return InkWell(borderRadius: BorderRadius.circular(22),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GlobalPrayerPage())),
      child: Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF0C3928), Color(0xFF10251B)]),
        borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFD6B56D).withValues(alpha: .35))),
        child: p == null ? const Row(children: [
          Icon(Icons.my_location_rounded, color: Color(0xFFD6B56D), size: 30), SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('مواقيت الصلاة العالمية', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            Text('اضغط لتحديد موقعك وحساب المواقيت تلقائياً', style: TextStyle(color: Colors.white70, fontSize: 11)),
          ])), Icon(Icons.chevron_left, color: Colors.white70),
        ]) : Builder(builder: (context) {
          final next = _SakinaPrayerCalc.next(p, now);
          return Row(children: [
            const Icon(Icons.mosque_rounded, color: Color(0xFFD6B56D), size: 32), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('الصلاة القادمة', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text(next.key, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
              Text(_SakinaPrayerCalc.left(next.value, now), style: const TextStyle(color: Color(0xFF9BDDB5), fontSize: 12)),
            ])), Text(_SakinaPrayerCalc.fmt(next.value), style: const TextStyle(color: Color(0xFFD6B56D), fontSize: 18, fontWeight: FontWeight.w900)),
          ]);
        })),
    );
  }
}
