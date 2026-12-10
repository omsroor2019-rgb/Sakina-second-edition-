import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

const Color _hadithGreen = Color(0xFF16B94F);
const Color _hadithGold = Color(0xFFD6B56D);
const Color _hadithSurface = Color(0xFF101512);


bool _hasArabicText(String value) => RegExp(r'[\u0600-\u06FF]').hasMatch(value);

String _normalizeEnglishLabel(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[_-]+'), ' ')
    .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

const Map<String, String> _arabicChapterNames = {
  'revelation': 'بدء الوحي',
  'belief': 'الإيمان',
  'faith': 'الإيمان',
  'knowledge': 'العلم',
  'ablutions wudu': 'الوضوء',
  'ablutions': 'الوضوء',
  'wudu': 'الوضوء',
  'bathing ghusl': 'الغسل',
  'bathing': 'الغسل',
  'ghusl': 'الغسل',
  'menstrual periods': 'الحيض',
  'menstruation': 'الحيض',
  'dry ablution tayammum': 'التيمم',
  'tayammum': 'التيمم',
  'prayers salat': 'الصلاة',
  'prayers': 'الصلاة',
  'salat': 'الصلاة',
  'times of the prayers': 'مواقيت الصلاة',
  'call to prayers adhaan': 'الأذان',
  'call to prayers': 'الأذان',
  'adhaan': 'الأذان',
  'friday prayer': 'الجمعة',
  'fear prayer': 'صلاة الخوف',
  'two festivals eids': 'العيدين',
  'two festivals': 'العيدين',
  'witr prayer': 'الوتر',
  'invoking allah for rain istisqaa': 'الاستسقاء',
  'invoking allah for rain': 'الاستسقاء',
  'eclipses': 'الكسوف',
  'prostration during recital of quran': 'سجود القرآن',
  'shortening the prayers at taqseer': 'تقصير الصلاة',
  'shortening the prayers': 'تقصير الصلاة',
  'prayer at night tahajjud': 'التهجد',
  'prayer at night': 'التهجد',
  'actions while praying': 'العمل في الصلاة',
  'forgetfulness': 'السهو',
  'funerals': 'الجنائز',
  'zakah': 'الزكاة',
  'zakat': 'الزكاة',
  'pilgrimage hajj': 'الحج',
  'pilgrimage': 'الحج',
  'hajj': 'الحج',
  'umrah': 'العمرة',
  'fasting': 'الصيام',
  'tarawih': 'صلاة التراويح',
  'night of power': 'ليلة القدر',
  'retiring to a mosque for prayer': 'الاعتكاف',
  'sales and trade': 'البيوع',
  'sales': 'البيوع',
  'loans': 'القروض',
  'gifts': 'الهبات',
  'marriage': 'النكاح',
  'divorce': 'الطلاق',
  'food': 'الأطعمة',
  'hunting': 'الصيد',
  'sacrifice': 'الأضاحي',
  'medicine': 'الطب',
  'clothing': 'اللباس',
  'good manners': 'الأدب',
  'manners': 'الأدب',
  'oaths': 'الأيمان والنذور',
  'judgments': 'الأحكام',
  'peace': 'السلام',
  'asking permission': 'الاستئذان',
  'invocations': 'الدعوات',
  'supplications': 'الدعاء',
  'heart softeners': 'الرقاق',
  'divine oneness': 'التوحيد',
  'monotheism': 'التوحيد',
  'oneness of allah': 'التوحيد',
  'interpretation of dreams': 'تعبير الرؤيا',
  'dreams': 'تعبير الرؤيا',
  'medicine and remedies': 'الطب',
  'virtues': 'الفضائل',
  'merits': 'الفضائل',
};

const Map<String, String> _arabicTopicNames = {
  'faith': 'الإيمان', 'belief': 'الإيمان', 'iman': 'الإيمان',
  'prayer': 'الصلاة', 'salah': 'الصلاة', 'salat': 'الصلاة',
  'quran': 'القرآن الكريم', 'knowledge': 'العلم', 'ilm': 'العلم',
  'charity': 'الصدقة والزكاة', 'zakat': 'الزكاة',
  'fasting': 'الصيام', 'sawm': 'الصيام', 'hajj': 'الحج',
  'pilgrimage': 'الحج', 'manners': 'الأخلاق والآداب',
  'akhlaq': 'الأخلاق والآداب', 'patience': 'الصبر', 'sabr': 'الصبر',
  'forgiveness': 'المغفرة', 'mercy': 'الرحمة',
  'repentance': 'التوبة', 'tawbah': 'التوبة', 'sincerity': 'الإخلاص',
  'purification': 'الطهارة', 'taharah': 'الطهارة',
  'family': 'الأسرة', 'marriage': 'الزواج', 'trade': 'البيع والمعاملات',
  'duaa': 'الدعاء', 'supplication': 'الدعاء',
};

String _arabicChapterTitle(Map<String, dynamic> item) {
  for (final key in const ['title_ar', 'arabic_title', 'name_ar', 'title', 'name']) {
    final value = (item[key] ?? '').toString().trim();
    if (value.isNotEmpty && _hasArabicText(value)) return value;
  }
  final raw = (item['title'] ?? item['name'] ?? item['slug'] ?? '').toString();
  final normalized = _normalizeEnglishLabel(raw);
  final translated = _arabicChapterNames[normalized];
  if (translated != null) return translated;
  final slug = _normalizeEnglishLabel((item['slug'] ?? item['code'] ?? '').toString());
  if (_arabicChapterNames.containsKey(slug)) return _arabicChapterNames[slug]!;
  final number = (item['number'] ?? item['id'] ?? item['slug'] ?? '').toString().trim();
  return number.isEmpty ? 'باب من أبواب الكتاب' : 'الباب رقم $number';
}

String _arabicTopicTitle(Map<String, dynamic> item, int index) {
  for (final key in const ['title_ar', 'arabic_title', 'name_ar', 'title', 'name']) {
    final value = (item[key] ?? '').toString().trim();
    if (value.isNotEmpty && _hasArabicText(value)) return value;
  }
  final slug = (item['slug'] ?? item['code'] ?? item['id'] ?? item['title'] ?? item['name'] ?? '').toString();
  final normalized = _normalizeEnglishLabel(slug);
  return _arabicTopicNames[normalized] ?? 'موضوع إسلامي ${index + 1}';
}

class HadithBookInfo {
  final String slug;
  final String arabicName;
  final String displayName;
  const HadithBookInfo(this.slug, this.arabicName, this.displayName);
}

const hadithApiBooks = <HadithBookInfo>[
  HadithBookInfo('bukhari', 'صحيح البخاري', 'الإمام محمد بن إسماعيل البخاري'),
  HadithBookInfo('muslim', 'صحيح مسلم', 'الإمام مسلم بن الحجاج'),
  HadithBookInfo('abudawud', 'سنن أبي داود', 'الإمام أبو داود السجستاني'),
  HadithBookInfo('tirmidhi', 'جامع الترمذي', 'الإمام محمد بن عيسى الترمذي'),
  HadithBookInfo('nasai', 'سنن النسائي', 'الإمام أحمد بن شعيب النسائي'),
  HadithBookInfo('ibnmajah', 'سنن ابن ماجه', 'الإمام محمد بن يزيد ابن ماجه'),
];

class HadithApiException implements Exception {
  final String message;
  final int? statusCode;
  const HadithApiException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

/// API-backed library for six major hadith collections.
/// Search responses are cached briefly; individual hadiths are cached longer
/// so every hadith opened once remains readable offline.
class HadithLibraryApi {
  static const String _origin = 'sahih-al-bukhari.com';
  static const String _basePath = '/api/v1';
  static const Duration _searchCacheDuration = Duration(minutes: 5);
  static const Duration _recordCacheDuration = Duration(days: 30);

  static final Map<String, Map<String, dynamic>> _offlineMemory = {};

  static Future<File> _offlineFile(String slug) async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory('${root.path}/hadith_offline');
    if (!await directory.exists()) await directory.create(recursive: true);
    return File('${directory.path}/ara-$slug.json.gz');
  }

  static Future<bool> hasOfflineBook(String slug) async {
    if (!hadithApiBooks.any((book) => book.slug == slug)) return false;
    return (await _offlineFile(slug)).exists();
  }

  /// Downloads one Arabic collection, validates it, then stores a gzip pack.
  /// The source dataset is released under Unlicense; grades are not assumed.
  static Future<int> downloadOfflineBook(String slug) async {
    if (!hadithApiBooks.any((book) => book.slug == slug)) {
      throw const HadithApiException('اسم كتاب الحديث غير صالح.');
    }
    final uri = Uri.parse('https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@df57907be35291c91ad6a6691180e22ca9920784/editions/ara-$slug.min.json');
    http.Response response;
    try {
      response = await http.get(uri, headers: const {'Accept':'application/json'})
          .timeout(const Duration(seconds: 150));
    } catch (error) {
      throw HadithApiException('تعذر تنزيل الكتاب: $error');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HadithApiException('تعذر تنزيل الكتاب: HTTP ${response.statusCode}', response.statusCode);
    }
    Map<String, dynamic> decoded;
    try {
      decoded = _asMap(jsonDecode(utf8.decode(response.bodyBytes)));
    } catch (_) {
      throw const HadithApiException('ملف الكتاب الذي تم تنزيله غير صالح.');
    }
    final records = _findList(decoded, ['hadiths']);
    final validCount = records.where((item) => _asMap(item)['text']?.toString().trim().isNotEmpty == true).length;
    if (records.length < 100 || validCount < 100) {
      throw const HadithApiException('الملف المستلم ناقص؛ لم يتم حفظه.');
    }
    final file = await _offlineFile(slug);
    final compressed = GZipCodec().encode(utf8.encode(jsonEncode(decoded)));
    await file.writeAsBytes(compressed, flush: true);
    _offlineMemory[slug] = decoded;
    return validCount;
  }

  static Future<Map<String, dynamic>?> _loadOfflineBook(String slug) async {
    if (_offlineMemory.containsKey(slug)) return _offlineMemory[slug];
    final file = await _offlineFile(slug);
    if (!await file.exists()) return null;
    try {
      final bytes = await file.readAsBytes();
      final raw = utf8.decode(GZipCodec().decode(bytes));
      final decoded = _asMap(jsonDecode(raw));
      final records = _findList(decoded, ['hadiths']);
      if (records.length < 100) return null;
      _offlineMemory[slug] = decoded;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  static String _normalizeArabic(String value) => value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');

  static Future<List<Map<String, dynamic>>> _searchOffline(String query, String? onlyBook, int limit) async {
    final result = <Map<String, dynamic>>[];
    final clean = query.trim();
    final target = _normalizeArabic(clean);
    if (target.isEmpty) return result;

    // Support a plain hadith number and common "book 123" search phrases.
    final numberMatch = RegExp(r'(?:^|\s)(\d+(?:\.\d+)?)$').firstMatch(clean);
    final requestedNumber = numberMatch?.group(1);
    final prefix = numberMatch == null ? '' : clean.substring(0, numberMatch.start).trim().toLowerCase();
    const slugAliases = <String, String>{
      'bukhari':'bukhari', 'البخاري':'bukhari', 'muslim':'muslim', 'مسلم':'muslim',
      'abudawud':'abudawud', 'ابوداود':'abudawud', 'tirmidhi':'tirmidhi', 'الترمذي':'tirmidhi',
      'nasai':'nasai', 'النسائي':'nasai', 'ibnmajah':'ibnmajah', 'ابنماجه':'ibnmajah',
    };
    final inferredBook = slugAliases[prefix];
    final effectiveBook = onlyBook ?? inferredBook;
    final List<String> books = effectiveBook == null
        ? hadithApiBooks.map((b) => b.slug).toList()
        : <String>[effectiveBook];

    for (final slug in books) {
      final pack = await _loadOfflineBook(slug);
      if (pack == null) continue;
      final records = _findList(pack, ['hadiths']);
      for (final raw in records) {
        final item = _asMap(raw);
        final text = (item['text'] ?? '').toString().trim();
        if (text.isEmpty) continue;
        final number = (item['hadithnumber'] ?? item['arabicnumber'] ?? '').toString();
        final matches = requestedNumber != null
            ? number == requestedNumber || (item['arabicnumber'] ?? '').toString() == requestedNumber
            : _normalizeArabic(text).contains(target);
        if (!matches || number.isEmpty) continue;
        result.add({
          'book_slug': slug,
          'number': number,
          'arabic': text,
          'reference': '${bookName(slug)} · رقم $number',
          'source_name': 'Hadith API — Arabic edition',
          'source': {'name':'Hadith API','edition':'Arabic edition; Unlicense'},
          '_offline_cache': true,
        });
        if (result.length >= limit) return result;
      }
    }
    return result;
  }

  /// Search only locally downloaded packs; never starts a network request.
  static Future<List<Map<String, dynamic>>> searchDownloadedBooks(
    String query, {int limit = 4}) async {
    final installed = <String>[];
    for (final book in hadithApiBooks) {
      if (await hasOfflineBook(book.slug)) installed.add(book.slug);
    }
    if (installed.isEmpty) return const [];
    final matches = <Map<String, dynamic>>[];
    for (final slug in installed) {
      final left = limit - matches.length;
      if (left <= 0) break;
      matches.addAll(await _searchOffline(query, slug, left));
    }
    return matches.take(limit).toList();
  }

  static Future<Map<String, dynamic>?> _offlineHadith(String slug, String number) async {
    final pack = await _loadOfflineBook(slug);
    if (pack == null) return null;
    for (final raw in _findList(pack, ['hadiths'])) {
      final item = _asMap(raw);
      final recordNumber = (item['hadithnumber'] ?? '').toString();
      final arabicNumber = (item['arabicnumber'] ?? '').toString();
      if (number != recordNumber && number != arabicNumber) continue;
      final text = (item['text'] ?? '').toString().trim();
      if (text.isEmpty) return null;
      return {
        'arabic': text,
        'reference': '${bookName(slug)} · رقم $number',
        'source_name': 'Hadith API — Arabic edition',
        'source': {'name':'Hadith API','edition':'Arabic edition; Unlicense'},
        '_offline_cache': true,
      };
    }
    return null;
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.map((key, val) => MapEntry(key.toString(), val));
    return <String, dynamic>{};
  }

  static List<dynamic> _findList(dynamic value, [List<String> keys = const ['data', 'items', 'results', 'chapters', 'hadiths', 'numbers', 'hadith_numbers', 'records', 'topics']]) {
    if (value is List) return value;
    final map = _asMap(value);
    for (final key in keys) {
      final candidate = map[key];
      if (candidate is List) return candidate;
      if (candidate is Map) {
        final nested = _findList(candidate, keys);
        if (nested.isNotEmpty) return nested;
      }
    }
    return const <dynamic>[];
  }

  static Future<Map<String, dynamic>> _getJson(String path, [Map<String, String>? query]) async {
    final uri = Uri.https(_origin, '$_basePath$path', query);
    http.Response response;
    try {
      response = await http.get(uri, headers: const {
        'Accept': 'application/json',
        'User-Agent': 'Sakina-Islamic-App/2.3',
      }).timeout(const Duration(seconds: 22));
    } catch (error) {
      throw HadithApiException('تعذّر الاتصال بمكتبة الحديث: $error');
    }

    Map<String, dynamic> decoded;
    try {
      decoded = _asMap(jsonDecode(utf8.decode(response.bodyBytes)));
    } catch (_) {
      throw HadithApiException('استجابة مكتبة الحديث غير مفهومة.', response.statusCode);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = _asMap(decoded['error']);
      final message = (error['message'] ?? error['code'] ?? 'HTTP ${response.statusCode}').toString();
      if (response.statusCode == 429) {
        final retryAfter = response.headers['retry-after'];
        final wait = retryAfter == null ? '' : ' أعد المحاولة بعد $retryAfter ثانية.';
        throw HadithApiException('وصلت المكتبة إلى حد الطلبات مؤقتاً.$wait', response.statusCode);
      }
      if (response.statusCode == 404 && error['code'] == 'licence_excluded') {
        final canonical = (error['canonical'] ?? '').toString();
        throw HadithApiException('هذا السجل غير متاح عبر API بسبب ترخيص مصدر النص. راجع صفحة المصدر: $canonical', response.statusCode);
      }
      throw HadithApiException('تعذّر جلب البيانات: $message', response.statusCode);
    }
    return decoded;
  }

  static Future<Map<String, dynamic>> search({
    required String query,
    String? book,
    int limit = 25,
    int offset = 0,
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) throw const HadithApiException('اكتب كلمة أو رقم حديث للبحث.');
    final pageSize = limit.clamp(1, 50).toInt();
    final safeOffset = offset < 0 ? 0 : offset;
    final selectedBooks = book == null ? hadithApiBooks.map((b) => b.slug).toList() : <String>[book];
    var hasOfflineSource = false;
    for (final slug in selectedBooks) {
      if (await hasOfflineBook(slug)) { hasOfflineSource = true; break; }
    }
    if (hasOfflineSource) {
      final offlineResults = await _searchOffline(clean, book, pageSize + safeOffset);
      return {
        'data': offlineResults.skip(safeOffset).take(pageSize).toList(),
        'offline': true,
      };
    }
    final cacheKey = 'sakina_hadith_search_${base64Url.encode(utf8.encode('${book ?? 'all'}|$clean|$limit|$offset'))}';
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(cacheKey);
    if (cached != null) {
      try {
        final wrapper = _asMap(jsonDecode(cached));
        final savedAt = DateTime.tryParse((wrapper['savedAt'] ?? '').toString());
        if (savedAt != null && DateTime.now().difference(savedAt) < _searchCacheDuration && wrapper['body'] is Map) {
          return _asMap(wrapper['body']);
        }
      } catch (_) {
        // Invalid cache is ignored; a fresh request follows.
      }
    }

    final parameters = <String, String>{
      'q': clean,
      'limit': pageSize.toString(),
      'offset': safeOffset.toString(),
    };
    if (book != null && book.isNotEmpty) parameters['book'] = book;
    final body = await _getJson('/search', parameters);
    await prefs.setString(cacheKey, jsonEncode({'savedAt': DateTime.now().toIso8601String(), 'body': body}));
    return body;
  }

  static Future<Map<String, dynamic>> hadith(String book, String number) async {
    final safeBook = hadithApiBooks.any((entry) => entry.slug == book) ? book : '';
    if (safeBook.isEmpty) throw const HadithApiException('اسم كتاب الحديث غير صالح.');
    final safeNumber = number.trim();
    if (safeNumber.isEmpty || !RegExp(r'^\d+(\.\d+)?$').hasMatch(safeNumber)) {
      throw const HadithApiException('رقم الحديث غير صالح.');
    }
    final offlineRecord = await _offlineHadith(safeBook, safeNumber);
    if (offlineRecord != null) return offlineRecord;
    final key = 'sakina_hadith_record_${safeBook}_$safeNumber';
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(key);
    Map<String, dynamic>? cachedBody;
    DateTime? savedAt;
    if (cached != null) {
      try {
        final wrapper = _asMap(jsonDecode(cached));
        cachedBody = _asMap(wrapper['body']);
        savedAt = DateTime.tryParse((wrapper['savedAt'] ?? '').toString());
      } catch (_) {
        cachedBody = null;
      }
    }
    if (cachedBody != null && savedAt != null && DateTime.now().difference(savedAt) < _recordCacheDuration) {
      return cachedBody;
    }
    try {
      final body = await _getJson('/hadith/$safeBook/$safeNumber');
      final record = body['data'] is Map ? _asMap(body['data']) : body;
      if ((record['arabic'] ?? '').toString().trim().isEmpty) {
        throw const HadithApiException('لم يوفّر المصدر نصاً عربياً لهذا الرقم.');
      }
      await prefs.setString(key, jsonEncode({'savedAt': DateTime.now().toIso8601String(), 'body': record}));
      return record;
    } catch (error) {
      if (cachedBody != null && (cachedBody['arabic'] ?? '').toString().isNotEmpty) {
        return <String, dynamic>{...cachedBody, '_offline_cache': true};
      }
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> chapters(String book) async {
    if (!hadithApiBooks.any((entry) => entry.slug == book)) return const [];
    final response = await _getJson('/books/$book/chapters');
    return _findList(response).map(_asMap).where((entry) => entry.isNotEmpty).toList();
  }

  static Future<List<Map<String, dynamic>>> chapterNumbers(String book, String chapterSlug) async {
    if (!hadithApiBooks.any((entry) => entry.slug == book)) return const [];
    final response = await _getJson('/books/$book/chapters/${Uri.encodeComponent(chapterSlug)}');
    return _findList(response).map((entry) {
      if (entry is num || entry is String) return <String, dynamic>{'number': entry};
      return _asMap(entry);
    }).where((entry) => entry.isNotEmpty).toList();
  }

  static Future<Map<String, dynamic>> random([String? book]) async {
    final parameters = <String, String>{};
    if (book != null && hadithApiBooks.any((entry) => entry.slug == book)) parameters['book'] = book;
    final response = await _getJson('/random', parameters);
    return response['data'] is Map ? _asMap(response['data']) : response;
  }

  static Future<Map<String, dynamic>> topics() => _getJson('/topics');

  static Future<Map<String, dynamic>> topic(String slug) =>
      _getJson('/topics/${Uri.encodeComponent(slug)}');

  static String bookName(String slug) => hadithApiBooks
      .firstWhere((entry) => entry.slug == slug, orElse: () => const HadithBookInfo('', 'كتاب الحديث', ''))
      .arabicName;
}

class HadithLibraryPage extends StatefulWidget {
  const HadithLibraryPage({super.key});
  @override
  State<HadithLibraryPage> createState() => _HadithLibraryPageState();
}

class _HadithLibraryPageState extends State<HadithLibraryPage> {
  final TextEditingController _searchController = TextEditingController();
  String? _book;
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;
  bool _searched = false;
  bool _downloading = false;
  String? _error;
  String? _status;
  String _featuredCategory = 'الكل';
  bool _showAllFeatured = false;

  Future<void> _downloadSelectedBook() async {
    final selected = _book;
    if (selected == null) {
      setState(() => _error = 'اختر كتاباً من القائمة أولاً حتى نعرف أي مجموعة تريد تنزيلها.');
      return;
    }
    setState(() { _downloading = true; _error = null; _status = null; });
    try {
      final count = await HadithLibraryApi.downloadOfflineBook(selected);
      if (!mounted) return;
      setState(() { _status = 'تم حفظ ${HadithLibraryApi.bookName(selected)} على جهازك · $count حديثاً متاحاً للبحث دون إنترنت.'; _downloading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _downloading = false; });
    }
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() => _error = 'اكتب كلمة أو اسم راوٍ أو رقم حديث للبحث.');
      return;
    }
    setState(() { _loading = true; _error = null; _status = null; _searched = true; });
    try {
      final response = await HadithLibraryApi.search(query: query, book: _book, limit: 30);
      final list = HadithLibraryApi._findList(response);
      if (!mounted) return;
      setState(() { _results = list.map(HadithLibraryApi._asMap).toList(); _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  Future<void> _random() async {
    setState(() { _loading = true; _error = null; _searched = true; });
    try {
      final record = await HadithLibraryApi.random(_book);
      final book = (record['book_slug'] ?? record['collection_slug'] ?? record['book'] ?? record['collection'] ?? _book ?? 'bukhari').toString();
      final number = (record['number'] ?? record['hadith_number'] ?? record['printed_number'] ?? '').toString();
      if (number.isEmpty) throw const HadithApiException('لم يرجع المصدر رقم الحديث.');
      if (!mounted) return;
      setState(() { _results = [<String, dynamic>{...record, 'book': book, 'number': number}]; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  void _openResult(Map<String, dynamic> item) {
    final book = (item['book_slug'] ?? item['collection_slug'] ?? item['book'] ?? item['collection'] ?? _book ?? 'bukhari').toString();
    final number = (item['number'] ?? item['hadith_number'] ?? item['printed_number'] ?? item['hadith_no'] ?? item['n'] ?? '').toString();
    if (number.isEmpty || !hadithApiBooks.any((entry) => entry.slug == book)) {
      setState(() => _error = 'لم يحدد المصدر رقم الحديث أو اسم الكتاب بصورة صحيحة.');
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => HadithDetailPage(book: book, number: number)));
  }

  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final localFeatured = hadiths.where((item) =>
      _featuredCategory == 'الكل' || item.category == _featuredCategory).toList();
    return Scaffold(
    appBar: AppBar(
      title: const Text('مكتبة الحديث العربية'),
      actions: [
        IconButton(
          tooltip: 'تصفح موضوعات الحديث',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HadithTopicsPage())),
          icon: const Icon(Icons.category_rounded),
        ),
        IconButton(
          tooltip: 'تصفح أبواب الكتب',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithBooksPage(initialBook: _book))),
          icon: const Icon(Icons.menu_book_rounded),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF073A29), Color(0xFF0D6942)]),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _hadithGold.withValues(alpha: .35)),
          ),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(Icons.auto_stories_rounded, color: _hadithGold, size: 30), SizedBox(width: 10), Text('موسوعة الكتب الستة', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))]),
            SizedBox(height: 8),
            Text('ابحث في النصوص العربية المتاحة من صحيح البخاري وصحيح مسلم والسنن الأربعة، مع رقم الحديث والباب والراوي ودرجة الحديث ومصدر الحكم عند توفرها.', style: TextStyle(color: Colors.white70, height: 1.75)),
          ]),
        ),

        const SizedBox(height: 15),
        Card(
          color: _hadithSurface,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.auto_stories_rounded, color: _hadithGold),
                SizedBox(width: 8),
                Expanded(child: Text('زاد المكتبة · أحاديث مختارة', style: TextStyle(color: _hadithGold, fontWeight: FontWeight.w900, fontSize: 16))),
              ]),
              const SizedBox(height: 5),
              Text('${hadiths.length} حديثاً عربياً مختاراً مع مراجعها، متاحاً للقراءة دون تنزيل الكتب.', style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.6)),
              const SizedBox(height: 10),
              Wrap(spacing: 7, runSpacing: 7, children: [
                for (final category in hadithCategories)
                  ChoiceChip(
                    label: Text(category),
                    selected: _featuredCategory == category,
                    onSelected: (_) => setState(() => _featuredCategory = category),
                    selectedColor: const Color(0xFF145B39),
                    backgroundColor: const Color(0xFF18221C),
                    labelStyle: TextStyle(color: _featuredCategory == category ? Colors.white : Colors.white70, fontSize: 11),
                  ),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        for (final item in localFeatured.take(_showAllFeatured ? localFeatured.length : 5))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.category, style: const TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w800, fontSize: 11)),
                const SizedBox(height: 8),
                SelectableText(item.text, textDirection: TextDirection.rtl, textAlign: TextAlign.justify, style: const TextStyle(color: Colors.white, height: 1.9, fontSize: 17)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(item.source, textDirection: TextDirection.rtl, style: const TextStyle(color: _hadithGold, fontSize: 11, height: 1.5))),
                  IconButton(
                    tooltip: 'نسخ الحديث ومرجعه',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: '${item.text}\n${item.source}'));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الحديث ومرجعه')));
                    },
                    icon: const Icon(Icons.copy_rounded, color: Colors.white60, size: 18),
                  ),
                ]),
              ]),
            ),
          ),
        if (localFeatured.length > 5)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => setState(() => _showAllFeatured = !_showAllFeatured),
              icon: Icon(_showAllFeatured ? Icons.expand_less : Icons.expand_more),
              label: Text(_showAllFeatured ? 'عرض مختصر' : 'عرض جميع المختارات (${localFeatured.length})'),
            ),
          ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          value: _book,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'مجموعة الحديث', prefixIcon: Icon(Icons.library_books_rounded), border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('جميع الكتب الستة')),
            for (final book in hadithApiBooks) DropdownMenuItem<String?>(value: book.slug, child: Text(book.arabicName)),
          ],
          onChanged: _loading ? null : (value) => setState(() => _book = value),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchController,
          textDirection: TextDirection.rtl,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: 'ابحث بلفظ الحديث أو الراوي أو رقم مثل: البخاري 1',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: _hadithSurface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: _loading || _downloading ? null : _search, icon: const Icon(Icons.search), label: const Text('بحث في الأحاديث'))),
          const SizedBox(width: 8),
          OutlinedButton.icon(onPressed: _loading || _downloading ? null : _random, icon: const Icon(Icons.shuffle_rounded), label: const Text('عشوائي')),
        ]),
        const SizedBox(height: 10),
        Card(color: _hadithSurface, child: Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('تنزيل كتاب للعمل دون إنترنت', style: TextStyle(color: _hadithGold, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          const Text('اختر كتاباً من القائمة أعلاه ثم نزّله. كل كتاب يُحفظ مضغوطاً على الجهاز، ويصبح البحث والفتح متاحين دون اتصال.', style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.6)),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: _loading || _downloading ? null : _downloadSelectedBook,
            icon: _downloading ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.download_for_offline_rounded),
            label: Text(_downloading ? 'جارٍ تنزيل الكتاب...' : 'تنزيل الكتاب المحدد'),
          )),
          if (_status != null) Padding(padding: const EdgeInsets.only(top:6), child: Text(_status!, style: const TextStyle(color: Color(0xFF83D9A5), fontSize: 11, height: 1.5))),
        ]))),
        const SizedBox(height: 13),
        Row(children: [
          const Expanded(child: Text('تصفح الكتب والأبواب', style: TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w900, fontSize: 16))),
          TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithBooksPage(initialBook: _book))), child: const Text('عرض الكتب')),
        ]),
        for (final book in hadithApiBooks.where((item) => _book == null || item.slug == _book))
          Card(
            child: ListTile(
              leading: const CircleAvatar(backgroundColor: _hadithSurface, child: Icon(Icons.menu_book_rounded, color: _hadithGold)),
              title: Text(book.arabicName, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(book.displayName, style: const TextStyle(color: Colors.white60, fontSize: 11)),
              trailing: const Icon(Icons.chevron_left_rounded, color: _hadithGreen),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithBooksPage(initialBook: book.slug))),
            ),
          ),
        if (_loading) const Padding(padding: EdgeInsets.all(25), child: Center(child: CircularProgressIndicator(color: _hadithGreen))),
        if (_error != null) Container(margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFF392A12), borderRadius: BorderRadius.circular(14)), child: Text('$_error\nيمكنك إعادة المحاولة عند توفر الإنترنت.', style: const TextStyle(color: Colors.white, height: 1.6))),
        if (_searched && !_loading && _results.isEmpty && _error == null)
          const Padding(padding: EdgeInsets.all(24), child: Text('لم تظهر نتائج مطابقة لهذا البحث.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60))),
        if (_results.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('نتائج البحث · ${_results.length}', style: const TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w900)),
          for (final item in _results) _HadithSearchResultTile(item: item, onTap: () => _openResult(item)),
        ],
        const SizedBox(height: 16),
        const Text('يمكن تنزيل كل كتاب كاملاً على حدة ليصبح البحث والقراءة متاحين دون إنترنت. مصدر التنزيل: fawazahmed0/hadith-api؛ لا تُعرض درجة للحديث إذا لم يوفرها سجل المصدر. قد توجد فروق بين أرقام وترتيب الروايات والطبعات، لذلك لا يُعد هذا بديلاً عن مراجعة طبعة محققة.', style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
      ],
    ),
    );
  }
}

