import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'hijri_calendar.dart';

const Color _sg = Color(0xFF087A43);
const Color _sd = Color(0xFF061B12);
const Color _sy = Color(0xFFE2B84D);
const Color _sc = Color(0xFF101A14);

class SeasonalDevotionsPage extends StatefulWidget {
  const SeasonalDevotionsPage({super.key});
  @override
  State<SeasonalDevotionsPage> createState() => _SeasonalDevotionsPageState();
}

class _SeasonalDevotionsPageState extends State<SeasonalDevotionsPage> {
  late String _seasonId;
  String _filter = 'الكل';
  Map<String, bool> _completed = {};
  bool _loadingTasks = true;
  static const _filters = ['الكل', 'أذكار', 'أدعية', 'أعمال وتذكير'];

  @override
  void initState() {
    super.initState();
    final month = toHijri(DateTime.now()).month;
    _seasonId = month == 8 ? 'shaban' : month == 9 ? 'ramadan' : 'rajab';
    _loadTasks();
  }

  SeasonalMonth get _month => seasonalMonths.firstWhere((m) => m.id == _seasonId);
  String get _todayKey {
    final now = DateTime.now();
    return now.year.toString().padLeft(4, '0') + '-' +
        now.month.toString().padLeft(2, '0') + '-' +
        now.day.toString().padLeft(2, '0');
  }
  String _taskKey(String id) => 'seasonal_plan_' + _todayKey + '_' + _seasonId + '_' + id;

  Future<void> _loadTasks() async {
    setState(() => _loadingTasks = true);
    final prefs = await SharedPreferences.getInstance();
    final values = <String, bool>{};
    for (final task in _month.tasks) {
      values[task.id] = prefs.getBool(_taskKey(task.id)) ?? false;
    }
    if (!mounted) return;
    setState(() { _completed = values; _loadingTasks = false; });
  }

  Future<void> _selectMonth(String id) async {
    if (_seasonId == id) return;
    setState(() { _seasonId = id; _filter = 'الكل'; });
    await _loadTasks();
  }

  Future<void> _toggleTask(SeasonalTask task, bool value) async {
    setState(() => _completed[task.id] = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_taskKey(task.id), value);
  }

  Future<void> _copy(SeasonalEntry entry) async {
    await Clipboard.setData(ClipboardData(text: entry.text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ النص'), duration: Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _month.entries.where((entry) => _filter == 'الكل' || entry.kind == _filter).toList();
    final done = _completed.values.where((v) => v).length;
    final total = _month.tasks.length;
    final progress = total == 0 ? 0.0 : done / total;

    return Scaffold(
      appBar: AppBar(title: const Text('نفحات إيمانية'), centerTitle: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            _SeasonHero(month: _month),
            const SizedBox(height: 16),
            _MonthSelector(selectedId: _seasonId, onSelected: _selectMonth),
            const SizedBox(height: 14),
            _InfoNotice(text: _month.notice),
            const SizedBox(height: 17),
            const _SectionHeading(title: 'وردك اليومي',
              subtitle: 'قائمة مرنة تساعدك على الاستمرار، وليست إلزاماً شرعياً.'),
            Card(
              color: _sc,
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.check_circle_outline, color: _sy),
                    const SizedBox(width: 9),
                    Expanded(child: Text(done.toString() + ' من ' + total.toString() + ' أعمال مكتملة اليوم',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                    Text((progress * 100).round().toString() + '%',
                      style: const TextStyle(color: _sy, fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(value: progress, minHeight: 7,
                      backgroundColor: const Color(0xFF26352B),
                      valueColor: const AlwaysStoppedAnimation(_sg)),
                  ),
                  const SizedBox(height: 8),
                  if (_loadingTasks)
                    const Center(child: CircularProgressIndicator())
                  else
                    for (final task in _month.tasks)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _completed[task.id] ?? false,
                        onChanged: (v) => _toggleTask(task, v ?? false),
                        activeColor: _sg,
                        checkColor: Colors.white,
                        title: Text(task.title, style: const TextStyle(color: Colors.white)),
                        subtitle: task.hint.isEmpty ? null : Text(task.hint,
                          style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      ),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            _SectionHeading(title: 'الأذكار والأدعية والأعمال',
              subtitle: entries.length.toString() + ' مادة مختارة لهذا الباب'),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final filter in _filters)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 7),
                    child: ChoiceChip(
                      label: Text(filter), selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                      selectedColor: _sg, backgroundColor: _sc,
                      side: BorderSide(color: _filter == filter ? _sy : const Color(0xFF293A30)),
                      labelStyle: TextStyle(color: _filter == filter ? Colors.white : Colors.white70,
                        fontWeight: FontWeight.w700),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            for (final entry in entries)
              _SeasonalEntryCard(entry: entry, onCopy: () => _copy(entry)),
            const SizedBox(height: 14),
            Card(
              color: const Color(0xFF171A12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: _sy.withValues(alpha: .35))),
              child: const Padding(
                padding: EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.menu_book_rounded, color: _sy),
                    SizedBox(width: 8),
                    Text('تنبيه في نسبة الأذكار', style: TextStyle(color: _sy, fontWeight: FontWeight.w900)),
                  ]),
                  SizedBox(height: 8),
                  Text('الأدعية الواردة هنا من القرآن أو السنة مع ذكر مصدرها. وما كان دعاءً عاماً فهو جائز دون اعتقاد فضيلة أو عدد مخصوص لم يثبت. لا نخصص لشهر رجب أو شعبان عبادة أو ذكراً بوقت أو عدد دون دليل.',
                    style: TextStyle(color: Colors.white70, height: 1.7)),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeasonHero extends StatelessWidget {
  final SeasonalMonth month;
  const _SeasonHero({required this.month});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
        colors: [month.primary, _sd]),
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: _sy.withValues(alpha: .7)),
      boxShadow: [BoxShadow(color: month.primary.withValues(alpha: .17),
        blurRadius: 18, offset: const Offset(0, 7))],
    ),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(month.title, style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text(month.subtitle, style: const TextStyle(color: Colors.white70, height: 1.6)),
        const SizedBox(height: 11),
        Text(month.themeLine, style: const TextStyle(color: _sy, fontSize: 12, fontWeight: FontWeight.w700)),
      ])),
      const SizedBox(width: 12),
      Icon(month.icon, color: _sy, size: 55),
    ]),
  );
}

