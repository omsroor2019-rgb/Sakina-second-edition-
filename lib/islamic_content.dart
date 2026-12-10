import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'data.dart';

/// Hisn al-Muslim Arabic data loader. Downloads once, validates the JSON,
/// and retains it in app support storage for later offline use.
class HisnMuslimStore {
  static const String _source =
      'https://cdn.jsdelivr.net/gh/YousefAsalya/Islamic-Pro-azkar-API@d793023e3b69c91674023f692425950c8ebbb64d/data/ar.json';
  static const Duration _timeout = Duration(seconds: 25);

  static Future<List<Zikr>> load() async {
    final directory = await getApplicationSupportDirectory();
    final file = File('${directory.path}/hisn_muslim_ar.json');
    String? raw;

    if (await file.exists()) {
      try {
        raw = await file.readAsString();
        _decode(raw);
      } catch (_) {
        raw = null;
      }
    }

    if (raw == null) {
      final response = await http.get(Uri.parse(_source), headers: const {
        'Accept': 'application/json',
        'User-Agent': 'Sakina-Islamic-App/2.4',
      }).timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('تعذر تحميل مكتبة حصن المسلم: HTTP ${response.statusCode}');
      }
      raw = utf8.decode(response.bodyBytes);
      _decode(raw); // Validate before storing.
      await file.parent.create(recursive: true);
      await file.writeAsString(raw, flush: true);
    }
    return _decode(raw);
  }

  static List<Zikr> _decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('Invalid Hisn al-Muslim data');
    final result = <Zikr>[];
    final seen = <String>{};
    for (final group in decoded) {
      if (group is! Map) continue;
      final category = (group['category'] ?? 'أذكار متنوعة').toString().trim();
      final records = group['array'];
      if (records is! List) continue;
      for (final record in records) {
        if (record is! Map) continue;
        final text = (record['text'] ?? '').toString().trim();
        if (text.isEmpty || !seen.add(_normalize(text))) continue;
        final rawCount = record['count'];
        final count = rawCount is int ? rawCount : int.tryParse('$rawCount') ?? 0;
        final id = (record['id'] ?? result.length + 1).toString();
        result.add(Zikr(
          '$category · ذكر $id',
          text,
          'حصن المسلم – الشيخ سعيد بن علي بن وهف القحطاني (مصدر مجموعة الأذكار)',
          count,
          category: category.isEmpty ? 'أذكار متنوعة' : category,
        ));
      }
    }
    if (result.length < 150) {
      throw const FormatException('Hisn al-Muslim data is incomplete');
    }
    return result;
  }

  static String _normalize(String value) => value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
}