class _HadithSearchResultTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onTap;
  const _HadithSearchResultTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final book = (item['book_slug'] ?? item['collection_slug'] ?? item['book'] ?? item['collection'] ?? '').toString();
    final number = (item['number'] ?? item['hadith_number'] ?? item['printed_number'] ?? item['hadith_no'] ?? '').toString();
    final reference = '${HadithLibraryApi.bookName(book)} · الحديث رقم ${number.isEmpty ? '—' : number}';
    final rawPreview = (item['snippet'] ?? item['match'] ?? item['arabic'] ?? item['text'] ?? '').toString();
    final preview = _hasArabicText(rawPreview) ? rawPreview : 'افتح لعرض نص الحديث باللغة العربية.';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(reference, style: const TextStyle(color: _hadithGold, fontWeight: FontWeight.w900)),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(preview, maxLines: 4, overflow: TextOverflow.ellipsis, textAlign: TextAlign.start, style: const TextStyle(color: Colors.white, height: 1.8, fontSize: 16)),
            ],
            const SizedBox(height: 7),
            Row(children: [Expanded(child: Text(HadithLibraryApi.bookName(book), style: const TextStyle(color: Colors.white54, fontSize: 11))), const Icon(Icons.chevron_left, color: _hadithGreen)]),
          ]),
        ),
      ),
    );
  }
}