class _MonthSelector extends StatelessWidget {
  final String selectedId;
  final ValueChanged<String> onSelected;
  const _MonthSelector({required this.selectedId, required this.onSelected});
  @override
  Widget build(BuildContext context) => Row(children: [
    for (final month in seasonalMonths)
      Expanded(child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => onSelected(month.id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
            decoration: BoxDecoration(
              color: selectedId == month.id ? const Color(0xFF135333) : _sc,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selectedId == month.id ? _sy : const Color(0xFF2A3B30)),
            ),
            child: Column(children: [
              Text(month.shortTitle, textAlign: TextAlign.center,
                style: TextStyle(color: selectedId == month.id ? Colors.white : Colors.white70,
                  fontWeight: FontWeight.w900, fontSize: 13)),
              const SizedBox(height: 3),
              Text(month.hijriLabel, style: const TextStyle(color: Colors.white54, fontSize: 10)),
            ]),
          ),
        ),
      )),
  ]);
}

class _InfoNotice extends StatelessWidget {
  final String text;
  const _InfoNotice({required this.text});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: const Color(0xFF151D16),
      borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF39452C))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.lightbulb_outline, color: _sy, size: 20),
      const SizedBox(width: 9),
      Expanded(child: Text(text, style: const TextStyle(color: Colors.white70, height: 1.65, fontSize: 12))),
    ]),
  );
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  const _SectionHeading({required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 2, bottom: 9),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 11)),
    ]),
  );
}

class _SeasonalEntryCard extends StatelessWidget {
  final SeasonalEntry entry;
  final VoidCallback onCopy;
  const _SeasonalEntryCard({required this.entry, required this.onCopy});
  IconData get _icon => switch (entry.kind) {
    'أذكار' => Icons.spa_rounded,
    'أدعية' => Icons.volunteer_activism_rounded,
    _ => Icons.auto_awesome_rounded,
  };
  Color get _accent => entry.kind == 'أعمال وتذكير' ? _sy : const Color(0xFF72D6A0);

