import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'islamic_content.dart';
import 'hadith_library.dart';

class _Knowledge {
  final String title, text, reference, kind;
  const _Knowledge(this.title, this.text, this.reference, this.kind);
}
class _ChatMessage {
  final bool fromUser;
  final String text;
  final List<_Knowledge> sources;
  const _ChatMessage(this.fromUser, this.text, [this.sources = const []]);
}

bool isSecureSakinaAiEndpoint(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.scheme.toLowerCase() == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasFragment;
}

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});
  @override State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  static const _remoteConsentKey = 'sakina_ai_remote_consent_host';

  Future<bool> _confirmRemoteConsent(Uri endpoint) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_remoteConsentKey) == endpoint.host) return true;
    if (!mounted) return false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إرسال السؤال إلى خادم خارجي؟'),
        content: Text(
          'عند الموافقة سيُرسل نص سؤالك ومقاطع المصادر المطابقة إلى خادم HTTPS على النطاق ${endpoint.host}. '
          'لن يُرسل موقعك أو ملفاتك المحلية. يمكنك المتابعة بالبحث المحلي دون إرسال أي شيء.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('البحث على الجهاز فقط'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('أوافق على الإرسال'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      await prefs.setString(_remoteConsentKey, endpoint.host);
      return true;
    }
    return false;
  }

  Future<void> _revokeRemoteConsent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_remoteConsentKey);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء موافقة الإرسال الخارجي.')),
      );
    }
  }
  static const endpoint = String.fromEnvironment('SAKINA_AI_ENDPOINT');

  Uri? get _secureEndpoint =>
      isSecureSakinaAiEndpoint(endpoint) ? Uri.parse(endpoint) : null;

  final input = TextEditingController();
  final scroll = ScrollController();
  final messages = <_ChatMessage>[
    const _ChatMessage(false, 'مرحباً بك في مساعد سكينة. أبحث لك في الأذكار والأحاديث والأدعية وأعرض المراجع المتاحة. لا أُصدر فتوى ولا أنسب حديثاً بلا مصدر.'),
  ];
  List<_Knowledge> knowledge = [];
  bool loading = true, sending = false;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final list = <_Knowledge>[];
    try {
      final azkar = await HisnMuslimStore.load();
      for (final z in azkar) {
        list.add(_Knowledge(z.title, z.text, z.source, 'ذكر'));
      }
    } catch (_) {}
    for (final h in hadiths) list.add(_Knowledge('حديث مختار', h.text, h.source, 'حديث'));
    for (final d in duas) list.add(_Knowledge(d.title, d.text, d.source, 'دعاء'));
    if (mounted) setState(() { knowledge = list; loading = false; });
  }

  String normalize(String s) => s.toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');

  List<({int score, _Knowledge item})> retrieve(String query) {
    final tokens = normalize(query).split(RegExp(r'\s+')).where((v) => v.length > 1).toSet();
    final found = <({int score, _Knowledge item})>[];
    for (final item in knowledge) {
      final hay = normalize('${item.title} ${item.text} ${item.reference}');
      var score = 0;
      for (final token in tokens) { if (hay.contains(token)) score += token.length > 4 ? 3 : 1; }
      if (score > 0) found.add((score: score, item: item));
    }
    found.sort((a,b) => b.score.compareTo(a.score));
    return found.take(4).toList();
  }


  Future<void> send([String? suggestion]) async {
    final question = (suggestion ?? input.text).trim();
    if (question.isEmpty || sending) return;
    if (question.length > 1200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اجعل السؤال 1200 حرف أو أقل.')),
      );
      return;
    }
    input.clear();
    setState(() { messages.add(_ChatMessage(true, question)); sending = true; });
    await _scrollBottom();
    final found = retrieve(question);
    final sources = found.map((e) => e.item).toList();
    try {
      final downloadedHadiths = await HadithLibraryApi.searchDownloadedBooks(question, limit: 4);
      for (final record in downloadedHadiths) {
        final text = (record['arabic'] ?? '').toString();
        if (text.trim().isEmpty) continue;
        final reference = (record['reference'] ?? 'مصدر الحديث').toString();
        if (sources.any((item) => item.text == text)) continue;
        sources.add(_Knowledge(reference, text, reference, 'حديث من كتاب محفوظ دون إنترنت'));
      }
    } catch (_) {
      // Keep the local adhkar/selected hadith/supplication search available.
    }
    var answer = sources.isEmpty
        ? 'لم أجد نصاً موثقاً مطابقاً في المكتبة المحلية. جرّب كلمات أكثر تحديداً أو نزّل كتاب الحديث المطلوب من المكتبة. لن أخمّن في مسألة دينية لا أملك لها مرجعاً.'
        : 'وجدت نصوصاً قريبة من سؤالك في مكتبة سكينة. الوضع الافتراضي هو بحث واسترجاع محلي للمصادر، وليس نموذجاً توليدياً أو فتوى. اقرأ النصوص ومراجعها أدناه.';
    final secureEndpoint = _secureEndpoint;
    if (secureEndpoint != null &&
        await _confirmRemoteConsent(secureEndpoint)) {
      final client = http.Client();
      try {
        final request = http.Request('POST', secureEndpoint)
          ..followRedirects = false
          ..maxRedirects = 0
          ..headers.addAll(const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          })
          ..body = jsonEncode({
            'question': question,
            'language': 'ar',
            'context': sources.map((e) => {
              'title': e.title,
              'text': e.text,
              'reference': e.reference,
              'kind': e.kind,
            }).toList(),
          });
        final streamed = await client.send(request).timeout(const Duration(seconds: 35));
        if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
          throw Exception('HTTP ${streamed.statusCode}');
        }
        final responseBytes = <int>[];
        await for (final chunk in streamed.stream.timeout(const Duration(seconds: 35))) {
          if (responseBytes.length + chunk.length > 256 * 1024) {
            throw const FormatException('استجابة الخادم أكبر من الحد المسموح.');
          }
          responseBytes.addAll(chunk);
        }
        final body = jsonDecode(utf8.decode(responseBytes)) as Map<String, dynamic>;
        final generated = (body['answer'] ?? '').toString().trim();
        if (generated.isNotEmpty && generated.length <= 16000) answer = generated;
      } catch (_) {
        // Retain the local, source-backed answer if the remote endpoint is unavailable.
      } finally {
        client.close();
      }
    }
    if (!mounted) return;
    setState(() { messages.add(_ChatMessage(false, answer, sources)); sending = false; });
    await _scrollBottom();
  }

  Future<void> _scrollBottom() async {
    await Future<void>.delayed(const Duration(milliseconds: 70));
    if (scroll.hasClients) await scroll.animateTo(scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
  }
  @override void dispose() { input.dispose(); scroll.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مساعد سكينة الذكي'), actions: [
      if (_secureEndpoint != null)
        IconButton(
          tooltip: 'إلغاء موافقة الإرسال الخارجي',
          onPressed: _revokeRemoteConsent,
          icon: const Icon(Icons.shield_outlined),
        ),
      IconButton(onPressed: sending ? null : () => setState(() {
        messages..clear()..add(const _ChatMessage(false, 'بدأنا محادثة جديدة. اسأل عن ذكر أو حديث أو دعاء.'));
      }), icon: const Icon(Icons.delete_sweep_outlined)),
    ]),
    body: Column(children: [
      Container(margin: const EdgeInsets.fromLTRB(13,10,13,7), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFF102817), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF286B48))),
        child: Row(children: [
          const Icon(Icons.verified_user_outlined, color: Color(0xFF83D9A5)), const SizedBox(width: 8),
          Expanded(child: Text(
            endpoint.isEmpty
                ? 'بحث موثق يعمل دون إنترنت بعد تنزيل المكتبة · التوليد الحواري يحتاج خادماً آمناً'
                : _secureEndpoint == null
                    ? 'تم تعطيل الاتصال الخارجي: عنوان الخادم يجب أن يستخدم HTTPS صالحاً.'
                    : 'الإرسال إلى خادم HTTPS يتطلب موافقتك المسبقة.',
            style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
          )),
        ])),
      if (loading) const LinearProgressIndicator(minHeight: 2),
      Expanded(child: ListView.builder(controller: scroll, padding: const EdgeInsets.all(12),
        itemCount: messages.length + (sending ? 1 : 0), itemBuilder: (context, i) {
          if (sending && i == messages.length) return const Padding(padding: EdgeInsets.all(12), child: Text('أبحث في المصادر…', style: TextStyle(color: Colors.white60)));
          final m = messages[i];
          return Align(alignment: m.fromUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: Container(constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .88),
              margin: const EdgeInsets.symmetric(vertical:5), padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: m.fromUser ? const Color(0xFF155B39) : const Color(0xFF151D18),
                borderRadius: BorderRadius.circular(16), border: Border.all(color: m.fromUser ? const Color(0xFF2D8054) : const Color(0xFF293A30))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.text, style: const TextStyle(color: Colors.white, height: 1.65)),
                if (m.sources.isNotEmpty) ...[
                  const Divider(color: Color(0xFF35483B), height:20),
                  const Text('المراجع المسترجعة', style: TextStyle(color: Color(0xFF83D9A5), fontWeight: FontWeight.w900, fontSize:12)),
                  for (final s in m.sources) Padding(padding: const EdgeInsets.only(top:8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s.kind} · ${s.title}', style: const TextStyle(color: Color(0xFFD6B56D), fontWeight: FontWeight.w800, fontSize:11)),
                    Text(s.text, maxLines:4, overflow:TextOverflow.ellipsis, style: const TextStyle(color:Colors.white,height:1.5,fontSize:12)),
                    Text(s.reference, style: const TextStyle(color:Colors.white54,fontSize:10)),
                  ])),
                ],
              ])),
          );
        })),
      if (messages.length == 1) Padding(padding: const EdgeInsets.fromLTRB(10,0,10,8), child: Wrap(spacing:6,runSpacing:6,children: [
        for (final q in ['أذكار الصباح','دعاء السفر','حديث عن الرحمة','ماذا يقال بعد الصلاة؟'])
          ActionChip(label:Text(q),onPressed:sending?null:()=>send(q),backgroundColor:const Color(0xFF102817),labelStyle:const TextStyle(color:Colors.white70,fontSize:11)),
      ])),
      SafeArea(top:false, child: Padding(padding: const EdgeInsets.fromLTRB(10,5,10,9), child: Row(children: [
        Expanded(child: TextField(controller:input,minLines:1,maxLines:4,maxLength:1200,textDirection:TextDirection.rtl,onSubmitted:(_)=>send(),
          decoration:InputDecoration(hintText:'اسأل عن حديث أو ذكر أو دعاء...',filled:true,fillColor:const Color(0xFF101512),border:OutlineInputBorder(borderRadius:BorderRadius.circular(17),borderSide:BorderSide.none)))),
        const SizedBox(width:7), IconButton.filled(onPressed:sending?null:()=>send(),icon:const Icon(Icons.send_rounded)),
      ]))),
    ]),
  );
}