class HadithBooksPage extends StatefulWidget {
  final String? initialBook;
  const HadithBooksPage({super.key, this.initialBook});
  @override
  State<HadithBooksPage> createState() => _HadithBooksPageState();
}

class _HadithBooksPageState extends State<HadithBooksPage> {
  String? _selected;
  List<Map<String, dynamic>> _chapters = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialBook;
    if (_selected != null) _loadChapters();
  }

  Future<void> _loadChapters() async {
    final selected = _selected;
    if (selected == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      final data = await HadithLibraryApi.chapters(selected);
      if (!mounted) return;
      setState(() { _chapters = data; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  String _chapterSlug(Map<String, dynamic> item) => (item['slug'] ?? item['number'] ?? item['id'] ?? '').toString();
  String _chapterTitle(Map<String, dynamic> item) => _arabicChapterTitle(item);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('كتب الحديث وأبوابها')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('اختر الكتاب', style: TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w900, fontSize: 17)),
      const SizedBox(height: 8),
      for (final book in hadithApiBooks)
        Card(child: ListTile(
          selected: _selected == book.slug,
          leading: const Icon(Icons.library_books_rounded, color: _hadithGold),
          title: Text(book.arabicName),
          subtitle: Text(book.displayName, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          trailing: Icon(_selected == book.slug ? Icons.expand_less : Icons.chevron_left, color: _hadithGreen),
          onTap: () { setState(() { _selected = book.slug; _chapters = []; }); _loadChapters(); },
        )),
      if (_selected != null) ...[
        const SizedBox(height: 12),
        Text('أبواب ${HadithLibraryApi.bookName(_selected!)}', style: const TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w900, fontSize: 17)),
        if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: _hadithGreen))),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
        for (final chapter in _chapters)
          Card(child: ListTile(
            title: Text(_chapterTitle(chapter)),
            subtitle: Text('الباب ${_chapterSlug(chapter)}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
            trailing: const Icon(Icons.chevron_left, color: _hadithGreen),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithChapterPage(book: _selected!, chapter: chapter))),
          )),
      ],
      const SizedBox(height: 12),
      const Text('تُعرض الأبواب بحسب فهرس المصدر، ويُفتح نص الحديث الكامل عند اختيار رقمه.', style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
    ]),
  );
}