  @override
  Widget build(BuildContext context) => Card(
    color: _sc, margin: const EdgeInsets.symmetric(vertical: 5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: Color(0xFF293A30))),
    child: ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
      leading: CircleAvatar(backgroundColor: _accent.withValues(alpha: .12),
        child: Icon(_icon, color: _accent)),
      title: Text(entry.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
      subtitle: Padding(padding: const EdgeInsets.only(top: 4),
        child: Text(entry.kind + ' · ' + entry.tag, style: const TextStyle(color: Colors.white54, fontSize: 11))),
      iconColor: _sy, collapsedIconColor: Colors.white54,
      children: [
        Align(alignment: Alignment.centerRight,
          child: Text(entry.text, textAlign: TextAlign.right,
            style: TextStyle(color: entry.kind == 'أعمال وتذكير' ? Colors.white70 : const Color(0xFFF3E9C9),
              fontSize: entry.kind == 'أعمال وتذكير' ? 14 : 20, height: 2,
              fontWeight: entry.kind == 'أعمال وتذكير' ? FontWeight.w500 : FontWeight.w600))),
        const SizedBox(height: 12),
        Container(width: double.infinity, padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFF0A120D), borderRadius: BorderRadius.circular(11)),
          child: Text('المصدر: ' + entry.source,
            style: const TextStyle(color: Colors.white60, fontSize: 11, height: 1.6))),
        Align(alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: onCopy, icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('نسخ النص'), style: TextButton.styleFrom(foregroundColor: _sy))),
      ],
    ),
  );
}

class SeasonalTask {
  final String id, title, hint;
  const SeasonalTask(this.id, this.title, [this.hint = '']);
}
class SeasonalEntry {
  final String title, text, source, kind, tag;
  const SeasonalEntry({required this.title, required this.text, required this.source,
    required this.kind, required this.tag});
}
class SeasonalMonth {
  final String id, title, shortTitle, hijriLabel, subtitle, themeLine, notice;
  final Color primary;
  final IconData icon;
  final List<SeasonalTask> tasks;
  final List<SeasonalEntry> entries;
  const SeasonalMonth({required this.id, required this.title, required this.shortTitle,
    required this.hijriLabel, required this.subtitle, required this.themeLine,
    required this.notice, required this.primary, required this.icon,
    required this.tasks, required this.entries});
}

