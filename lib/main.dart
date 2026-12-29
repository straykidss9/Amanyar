import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  runApp(const AmanYarApp());
}

const Color ink = Color(0xFFF1F5FC);
const Color inkSoft = Color(0xFFD0D9E8);
const Color blue = Color(0xFF5D8BFF);
const Color teal = Color(0xFF42E0D0);
const Color canvas = Color(0xFF0B1220);
const Color muted = Color(0xFF9EADC3);

class AmanYarApp extends StatelessWidget {
  const AmanYarApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      brightness: Brightness.dark,
      primary: blue,
      surface: const Color(0xFF172338),
    );

    return MaterialApp(
      title: 'امن‌یار',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: canvas,
        fontFamily: 'NotoSansArabicUI',
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          headlineMedium: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
          ),
          titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w800),
          titleMedium: TextStyle(color: ink, fontWeight: FontWeight.w700),
          bodyMedium: TextStyle(color: inkSoft, height: 1.65),
          bodySmall: TextStyle(color: muted, height: 1.6),
        ),
        inputDecorationTheme: InputDecorationTheme(
          labelStyle: const TextStyle(color: inkSoft),
          hintStyle: const TextStyle(color: Color(0xFF8293AD)),
          filled: true,
          fillColor: const Color(0xFF111D30),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF2A3A53)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: blue, width: 1.5),
          ),
        ),
      ),
      home: const AmanYarShell(),
    );
  }
}

class ScanRecord {
  final String title;
  final String type;
  final int score;
  final String level;
  final DateTime date;
  final List<String> reasons;

  const ScanRecord({
    required this.title,
    required this.type,
    required this.score,
    required this.level,
    required this.date,
    required this.reasons,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'type': type,
        'score': score,
        'level': level,
        'date': date.toIso8601String(),
        'reasons': reasons,
      };

  factory ScanRecord.fromJson(Map<String, dynamic> json) => ScanRecord(
        title: json['title'] as String? ?? '',
        type: json['type'] as String? ?? 'بررسی',
        score: json['score'] as int? ?? 0,
        level: _normalizeStoredLevel(json['level'] as String? ?? 'کم‌خطر'),
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        reasons: (json['reasons'] as List<dynamic>? ?? const [])
            .map((item) => item.toString())
            .toList(),
      );
}

String _normalizeStoredLevel(String value) {
  switch (value) {
    case 'زیاد':
    case 'مشکوک':
      return 'مشکوک';
    case 'متوسط':
    case 'نیازمند تأیید':
      return 'نیازمند تأیید';
    case 'کم':
    case 'کم‌خطر':
      return 'کم‌خطر';
    default:
      return value;
  }
}

class AnalysisResult {
  final int score;
  final String level;
  final List<String> reasons;
  final String advice;

  const AnalysisResult({
    required this.score,
    required this.level,
    required this.reasons,
    required this.advice,
  });
}

class AmanYarShell extends StatefulWidget {
  const AmanYarShell({super.key});

