import 'dart:math' as math;
import 'package:flutter/material.dart';

/// أسماء الشهور بترتيبها، والفهرس يبدأ من صفر.
const List<String> hijriMonths = <String>[
  'محرّم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوّال',
  'ذو القعدة',
  'ذو الحجة',
];

class HijriDate {
  final int year;
  final int month;
  final int day;

  const HijriDate({
    required this.year,
    required this.month,
    required this.day,
  });
}

/// يحوّل التاريخ الميلادي إلى هجري وفق التقويم الهجري الحسابي المدني.
/// قد يختلف التاريخ يوماً عن التقويم المعتمد على رؤية الهلال محلياً.
HijriDate toHijri(DateTime date) {
  final jd = _gregorianToJdn(date.year, date.month, date.day);
  var l = jd - 1948440 + 10632;
  final n = (l - 1) ~/ 10631;
  l = l - 10631 * n + 354;

  final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
      (l ~/ 5670) * ((43 * l) ~/ 15238);

  l = l -
      ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
      (j ~/ 16) * ((15238 * j) ~/ 43) +
      29;

  final month = (24 * l) ~/ 709;
  final day = l - (709 * month) ~/ 24;
  final year = 30 * n + j - 30;

  return HijriDate(year: year, month: month, day: day);
}

int _gregorianToJdn(int year, int month, int day) {
  final a = (14 - month) ~/ 12;
  final y = year + 4800 - a;
  final m = month + 12 * a - 3;
  return day +
      (153 * m + 2) ~/ 5 +
      365 * y +
      y ~/ 4 -
      y ~/ 100 +
      y ~/ 400 -
      32045;
}

int _hijriToJdn(int year, int month, int day) {
  final daysBeforeMonth = (59 * (month - 1) + 1) ~/ 2;
  return 1948440 +
      (year - 1) * 354 +
      (3 + 11 * year) ~/ 30 +
      daysBeforeMonth +
      day -
      1;
}

/// يحوّل تاريخاً هجرياً إلى تاريخ ميلادي وفق التقويم الحسابي المدني.
DateTime hijriToGregorian(int year, int month, int day) {
  final jdn = _hijriToJdn(year, month, day);
  var a = jdn + 32044;
  final b = (4 * a + 3) ~/ 146097;
  final c = a - (146097 * b) ~/ 4;
  final d = (4 * c + 3) ~/ 1461;
  final e = c - (1461 * d) ~/ 4;
  final m = (5 * e + 2) ~/ 153;

  final gregorianDay = e - (153 * m + 2) ~/ 5 + 1;
  final gregorianMonth = m + 3 - 12 * (m ~/ 10);
  final gregorianYear = 100 * b + d - 4800 + m ~/ 10;

  return DateTime(gregorianYear, gregorianMonth, gregorianDay);
}

int hijriMonthLength(int year, int month) {
  final nextYear = month == 12 ? year + 1 : year;
  final nextMonth = month == 12 ? 1 : month + 1;
  return _hijriToJdn(nextYear, nextMonth, 1) -
      _hijriToJdn(year, month, 1);
}

class HijriPage extends StatefulWidget {
  const HijriPage({super.key});

  @override
  State<HijriPage> createState() => _HijriPageState();
}

class _HijriPageState extends State<HijriPage> {
  late int _year;
  late int _month;
  late DateTime _selectedDate;

  static const Color _green = Color(0xFF087A3B);
  static const Color _gold = Color(0xFFD9AD45);

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    final today = toHijri(_selectedDate);
    _year = today.year;
    _month = today.month;
  }

  void _changeMonth(int amount) {
    final absoluteMonth = _year * 12 + _month - 1 + amount;
    final nextYear = absoluteMonth ~/ 12;
    final nextMonth = absoluteMonth % 12 + 1;
    setState(() {
      _year = nextYear;
      _month = nextMonth;
      _selectedDate = hijriToGregorian(_year, _month, 1);
    });
  }

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _gregorianLabel(DateTime date) =>
      date.year.toString() +
      '/' +
      date.month.toString().padLeft(2, '0') +
      '/' +
      date.day.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final firstDay = hijriToGregorian(_year, _month, 1);
    final daysInMonth = hijriMonthLength(_year, _month);
    final leadingCells = firstDay.weekday % 7;
    final cellCount = ((leadingCells + daysInMonth + 6) ~/ 7) * 7;
    final selectedHijri = toHijri(_selectedDate);
    final todayHijri = toHijri(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('التقويم الهجري'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _green.withValues(alpha: 0.15)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'الشهر السابق',
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            hijriMonths[_month - 1],
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: _green,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _year.toString() + ' هـ',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'الشهر التالي',
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: const [
                  'الأحد',
                  'الإثنين',
                  'الثلاثاء',
                  'الأربعاء',
                  'الخميس',
                  'الجمعة',
                  'السبت',
                ]
                    .map(
                      (name) => Expanded(
                        child: Center(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: 11,
                              color: _green,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: cellCount,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 5,
                  crossAxisSpacing: 5,
                  childAspectRatio: 0.95,
                ),
                itemBuilder: (context, index) {
                  final day = index - leadingCells + 1;
                  if (day < 1 || day > daysInMonth) {
                    return const SizedBox.shrink();
                  }

                  final date = hijriToGregorian(_year, _month, day);
                  final isToday = _sameDate(
                    date,
                    hijriToGregorian(
                      todayHijri.year,
                      todayHijri.month,
                      todayHijri.day,
                    ),
                  );
                  final isSelected = _sameDate(date, _selectedDate);

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _selectedDate = date),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? _green
                            : isToday
                                ? _gold.withValues(alpha: 0.18)
                                : Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isToday && !isSelected
                              ? _gold
                              : Theme.of(context).dividerColor.withValues(
                                    alpha: 0.25,
                                  ),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        day.toString(),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : null,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    const Text(
                      'التاريخ المحدد',
                      style: TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      selectedHijri.day.toString() +
                          ' ' +
                          hijriMonths[selectedHijri.month - 1] +
                          ' ' +
                          selectedHijri.year.toString() +
                          ' هـ',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'الميلادي: ' + _gregorianLabel(_selectedDate),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'حساب تقويمي تقريبي؛ قد يختلف عن التقويم المحلي المعتمد على رؤية الهلال بيوم.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