const seasonalMonths = <SeasonalMonth>[
  SeasonalMonth(
    id: 'rajab', title: 'شهر رجب', shortTitle: 'رجب', hijriLabel: '7 هـ',
    subtitle: 'تهيئة القلب وتجديد التوبة والاستعداد للطاعة.',
    themeLine: 'شهر من الأشهر الحُرُم',
    notice: 'رجب من الأشهر الحرم بنص القرآن. لا يثبت حديث صحيح يخصصه بصلاة أو صيام يوم بعينه أو ذكر مخصوص؛ فاجعل عملك من الطاعات العامة الثابتة.',
    primary: Color(0xFF145337), icon: Icons.nights_stay_rounded,
    tasks: [
      SeasonalTask('fard', 'المحافظة على الصلوات الخمس'),
      SeasonalTask('quran', 'قراءة ورد من القرآن'),
      SeasonalTask('istighfar', 'الإكثار من الاستغفار والتوبة'),
      SeasonalTask('charity', 'صدقة أو مساعدة محتاج'),
      SeasonalTask('fast', 'صيام تطوع لمن اعتاد ذلك واستطاع', 'دون اعتقاد فضل خاص ليوم معين من رجب'),
      SeasonalTask('family', 'صلة رحم أو إحسان إلى الوالدين'),
    ],
    entries: [
      SeasonalEntry(title: 'الاستغفار والتوبة', text: 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
        source: 'صحيح البخاري 6307؛ وصحيح مسلم 2702. ثبت أن النبي ﷺ كان يستغفر الله ويتوب إليه كثيراً.',
        kind: 'أذكار', tag: 'استغفار'),
      SeasonalEntry(title: 'سيد الاستغفار', text: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
        source: 'صحيح البخاري 6306.', kind: 'أذكار', tag: 'ذكر مأثور'),
      SeasonalEntry(title: 'التسبيح والتحميد', text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        source: 'صحيح البخاري 6405، وصحيح مسلم 2692. ورد الحث على قولها مئة مرة في اليوم.',
        kind: 'أذكار', tag: 'ذكر يومي'),
      SeasonalEntry(title: 'الصلاة على النبي ﷺ', text: 'إِنَّ اللَّهَ وَمَلَائِكَتَهُ يُصَلُّونَ عَلَى النَّبِيِّ ۚ يَا أَيُّهَا الَّذِينَ آمَنُوا صَلُّوا عَلَيْهِ وَسَلِّمُوا تَسْلِيمًا',
        source: 'القرآن الكريم، سورة الأحزاب: 56. الآية أمر بالصلاة والسلام على النبي ﷺ.',
        kind: 'أذكار', tag: 'قرآن كريم'),
      SeasonalEntry(title: 'دعاء التوبة', text: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ',
        source: 'القرآن الكريم، سورة الأعراف: 23.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'دعاء المغفرة والرحمة', text: 'رَبِّ اغْفِرْ وَارْحَمْ وَأَنْتَ خَيْرُ الرَّاحِمِينَ',
        source: 'القرآن الكريم، سورة المؤمنون: 118.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'دعاء الثبات', text: 'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِنْ لَدُنْكَ رَحْمَةً إِنَّكَ أَنْتَ الْوَهَّابُ',
        source: 'القرآن الكريم، سورة آل عمران: 8.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'دعاء خير الدنيا والآخرة', text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
        source: 'القرآن الكريم، سورة البقرة: 201.', kind: 'أدعية', tag: 'دعاء جامع'),
      SeasonalEntry(title: 'لماذا نعتني برجب؟', text: 'قال الله تعالى: ﴿إِنَّ عِدَّةَ الشُّهُورِ عِنْدَ اللَّهِ اثْنَا عَشَرَ شَهْرًا ... مِنْهَا أَرْبَعَةٌ حُرُمٌ﴾. ورجب من الأشهر الحرم. يُستحب للمسلم اغتنام الزمن بالطاعة وترك الظلم والمعاصي، من غير اختراع عبادة مخصوصة لم تثبت.',
        source: 'القرآن الكريم، سورة التوبة: 36؛ وصحيح البخاري 3197، وصحيح مسلم 1679 في تسمية رجب من الأشهر الحرم.', kind: 'أعمال وتذكير', tag: 'فضل الشهر'),
      SeasonalEntry(title: 'تنبيه حول دعاء مشهور', text: 'الدعاء المتداول: «اللهم بارك لنا في رجب وشعبان وبلغنا رمضان» رُوي في حديث ضعيف، فلا يصح نسبته إلى النبي ﷺ ولا اعتقاد أنه سنة خاصة. يجوز الدعاء بمعناه دعاءً عاماً دون نسبته إلى السنة.',
        source: 'فتوى الشيخ ابن باز رقم 2757؛ والدرر السنية، الموسوعة الحديثية.',
        kind: 'أعمال وتذكير', tag: 'تنبيه علمي'),
    ],
  ),
  SeasonalMonth(
    id: 'shaban', title: 'شهر شعبان', shortTitle: 'شعبان', hijriLabel: '8 هـ',
    subtitle: 'الاستعداد لرمضان بالعمل المتدرج وتجديد النية.',
    themeLine: 'شهر كان النبي ﷺ يكثر فيه الصيام',
    notice: 'ثبت أن النبي ﷺ كان يكثر الصيام في شعبان. أما تخصيص ليلة النصف بصلوات أو أذكار وأعداد محددة، فلا نعرضه هنا على أنه سنة ثابتة.',
    primary: Color(0xFF145044), icon: Icons.auto_awesome_rounded,
    tasks: [
      SeasonalTask('fard', 'المحافظة على الصلوات الخمس'),
      SeasonalTask('quran', 'زيادة ورد القرآن تدريجياً'),
      SeasonalTask('fast', 'صيام ما تيسر من شعبان', 'مع مراعاة القدرة والأحكام الواردة في الصيام'),
      SeasonalTask('qada', 'قضاء ما عليك من صيام رمضان السابق'),
      SeasonalTask('night', 'قيام أو وتر ولو بركعات قليلة'),
      SeasonalTask('charity', 'صدقة وإطعام محتاج'),
      SeasonalTask('plan', 'تهيئة جدول واقعي لرمضان'),
    ],
    entries: [
      SeasonalEntry(title: 'فضل الإكثار من الصيام في شعبان', text: 'قالت عائشة رضي الله عنها: «وَمَا رَأَيْتُهُ فِي شَهْرٍ أَكْثَرَ صِيَامًا مِنْهُ فِي شَعْبَانَ».',
        source: 'صحيح البخاري 1969، وصحيح مسلم 1156.', kind: 'أعمال وتذكير', tag: 'حديث صحيح'),
      SeasonalEntry(title: 'قضاء الصيام قبل رمضان', text: 'قالت عائشة رضي الله عنها: «كَانَ يَكُونُ عَلَيَّ الصَّوْمُ مِنْ رَمَضَانَ، فَمَا أَسْتَطِيعُ أَنْ أَقْضِيَهُ إِلَّا فِي شَعْبَانَ».',
        source: 'صحيح البخاري 1950، وصحيح مسلم 1146.', kind: 'أعمال وتذكير', tag: 'قضاء الصيام'),
      SeasonalEntry(title: 'دعاء طلب التقوى', text: 'اللَّهُمَّ آتِ نَفْسِي تَقْوَاهَا، وَزَكِّهَا أَنْتَ خَيْرُ مَنْ زَكَّاهَا، أَنْتَ وَلِيُّهَا وَمَوْلَاهَا',
        source: 'صحيح مسلم 2722.', kind: 'أدعية', tag: 'دعاء نبوي'),
      SeasonalEntry(title: 'دعاء الثبات على الدين', text: 'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ',
        source: 'جامع الترمذي 2140؛ حديث حسن.', kind: 'أدعية', tag: 'دعاء نبوي'),
      SeasonalEntry(title: 'دعاء الاستعانة على العبادة', text: 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ',
        source: 'سنن أبي داود 1522، وصححه أهل العلم.', kind: 'أدعية', tag: 'بعد الصلاة'),
      SeasonalEntry(title: 'دعاء قبول العمل', text: 'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ الْعَلِيمُ',
        source: 'القرآن الكريم، سورة البقرة: 127.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'دعاء صلاح القلب', text: 'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِنْ لَدُنْكَ رَحْمَةً إِنَّكَ أَنْتَ الْوَهَّابُ',
        source: 'القرآن الكريم، سورة آل عمران: 8.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'الاستغفار', text: 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
        source: 'صحيح البخاري 6307؛ وصحيح مسلم 2702.', kind: 'أذكار', tag: 'ذكر مأثور'),
      SeasonalEntry(title: 'الصلاة على النبي ﷺ', text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
        source: 'أصل الصلاة على النبي ﷺ ثابت في القرآن، سورة الأحزاب: 56. وهذه صيغة موجزة للصلاة والسلام.',
        kind: 'أذكار', tag: 'ذكر عام'),
      SeasonalEntry(title: 'خطوات عملية قبل رمضان', text: 'عوّد نفسك على ورد قرآني يناسب وقتك، واضبط النوم، وتعلّم أحكام الصيام، وهيّئ قائمة دعاء، وبادر بقضاء ما عليك من الصيام الواجب. اجعل العمل متدرجاً حتى تستطيع المداومة.',
        source: 'إرشادات عملية عامة، وليست حديثاً نبوياً.', kind: 'أعمال وتذكير', tag: 'التهيئة لرمضان'),
    ],
  ),
  SeasonalMonth(
    id: 'ramadan', title: 'شهر رمضان', shortTitle: 'رمضان', hijriLabel: '9 هـ',
    subtitle: 'شهر الصيام والقرآن والقيام والرحمة.',
    themeLine: '﴿شَهْرُ رَمَضَانَ الَّذِي أُنْزِلَ فِيهِ الْقُرْآنُ﴾',
    notice: 'اجمع في رمضان بين الصيام والقرآن والقيام والدعاء والصدقة وصلة الرحم. الأذكار أدناه موثقة بمصادرها، ولا نثبت دعاءً مخصوصاً للسحور أو الإفطار إلا بدليل.',
    primary: Color(0xFF125B3B), icon: Icons.nightlight_round,
    tasks: [
      SeasonalTask('fard', 'المحافظة على الصلوات الخمس'),
      SeasonalTask('quran', 'ورد يومي من القرآن'),
      SeasonalTask('fast', 'صيام اليوم بنية واحتساب'),
      SeasonalTask('sahoor', 'السحور وتأخيره إلى ما قبل الفجر'),
      SeasonalTask('iftar', 'تعجيل الفطر بعد تحقق الغروب'),
      SeasonalTask('night', 'قيام الليل أو صلاة التراويح'),
      SeasonalTask('dua', 'وقت للدعاء والاستغفار'),
      SeasonalTask('charity', 'صدقة أو تفطير صائم'),
      SeasonalTask('family', 'صلة الرحم والإحسان'),
    ],
    entries: [
      SeasonalEntry(title: 'دعاء ليلة القدر', text: 'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
        source: 'جامع الترمذي 3513، وسنن ابن ماجه 3850؛ صححه أهل العلم. سألت عائشة رضي الله عنها النبي ﷺ ما تقول في ليلة القدر.',
        kind: 'أدعية', tag: 'ليلة القدر'),
      SeasonalEntry(title: 'دعاء الإفطار', text: 'ذَهَبَ الظَّمَأُ، وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ',
        source: 'سنن أبي داود 2357؛ حسنه الألباني في صحيح أبي داود.', kind: 'أدعية', tag: 'بعد الإفطار'),
      SeasonalEntry(title: 'دعاء قبول الصيام والعمل', text: 'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ الْعَلِيمُ',
        source: 'القرآن الكريم، سورة البقرة: 127.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'دعاء خير الدنيا والآخرة', text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
        source: 'القرآن الكريم، سورة البقرة: 201. من جوامع الدعاء.', kind: 'أدعية', tag: 'دعاء جامع'),
      SeasonalEntry(title: 'دعاء العفو والمغفرة', text: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ',
        source: 'القرآن الكريم، سورة الأعراف: 23.', kind: 'أدعية', tag: 'من القرآن'),
      SeasonalEntry(title: 'ذكر السحور', text: 'تَسَحَّرُوا فَإِنَّ فِي السَّحُورِ بَرَكَةً',
        source: 'صحيح البخاري 1923، وصحيح مسلم 1095. هذا حديث يحث على السحور، وليس دعاءً مخصوصاً.',
        kind: 'أذكار', tag: 'السحور'),
      SeasonalEntry(title: 'الاستغفار', text: 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
        source: 'صحيح البخاري 6307، وصحيح مسلم 2702.', kind: 'أذكار', tag: 'ذكر مأثور'),
      SeasonalEntry(title: 'التسبيح والتحميد', text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        source: 'صحيح البخاري 6405، وصحيح مسلم 2692؛ ورد الحث على قولها مئة مرة في اليوم.',
        kind: 'أذكار', tag: 'ذكر يومي'),
      SeasonalEntry(title: 'صيام رمضان إيماناً واحتساباً', text: 'مَنْ صَامَ رَمَضَانَ إِيمَانًا وَاحْتِسَابًا غُفِرَ لَهُ مَا تَقَدَّمَ مِنْ ذَنْبِهِ',
        source: 'صحيح البخاري 38، وصحيح مسلم 760.', kind: 'أعمال وتذكير', tag: 'فضل الصيام'),
      SeasonalEntry(title: 'قيام رمضان', text: 'مَنْ قَامَ رَمَضَانَ إِيمَانًا وَاحْتِسَابًا غُفِرَ لَهُ مَا تَقَدَّمَ مِنْ ذَنْبِهِ',
        source: 'صحيح البخاري 37، وصحيح مسلم 759.', kind: 'أعمال وتذكير', tag: 'قيام الليل'),
      SeasonalEntry(title: 'تفطير الصائم', text: 'مَنْ فَطَّرَ صَائِمًا كَانَ لَهُ مِثْلُ أَجْرِهِ، غَيْرَ أَنَّهُ لَا يَنْقُصُ مِنْ أَجْرِ الصَّائِمِ شَيْئًا',
        source: 'جامع الترمذي 807؛ قال الترمذي: حسن صحيح.', kind: 'أعمال وتذكير', tag: 'الصدقة والإطعام'),
      SeasonalEntry(title: 'الاجتهاد في العشر الأواخر', text: 'كَانَ النَّبِيُّ ﷺ إِذَا دَخَلَ الْعَشْرُ شَدَّ مِئْزَرَهُ، وَأَحْيَا لَيْلَهُ، وَأَيْقَظَ أَهْلَهُ',
        source: 'صحيح البخاري 2024، من حديث عائشة رضي الله عنها.', kind: 'أعمال وتذكير', tag: 'العشر الأواخر'),
      SeasonalEntry(title: 'تلاوة القرآن والتدبر', text: 'شهر رمضان هو الشهر الذي أُنزل فيه القرآن، فاجعل لك ورداً ثابتاً مع التدبر والعمل، ولو كان قليلاً مع المداومة.',
        source: 'القرآن الكريم، سورة البقرة: 185. توجيه عملي مستفاد من فضل القرآن في رمضان.',
        kind: 'أعمال وتذكير', tag: 'القرآن الكريم'),
      SeasonalEntry(title: 'إطعام الطعام وصلة الرحم', text: 'اجعل من أعمالك تفقد المحتاجين، وإطعام الصائمين، وصلة الرحم، والعفو عن الناس، وإصلاح ذات البين.',
        source: 'توجيهات عامة تدخل في أبواب البر والإحسان، وليست صيغة حديث.',
        kind: 'أعمال وتذكير', tag: 'أعمال الخير'),
    ],
  ),
];