class HadithChapterPage extends StatefulWidget {
  final String book;
  final Map<String, dynamic> chapter;
  const HadithChapterPage({super.key, required this.book, required this.chapter});
  @override
  State<HadithChapterPage> createState() => _HadithChapterPageState();
}

class _HadithChapterPageState extends State<HadithChapterPage> {
  List<Map<String, dynamic>> _numbers = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final slug = (widget.chapter['slug'] ?? widget.chapter['number'] ?? widget.chapter['id'] ?? '').toString();
    try {
      final rows = await HadithLibraryApi.chapterNumbers(widget.book, slug);
      if (!mounted) return;
      setState(() { _numbers = rows; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  String _number(Map<String, dynamic> item) => (item['number'] ?? item['hadith_number'] ?? item['printed_number'] ?? item['n'] ?? '').toString();
  bool _served(Map<String, dynamic> item) {
    final raw = item['served'] ?? item['available'] ?? item['is_available'];
    return raw == true || raw == 1 || raw == 'true' || raw == '1' || raw == null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_arabicChapterTitle(widget.chapter))),
    body: _loading
        ? const Center(child: CircularProgressIndicator(color: _hadithGreen))
        : _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center)))
            : ListView(padding: const EdgeInsets.all(16), children: [
                Text(HadithLibraryApi.bookName(widget.book), style: const TextStyle(color: _hadithGold, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                for (final item in _numbers)
                  Card(child: ListTile(
                    leading: const CircleAvatar(backgroundColor: _hadithSurface, child: Icon(Icons.format_list_numbered, color: _hadithGreen)),
                    title: Text('الحديث رقم ${_number(item).isEmpty ? '—' : _number(item)}'),
                    subtitle: Text(_served(item) ? 'متاح للقراءة' : 'غير متاح من واجهة البيانات', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    trailing: Icon(_served(item) ? Icons.chevron_left : Icons.lock_outline, color: _hadithGreen),
                    onTap: _served(item) && _number(item).isNotEmpty
                        ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithDetailPage(book: widget.book, number: _number(item))))
                        : null,
                  )),
                if (_numbers.isEmpty) const Text('لم يرجع المصدر أرقاماً لهذا الباب.', style: TextStyle(color: Colors.white60)),
              ]),
  );
}


