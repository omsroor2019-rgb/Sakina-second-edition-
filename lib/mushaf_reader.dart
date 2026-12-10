import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

const Color _sakinaGreen = Color(0xFF008D38);
const Color _sakinaBrightGreen = Color(0xFF16B94F);
const Color _sakinaGold = Color(0xFFF4C21B);
const Color _sakinaNight = Color(0xFF050805);
const Color _sakinaPanel = Color(0xFF102817);
const Color _paper = Color(0xFFFFF9EC);

/// Offline Madani Mushaf reader. Every page is a bundled Flutter asset.
/// No HTTP calls, first-run download, or page-download controls exist here.
class MushafReaderPage extends StatefulWidget {
  final int initialPage;
  const MushafReaderPage({super.key, this.initialPage = 1});

  @override
  State<MushafReaderPage> createState() => _MushafReaderPageState();
}

class _MushafReaderPageState extends State<MushafReaderPage> {
  static const int _totalPages = 604;
  static const String _savedPageKey = 'sakina_mushaf_last_page';

  late final PageController _controller;
  int _page = 1;
  bool _autoFlip = false;
  bool _showChrome = true;
  Timer? _autoFlipTimer;

  // First page of each surah in the 604-page Madani layout.
  static const Map<int, int> _surahPages = {
    1: 1, 2: 2, 3: 50, 4: 77, 5: 107, 6: 128, 7: 151, 8: 177,
    9: 187, 10: 208, 11: 222, 12: 236, 13: 249, 14: 256, 15: 262,
    16: 268, 17: 282, 18: 294, 19: 305, 20: 313, 21: 322, 22: 332,
    23: 342, 24: 350, 25: 360, 26: 367, 27: 377, 28: 386, 29: 397,
    30: 405, 31: 411, 32: 415, 33: 418, 34: 428, 35: 435, 36: 441,
    37: 446, 38: 453, 39: 459, 40: 468, 41: 477, 42: 483, 43: 490,
    44: 496, 45: 499, 46: 503, 47: 507, 48: 511, 49: 516, 50: 518,
    51: 521, 52: 524, 53: 526, 54: 529, 55: 532, 56: 535, 57: 538,
    58: 542, 59: 546, 60: 549, 61: 552, 62: 553, 63: 555, 64: 556,
    65: 558, 66: 560, 67: 562, 68: 565, 69: 567, 70: 569, 71: 571,
    72: 572, 73: 574, 74: 576, 75: 578, 76: 579, 77: 581, 78: 582,
    79: 584, 80: 585, 81: 585, 82: 587, 83: 588, 84: 590, 85: 590,
    86: 591, 87: 592, 88: 593, 89: 594, 90: 595, 91: 595, 92: 596,
    93: 596, 94: 597, 95: 597, 96: 598, 97: 598, 98: 599, 99: 599,
    100: 600, 101: 600, 102: 600, 103: 601, 104: 601, 105: 601,
    106: 602, 107: 602, 108: 602, 109: 603, 110: 603, 111: 603,
    112: 604, 113: 604, 114: 604,
  };

