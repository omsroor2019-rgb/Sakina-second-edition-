import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakinah/assistant.dart';
import 'package:sakinah/data.dart';
import 'package:sakinah/extra_pages.dart';
import 'package:sakinah/hadith_library.dart';
import 'package:sakinah/seasonal_devotions.dart';
import 'package:sakinah/main.dart' as app;

void main() {
  test('Offline Madani Mushaf ships all 604 page PNG assets', () {
    final directory = Directory('assets/mushaf/pages');
    expect(directory.existsSync(), isTrue, reason: 'Run tool/prepare_mushaf_assets.sh before testing.');
    final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('.png')).toList();
    expect(files, hasLength(604));
    for (var page = 1; page <= 604; page++) {
      final file = File('${directory.path}/$page.png');
      expect(file.existsSync(), isTrue, reason: 'Missing Mushaf page $page');
      final bytes = file.openSync();
      final signature = bytes.readSync(8);
      bytes.closeSync();
      expect(signature, <int>[137, 80, 78, 71, 13, 10, 26, 10], reason: 'Invalid PNG for Mushaf page $page');
      expect(file.lengthSync(), greaterThan(1000), reason: 'Truncated Mushaf page $page');
    }
  });

  test('Quran chapter index contains all 114 chapters and 6236 verses', () {
    expect(surahs, hasLength(114));
    expect(surahs.fold<int>(0, (sum, s) => sum + s.verses), 6236);
    expect(surahs.first.name, 'الفاتحة');
    expect(surahs.last.name, 'الناس');
  });

  test('Arabic Quran search normalizes tashkeel and common letter variants', () {
    expect(normalizeArabic('إِنَّ اللَّهَ'), normalizeArabic('ان الله'));
    expect(normalizeArabic('هَٰذَا'), normalizeArabic('هذا'));
    expect(normalizeArabic('مُوسَى'), normalizeArabic('موسي'));
    expect(normalizeArabic('رحمة'), isNot(normalizeArabic('رحمه')));
  });

  test('Ali Jaber audio uses the verified MP3Quran full-surah directory', () {
    expect(
      app.AudioLibrary.surahAudioUrl(1, 'mp3quran_ali_jaber'),
      'https://cdn.mp3quran.net/audio/ali-jaber/r1/001.mp3',
    );
    expect(
      app.AudioLibrary.surahAudioUrl(114, 'mp3quran_ali_jaber'),
      'https://cdn.mp3quran.net/audio/ali-jaber/r1/114.mp3',
    );
  });

  test('AlQuran Cloud fallback readers use the documented surah audio route', () {
    expect(
      app.AudioLibrary.surahAudioUrl(1, 'ar.alafasy'),
      'https://cdn.islamic.network/quran/audio-surah/128/ar.alafasy/1.mp3',
    );
    expect(
      app.AudioLibrary.surahAudioUrl(1, 'ar.sudais'),
      'https://cdn.islamic.network/quran/audio-surah/192/ar.sudais/1.mp3',
    );
  });

  test('Static reciters have unique editions, valid sources and correct bitrates', () {
    // The built-in fallback catalogue contains nine AlQuran Cloud readers
    // plus Ali Jaber, whose verified full-surah recordings come from MP3Quran.
    expect(reciters, hasLength(10));
    expect(reciters.map((r) => r['edition']).toSet(), hasLength(reciters.length));

    expect(
      reciters.singleWhere((r) => r['name'] == 'علي جابر'),
      containsPair('edition', 'mp3quran_ali_jaber'),
    );
    final aliJaber = reciters.singleWhere((r) => r['name'] == 'علي جابر');
    expect(aliJaber['source'], 'mp3quran_fallback');
    expect(aliJaber['bitrate'], 'API');

    final alQuranReaders = reciters.where((r) => r['source'] == 'alquran').toList();
    expect(alQuranReaders, hasLength(9));
    expect(alQuranReaders.every((r) => r['bitrate'] != 'API'), isTrue);
    expect(
      reciters.map((r) => r['name']).toSet(),
      containsAll(['مشاري العفاسي', 'سعود الشريم', 'عبدالرحمن السديس']),
    );
    expect(reciters.firstWhere((r) => r['edition'] == 'ar.alafasy')['bitrate'], '128');
    expect(reciters.firstWhere((r) => r['edition'] == 'ar.shuraim')['bitrate'], '128');
    expect(reciters.firstWhere((r) => r['edition'] == 'ar.sudais')['bitrate'], '192');
  });

  test('Manual prayer times match the approved Al Mukalla schedule', () {
    final date = DateTime(2026, 11, 22);
    final times = app.ApprovedPrayerSchedule.forDate(date);
    expect(times.map((entry) => '${entry.key} ${entry.value.hour.toString().padLeft(2, "0")}:${entry.value.minute.toString().padLeft(2, "0")}').toList(), [
      'الفجر 04:31',
      'الشروق 05:46',
      'الظهر 11:30',
      'العصر 14:46',
      'المغرب 17:11',
      'العشاء 18:41',
    ]);
    expect(app.ApprovedPrayerSchedule.nextPrayer(DateTime(2026, 11, 22, 4, 20)).key, 'الفجر');
    expect(app.ApprovedPrayerSchedule.nextPrayer(DateTime(2026, 11, 22, 17, 30)).key, 'العشاء');
    expect(app.ApprovedPrayerSchedule.nextPrayer(DateTime(2026, 11, 22, 20, 0)).key, 'الفجر');
  });

  test('Optional AI endpoint refuses cleartext and credential-bearing URLs', () {
    expect(isSecureSakinaAiEndpoint('https://api.example.com/answer'), isTrue);
    expect(isSecureSakinaAiEndpoint('http://api.example.com/answer'), isFalse);
    expect(isSecureSakinaAiEndpoint('https:///answer'), isFalse);
    expect(isSecureSakinaAiEndpoint('https://user:pass@api.example.com/answer'), isFalse);
    expect(isSecureSakinaAiEndpoint('https://api.example.com/answer#fragment'), isFalse);
  });

  test('Optional AI endpoint accepts only valid HTTPS origins', () {
    expect(isSecureSakinaAiEndpoint('https://api.example.com/answer'), isTrue);
    expect(isSecureSakinaAiEndpoint('http://api.example.com/answer'), isFalse);
    expect(isSecureSakinaAiEndpoint('https:///answer'), isFalse);
    expect(isSecureSakinaAiEndpoint('https://user:pass@api.example.com/answer'), isFalse);
    expect(isSecureSakinaAiEndpoint('https://api.example.com/answer#fragment'), isFalse);
  });

  test('Audio downloads require HTTPS and reject embedded credentials', () {
    expect(app.isSecureAudioUrl('https://cdn.example.com/audio.mp3'), isTrue);
    expect(app.isSecureAudioUrl('http://cdn.example.com/audio.mp3'), isFalse);
    expect(app.isSecureAudioUrl('https:///audio.mp3'), isFalse);
    expect(app.isSecureAudioUrl('https://user:pass@cdn.example.com/audio.mp3'), isFalse);
  });

  test('Reciter cache paths reject traversal and unsafe path segments', () {
    expect(app.isSafeReciterEdition('ar.alafasy'), isTrue);
    expect(app.isSafeReciterEdition('mp3quran_v4_reader/riwayah'), isTrue);
    expect(app.isSafeReciterEdition('../outside'), isFalse);
    expect(app.isSafeReciterEdition('reader/../../outside'), isFalse);
    expect(app.isSafeReciterEdition(r'reader\outside'), isFalse);
  });

  test('Sakinah launcher icon source is present and no logo wallpaper is bundled', () {
    final icon = File('assets/images/sakinah_app_logo.png');
    expect(icon.existsSync(), isTrue);
    expect(icon.lengthSync(), greaterThan(10000));
    expect(File('assets/images/sakinah_background.webp').existsSync(), isFalse);
  });

  test('Hadith library module and app identity assets are present', () {
    expect(File('lib/hadith_library.dart').existsSync(), isTrue);
    expect(File('assets/images/sakinah_app_logo.png').existsSync(), isTrue);
    expect(File('SAKINA-APP-LOGO.png').existsSync(), isTrue);
  });

  test('SAKINA 2.4 global modules and attribution files are present', () {
    expect(File('lib/global_prayer_engine.dart').existsSync(), isTrue);
    expect(File('lib/islamic_content.dart').existsSync(), isTrue);
    expect(File('lib/assistant.dart').existsSync(), isTrue);
    expect(File('CONTENT_ATTRIBUTION_AR.md').existsSync(), isTrue);
    expect(File('licenses/HADITH_API_UNLICENSE.txt').existsSync(), isTrue);
  });

  test('Hadith API catalogue contains the six named collections', () {
    expect(hadithApiBooks, hasLength(6));
    expect(hadithApiBooks.map((book) => book.slug).toSet(), containsAll([
      'bukhari', 'muslim', 'abudawud', 'tirmidhi', 'nasai', 'ibnmajah',
    ]));
    expect(hadithApiBooks.every((book) => book.arabicName.isNotEmpty && book.displayName.isNotEmpty), isTrue);
  });

  test('Seasonal devotions includes Rajab, Shaban and Ramadan sections', () {
    expect(seasonalMonths.map((m) => m.id), ['rajab', 'shaban', 'ramadan']);
    expect(seasonalMonths.every((m) => m.tasks.length >= 5), isTrue);
    expect(seasonalMonths.every((m) => m.entries.length >= 8), isTrue);
    expect(seasonalMonths.every((m) =>
      m.entries.every((entry) => entry.title.isNotEmpty &&
        entry.text.trim().isNotEmpty && entry.source.trim().isNotEmpty)), isTrue);
  });

  test('Seasonal content distinguishes established practices from weak reports', () {
    final rajab = seasonalMonths.firstWhere((m) => m.id == 'rajab');
    expect(rajab.notice, contains('لا يثبت حديث صحيح'));
    expect(rajab.entries.any((entry) =>
      entry.title == 'تنبيه حول دعاء مشهور' &&
      entry.text.contains('حديث ضعيف')), isTrue);

    final shaban = seasonalMonths.firstWhere((m) => m.id == 'shaban');
    expect(shaban.entries.any((entry) => entry.source.contains('البخاري 1969')), isTrue);

    final ramadan = seasonalMonths.firstWhere((m) => m.id == 'ramadan');
    expect(ramadan.entries.any((entry) => entry.title == 'دعاء ليلة القدر'), isTrue);
    expect(ramadan.entries.any((entry) => entry.title == 'دعاء الإفطار'), isTrue);
  });

  test('Adhkar, hadiths and supplications are present', () {
    expect(adhkar, isNotEmpty);
    expect(hadiths, isNotEmpty);
    expect(duas, isNotEmpty);
    expect(adhkarCategories, containsAll(['أذكار الصباح والمساء', 'أذكار الصلاة', 'أذكار بعد الصلاة', 'أذكار النوم', 'أذكار السفر', 'أذكار المسجد']));
    expect(hadithCategories, contains('الأخلاق والمعاملة'));
    expect(duaCategories, contains('أدعية من القرآن'));
    expect(adhkar.length, greaterThanOrEqualTo(30));
    expect(hadiths.length, greaterThanOrEqualTo(20));
    expect(duas.length, greaterThanOrEqualTo(18));
    expect(duaCategories, containsAll(['الهم والكرب', 'الهداية والثبات', 'الوالدان والأسرة', 'الرزق والخير', 'قبول العمل', 'الصبر والثبات']));
    expect(adhkar.every((item) => item.text.trim().isNotEmpty && item.source.trim().isNotEmpty), isTrue);
    expect(adhkar.every((item) => adhkarCategories.contains(item.category)), isTrue);
    expect(hadiths.every((item) => item.text.trim().isNotEmpty && item.source.trim().isNotEmpty), isTrue);
    expect(hadiths.every((item) => hadithCategories.contains(item.category)), isTrue);
    expect(duas.every((item) => item.text.trim().isNotEmpty && item.source.trim().isNotEmpty), isTrue);
    expect(duas.every((item) => duaCategories.contains(item.category) && duaCategories.contains(item.topic)), isTrue);
  });
}