class HadithTopicsPage extends StatefulWidget {
  const HadithTopicsPage({super.key});
  @override
  State<HadithTopicsPage> createState() => _HadithTopicsPageState();
}

class _HadithTopicsPageState extends State<HadithTopicsPage> {
  List<Map<String, dynamic>> _topics = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await HadithLibraryApi.topics();
      if (!mounted) return;
      setState(() {
        _topics = HadithLibraryApi._findList(response)
            .map(HadithLibraryApi._asMap)
            .where((item) => item.isNotEmpty)
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('موضوعات الأحاديث')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('تصفح الأحاديث حسب الموضوع، حتى دون اتصال بالإنترنت.', style: TextStyle(color: Colors.white70, height: 1.7)),
        const SizedBox(height: 12),
        const Text('موضوعات جاهزة داخل التطبيق', style: TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 6),
        for (final category in hadithCategories.skip(1))
          Card(child: ListTile(
            leading: const CircleAvatar(backgroundColor: _hadithSurface, child: Icon(Icons.bookmark_rounded, color: _hadithGold)),
            title: Text(category, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${hadiths.where((item) => item.category == category).length} أحاديث مختارة'),
            trailing: const Icon(Icons.chevron_left, color: _hadithGreen),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => HadithTopicPage(slug: '', title: category, localCategory: category),
            )),
          )),
        const SizedBox(height: 12),
        const Text('فهرس الموضوعات الموسّع', style: TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w900, fontSize: 16)),
        if (_loading) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator(color: _hadithGreen))),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('تعذّر تحديث الفهرس من المصدر حالياً. الموضوعات الجاهزة أعلاه ما زالت متاحة.\n${_error!}', style: const TextStyle(color: Colors.orangeAccent, height: 1.6, fontSize: 12)),
          ),
        for (final entry in _topics.asMap().entries)
          Card(child: ListTile(
            leading: const Icon(Icons.category_rounded, color: _hadithGold),
            title: Text(_arabicTopicTitle(entry.value, entry.key)),
            subtitle: Text('${entry.value['hadith_count'] ?? entry.value['count'] ?? '—'} حديثاً في فهرس المصدر'),
            trailing: const Icon(Icons.chevron_left, color: _hadithGreen),
            onTap: () {
              final item = entry.value;
              final slug = (item['slug'] ?? item['code'] ?? item['id'] ?? '').toString();
              if (slug.isEmpty) return;
              final title = _arabicTopicTitle(item, entry.key);
              Navigator.push(context, MaterialPageRoute(builder: (_) => HadithTopicPage(slug: slug, title: title)));
            },
          )),
        if (!_loading && _topics.isEmpty && _error == null)
          const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد موضوعات موسّعة متاحة حالياً؛ استخدم الموضوعات الجاهزة أعلاه.', style: TextStyle(color: Colors.white60))),
        const SizedBox(height: 12),
        const Text('الأحاديث المحلية المختارة مرفقة بمراجع الكتب وأرقام الروايات كما هي في قاعدة محتوى التطبيق.', style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
      ],
    ),
  );
}