  String _assetForPage(int page) => 'assets/mushaf/pages/$page.png';

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, _totalPages).toInt();
    _controller = PageController(initialPage: _page - 1);
    _restorePage();
  }

  @override
  void dispose() {
    _autoFlipTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _restorePage() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_savedPageKey);
    if (!mounted || widget.initialPage != 1 || saved == null || saved < 1 || saved > _totalPages) return;
    setState(() => _page = saved);
    if (_controller.hasClients) _controller.jumpToPage(saved - 1);
    _precacheAround(saved);
  }

  void _precacheAround(int page) {
    for (final candidate in <int>[page - 1, page + 1]) {
      if (candidate >= 1 && candidate <= _totalPages) {
        precacheImage(AssetImage(_assetForPage(candidate)), context);
      }
    }
  }

  Future<void> _onPageChanged(int index) async {
    final page = index + 1;
    setState(() => _page = page);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_savedPageKey, page);
    _precacheAround(page);
  }

  void _goToPage(int page) {
    final safePage = page.clamp(1, _totalPages).toInt();
    if (!_controller.hasClients) return;
    _controller.animateToPage(
      safePage - 1,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _choosePage() async {
    final input = TextEditingController(text: '$_page');
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _sakinaPanel,
        title: const Text('الانتقال إلى صفحة', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.rtl,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'رقم الصفحة من 1 إلى 604',
            hintStyle: TextStyle(color: Colors.white54),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: _sakinaGold)),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: _sakinaBrightGreen, width: 2)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _sakinaGreen),
            onPressed: () => Navigator.pop(dialogContext, int.tryParse(input.text.trim())),
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
    input.dispose();
    if (selected != null && selected >= 1 && selected <= _totalPages) _goToPage(selected);
  }

  Future<void> _chooseSurah() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _sakinaPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * .78,
          child: Column(children: [
            const SizedBox(height: 12),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(8))),
            const Padding(
              padding: EdgeInsets.all(18),
              child: Text('فهرس سور القرآن الكريم', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _sakinaGold)),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: surahs.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final surah = surahs[index];
                  final page = _surahPages[surah.number] ?? 1;
                  return ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _sakinaGreen.withValues(alpha: .22),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: _sakinaGold.withValues(alpha: .55)),
                      ),
                      child: Text('${surah.number}', style: const TextStyle(color: _sakinaGold, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(surah.name, textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    subtitle: Text('${surah.verses} آية · ${surah.type}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    trailing: Text('ص $page', style: const TextStyle(color: _sakinaGold, fontWeight: FontWeight.bold)),
                    onTap: () => Navigator.pop(sheetContext, surah.number),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
    if (selected != null) _goToPage(_surahPages[selected] ?? 1);
  }

  void _toggleAutoFlip() {
    if (_autoFlip) {
      _autoFlipTimer?.cancel();
      _autoFlipTimer = null;
      setState(() => _autoFlip = false);
      return;
    }
    setState(() => _autoFlip = true);
    _autoFlipTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || _page >= _totalPages) {
        _autoFlipTimer?.cancel();
        if (mounted) setState(() => _autoFlip = false);
        return;
      }
      _goToPage(_page + 1);
    });
  }

  Future<void> _savePosition() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_savedPageKey, _page);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('حُفظ موضع القراءة عند الصفحة $_page'),
        backgroundColor: _sakinaGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showSourceNotice() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _sakinaPanel,
        title: const Text('مصدر صفحات المصحف', style: TextStyle(color: _sakinaGold, fontWeight: FontWeight.w900)),
        content: const SingleChildScrollView(
          child: Text(
            'صفحات مصحف المدينة الـ604 مضمّنة ضمن أصول هذا البناء وتُعرض محلياً دون اتصال.\n\n'
            'مصدر مجموعة الصور: Miftah-Fentaw / Quran-Images.\n'
            'الترخيص المعلن للمجموعة: MIT، مع الاحتفاظ بنسبة المصدر.\n\n'
            'نسبة المصدر الأصلي حسب مستودع الصور: Quran-PNG by GovarJabbar، وأدوات quran.com-images، مع الإشارة إلى مجمع الملك فهد لطباعة المصحف الشريف.\n\n'
            'لا تُعدّل صور الصفحات داخل هذا التطبيق. راجع إشعار الحقوق المرفق في المشروع قبل إعادة التوزيع التجاري.',
            textDirection: TextDirection.rtl,
            style: TextStyle(color: Colors.white, height: 1.6, fontSize: 13),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق', style: TextStyle(color: _sakinaGold))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _page / _totalPages;
    return Scaffold(
      backgroundColor: _sakinaNight,
      appBar: _showChrome
          ? AppBar(
              backgroundColor: _sakinaNight,
              foregroundColor: Colors.white,
              elevation: 0,
              titleSpacing: 8,
              title: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('مصحف سكينة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('مصحف المدينة · رواية حفص', style: TextStyle(fontSize: 10, color: Colors.white60, fontWeight: FontWeight.normal)),
                ],
              ),
              actions: [
                IconButton(tooltip: 'مصدر الصفحات', onPressed: _showSourceNotice, icon: const Icon(Icons.info_outline_rounded, color: _sakinaGold)),
                IconButton(tooltip: 'فهرس السور', onPressed: _chooseSurah, icon: const Icon(Icons.menu_book_rounded, color: _sakinaGold)),
                IconButton(tooltip: 'رقم الصفحة', onPressed: _choosePage, icon: const Icon(Icons.find_in_page_outlined, color: _sakinaGold)),
              ],
            )
          : null,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _showChrome = !_showChrome),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.25,
                colors: [_sakinaPanel, _sakinaNight],
              ),
            ),
            child: Column(children: [
              if (_showChrome) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 5, 14, 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: _sakinaPanel.withValues(alpha: .92),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _sakinaGold.withValues(alpha: .38)),
                    ),
                    child: Row(children: [
                      IconButton(
                        tooltip: 'الصفحة السابقة',
                        onPressed: _page > 1 ? () => _goToPage(_page - 1) : null,
                        icon: const Icon(Icons.chevron_right_rounded, color: _sakinaGold, size: 30),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _choosePage,
                          child: Column(children: [
                            Text('$_page', style: const TextStyle(color: _sakinaGold, fontSize: 19, fontWeight: FontWeight.w900)),
                            const Text('من 604 صفحة · اضغط للانتقال', style: TextStyle(color: Colors.white60, fontSize: 10)),
                          ]),
                        ),
                      ),
                      IconButton(
                        tooltip: 'الصفحة التالية',
                        onPressed: _page < _totalPages ? () => _goToPage(_page + 1) : null,
                        icon: const Icon(Icons.chevron_left_rounded, color: _sakinaGold, size: 30),
                      ),
                    ]),
                  ),
                ),
              ],
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _totalPages,
                  allowImplicitScrolling: true,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    final page = index + 1;
                    return Padding(
                      padding: EdgeInsets.fromLTRB(12, _showChrome ? 2 : 10, 12, _showChrome ? 10 : 10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _paper,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: _sakinaGold.withValues(alpha: .75), width: 1.2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 7)),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: LayoutBuilder(
                          builder: (context, constraints) => InteractiveViewer(
                            minScale: 1,
                            maxScale: 4,
                            panEnabled: true,
                            boundaryMargin: const EdgeInsets.all(28),
                            child: SizedBox(
                              width: constraints.maxWidth,
                              height: constraints.maxHeight,
                              child: Image.asset(
                                _assetForPage(page),
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                errorBuilder: (context, error, stack) => _MissingPageAsset(page: page),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_showChrome) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      color: _sakinaGold,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 7),
                  decoration: const BoxDecoration(
                    color: Color(0xFF07110A),
                    border: Border(top: BorderSide(color: Color(0x334BCB73))),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _ReaderAction(icon: Icons.first_page_rounded, label: 'البداية', onTap: () => _goToPage(1)),
                    _ReaderAction(icon: Icons.list_alt_rounded, label: 'السور', onTap: _chooseSurah),
                    _ReaderAction(
                      icon: _autoFlip ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                      label: _autoFlip ? 'إيقاف' : 'تقليب تلقائي',
                      active: _autoFlip,
                      onTap: _toggleAutoFlip,
                    ),
                    _ReaderAction(icon: Icons.bookmark_add_outlined, label: 'حفظ الموضع', onTap: _savePosition),
                    _ReaderAction(icon: Icons.last_page_rounded, label: 'النهاية', onTap: () => _goToPage(_totalPages)),
                  ]),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _ReaderAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _ReaderAction({required this.icon, required this.label, required this.onTap, this.active = false});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: active ? _sakinaBrightGreen : _sakinaGold, size: 22),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: active ? Colors.white : Colors.white70, fontSize: 9, fontWeight: active ? FontWeight.bold : FontWeight.normal)),
          ]),
        ),
      );
}

class _MissingPageAsset extends StatelessWidget {
  final int page;
  const _MissingPageAsset({required this.page});

  @override
  Widget build(BuildContext context) => Container(
        color: _paper,
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.menu_book_rounded, color: _sakinaGreen, size: 48),
            const SizedBox(height: 12),
            const Text('ملفات المصحف غير مضافة إلى هذا البناء', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF1B2C20), fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 7),
            Text('الصفحة $page · يجب تجهيز أصول الصفحات قبل إنشاء التطبيق.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF59665C), fontSize: 12)),
          ]),
        ),
      );
}