  @override
  State<AmanYarShell> createState() => _AmanYarShellState();
}

class _AmanYarShellState extends State<AmanYarShell> {
  int selected = 0;
  final List<ScanRecord> history = [];
  static const String _historyKey = 'amanyar_scan_history_v1';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(ScanRecord.fromJson)
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      if (mounted) setState(() {
        history
          ..clear()
          ..addAll(loaded);
      });
    } catch (_) {
      await prefs.remove(_historyKey);
    }
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _historyKey,
      jsonEncode(history.map((record) => record.toJson()).toList()),
    );
  }

  void addRecord(ScanRecord record) {
    setState(() {
      history.insert(0, record);
      if (history.length > 300) history.removeLast();
    });
    _saveHistory();
  }

  void clearHistory() {
    setState(history.clear);
    _saveHistory();
  }

  void navigate(int index) {
    if (index == selected || index < 0 || index > 5) return;

    // Switch the visible section without placing a transparent modal route
    // above the app. A modal route can intercept pointer events and make
    // every control appear frozen, especially in Flutter Web.
    setState(() => selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardPage(
        history: history,
        onNavigate: navigate,
      ),
      MessageScanPage(onSave: addRecord),
      LinkScanPage(onSave: addRecord),
      HistoryScreen(history: history, onClear: clearHistory),
      const LearnScreen(),
      // دوربین QR فقط وقتی صفحه اسکن هوشمند باز است ساخته شود.
      // ساخت زودهنگام MobileScanner در IndexedStack می‌تواند دوربین را
      // در پس‌زمینه فعال نگه دارد و در Flutter Web باعث کندی/گیرکردن شود.
      if (selected == 5)
        SmartScanPage(onSave: addRecord)
      else
        const SizedBox.shrink(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 900;
          return Scaffold(
            body: Row(
              // پوسته را با ترتیب فیزیکی مشخص می‌چینیم: محتوا در چپ و
              // نوار کناری در راست. جهت متن هر بخش جداگانه RTL باقی می‌ماند.
              textDirection: TextDirection.ltr,
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(
                      children: [
                        _TopBar(
                          desktop: desktop,
                          onInfo: () => showAboutDialog(
                            context: context,
                            applicationName: 'امن‌یار',
                            applicationVersion: '1.1.0',
                            applicationLegalese:
                                'دستیار آموزشی برای بررسی اولیه نشانه‌های فیشینگ در پیام، لینک، تصویر و QR. نتیجه‌ها قطعی نیستند و استعلام زنده دامنه انجام نمی‌شود.',
                          ),
                        ),
                        Expanded(
                          child: IndexedStack(
                            index: selected,
                            children: pages,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (desktop)
                  _DesktopSidebar(
                    selected: selected,
                    onSelect: navigate,
                  ),
              ],
            ),
            bottomNavigationBar: desktop
                ? null
                : NavigationBar(
                    selectedIndex: selected,
                    onDestinationSelected: navigate,
                    backgroundColor: const Color(0xFF111D30),
                    indicatorColor: const Color(0xFF263B5B),
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.grid_view_rounded),
                        label: 'خانه',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.sms_outlined),
                        label: 'پیامک',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.link_rounded),
                        label: 'لینک',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.history_rounded),
                        label: 'تاریخچه',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.school_outlined),
                        label: 'آموزش',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.document_scanner_outlined),
                        label: 'اسکن هوشمند',
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}


class SmartScanPage extends StatefulWidget {
  final ValueChanged<ScanRecord> onSave;
  const SmartScanPage({super.key, required this.onSave});

  @override
  State<SmartScanPage> createState() => _SmartScanPageState();
}

class _SmartScanPageState extends State<SmartScanPage> {
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;
  bool _qrHandled = false;
  String _status = 'یک تصویر از پیام انتخاب کنید یا با دوربین عکس بگیرید.';
  String _extracted = '';
  AnalysisResult? _result;

  Future<void> _pickAndRead(ImageSource source) async {
    if (_busy) return;
    setState(() { _busy = true; _status = 'در حال استخراج متن تصویر...'; });
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 90);
      if (!mounted) return;
      if (file == null) {
        setState(() { _status = 'انتخاب تصویر لغو شد.'; _busy = false; });
        return;
      }
      final text = (await TesseractOcr.extractText(
        file.path,
        config: OCRConfig(
          language: 'fas+eng',
          engine: OCREngine.tesseract,
        ),
      )).trim();
      if (!mounted) return;
      if (text.isEmpty) {
        setState(() {
          _status = 'متنی در تصویر پیدا نشد. تصویر واضح‌تر و مستقیم‌تری بگیرید.';
          _busy = false;
        });
        return;
      }
      final result = analyzeMessage(text);
      final detectedUrls = extractUrls(text);
      final scanReasons = List<String>.from(result.reasons);
      if (detectedUrls.isEmpty) {
        scanReasons.add('در متن استخراج‌شده لینکی پیدا نشد؛ تحلیل بر اساس محتوای نوشتاری انجام شد.');
      } else {
        scanReasons.add('${detectedUrls.length} نشانی اینترنتی از تصویر استخراج شد و پرریسک‌ترین مورد در امتیاز پیام لحاظ شد.');
      }
      final combinedResult = AnalysisResult(
        score: result.score,
        level: result.level,
        reasons: scanReasons,
        advice: result.advice,
      );
      setState(() {
        _extracted = text;
        _result = combinedResult;
        _status = detectedUrls.isEmpty
            ? 'متن استخراج و تحلیل شد؛ لینکی در تصویر پیدا نشد.'
            : 'متن استخراج و تحلیل شد؛ ${detectedUrls.length} لینک شناسایی شد.';
        _busy = false;
      });
      widget.onSave(ScanRecord(
        title: text.length > 90 ? '${text.substring(0, 90)}…' : text,
        type: source == ImageSource.camera ? 'اسکن دوربین' : 'اسکرین‌شات',
        score: combinedResult.score, level: combinedResult.level, date: DateTime.now(),
        reasons: combinedResult.reasons,
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = 'خواندن تصویر انجام نشد. مجوز دسترسی به تصویر/دوربین و واضح بودن عکس را بررسی کنید. اگر مشکل ادامه داشت، برنامه را ببندید و دوباره باز کنید.';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          const _PageHeading(
            eyebrow: 'ابزارهای بررسی',
            title: 'اسکن هوشمند',
            subtitle: 'تحلیل پیام از روی تصویر، دوربین یا کد QR',
          ),
          const SizedBox(height: 18),
          _SurfaceCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Icon(Icons.document_scanner_outlined, size: 54, color: blue),
              const SizedBox(height: 12),
              Text(_status, textAlign: TextAlign.center),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _busy ? null : () => _pickAndRead(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('انتخاب اسکرین‌شات از گالری'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pickAndRead(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('عکس گرفتن از صفحه گوشی دیگر'),
              ),
              if (_busy) const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _SurfaceCard(child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('اسکن QR Code', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 230,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: MobileScanner(
                    onDetect: (capture) {
                      final value = capture.barcodes
                          .map((b) => b.rawValue)
                          .whereType<String>()
                          .firstWhere((v) => v.isNotEmpty, orElse: () => '');
                      if (value.isEmpty || !mounted || _qrHandled) return;
                      _qrHandled = true;
                      final qrLink = extractUrls(value);
                      final qrLooksLikeUrl = qrLink.isNotEmpty ||
                          RegExp(
                            r'^(?:www\.)?(?:[a-z0-9-]+\.)+[a-z]{2,}(?:[/:?#]|$)',
                            caseSensitive: false,
                          ).hasMatch(value.trim());
                      final result = qrLooksLikeUrl
                          ? analyzeLink(value)
                          : analyzeMessage(value);
                      setState(() {
                        _extracted = value;
                        _result = result;
                        _status = qrLooksLikeUrl
                            ? 'کد QR خوانده شد؛ نشانی آن به‌صورت محلی تحلیل شد.'
                            : 'محتوای متنی QR خوانده و از نظر نشانه‌های فیشینگ بررسی شد.';
                      });
                      widget.onSave(ScanRecord(
                        title: value, type: 'QR Code', score: result.score,
                        level: result.level, date: DateTime.now(),
                        reasons: result.reasons,
                      ));
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _qrHandled = false),
                icon: const Icon(Icons.refresh), label: const Text('اسکن دوباره'),
              ),
              const SizedBox(height: 6),
              const Text('کد را داخل کادر دوربین قرار دهید. لینک باز نمی‌شود؛ فقط تحلیل خواهد شد.',
                style: TextStyle(color: muted, fontSize: 12)),
            ],
          )),
          if (_extracted.isNotEmpty) ...[
            const SizedBox(height: 14),
            _SurfaceCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('متن یا لینک استخراج‌شده', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SelectableText(_extracted),
                if (_result != null) ...[
                  const Divider(height: 24),
                  Text('امتیاز خطر: ${_result!.score} از ۱۰۰'),
                  Text('وضعیت: ${_result!.level}'),
                  ..._result!.reasons.map((r) => Text('• $r')),
                ],
              ],
            )),
          ],
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final bool desktop;
  final VoidCallback onInfo;

  const _TopBar({required this.desktop, required this.onInfo});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 78,
      padding: EdgeInsets.symmetric(horizontal: desktop ? 34 : 20),
      decoration: const BoxDecoration(
        color: const Color(0xFF111D30),
        border: Border(bottom: BorderSide(color: Color(0xFF26364D))),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          if (!desktop) ...[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(13),
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/aman_yar_logo.png', fit: BoxFit.cover)),
            ),
            const SizedBox(width: 11),
            const Text(
              'امن‌یار',
              style: TextStyle(
                color: ink,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ] else
            const Text(
              'مرکز امنیت دیجیتال',
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF123A3A),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Row(
              children: [
                Icon(Icons.circle, size: 8, color: Color(0xFF18A889)),
                SizedBox(width: 7),
                Text(
                  'تحلیل محلی فعال',
                  style: TextStyle(
                    color: Color(0xFF42E0D0),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: onInfo,
            tooltip: 'درباره برنامه',
            icon: const Icon(Icons.info_outline_rounded, color: muted),
          ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;

  const _DesktopSidebar({
    required this.selected,
    required this.onSelect,
  });

  static const items = [
    (Icons.grid_view_rounded, 'داشبورد'),
    (Icons.sms_outlined, 'تحلیل پیامک'),
    (Icons.link_rounded, 'بررسی لینک'),
    (Icons.history_rounded, 'تاریخچه'),
    (Icons.school_outlined, 'آموزش امنیت'),
    (Icons.document_scanner_outlined, 'اسکن هوشمند'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      color: const Color(0xFF111D30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 34),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFF243A5B),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset('assets/aman_yar_logo.png', fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'امن‌یار',
                      style: TextStyle(
                        color: ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'امنیت در دنیای دیجیتال',
                      style: TextStyle(color: Color(0xFFB8C6D9), fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 0, 22, 12),
            child: Text(
              'منوی اصلی',
              style: TextStyle(
                color: Color(0xFF8293AD),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (int i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: InkWell(
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(13),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: selected == i
                        ? const Color(0xFF263B5B)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                    border: selected == i
                        ? const Border(
                            right: BorderSide(color: teal, width: 3),
                          )
                        : null,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        items[i].$1,
                        color: selected == i
                            ? teal
                            : const Color(0xFF9BAAC1),
                        size: 20,
                      ),
                      const SizedBox(width: 13),
                      Text(
                        items[i].$2,
                        style: TextStyle(
                          color: selected == i
                              ? Colors.white
                              : const Color(0xFFD0D9E8),
                          fontWeight: selected == i
                              ? FontWeight.w800
                              : FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2A43),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline_rounded, color: teal),
                SizedBox(height: 9),
                Text(
                  'حریم خصوصی',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'متن‌ها در این نسخه برای تحلیل به سرور ارسال نمی‌شوند.',
                  style: TextStyle(
                    color: Color(0xFFA8B5C8),
                    fontSize: 10,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardPage extends StatelessWidget {
  final List<ScanRecord> history;
  final ValueChanged<int> onNavigate;

  const DashboardPage({
    super.key,
    required this.history,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PageHeading(
            eyebrow: 'داشبورد',
            title: 'سلام، به امن‌یار خوش آمدید',
            subtitle: 'قبل از اعتماد به پیام‌ها و لینک‌ها، آن‌ها را بررسی کنید.',
            trailing: const _DateChip(),
          ),
          const SizedBox(height: 24),
          _HeroPanel(onStart: () => onNavigate(1)),
          const SizedBox(height: 24),
          const _SectionHeading(
            title: 'ابزارهای امنیتی',
            subtitle: 'بررسی سریع محتوای مشکوک',
          ),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > 680;
              return GridView.count(
                crossAxisCount: wide ? 3 : 1,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: wide ? 1.55 : 3.0,
                children: [
                  _ToolCard(
                    icon: Icons.sms_rounded,
                    title: 'تحلیل پیامک',
                    description: 'بررسی متن و نشانه‌های فریب',
                    accent: blue,
                    onTap: () => onNavigate(1),
                  ),
                  _ToolCard(
                    icon: Icons.travel_explore_rounded,
                    title: 'بررسی لینک',
                    description: 'تحلیل ساختار ظاهری آدرس',
                    accent: const Color(0xFF14A995),
                    onTap: () => onNavigate(2),
                  ),
                  _ToolCard(
                    icon: Icons.menu_book_rounded,
                    title: 'آموزش امنیت',
                    description: 'یادگیری و آزمون کوتاه',
                    accent: const Color(0xFF9A69DF),
                    onTap: () => onNavigate(4),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 25),
          const _SectionHeading(
            title: 'نمای کلی فعالیت',
            subtitle: 'آمار بررسی‌های ثبت‌شده روی دستگاه',
          ),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > 600;
              final cards = [
                _StatCard(
                  label: 'کل بررسی‌ها',
                  value: '${history.length}',
                  icon: Icons.fact_check_outlined,
                  color: blue,
                ),
                _StatCard(
                  label: 'ریسک بالا',
                  value: '${history.where((e) => e.level == 'مشکوک').length}',
                  icon: Icons.gpp_bad_outlined,
                  color: const Color(0xFFE15D69),
                ),
                _StatCard(
                  label: 'نیازمند تأیید',
                  value: '${history.where((e) => e.level == 'نیازمند تأیید').length}',
                  icon: Icons.help_outline_rounded,
                  color: const Color(0xFFE49A32),
                ),
                _StatCard(
                  label: 'کم‌خطر',
                  value: '${history.where((e) => e.level == 'کم‌خطر').length}',
                  icon: Icons.verified_user_outlined,
                  color: const Color(0xFF1C9B78),
                ),
              ];
              return GridView.count(
                crossAxisCount: wide ? 3 : 1,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 13,
                mainAxisSpacing: 13,
                childAspectRatio: wide ? 2.2 : 4.2,
                children: cards,
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'اسکن تصویر و QR: ${history.where((e) => e.type == 'اسکرین‌شات' || e.type == 'اسکن دوربین' || e.type == 'QR Code').length}',
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          const SizedBox(height: 25),
          Row(
            children: [
              const Expanded(
                child: _SectionHeading(
                  title: 'آخرین بررسی‌ها',
                  subtitle: 'فعالیت‌های اخیر شما',
                ),
              ),
              TextButton(
                onPressed: () => onNavigate(3),
                child: const Text('مشاهده تاریخچه'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (history.isEmpty)
            const _EmptyState(
              icon: Icons.manage_search_rounded,
              title: 'هنوز بررسی‌ای انجام نشده',
              subtitle: 'اولین پیامک یا لینک خود را بررسی کنید.',
            )
          else
            ...history.take(4).map((record) => _HistoryTile(record: record)),
          const SizedBox(height: 18),
          const _Disclaimer(),
        ],
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  final VoidCallback onStart;

  const _HeroPanel({required this.onStart});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172641), Color(0xFF263F68)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: ink.withOpacity(0.13),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: teal.withOpacity(0.13),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Text(
                        'محافظ هوشمند شما',
                        style: TextStyle(
                          color: teal,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 17),
                    Text(
                      compact
                          ? 'قبل از کلیک، بررسی کن.'
                          : 'یک لحظه بررسی؛\nیک قدم امن‌تر.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        height: 1.45,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'نشانه‌های خطر در پیام‌ها و لینک‌ها را بشناسید و با آگاهی تصمیم بگیرید.',
                      style: TextStyle(
                        color: Color(0xFFC6D1E2),
                        fontSize: 12,
                        height: 1.9,
                      ),
                    ),
                    const SizedBox(height: 19),
                    FilledButton.icon(
                      onPressed: onStart,
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('شروع بررسی'),
                      style: FilledButton.styleFrom(
                        backgroundColor: teal,
                        foregroundColor: ink,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 20),
                Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.045),
                    border: Border.all(
                      color: teal.withOpacity(0.24),
                      width: 1.5,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.shield_moon_rounded,
                      size: 92,
                      color: teal,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class MessageScanPage extends StatefulWidget {
  final ValueChanged<ScanRecord> onSave;

  const MessageScanPage({super.key, required this.onSave});

  @override
  State<MessageScanPage> createState() => _MessageScanPageState();
}

class _MessageScanPageState extends State<MessageScanPage> {
  final controller = TextEditingController();
  AnalysisResult? result;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void runAnalysis() {
    final value = controller.text.trim();
    if (value.isEmpty) {
      _showMessage(context, 'متن پیام را وارد کنید.');
      return;
    }
    final analysis = analyzeMessage(value);
    setState(() => result = analysis);
    widget.onSave(
      ScanRecord(
        title: value.length > 70 ? '${value.substring(0, 70)}…' : value,
        type: 'پیامک',
        score: analysis.score,
        level: analysis.level,
        date: DateTime.now(),
        reasons: analysis.reasons,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeading(
            eyebrow: 'ابزار بررسی',
            title: 'تحلیل پیامک',
            subtitle: 'متن پیام دریافتی را وارد کنید تا نشانه‌های مشکوک بررسی شوند.',
          ),
          const SizedBox(height: 22),
          _InputPanel(
            title: 'متن پیام',
            description: 'متن پیامک را بدون ارسال اطلاعات حساس وارد کنید.',
            child: Column(
              children: [
                TextField(
                  controller: controller,
                  minLines: 6,
                  maxLines: 9,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(
                    hintText: 'مثلاً: حساب شما مسدود شده است؛ برای پیگیری وارد لینک زیر شوید...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'تحلیل با مدل طبقه‌بندی آزمایشی و قواعد محلی انجام می‌شود.',
                        style: TextStyle(color: muted, fontSize: 10),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: runAnalysis,
                      icon: const Icon(Icons.manage_search_rounded, size: 18),
                      label: const Text('تحلیل پیام'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 20),
            _ResultPanel(result: result!),
          ],
          const SizedBox(height: 18),
          const _SafetyNote(
            text: 'نتیجه این ابزار قطعی نیست. پیام‌های مهم را از طریق شماره یا وب‌سایت رسمی سازمان مربوطه بررسی کنید.',
          ),
        ],
      ),
    );
  }
}

class LinkScanPage extends StatefulWidget {
  final ValueChanged<ScanRecord> onSave;

  const LinkScanPage({super.key, required this.onSave});

  @override
  State<LinkScanPage> createState() => _LinkScanPageState();
}

class _LinkScanPageState extends State<LinkScanPage> {
  final controller = TextEditingController();
  AnalysisResult? result;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void runAnalysis() {
    final value = controller.text.trim();
    if (value.isEmpty) {
      _showMessage(context, 'آدرس لینک را وارد کنید.');
      return;
    }
    final analysis = analyzeLink(value);
    setState(() => result = analysis);
    widget.onSave(
      ScanRecord(
        title: value,
        type: 'لینک',
        score: analysis.score,
        level: analysis.level,
        date: DateTime.now(),
        reasons: analysis.reasons,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeading(
            eyebrow: 'ابزار بررسی',
            title: 'بررسی لینک',
            subtitle: 'ساختار ظاهری آدرس را بررسی کنید؛ لینک مشکوک را باز نکنید.',
          ),
          const SizedBox(height: 22),
          _InputPanel(
            title: 'آدرس اینترنتی',
            description: 'آدرس کامل یا دامنه را وارد کنید.',
            child: Column(
              children: [
                TextField(
                  controller: controller,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: 'https://example.com',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'این نسخه لینک را باز یا به اینترنت ارسال نمی‌کند.',
                        style: TextStyle(color: muted, fontSize: 10),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: runAnalysis,
                      icon: const Icon(Icons.shield_outlined, size: 18),
                      label: const Text('بررسی لینک'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 20),
            _ResultPanel(result: result!),
          ],
          const SizedBox(height: 18),
          const _SafetyNote(
            text: 'HTTPS به‌تنهایی به معنی معتبر بودن سایت نیست. این ابزار اعتبار دامنه را از پایگاه‌های زنده استعلام نمی‌کند.',
          ),
        ],
      ),
    );
  }
}

class HistoryScreen extends StatelessWidget {
  final List<ScanRecord> history;
  final VoidCallback onClear;

  const HistoryScreen({
    super.key,
    required this.history,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeading(
            eyebrow: 'گزارش فعالیت',
            title: 'تاریخچه بررسی‌ها',
            subtitle: 'نتایج بررسی‌های ذخیره‌شده روی همین دستگاه.',
          ),
          const SizedBox(height: 20),
          if (history.isEmpty)
            const _EmptyState(
              icon: Icons.history_rounded,
              title: 'تاریخچه خالی است',
              subtitle: 'بعد از بررسی یک پیامک یا لینک، نتیجه اینجا نمایش داده می‌شود.',
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${history.length} بررسی ثبت شده',
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('پاک کردن تاریخچه؟'),
                        content: const Text('تمام نتایج ثبت‌شده در این اجرای برنامه پاک می‌شوند.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('انصراف'),
                          ),
                          FilledButton(
                            onPressed: () {
                              onClear();
                              Navigator.pop(dialogContext);
                              _showMessage(context, 'تاریخچه پاک شد.');
                            },
                            child: const Text('پاک کردن'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.info_outline, size: 17),
                  label: const Text('مدیریت'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...history.map((record) => _HistoryTile(record: record)),
          ],
          const SizedBox(height: 16),
          const _SafetyNote(
            text: 'تاریخچه روی همین دستگاه ذخیره می‌شود و به سرور ارسال نمی‌شود. با پاک کردن داده‌های برنامه ممکن است حذف شود.',
          ),
        ],
      ),
    );
  }
}

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  int questionIndex = 0;
  int? selectedAnswer;
  int correctAnswers = 0;
  bool finished = false;

  final questions = const [
    {
      'q': 'فردی از شما کد پیامکی بانکتان را می‌خواهد. چه می‌کنید؟',
      'a': ['کد را برای او می‌فرستم', 'کد را محرمانه نگه می‌دارم', 'از او می‌خواهم دوباره تماس بگیرد'],
      'correct': 1,
      'why': 'کد یک‌بارمصرف و رمز عبور را نباید در اختیار دیگران قرار داد.',
    },
    {
      'q': 'لینکی با وعده برنده شدن جایزه دریافت کرده‌اید. بهترین کار چیست؟',
      'a': ['فوراً روی آن کلیک می‌کنم', 'اطلاعات بانکی را وارد می‌کنم', 'منبع پیام را از راه رسمی بررسی می‌کنم'],
      'correct': 2,
      'why': 'وعده جایزه می‌تواند برای فریب و سرقت اطلاعات استفاده شود.',
    },
    {
      'q': 'چگونه اصالت یک پیام بانکی را بررسی کنیم؟',
      'a': ['از راه رسمی بانک پیگیری می‌کنم', 'به لینک داخل پیام اعتماد می‌کنم', 'رمز خود را برای فرستنده می‌فرستم'],
      'correct': 0,
      'why': 'از راه‌های ارتباطی رسمی و مستقل استفاده کنید.',
    },
  ];

  void answer(int value) {
    if (selectedAnswer != null) return;
    setState(() {
      selectedAnswer = value;
      if (value == questions[questionIndex]['correct']) correctAnswers++;
    });
  }

  void next() {
    setState(() {
      if (questionIndex == questions.length - 1) {
        finished = true;
      } else {
        questionIndex++;
        selectedAnswer = null;
      }
    });
  }

  void restart() {
    setState(() {
      questionIndex = 0;
      selectedAnswer = null;
      correctAnswers = 0;
      finished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeading(
            eyebrow: 'دانش امنیتی',
            title: 'آموزش امنیت دیجیتال',
            subtitle: 'با چند عادت ساده، احتمال گرفتار شدن در دام فریب‌های آنلاین را کمتر کنید.',
          ),
          const SizedBox(height: 20),
          const _LearningTip(
            icon: Icons.password_rounded,
            title: 'رمزهای عبور قوی بسازید',
            text: 'برای حساب‌های مهم از رمزهای طولانی و متفاوت استفاده کنید.',
            color: blue,
          ),
          const _LearningTip(
            icon: Icons.phonelink_lock_rounded,
            title: 'تأیید دومرحله‌ای را فعال کنید',
            text: 'برای حساب‌های مهم یک لایه امنیتی اضافه در نظر بگیرید.',
            color: Color(0xFF14A995),
          ),
          const _LearningTip(
            icon: Icons.person_search_rounded,
            title: 'هویت فرستنده را بررسی کنید',
            text: 'برای پیگیری پیام‌های بانکی از برنامه یا شماره رسمی استفاده کنید.',
            color: Color(0xFF9A69DF),
          ),
          const SizedBox(height: 22),
          const _SectionHeading(
            title: 'آزمون سنجش آگاهی',
            subtitle: 'سه سؤال کوتاه برای سنجش دانسته‌ها',
          ),
          const SizedBox(height: 13),
          _SurfaceCard(
            child: finished
                ? Column(
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        color: Color(0xFFE7A92E),
                        size: 58,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'آزمون به پایان رسید',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'پاسخ صحیح: $correctAnswers از ${questions.length}',
                        style: const TextStyle(color: muted),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: restart,
                        child: const Text('شروع دوباره'),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'سؤال ${questionIndex + 1} از ${questions.length}',
                              style: const TextStyle(
                                color: blue,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${((questionIndex + 1) / questions.length * 100).round()}٪',
                            style: const TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: (questionIndex + 1) / questions.length,
                          minHeight: 6,
                          backgroundColor: const Color(0xFF2A3A53),
                          color: blue,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        questions[questionIndex]['q'] as String,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 15,
                          height: 1.8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...(questions[questionIndex]['a'] as List<String>)
                          .asMap()
                          .entries
                          .map((entry) {
                        final correct = questions[questionIndex]['correct'] as int;
                        final isCorrect = selectedAnswer != null && entry.key == correct;
                        final isWrong = selectedAnswer == entry.key && entry.key != correct;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: OutlinedButton(
                            onPressed: () => answer(entry.key),
                            style: OutlinedButton.styleFrom(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.all(15),
                              backgroundColor: isCorrect
                                  ? const Color(0xFF173B35)
                                  : isWrong
                                      ? const Color(0xFF42242B)
                                      : const Color(0xFF172338),
                              side: BorderSide(
                                color: isCorrect
                                    ? const Color(0xFF27A477)
                                    : isWrong
                                        ? Colors.redAccent
                                        : const Color(0xFF35445A),
                              ),
                            ),
                            child: Text(
                              entry.value,
                              style: const TextStyle(color: ink),
                            ),
                          ),
                        );
                      }),
                      if (selectedAnswer != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          questions[questionIndex]['why'] as String,
                          style: const TextStyle(color: muted, height: 1.8),
                        ),
                        const SizedBox(height: 13),
                        FilledButton(
                          onPressed: next,
                          child: Text(
                            questionIndex == questions.length - 1
                                ? 'مشاهده نتیجه'
                                : 'سؤال بعدی',
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  final AnalysisResult result;

  const _ResultPanel({required this.result});

  @override
  Widget build(BuildContext context) {
    final Color color = result.level == 'مشکوک' || result.level == 'نامعتبر'
        ? const Color(0xFFE05260)
        : result.level == 'نیازمند تأیید'
            ? const Color(0xFFE49A32)
            : const Color(0xFF1C9B78);

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeading(
            title: 'نتیجه تحلیل',
            subtitle: 'امتیاز تخمینی بر اساس نشانه‌های پیدا شده',
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              SizedBox(
                width: 104,
                height: 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: result.score / 100,
                        strokeWidth: 9,
                        strokeCap: StrokeCap.round,
                        backgroundColor: const Color(0xFF2A3A53),
                        color: color,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${result.score}',
                          style: TextStyle(
                            color: color,
                            fontSize: 29,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'از ۱۰۰',
                          style: TextStyle(color: muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'سطح ریسک تخمینی',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.11),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        result.level,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      result.advice,
                      style: const TextStyle(
                        color: inkSoft,
                        fontSize: 11,
                        height: 1.8,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'بازه‌ها: ۰ تا ۱۹ کم‌خطر  •  ۲۰ تا ۵۹ نیازمند تأیید  •  ۶۰ تا ۱۰۰ مشکوک',
            style: TextStyle(color: inkSoft, fontSize: 10, height: 1.6),
          ),
          const SizedBox(height: 6),
          const Text(
            'روش بررسی: قواعد محلی و الگوهای متنی آزمایشی؛ این امتیاز احتمال آماری کالیبره‌شده نیست.',
            style: TextStyle(color: muted, fontSize: 10, height: 1.6),
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF2A3A53)),
          const SizedBox(height: 10),
          const Text(
            'نشانه‌های شناسایی‌شده',
            style: TextStyle(color: ink, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          ...result.reasons.map(
            (reason) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.flag_outlined, color: color, size: 18),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      reason,
                      style: const TextStyle(
                        color: inkSoft,
                        fontSize: 12,
                        height: 1.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _SafetyNote(
            text: 'امتیاز بالا یا پایین به‌تنهایی اثبات‌کننده مخرب یا امن بودن محتوا نیست.',
          ),
        ],
      ),
    );
  }
}

// Local text classifier prototype and transparent rule-based link analysis.
String _normalizePersianText(String value) {
  var normalized = value
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('ة', 'ه')
      .replaceAll('ۀ', 'ه');

  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  for (var i = 0; i < 10; i++) {
    normalized = normalized.replaceAll(persianDigits[i], '$i');
    normalized = normalized.replaceAll(arabicDigits[i], '$i');
  }

  return normalized
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();
}

bool _containsAny(String text, List<String> terms) =>
    terms.any((term) => text.contains(term));

// Local baseline: combines transparent indicators with a small Naive Bayes
// prototype. Scores are heuristic risk indicators, not calibrated probabilities.
List<String> extractUrls(String text) {
  final matches = RegExp(
    r'(https?://[^\s<>()]+|www\.[^\s<>()]+)',
    caseSensitive: false,
  ).allMatches(text);
  return matches.map((match) {
    return (match.group(0) ?? '').replaceFirst(
      RegExp(r'[.,!?;:،؛)\]}]+$'),
      '',
    );
  }).where((value) => value.isNotEmpty).toList();
}

AnalysisResult analyzeMessage(String text) {
  final t = _normalizePersianText(text);
  if (t.isEmpty) {
    return const AnalysisResult(
      score: 0,
      level: 'کم‌خطر',
      reasons: ['متنی برای بررسی وارد نشده است.'],
      advice: 'ابتدا متن پیام را وارد کنید.',
    );
  }

  int score = 0;
  final reasons = <String>[];
  void flag(bool condition, int points, String reason) {
    if (condition && !reasons.contains(reason)) {
      score += points;
      reasons.add(reason);
    }
  }

  final urgency = _containsAny(t, [
    'فوری', 'فوراً', 'همین الان', 'همین لحظه', 'مهلت محدود',
    'مسدود می شود', 'مسدود خواهد شد', 'قطع خواهد شد', 'آخرین فرصت',
    'در اسرع وقت', 'تا چند دقیقه دیگر', 'عدم اقدام',
  ]);
  final reward = _containsAny(t, [
    'برنده', 'جایزه', 'هدیه رایگان', 'قرعه کشی', 'سود رایگان',
    'کمک هزینه', 'واریز هدیه',
  ]);
  final credentialRequest = _containsAny(t, [
    'رمز', 'کد تایید', 'کد تأیید', 'کد یکبار مصرف', 'کد یک بار مصرف',
    'رمز پویا', 'رمز یکبار مصرف', 'رمز دوم', 'کد ورود', 'کد امنیتی', 'otp', 'cvv2',
  ]);
  final sensitiveData = _containsAny(t, [
    'اطلاعات بانکی', 'شماره کارت', 'کارت بانکی', 'حساب بانکی',
    'رمز عبور', 'اطلاعات هویتی', 'کد ملی', 'شماره شبا', 'تاریخ انقضا',
  ]);
  final payment = _containsAny(t, [
    'پرداخت', 'واریز', 'جریمه', 'هزینه ارسال', 'تراکنش ناموفق',
    'تکمیل خرید', 'پرداخت ناموفق',
  ]);
  final action = _containsAny(t, [
    'کلیک کنید', 'وارد شوید', 'روی لینک', 'لینک زیر', 'ثبت اطلاعات',
    'همین حالا وارد', 'برای دریافت', 'جهت فعال سازی', 'جهت فعال‌سازی',
    'مشاهده ابلاغیه', 'تکمیل احراز هویت', 'ورود به پنل',
  ]);
  final extractedLinks = extractUrls(text);
  final linkPresent = extractedLinks.isNotEmpty;
  final impersonation = _containsAny(t, [
    'بانک مرکزی', 'پلیس فتا', 'سامانه ثنا', 'قوه قضاییه',
    'اداره پست', 'سازمان امور مالیاتی', 'یارانه شما',
  ]);
  final asksForContact = _containsAny(t, [
    'به این شماره تماس بگیرید', 'در واتساپ پیام دهید',
    'با پشتیبانی تلگرام', 'شماره کارت را ارسال کنید',
  ]);
  final credentialSubmission = credentialRequest && _containsAny(t, [
    'ارسال کنید', 'وارد کنید', 'ثبت کنید', 'برای ما بفرستید',
    'در اختیار ما قرار دهید', 'ارسال نمایید', 'وارد نمایید',
  ]);

  // Strongest signals are requests for credentials or sensitive information.
  flag(credentialRequest, 26, 'درخواست یا اشاره به رمز و کد تأیید؛ این اطلاعات را در اختیار دیگران نگذارید.');
  flag(sensitiveData, 24, 'اشاره به اطلاعات حساس بانکی یا هویتی.');
  flag(urgency, 13, 'استفاده از عبارت‌های ایجادکننده ترس، عجله یا محدودیت زمانی.');
  flag(reward, 13, 'وعده جایزه، هدیه یا منفعت غیرمنتظره.');
  flag(payment, 10, 'درخواست پرداخت یا اشاره به تراکنش مالی.');
  flag(action, 10, 'ترغیب به کلیک، ورود یا ثبت اطلاعات.');
  flag(linkPresent, 0, 'وجود نشانی اینترنتی در متن پیام؛ ساختار خود لینک نیز جداگانه بررسی شد.');
  flag(impersonation, 8, 'ذکر نام یک نهاد رسمی؛ هویت فرستنده از روی متن قابل تأیید نیست.');
  flag(asksForContact, 10, 'هدایت کاربر به تماس یا پیام‌رسان برای ادامه فرایند.');

  // A lightweight text model contributes only when it has enough text to inspect.
  // Its output is deliberately not shown as a probability or proof of fraud.
  final tokens = _tokenizeForModel(t);
  if (tokens.length >= 4) {
    final modelScore = _naiveBayesScamProbability(t);
    if (modelScore >= 0.72) {
      flag(true, 10, 'الگوی کلی متن به نمونه‌های فریبنده موجود در مجموعه آموزشی شباهت دارد.');
    } else if (modelScore >= 0.55) {
      flag(true, 4, 'مدل آزمایشی شباهت محدودی به برخی نمونه‌های فریبنده پیدا کرده است.');
    }
  }

  // A URL alone is not proof of fraud. A short, ordinary informational message
  // with no other indicators should not be labeled as high risk.
  if (reasons.isEmpty) {
    reasons.add('در این متن نشانه مشخصی از قواعد فعلی پیدا نشد؛ هویت فرستنده به‌صورت مستقل تأیید نشده است.');
  }

  // Analyze embedded URLs locally; never open them or send them to a server.
  // Use the riskiest extracted URL so multiple links do not inflate the score.
  if (extractedLinks.isNotEmpty) {
    final linkResults = extractedLinks.take(5).map(analyzeLink).toList();
    linkResults.sort((a, b) => b.score.compareTo(a.score));
    final riskiestLink = linkResults.first;
    // Keep link and message risk scales consistent: a link's full score is
    // included in the message score. Ordinary links with low link scores
    // therefore add only a small amount, while high-risk links remain high-risk.
    final linkContribution = riskiestLink.score;
    score += linkContribution;
    reasons.add('لینک داخل پیام به‌صورت محلی بررسی شد؛ امتیاز خطر لینک: ${riskiestLink.score} از ۱۰۰.');
    for (final reason in riskiestLink.reasons) {
      if (!reason.startsWith('نشانه مشخص')) {
        reasons.add('نشانه در لینک: $reason');
      }
    }

    if (riskiestLink.score >= 30 && (urgency || action || credentialRequest || sensitiveData)) {
      score += 8;
      reasons.add('ترکیب لینک دارای نشانه‌های خطر با متن فریبنده یا درخواست اقدام، ریسک را افزایش می‌دهد.');
    }
    if (extractedLinks.length > 1) {
      reasons.add('تعداد لینک‌های پیدا شده در پیام: ${extractedLinks.length}؛ فقط پرریسک‌ترین لینک در امتیاز لحاظ شد.');
    }
  }

  // Asking the recipient to submit a password or one-time code is dangerous
  // regardless of the sender's claimed identity. The app cannot authenticate
  // the sender, so this pattern receives a high-risk floor.
  if (credentialSubmission) {
    score = math.max(score, 60).toInt();
    reasons.add('درخواست صریح برای ارسال یا وارد کردن رمز/کد تأیید شناسایی شد؛ این اطلاعات را برای هیچ فرستنده‌ای ارسال نکنید.');
  }

  // Combined social-engineering patterns deserve extra attention.
  if ((credentialRequest || sensitiveData) && (linkPresent || action)) {
    score += 12;
    reasons.add('ترکیب درخواست اطلاعات حساس با هدایت کاربر به لینک یا اقدام فوری، الگوی پرخطر‌تری است.');
  }

  return _makeResult(score.clamp(0, 100).toInt(), reasons);
}

List<String> _tokenizeForModel(String text) {
  return _normalizePersianText(text)
      .replaceAll(RegExp(r'[^\u0600-\u06FFa-z0-9]+'), ' ')
      .split(RegExp(r'\s+'))
      .where((word) => word.length > 1)
      .toList();
}

double _naiveBayesScamProbability(String text) {
  const scamExamples = [
    'حساب شما مسدود شد برای فعال سازی فوری وارد لینک شوید',
    'شما برنده جایزه شدید برای دریافت هدیه اطلاعات بانکی را وارد کنید',
    'ابلاغیه قضایی فوری مشاهده از طریق لینک پرداخت جریمه',
    'کد تایید و رمز یکبار مصرف را برای پشتیبانی ارسال کنید',
    'تراکنش ناموفق برای جلوگیری از مسدودی روی لینک کلیک کنید',
    'هزینه ارسال بسته را پرداخت کنید وگرنه مرسوله برگشت می خورد',
    'فرصت محدود دریافت سود رایگان با ثبت شماره کارت',
    'احراز هویت حساب شما نیازمند ورود فوری به لینک زیر است',
    'برنده قرعه کشی شده اید برای دریافت جایزه کلیک کنید',
    'حساب بانکی شما در خطر است رمز و cvv2 را وارد کنید',
    'برای رفع مسدودی حساب اطلاعات کارت بانکی را ثبت کنید',
    'هدیه ویژه شما آماده است با پرداخت هزینه آن را دریافت کنید',
    'برای جلوگیری از مسدودی حساب بانکی رمز پویا را در لینک زیر وارد کنید',
    'کاربر گرامی بسته شما توقیف شده برای آزادسازی هزینه پرداخت کنید',
    'ابلاغ قضایی شما صادر شد برای مشاهده فوری وارد سامانه شوید',
    'برنده خوش شانس ما شده اید شماره کارت و کد امنیتی را ارسال کنید',
    'یارانه شما قطع می شود برای ثبت اطلاعات هویتی کلیک کنید',
    'حساب کاربری شما غیرفعال شده برای فعال سازی مجدد رمز عبور را وارد کنید',
    'تراکنش مشکوک شناسایی شد جهت لغو تراکنش کد یکبار مصرف را ارسال کنید',
    'فرصت دریافت وام فوری با سود کم فقط با ثبت اطلاعات بانکی',
    'هزینه شکایت ثبت شده را پرداخت کنید وگرنه پرونده مسدود می شود',
    'برای دریافت بسته پستی آدرس و شماره کارت خود را ثبت کنید',
    'پشتیبانی بانک هستیم رمز دوم و cvv2 را اعلام کنید',
    'حساب شما در آستانه مسدودی است همین حالا روی لینک کلیک کنید',
  ];
  const safeExamples = [
    'جلسه کلاس فردا ساعت ده در سالن برگزار می شود',
    'سلام لطفا فایل تمرین را تا پایان هفته ارسال کنید',
    'رسید پرداخت شما در برنامه بانکی قابل مشاهده است',
    'یادآوری قرار ملاقات شما برای روز دوشنبه ثبت شد',
    'گزارش ماهانه آماده شد لطفا آن را در سامانه داخلی ببینید',
    'سفارش شما ثبت شد و پس از آماده سازی اطلاع رسانی می شود',
    'دانشجویان برای دریافت برنامه امتحانات به آموزش مراجعه کنند',
    'با تشکر از حضور شما نظرسنجی کلاس در گروه قرار گرفت',
    'بسته شما تحویل پست شد و کد رهگیری در رسید موجود است',
    'فردا کلاس به دلیل تعطیلی برگزار نخواهد شد',
    'درخواست شما ثبت شد کارشناسان در ساعات اداری پاسخ می دهند',
    'برای تغییر گذرواژه از تنظیمات رسمی حساب خود استفاده کنید',
    'کلاس آزمایشگاه روز سه شنبه در ساختمان شماره دو برگزار می شود',
    'فاکتور خرید شما در حساب کاربری قابل دریافت است',
    'برای پیگیری درخواست خود با شماره رسمی درج شده در سایت تماس بگیرید',
    'سامانه آموزشی برنامه هفتگی نیمسال جدید را منتشر کرد',
    'یادآوری: جلسه مشاوره شما فردا ساعت پانزده است',
    'گزارش حضور و غیاب این ماه آماده مشاهده است',
    'لطفا نسخه نهایی فایل را تا ساعت دوازده در سامانه درس بارگذاری کنید',
    'پرداخت شهریه شما با موفقیت در درگاه دانشگاه ثبت شد',
    'کد رهگیری مرسوله شما در رسید خرید درج شده است',
    'برای مشاهده اطلاعیه ها به وب سایت رسمی دانشگاه مراجعه کنید',
    'درخواست پشتیبانی شما دریافت شد و در صف بررسی قرار گرفت',
    'نتیجه آزمون در پنل دانشجویی منتشر خواهد شد',
  ];

  final scamCounts = <String, int>{};
  final safeCounts = <String, int>{};
  int scamTotal = 0;
  int safeTotal = 0;
  for (final sample in scamExamples) {
    for (final token in _tokenizeForModel(sample)) {
      scamCounts[token] = (scamCounts[token] ?? 0) + 1;
      scamTotal++;
    }
  }
  for (final sample in safeExamples) {
    for (final token in _tokenizeForModel(sample)) {
      safeCounts[token] = (safeCounts[token] ?? 0) + 1;
      safeTotal++;
    }
  }

  final vocabulary = <String>{...scamCounts.keys, ...safeCounts.keys};
  final tokens = _tokenizeForModel(text);
  double logScam = -0.69314718056;
  double logSafe = -0.69314718056;
  for (final token in tokens) {
    logScam += _log((scamCounts[token] ?? 0) + 1, scamTotal + vocabulary.length);
    logSafe += _log((safeCounts[token] ?? 0) + 1, safeTotal + vocabulary.length);
  }
  final maxLog = logScam > logSafe ? logScam : logSafe;
  final scamExp = _exp(logScam - maxLog);
  final safeExp = _exp(logSafe - maxLog);
  return scamExp / (scamExp + safeExp);
}

double _log(int numerator, int denominator) =>
    math.log(numerator / denominator);

double _exp(double value) => math.exp(value);

/// نشانه‌های نام بانک‌ها و سازمان‌های شناخته‌شده در بخش میزبان آدرس.
/// این فهرست فقط برای کشف شباهت ظاهری است و فهرست تأیید دامنه‌های رسمی نیست.
const Map<String, List<String>> _knownBrandAliases = {
  'ملت': ['mellat', 'bankmellat'],
  'ملی': ['bmi', 'bankmelli', 'melli'],
  'صادرات': ['bsi', 'bsiir', 'saderat'],
  'تجارت': ['tejarat'],
  'سپه': ['sepah'],
  'پاسارگاد': ['pasargad'],
  'پارسیان': ['parsian'],
  'سامان': ['saman'],
  'مسکن': ['bank-maskan', 'maskan'],
  'رفاه': ['refah'],
  'شهر': ['shahr'],
};

bool _labelLooksLikeBrand(String label, String alias) {
  if (label == alias) return true;
  if (alias.length <= 3) {
    return label.startsWith('$alias-') || label.endsWith('-$alias');
  }
  return label.contains(alias);
}

AnalysisResult analyzeLink(String input) {
  int score = 0;
  final reasons = <String>[];

  void flag(bool condition, int points, String reason) {
    if (condition && !reasons.contains(reason)) {
      score += points;
      reasons.add(reason);
    }
  }

  var normalized = input.trim();

  // شماره‌گذاری‌هایی مانند «1. https://example.com» را از ابتدای ورودی حذف کن.
  // ارقام فارسی و عربی نیز پشتیبانی می‌شوند.
  normalized = normalized.replaceFirst(
    RegExp(r'^\s*[0-9۰-۹٠-٩]+\s*[\.．、)）:-]\s*'),
    '',
  );
  normalized = normalized.replaceFirst(RegExp(r'^[•▪◦-]\s*'), '');

  if (normalized.startsWith('www.')) normalized = 'https://$normalized';
  if (!normalized.contains('://')) normalized = 'https://$normalized';

  final uri = Uri.tryParse(normalized);
  if (uri == null ||
      uri.host.isEmpty ||
      !['http', 'https'].contains(uri.scheme.toLowerCase())) {
    return const AnalysisResult(
      // ورودی نامعتبر با لینک مخرب یکی نیست؛ امتیاز خطر نباید ۱۰۰ شود.
      score: 0,
      level: 'نامعتبر',
      reasons: ['این ورودی ساختار یک نشانی اینترنتی معتبر را ندارد؛ خطر آن قابل امتیازدهی نیست.'],
      advice: 'نشانی را بدون متن اضافه و با قالبی مانند https://example.com وارد کنید.',
    );
  }

  final host = uri.host.toLowerCase();
  final normalizedHost = host.replaceAll('-', ' ').replaceAll('_', ' ');
  final normalizedPath = '${uri.path} ${uri.query}'
      .toLowerCase()
      .replaceAll('-', ' ')
      .replaceAll('_', ' ');

  // موارد فنی پرخطرتر
  flag(uri.scheme.toLowerCase() != 'https', 18,
      'استفاده از HTTP به‌جای HTTPS؛ ارتباط رمزگذاری‌شده نیست.');
  flag(host.startsWith('xn--') || host.contains('.xn--'), 30,
      'وجود دامنه با کدگذاری بین‌المللی؛ ممکن است برای شبیه‌سازی حروف استفاده شده باشد.');
  flag(RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host), 25,
      'استفاده از نشانی IP به‌جای نام دامنه.');
  flag(['bit.ly', 'tinyurl.com', 't.co', 'is.gd', 'cutt.ly'].contains(host),
      18, 'استفاده از سرویس کوتاه‌کننده لینک؛ مقصد نهایی از روی آدرس مشخص نیست.');
  flag(uri.userInfo.isNotEmpty, 25,
      'وجود اطلاعات کاربری در بخش ابتدایی آدرس.');
  flag(uri.hasPort && uri.port != 80 && uri.port != 443, 15,
      'استفاده از درگاه غیرمعمول در آدرس.');
  flag(host.split('.').any((part) => part.length > 25), 10,
      'وجود بخش بسیار طولانی در نام دامنه.');
  flag(host.split('.').length > 4, 10,
      'وجود تعداد زیادی زیردامنه در آدرس.');
  flag(RegExp(r'^[0-9.]+$').hasMatch(host) && !RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host),
      18, 'ساختار میزبان عددی و غیرمعمول است.');
  flag(host.split('.').firstWhere((part) => part.isNotEmpty, orElse: () => '').split('-').length >= 4,
      8, 'وجود چندین خط تیره در بخش اصلی نام میزبان؛ نشانه‌ای برای بررسی بیشتر است.');
  flag(RegExp(r'\.(apk|exe|msi|bat|cmd|js|scr|dmg)(\?|$)', caseSensitive: false).hasMatch('${uri.path}?${uri.query}'),
      14, 'آدرس به فایل اجرایی یا اسکریپتی اشاره می‌کند؛ پیش از دریافت یا اجرا، منبع را مستقل بررسی کنید.');
  flag(RegExp(r'(^|[?&])(redirect|redirect_url|return|return_url|next|url)=', caseSensitive: false).hasMatch(uri.query),
      8, 'پارامتر هدایت به نشانی دیگر در لینک وجود دارد؛ مقصد نهایی ممکن است با آدرس فعلی متفاوت باشد.');

  // واژه‌های مربوط به ورود/تأیید فقط با توجه به محل حضورشان بررسی می‌شوند.
  // واژه‌هایی مانند bank یا login به‌تنهایی نشانه کلاهبرداری نیستند.
  final hasSecureLogin = normalizedHost.contains('secure login') ||
      normalizedHost.contains('securelogin');
  final hasVerification = normalizedHost.contains('verify') ||
      normalizedHost.contains('verification') ||
      normalizedPath.contains('verify') ||
      normalizedPath.contains('verification');
  final hasCredentialTerms = _containsAny(
    '$normalizedHost $normalizedPath',
    ['password', 'passwd', 'signin', 'log in', 'account', 'credential', 'otp'],
  );

  flag(hasSecureLogin, 16,
      'وجود عبارت مرتبط با ورود امن در نام دامنه؛ این عبارت به‌تنهایی اثبات‌کننده جعل نیست.');
  flag(hasVerification, 13,
      'وجود واژه تأیید هویت در آدرس؛ این نشانه باید همراه سایر موارد بررسی شود.');
  flag(hasCredentialTerms, 10,
      'وجود واژه‌های مرتبط با ورود به حساب یا اطلاعات ورود در آدرس.');

  // نام برند در زیردامنه می‌تواند نشانه جعل هویت باشد؛ اما نام برند در
  // دامنه اصلی به‌تنهایی برای مشکوک دانستن سایت کافی نیست.
  final hostLabels = host.split('.');
  final brandMatches = <String>[];
  for (final entry in _knownBrandAliases.entries) {
    final matchedIndex = hostLabels.indexWhere((label) =>
        entry.value.any((alias) => _labelLooksLikeBrand(label, alias)));
    if (matchedIndex >= 0) {
      brandMatches.add('${entry.key}|$matchedIndex');
    }
  }

  var brandInMainDomain = false;
  for (final match in brandMatches) {
    final parts = match.split('|');
    final brandName = parts[0];
    final labelIndex = int.parse(parts[1]);
    final isInSubdomain = hostLabels.length > 2 &&
        labelIndex < hostLabels.length - 2;
    if (isInSubdomain) {
      flag(true, 35,
          'نام بانک/سازمان «$brandName» در زیردامنه آمده، نه در دامنه اصلی؛ احتمال جعل هویت دامنه وجود دارد.');
    } else {
      brandInMainDomain = true;
    }
  }

  // امتیاز ترکیبی فقط از نشانه‌های واقعاً امتیازدار محاسبه می‌شود.
  final indicatorCount = reasons.length;
  if (indicatorCount >= 2) {
    score += 12;
    reasons.add('ترکیب چند نشانه مستقل در یک آدرس، سطح توجه لازم را افزایش می‌دهد.');
  }
  if (indicatorCount >= 3) {
    score += 10;
    reasons.add('تجمع سه نشانه یا بیشتر، امتیاز خطر ترکیبی را افزایش می‌دهد.');
  }

  if (brandInMainDomain) {
    reasons.add('نام یک بانک یا سازمان در دامنه دیده می‌شود؛ این موضوع به‌تنهایی نه رسمی‌بودن دامنه را ثابت می‌کند و نه نشانه قطعی کلاهبرداری است.');
    // امتیاز اندک برای یادآوری بررسی مستقل، نه متهم کردن دامنه.
    score += 8;
  }

  if (reasons.isEmpty) {
    reasons.add('نشانه مشخصی از قواعد بررسی‌شده پیدا نشد؛ این موضوع امن بودن سایت را تضمین نمی‌کند.');
  }
  return _makeResult(score.clamp(0, 100).toInt(), reasons);
}

AnalysisResult _makeResult(int score, List<String> reasons) {
  final String level;
  final String advice;

  if (score >= 60) {
    level = 'مشکوک';
    advice =
        'چند نشانه پرخطر شناسایی شده است. روی لینک کلیک نکنید و رمز، کد تأیید یا اطلاعات بانکی را ارسال نکنید.';
  } else if (score >= 20) {
    level = 'نیازمند تأیید';
    advice =
        'نشانه‌هایی نیازمند بررسی بیشتر وجود دارد. هویت فرستنده و نشانی رسمی را از راهی مستقل بررسی کنید.';
  } else {
    level = 'کم‌خطر';
    advice =
        'نشانه‌های خطر بررسی‌شده کم بوده‌اند؛ اما این نتیجه اعتبار فرستنده یا امن بودن قطعی لینک را تأیید نمی‌کند.';
  }

  return AnalysisResult(
    score: score,
    level: level,
    reasons: reasons,
    advice: advice,
  );
}

class _PageFrame extends StatelessWidget {
  final Widget child;

  const _PageFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth >= 1200 ? 1120.0 : 920.0;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 27, 22, 34),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PageHeading extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const _PageHeading({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: const TextStyle(
                color: blue,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                color: ink,
                fontSize: 25,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                color: muted,
                fontSize: 12,
                height: 1.8,
              ),
            ),
          ],
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF172338),
        border: Border.all(color: const Color(0xFF2A3A53)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.calendar_today_rounded, color: muted, size: 15),
          const SizedBox(width: 8),
          Text(
            '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}',
            style: const TextStyle(
              color: inkSoft,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(color: muted, fontSize: 11),
        ),
      ],
    );
  }
}

class _ToolCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color accent;
  final VoidCallback onTap;

  const _ToolCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF172338),
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xFF2A3A53)),
          ),
          child: Row(
            children: [
              Container(
                width: 47,
                height: 47,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: const TextStyle(
                        color: muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: Color(0xFFADB8C8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: const EdgeInsets.all(17),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InputPanel extends StatelessWidget {
  final String title;
  final String description;
  final Widget child;

  const _InputPanel({
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: ink,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          const SizedBox(height: 17),
          child,
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final ScanRecord record;

  const _HistoryTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final color = record.level == 'مشکوک'
        ? const Color(0xFFE05260)
        : record.level == 'نیازمند تأیید'
            ? const Color(0xFFE49A32)
            : const Color(0xFF1C9B78);
    final dateText =
        '${record.date.year}/${record.date.month.toString().padLeft(2, '0')}/${record.date.day.toString().padLeft(2, '0')}';
    final timeText =
        '${record.date.hour.toString().padLeft(2, '0')}:${record.date.minute.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF172338),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF2A3A53)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              record.type == 'لینک' || record.type == 'QR Code'
                  ? Icons.link_rounded
                  : record.type == 'اسکرین‌شات' || record.type == 'اسکن دوربین'
                      ? Icons.document_scanner_outlined
                      : Icons.sms_rounded,
              color: color,
            ),
          ),
          title: Text(
            record.type,
            style: const TextStyle(
              color: ink,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
                const SizedBox(height: 5),
                Text(
                  '$dateText • $timeText • ${record.reasons.length} نشانه',
                  style: const TextStyle(
                    color: Color(0xFF8293AD),
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${record.score}/100',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                record.level,
                style: TextStyle(color: color, fontSize: 9),
              ),
              const Icon(Icons.expand_more, color: muted, size: 17),
            ],
          ),
          children: [
            const Divider(color: Color(0xFF2A3A53), height: 12),
            const Align(
              alignment: Alignment.centerRight,
              child: Text(
                'دلایل ثبت‌شده در زمان بررسی',
                style: TextStyle(
                  color: ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 9),
            ...record.reasons.map(
              (reason) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 6, color: color),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        reason,
                        style: const TextStyle(
                          color: inkSoft,
                          fontSize: 10,
                          height: 1.7,
                        ),
                      ),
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

class _LearningTip extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final Color color;

  const _LearningTip({
    required this.icon,
    required this.title,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF172338),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF2A3A53)),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 11,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: Color(0xFF203452),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: blue, size: 29),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: ink,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: muted,
              fontSize: 11,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  final String text;

  const _SafetyNote({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF332A1B),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF65502B)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFFE7B85C),
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFF0D69A),
                fontSize: 10,
                height: 1.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    return const _SafetyNote(
      text: 'امن‌یار ابزار کمکی آموزشی است. نتیجه کم‌ریسک به معنی تأیید قطعی امنیت محتوا نیست.',
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF172338),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2A3A53)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