class HadithTopicPage extends StatefulWidget {
  final String slug;
  final String title;
  final String? localCategory;
  const HadithTopicPage({super.key, required this.slug, required this.title, this.localCategory});
  @override
  State<HadithTopicPage> createState() => _HadithTopicPageState();
}

class _HadithTopicPageState extends State<HadithTopicPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.localCategory == null) {
      _load();
    } else {
      _loading = false;
    }
  }

  Future<void> _load() async {
    try {
      final response = await HadithLibraryApi.topic(widget.slug);
      if (!mounted) return;
      setState(() {
        _items = HadithLibraryApi._findList(response).map(HadithLibraryApi._asMap).where((item) => item.isNotEmpty).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  String _book(Map<String, dynamic> item) => (item['book_slug'] ?? item['collection_slug'] ?? item['book'] ?? item['collection'] ?? '').toString();
  String _number(Map<String, dynamic> item) => (item['number'] ?? item['hadith_number'] ?? item['printed_number'] ?? item['hadith_no'] ?? '').toString();

  @override
  Widget build(BuildContext context) {
    final localItems = widget.localCategory == null
        ? const <HadithItem>[]
        : hadiths.where((item) => item.category == widget.localCategory).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _hadithGreen))
          : widget.localCategory != null
              ? ListView(padding: const EdgeInsets.all(16), children: [
                  Text('${localItems.length} أحاديث مختارة في هذا الباب', style: const TextStyle(color: Color(0xFF75D69D), fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  for (final item in localItems)
                    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SelectableText(item.text, textDirection: TextDirection.rtl, textAlign: TextAlign.justify, style: const TextStyle(color: Colors.white, height: 1.9, fontSize: 18)),
                      const SizedBox(height: 10),
                      Text(item.source, style: const TextStyle(color: _hadithGold, fontSize: 11, height: 1.6)),
                    ]))),
                ])
              : _error != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذّر جلب أحاديث الموضوع من المصدر.\n${_error!}', textAlign: TextAlign.center)))
                  : ListView(padding: const EdgeInsets.all(16), children: [
                      if (_items.isEmpty) const Text('لا توجد أحاديث مرتبطة بهذا الموضوع في استجابة المصدر.'),
                      for (final item in _items)
                        Card(child: ListTile(
                          title: Text('${HadithLibraryApi.bookName(_book(item))} · الحديث رقم ${_number(item).isEmpty ? '—' : _number(item)}'),
                          subtitle: Text(
                            _hasArabicText((item['snippet'] ?? item['arabic'] ?? item['text'] ?? '').toString())
                                ? (item['snippet'] ?? item['arabic'] ?? item['text']).toString()
                                : 'افتح لعرض نص الحديث باللغة العربية.',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_left, color: _hadithGreen),
                          onTap: hadithApiBooks.any((book) => book.slug == _book(item)) && _number(item).isNotEmpty
                              ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithDetailPage(book: _book(item), number: _number(item))))
                              : null,
                        )),
                    ]),
    );
  }
}

class HadithDetailPage extends StatefulWidget {
  final String book;
  final String number;
  const HadithDetailPage({super.key, required this.book, required this.number});
  @override
  State<HadithDetailPage> createState() => _HadithDetailPageState();
}

class _HadithDetailPageState extends State<HadithDetailPage> {
  Map<String, dynamic>? _record;
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final item = await HadithLibraryApi.hadith(widget.book, widget.number);
      if (!mounted) return;
      setState(() { _record = item; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  String _asText(dynamic value) => value == null ? '' : value.toString().trim();
  Map<String, dynamic> _map(dynamic value) => HadithLibraryApi._asMap(value);

  @override
  Widget build(BuildContext context) {
    final record = _record ?? const <String, dynamic>{};
    final chapter = _map(record['chapter']);
    final grade = _map(record['grade']);
    final source = _map(record['source']);
    final licence = _map(record['licence'] ?? record['license']);
    final gradeLabel = _asText(grade['label']).isNotEmpty ? _asText(grade['label']) : _asText(record['grade_label']);
    final grader = _asText(grade['grader']).isNotEmpty ? _asText(grade['grader']) : _asText(record['grader']);
    final basis = _asText(grade['basis']).isNotEmpty ? _asText(grade['basis']) : _asText(record['grade_basis']);
    final arabic = _asText(record['arabic'] ?? record['text_ar'] ?? record['matn']);
    final reference = '${HadithLibraryApi.bookName(widget.book)} · الحديث رقم ${widget.number}';
    final chapterTitle = _arabicChapterTitle({
      ...chapter,
      'title': chapter['title'] ?? chapter['name'] ?? record['chapter_title'],
    });
    final canonical = _asText(record['canonical']);
    final confirmed = record['confirmed_in_sources'];
    final allGraders = _map(grade['all_graders']);
    return Scaffold(
      appBar: AppBar(
        title: const Text('نص الحديث وتخريجه'),
        actions: [
          if (arabic.isNotEmpty)
            IconButton(
              tooltip: 'نسخ الحديث ومراجعه',
              onPressed: () {
                final copyText = '$reference\n\n$arabic\n\n${gradeLabel.isEmpty ? '' : 'الدرجة: $gradeLabel — $grader\n'}${canonical.isEmpty ? '' : canonical}';
                Clipboard.setData(ClipboardData(text: copyText));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الحديث وبياناته')));
              },
              icon: const Icon(Icons.copy_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _hadithGreen))
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(22), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة'))])))
              : ListView(padding: const EdgeInsets.fromLTRB(17, 15, 17, 28), children: [
                  Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF073A29), Color(0xFF0D6942)]), borderRadius: BorderRadius.circular(20)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(reference, style: const TextStyle(color: _hadithGold, fontWeight: FontWeight.w900, fontSize: 17)),
                      const SizedBox(height: 8),
                      Text(HadithLibraryApi.bookName(widget.book), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      if (chapterTitle != 'باب من أبواب الكتاب') ...[
                        const SizedBox(height: 5),
                        Text('الباب: $chapterTitle', style: const TextStyle(color: Colors.white70, height: 1.5)),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Card(child: Padding(padding: const EdgeInsets.all(18), child: SelectableText(arabic, textAlign: TextAlign.justify, textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.white, height: 2.1, fontSize: 21)))),
                  if (_asText(record['narrator']).isNotEmpty || _asText(record['companion']).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _HadithMetaCard(title: 'الراوي', value: _asText(record['narrator']).isNotEmpty ? _asText(record['narrator']) : _asText(record['companion'])),
                  ],
                  if (gradeLabel.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _HadithMetaCard(title: 'درجة الحديث', value: '$gradeLabel${grader.isEmpty ? '' : ' — $grader'}${basis.isEmpty ? '' : '\n$basis'}'),
                  ],
                  if (allGraders.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _HadithMetaCard(title: 'أقوال المحققين في المصدر', value: allGraders.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n')),
                  ],
                  if (confirmed is num) ...[
                    const SizedBox(height: 10),
                    _HadithMetaCard(title: 'المقابلة مع نسخ أخرى', value: '$confirmed مصدر/نسخة وافقت النص في عملية المقابلة. هذا الرقم ليس حكماً على درجة الحديث.'),
                  ],
                  if (_asText(record['status']).isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _HadithMetaCard(title: 'حالة السجل', value: _asText(record['status']) == 'under_review' ? 'هذا السجل قيد المراجعة في المصدر.' : _asText(record['status'])),
                  ],
                  if (record['_offline_cache'] == true) ...[
                    const SizedBox(height: 10),
                    const _HadithMetaCard(title: 'وضع القراءة', value: 'تعذّر الاتصال؛ عُرضت النسخة المحفوظة على هذا الجهاز.'),
                  ],
                  const SizedBox(height: 12),
                  _HadithMetaCard(title: 'مصدر النص العربي', value: '${_asText(source['name']).isEmpty ? (_asText(record['source_name']).isEmpty ? 'المصدر المسجل في خدمة الحديث' : _asText(record['source_name'])) : source['name']}${_asText(source['edition']).isEmpty ? '' : '\nالطبعة/المجموعة: ${source['edition']}'}'),
                  if (licence.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _HadithMetaCard(title: 'الترخيص', value: _asText(_map(licence['arabic_text'])['name']).isEmpty ? 'راجع الترخيص المحدد لدى المصدر.' : _asText(_map(licence['arabic_text'])['name'])),
                  ],
                  if (canonical.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _HadithMetaCard(title: 'صفحة الحديث الأصلية', value: canonical),
                  ],
                  const SizedBox(height: 12),
                  const Text('تنبيه علمي: عرض الدرجة هنا نقلٌ عن المصدر مع اسم من نسب إليه الحكم. وقد تختلف أحكام المحدّثين؛ لا يُستنبط حكم شرعي من التطبيق وحده، ويُرجع في الفتوى إلى أهل العلم.', style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.8)),
                ]),
    );
  }
}

class _HadithMetaCard extends StatelessWidget {
  final String title;
  final String value;
  const _HadithMetaCard({required this.title, required this.value});
  @override
  Widget build(BuildContext context) => Card(
    color: _hadithSurface,
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: _hadithGold, fontWeight: FontWeight.w900, fontSize: 13)),
      const SizedBox(height: 6),
      SelectableText(value, textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.white70, height: 1.65, fontSize: 13)),
    ])),
  );
}
