import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/book.dart';
import '../services/epub_service.dart';
import '../services/storage_service.dart';

// ── Reading theme ──────────────────────────────────────────────────────────

enum ReadingTheme { light, sepia, dark }

class ReaderTheme {
  final Color background;
  final Color text;
  final Color barBackground;
  final Color barBorder;
  final Color accent;
  final Color mutedText;
  final Color dimText;

  const ReaderTheme({
    required this.background,
    required this.text,
    required this.barBackground,
    required this.barBorder,
    required this.accent,
    required this.mutedText,
    required this.dimText,
  });

  static const light = ReaderTheme(
    background: Color(0xFFF9F9F9),
    text: Color(0xFF1A1A1A),
    barBackground: Color(0xFFF0F0F0),
    barBorder: Color(0xFFDDDDDD),
    accent: Color(0xFF6B4C3B),
    mutedText: Color(0xFF8B6F47),
    dimText: Color(0xFFAAAAAA),
  );

  static const sepia = ReaderTheme(
    background: Color(0xFFF5F0E8),
    text: Color(0xFF2C2C2C),
    barBackground: Color(0xFFEDE8DE),
    barBorder: Color(0xFFD5CCBA),
    accent: Color(0xFF8B6F47),
    mutedText: Color(0xFF8B6F47),
    dimText: Color(0xFFB09070),
  );

  static const dark = ReaderTheme(
    background: Color(0xFF14131F),
    text: Color(0xFFE5E0D8),
    barBackground: Color(0xFF1E1D2E),
    barBorder: Color(0xFF32304A),
    accent: Color(0xFF8B9DC3),
    mutedText: Color(0xFF7B7FA8),
    dimText: Color(0xFF4A4860),
  );

  static ReaderTheme fromEnum(ReadingTheme t) {
    switch (t) {
      case ReadingTheme.light:
        return light;
      case ReadingTheme.sepia:
        return sepia;
      case ReadingTheme.dark:
        return dark;
    }
  }

  static ReadingTheme fromString(String? s) {
    switch (s) {
      case 'light':
        return ReadingTheme.light;
      case 'dark':
        return ReadingTheme.dark;
      default:
        return ReadingTheme.sepia;
    }
  }

  static String toKey(ReadingTheme t) {
    switch (t) {
      case ReadingTheme.light:
        return 'light';
      case ReadingTheme.sepia:
        return 'sepia';
      case ReadingTheme.dark:
        return 'dark';
    }
  }

  /// Returns a copy of this theme with the accent color overridden,
  /// or the original theme if [override] is null.
  ReaderTheme withAccent(Color? override) {
    if (override == null) return this;
    return ReaderTheme(
      background: background,
      text: text,
      barBackground: barBackground,
      barBorder: barBorder,
      accent: override,
      mutedText: mutedText,
      dimText: dimText,
    );
  }
}

// ── Accent color palette ───────────────────────────────────────────────────

class AccentSwatch {
  final String key;
  final Color color;
  const AccentSwatch(this.key, this.color);
}

const List<AccentSwatch> kAccentSwatches = [
  AccentSwatch('default', Color(0x00000000)), // null override - theme default
  AccentSwatch('blue', Color(0xFF6FA8DC)),
  AccentSwatch('green', Color(0xFF8FBC8F)),
  AccentSwatch('purple', Color(0xFFB19CD9)),
  AccentSwatch('rose', Color(0xFFD98899)),
  AccentSwatch('teal', Color(0xFF7FC8C2)),
  AccentSwatch('amber', Color(0xFFE0B05C)),
  AccentSwatch('grey', Color(0xFFB0B0B8)),
];

// ── Reading mode ───────────────────────────────────────────────────────────

enum ReadingMode { scroll, pageflip }

extension ReadingModeX on ReadingMode {
  static ReadingMode fromString(String? s) {
    switch (s) {
      case 'pageflip':
        return ReadingMode.pageflip;
      default:
        return ReadingMode.scroll;
    }
  }

  static String toKey(ReadingMode m) {
    switch (m) {
      case ReadingMode.scroll:
        return 'scroll';
      case ReadingMode.pageflip:
        return 'pageflip';
    }
  }

  String get label {
    switch (this) {
      case ReadingMode.scroll:
        return 'Scroll';
      case ReadingMode.pageflip:
        return 'Page';
    }
  }
}

// ── Typography settings ────────────────────────────────────────────────────

class TypographySettings {
  final double fontSize;
  final double lineSpacing;
  // 'serif' | 'sans' | 'mono' | 'dyslexic' | 'lora' | 'merriweather' |
  // 'georgia' | 'atkinson'
  final String fontFamily;
  final double letterSpacing;

  const TypographySettings({
    this.fontSize = 17.0,
    this.lineSpacing = 1.75,
    this.fontFamily = 'serif',
    this.letterSpacing = 0.0,
  });

  TypographySettings copyWith({
    double? fontSize,
    double? lineSpacing,
    String? fontFamily,
    double? letterSpacing,
  }) =>
      TypographySettings(
        fontSize: fontSize ?? this.fontSize,
        lineSpacing: lineSpacing ?? this.lineSpacing,
        fontFamily: fontFamily ?? this.fontFamily,
        letterSpacing: letterSpacing ?? this.letterSpacing,
      );

  String? get resolvedFontFamily {
    switch (fontFamily) {
      case 'sans':
        return 'sans-serif';
      case 'mono':
        return 'monospace';
      case 'dyslexic':
        return 'OpenDyslexic';
      case 'serif':
      default:
        return null;
    }
  }

  /// Resolves the final TextStyle, applying Google Fonts for the extended
  /// font options and falling back to resolvedFontFamily for the rest.
  TextStyle resolvedTextStyle(TextStyle base) {
    switch (fontFamily) {
      case 'lora':
        return GoogleFonts.lora(textStyle: base);
      case 'merriweather':
        return GoogleFonts.merriweather(textStyle: base);
      case 'georgia':
        return GoogleFonts.gelasio(textStyle: base);
      case 'atkinson':
        return GoogleFonts.atkinsonHyperlegible(textStyle: base);
      default:
        return base.copyWith(fontFamily: resolvedFontFamily);
    }
  }
}

// ── ReaderScreen — chapter list ────────────────────────────────────────────

class ReaderScreen extends StatefulWidget {
  final Book book;
  const ReaderScreen({super.key, required this.book});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  List<EpubChapter> _chapters = [];
  bool _loading = true;
  String? _error;
  Color? _accentOverride;

  @override
  void initState() {
    super.initState();
    _loadChapters();
    _loadAccent();
  }

  Future<void> _loadAccent() async {
    final accentColor = await StorageService.getSetting('accent_color');
    final parsed = int.tryParse(accentColor ?? '');
    if (mounted && parsed != null) {
      setState(() => _accentOverride = Color(parsed));
    }
  }

  Future<void> _loadChapters() async {
    try {
      final chapters = await EpubService.getChapters(widget.book.filePath);
      setState(() {
        _chapters = chapters;
        _loading = false;
      });

      final savedIndex = widget.book.lastChapterIndex;
      if (savedIndex > 0 && savedIndex < chapters.length && mounted) {
        _openChapter(chapters[savedIndex], replace: true);
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _openChapter(EpubChapter chapter,
      {bool replace = false, double scrollOffset = 0.0}) {
    final route = MaterialPageRoute(
      builder: (_) => ChapterScreen(
        book: widget.book,
        chapter: chapter,
        allChapters: _chapters,
        initialScrollOffset: scrollOffset,
        sessionStart: DateTime.now(),
      ),
    );
    if (replace) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F0E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F0E8),
        elevation: 0,
        title: Text(
          widget.book.title,
          style: const TextStyle(
            color: Color(0xFF2C2C2C),
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        iconTheme: const IconThemeData(color: Color(0xFF2C2C2C)),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF8B6F47)),
            SizedBox(height: 16),
            Text('Loading chapters…',
                style: TextStyle(color: Color(0xFF8B6F47))),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load this book.\n\n$_error',
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center),
        ),
      );
    }

    if (_chapters.isEmpty) {
      return const Center(
        child: Text('No chapters found in this EPUB.',
            style: TextStyle(color: Color(0xFF8B6F47))),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: _chapters.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        indent: 56,
        endIndent: 24,
        color: Color(0xFFDDD5C4),
      ),
      itemBuilder: (context, index) {
        final chapter = _chapters[index];
        final hasTitle = chapter.title.isNotEmpty;
        final isCurrent = index == widget.book.lastChapterIndex;
        return InkWell(
          onTap: () => _openChapter(
            chapter,
            scrollOffset: isCurrent ? widget.book.scrollOffset : 0.0,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: isCurrent
                          ? const Color(0xFF8B6F47)
                          : const Color(0xFFB09070),
                      fontSize: 13,
                      fontWeight:
                          isCurrent ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasTitle ? chapter.title : 'Chapter ${index + 1}',
                    style: TextStyle(
                      color: const Color(0xFF2C2C2C),
                      fontSize: 15,
                      fontWeight:
                          isCurrent ? FontWeight.w600 : FontWeight.w400,
                      height: 1.3,
                    ),
                  ),
                ),
                if (isCurrent)
                  Icon(Icons.bookmark,
                      color: _accentOverride ?? const Color(0xFF8B6F47),
                      size: 16),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right,
                    color: Color(0xFFB09070), size: 20),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── ChapterScreen ──────────────────────────────────────────────────────────

class ChapterScreen extends StatefulWidget {
  final Book book;
  final EpubChapter chapter;
  final List<EpubChapter> allChapters;
  final double initialScrollOffset;
  final DateTime? sessionStart;

  const ChapterScreen({
    super.key,
    required this.book,
    required this.chapter,
    required this.allChapters,
    this.initialScrollOffset = 0.0,
    this.sessionStart,
  });

  @override
  State<ChapterScreen> createState() => _ChapterScreenState();
}

class _ChapterScreenState extends State<ChapterScreen> {
  late List<String> _paragraphs;
  bool _parsing = true;
  late final ScrollController _scrollController;

  // ── Theme ────────────────────────────────────────────────────────────────
  ReadingTheme _readingTheme = ReadingTheme.sepia;

  // ── Typography ───────────────────────────────────────────────────────────
  TypographySettings _typo = const TypographySettings();

  // ── Reading mode ─────────────────────────────────────────────────────────
  ReadingMode _readingMode = ReadingMode.scroll;
  late PageController _pageController;
  final Map<int, List<String>> _allParagraphs = {};
  final Map<int, bool> _parsingPage = {};

  // ── UI visibility ────────────────────────────────────────────────────────
  bool _barsVisible = true;
  Timer? _hideTimer;
  static const _hideDelay = Duration(seconds: 3);

  int _pageFlipIndex = 0;
  Color? _accentOverride;

  // ── Reading session ──────────────────────────────────────────────────────
  late DateTime _sessionStart;
  Timer? _sessionTimer;
  Duration _sessionElapsed = Duration.zero;

  int get _currentIndex =>
      _readingMode == ReadingMode.pageflip ? _pageFlipIndex : widget.chapter.index;
  bool get _hasPrev => _currentIndex > 0;
  bool get _hasNext => _currentIndex < widget.allChapters.length - 1;
  ReaderTheme get _theme =>
      ReaderTheme.fromEnum(_readingTheme).withAccent(_accentOverride);

  @override
  void initState() {
    super.initState();
    _sessionStart = widget.sessionStart ?? DateTime.now();
    _sessionElapsed = DateTime.now().difference(_sessionStart);
    _sessionTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {
          _sessionElapsed = DateTime.now().difference(_sessionStart);
        });
      }
    });
    _scrollController = ScrollController(
      initialScrollOffset: widget.initialScrollOffset,
    );
    _pageController = PageController(initialPage: widget.chapter.index);
    _pageFlipIndex = widget.chapter.index;
    _scrollController.addListener(_onScrollProgress);
    _saveChapterIndex();
    _parse();
    _loadSettings();
    _resetHideTimer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _sessionTimer?.cancel();
    _saveScrollOffset(
        _scrollController.hasClients ? _scrollController.offset : 0.0);
    _scrollController.removeListener(_onScrollProgress);
    _scrollController.dispose();
    _pageController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // ── Settings load/save ────────────────────────────────────────────────────

  Future<void> _loadSettings() async {
    final theme = await StorageService.getSetting('reading_theme');
    final fontSize = await StorageService.getSetting('font_size');
    final lineSpacing = await StorageService.getSetting('line_spacing');
    final fontFamily = await StorageService.getSetting('font_family');
    final letterSpacing = await StorageService.getSetting('letter_spacing');
    final readingMode = await StorageService.getSetting('reading_mode');
    final accentColor = await StorageService.getSetting('accent_color');
    if (mounted) {
      setState(() {
        _readingTheme = ReaderTheme.fromString(theme);
        _typo = TypographySettings(
          fontSize: double.tryParse(fontSize ?? '') ?? 17.0,
          lineSpacing: double.tryParse(lineSpacing ?? '') ?? 1.75,
          fontFamily: fontFamily ?? 'serif',
          letterSpacing: double.tryParse(letterSpacing ?? '') ?? 0.0,
        );
        _readingMode = ReadingModeX.fromString(readingMode);
        final parsedAccent = int.tryParse(accentColor ?? '');
        _accentOverride =
            parsedAccent != null ? Color(parsedAccent) : null;
      });
      if (_readingMode == ReadingMode.pageflip) {
        _ensurePageParsed(widget.chapter.index);
      }
    }
  }

  Future<void> _saveAccentColor(Color? color) async {
    if (color == null) {
      await StorageService.setSetting('accent_color', '');
    } else {
      await StorageService.setSetting(
          'accent_color', color.value.toString());
    }
  }

  void _setAccentOverride(Color? color) {
    setState(() => _accentOverride = color);
    _saveAccentColor(color);
  }

  Future<void> _saveTheme(ReadingTheme t) async {
    await StorageService.setSetting('reading_theme', ReaderTheme.toKey(t));
  }

  Future<void> _saveTypo(TypographySettings t) async {
    await StorageService.setSetting('font_size', t.fontSize.toString());
    await StorageService.setSetting('line_spacing', t.lineSpacing.toString());
    await StorageService.setSetting('font_family', t.fontFamily);
    await StorageService.setSetting(
        'letter_spacing', t.letterSpacing.toString());
  }

  Future<void> _saveReadingMode(ReadingMode m) async {
    await StorageService.setSetting('reading_mode', ReadingModeX.toKey(m));
  }

  void _setReadingMode(ReadingMode next) {
    if (next == _readingMode) return;
    final startIndex = _currentIndex;
    setState(() {
      _readingMode = next;
      if (next == ReadingMode.pageflip) {
        _pageFlipIndex = startIndex;
      }
    });
    _saveReadingMode(next);
    if (next == ReadingMode.pageflip) {
      _ensurePageParsed(startIndex);
      if (startIndex + 1 < widget.allChapters.length) {
        _ensurePageParsed(startIndex + 1);
      }
      if (startIndex - 1 >= 0) {
        _ensurePageParsed(startIndex - 1);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(startIndex);
        }
      });
    }
    _resetHideTimer();
  }

  Future<void> _ensurePageParsed(int chapterIndex) async {
    if (_allParagraphs.containsKey(chapterIndex) ||
        _parsingPage[chapterIndex] == true) {
      return;
    }
    if (chapterIndex < 0 || chapterIndex >= widget.allChapters.length) return;
    _parsingPage[chapterIndex] = true;
    final chapter = widget.allChapters[chapterIndex];
    final paragraphs = await Future.microtask(
      () => HtmlStripper.toParagraphs(chapter.htmlContent),
    );
    final cleaned = _removeHeadingBleed(paragraphs, chapter.title);
    _parsingPage[chapterIndex] = false;
    if (mounted) {
      setState(() {
        _allParagraphs[chapterIndex] = cleaned;
      });
    }
  }

  void _onPageChanged(int index) {
    _pageFlipIndex = index;
    StorageService.updateChapterIndex(widget.book.id, index);
    _ensurePageParsed(index);
    if (index + 1 < widget.allChapters.length) {
      _ensurePageParsed(index + 1);
    }
    if (index - 1 >= 0) {
      _ensurePageParsed(index - 1);
    }
    setState(() {});
  }

  void _goToPage(int index) {
    if (index < 0 || index >= widget.allChapters.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _onScrollProgress() {
    if (mounted) setState(() {});
  }

  /// Returns the current reading progress as a fraction (0.0 - 1.0).
  /// Scroll mode: position within the current chapter.
  /// Pageflip mode: overall position within the book (by chapter).
  /// Formats session elapsed time as "Xm" (under an hour) or "Xh Ym".
  String get _sessionLabel {
    final minutes = _sessionElapsed.inMinutes;
    if (minutes < 60) {
      return '${minutes}m';
    }
    final hours = minutes ~/ 60;
    final remMinutes = minutes % 60;
    return '${hours}h ${remMinutes}m';
  }

  double get _progressFraction {
    if (_readingMode == ReadingMode.pageflip) {
      final total = widget.allChapters.length;
      if (total <= 1) return 1.0;
      return (_currentIndex + 1) / total;
    }
    if (!_scrollController.hasClients) return 0.0;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return 1.0;
    final fraction = _scrollController.offset / maxExtent;
    return fraction.clamp(0.0, 1.0);
  }

  void _openTypographyPanel() {
    _hideTimer?.cancel();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TypographyPanel(
        theme: _theme,
        baseTheme: ReaderTheme.fromEnum(_readingTheme),
        settings: _typo,
        accentOverride: _accentOverride,
        readingTheme: _readingTheme,
        readingMode: _readingMode,
        currentIndex: _currentIndex,
        totalChapters: widget.allChapters.length,
        chapterTitle: widget.allChapters[_currentIndex].title,
        onChanged: (updated) {
          setState(() => _typo = updated);
          _saveTypo(updated);
        },
        onAccentChanged: _setAccentOverride,
        onThemeChanged: (t) {
          setState(() => _readingTheme = t);
          _saveTheme(t);
        },
        onReadingModeChanged: (m) {
          _setReadingMode(m);
        },
      ),
    ).then((_) => _resetHideTimer());
  }

  // ── Bar visibility ────────────────────────────────────────────────────────

  void _resetHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideDelay, _hideBars);
  }

  void _hideBars() {
    if (!mounted) return;
    setState(() => _barsVisible = false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _showBars() {
    if (!mounted) return;
    setState(() => _barsVisible = true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _resetHideTimer();
  }

  void _onTap() {
    if (_barsVisible) {
      _resetHideTimer();
    } else {
      _showBars();
    }
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  Future<void> _saveChapterIndex() async {
    await StorageService.updateChapterIndex(widget.book.id, _currentIndex);
  }

  Future<void> _saveScrollOffset(double offset) async {
    await StorageService.updateScrollOffset(widget.book.id, offset);
  }

  Future<void> _parse() async {
    final paragraphs = await Future.microtask(
      () => HtmlStripper.toParagraphs(widget.chapter.htmlContent),
    );
    final cleaned = _removeHeadingBleed(paragraphs, widget.chapter.title);
    if (mounted) {
      setState(() {
        _paragraphs = cleaned;
        _parsing = false;
      });
      if (widget.initialScrollOffset > 0) {
        _restoreScrollPosition();
      }
    }
  }

  void _restoreScrollPosition() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      if (maxExtent >= widget.initialScrollOffset) {
        _scrollController.jumpTo(widget.initialScrollOffset);
      } else {
        _restoreScrollPosition();
      }
    });
  }

  void _navigateTo(EpubChapter target) {
    _saveScrollOffset(
        _scrollController.hasClients ? _scrollController.offset : 0.0);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ChapterScreen(
          book: widget.book,
          chapter: target,
          allChapters: widget.allChapters,
          initialScrollOffset: 0.0,
          sessionStart: _sessionStart,
        ),
      ),
    );
  }

  List<String> _removeHeadingBleed(List<String> paragraphs, String title) {
    if (paragraphs.isEmpty || title.isEmpty) return paragraphs;
    final first = paragraphs.first.trim().toLowerCase();
    final t = title.trim().toLowerCase();
    if (first == t || first.startsWith(t) || t.startsWith(first)) {
      return paragraphs.sublist(1);
    }
    return paragraphs;
  }

  (String, String) _splitFirstSentence(String paragraph) {
    final match = RegExp(r'[.!?](?:\s|$)').firstMatch(paragraph);
    if (match == null) return (paragraph, '');
    final first = paragraph.substring(0, match.end).trim();
    final rest = paragraph.substring(match.end).trim();
    return (first, rest);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final theme = _theme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      color: theme.background,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: _onTap,
          child: Stack(
            children: [
              // ── Reading content ──────────────────────────────────────
              _readingMode == ReadingMode.pageflip
                  ? _buildPageFlipContent(theme, bottomPadding)
                  : (_parsing
                      ? Center(
                          child: CircularProgressIndicator(color: theme.accent),
                        )
                      : _FadeIn(
                          key: ValueKey('scroll-${widget.chapter.index}'),
                          child: _buildContent(theme, bottomPadding),
                        )),

              // ── Reading progress bar (always visible) ─────────────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _ProgressBar(
                  fraction: _progressFraction,
                  theme: theme,
                ),
              ),

              // ── Top bar ──────────────────────────────────────────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedSlide(
                  offset: _barsVisible ? Offset.zero : const Offset(0, -1),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  child: AnimatedOpacity(
                    opacity: _barsVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: _TopBar(
                      bookTitle: widget.book.title,
                      theme: theme,
                    ),
                  ),
                ),
              ),

              // ── Bottom bar ────────────────────────────────────────────
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: AnimatedSlide(
                  offset: _barsVisible ? Offset.zero : const Offset(0, 1),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  child: AnimatedOpacity(
                    opacity: _barsVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: _NavBar(
                      hasPrev: _hasPrev,
                      hasNext: _hasNext,
                      currentIndex: _currentIndex,
                      totalChapters: widget.allChapters.length,
                      bottomPadding: bottomPadding,
                      theme: theme,
                      onPrev: _hasPrev
                          ? () {
                              if (_readingMode == ReadingMode.pageflip) {
                                _goToPage(_currentIndex - 1);
                              } else {
                                _navigateTo(
                                    widget.allChapters[_currentIndex - 1]);
                              }
                            }
                          : null,
                      onNext: _hasNext
                          ? () {
                              if (_readingMode == ReadingMode.pageflip) {
                                _goToPage(_currentIndex + 1);
                              } else {
                                _navigateTo(
                                    widget.allChapters[_currentIndex + 1]);
                              }
                            }
                          : null,
                      onOpenSettings: _openTypographyPanel,
                      sessionLabel: _sessionLabel,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(ReaderTheme theme, double bottomPadding) {
    if (_paragraphs.isEmpty) {
      return Center(
        child: Text(
          'This chapter appears to be empty.',
          style: TextStyle(color: theme.mutedText),
        ),
      );
    }

    final topBarHeight = MediaQuery.of(context).padding.top + kToolbarHeight;
    const navBarHeight = 60.0;

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(
        24,
        topBarHeight + 24,
        24,
        navBarHeight + bottomPadding + 24,
      ),
      itemCount: _paragraphs.length + 1,
      itemBuilder: (context, index) {
        // ── Chapter title ──
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 32),
            child: Text(
              widget.chapter.title.isNotEmpty
                  ? widget.chapter.title
                  : 'Chapter ${_currentIndex + 1}',
              style: _typo.resolvedTextStyle(TextStyle(
                color: theme.text,
                fontSize: _typo.fontSize + 6,
                fontWeight: FontWeight.w700,
                height: 1.3,
                letterSpacing: _typo.letterSpacing,
              )),
            ),
          );
        }

        final paraIndex = index - 1;
        final text = _paragraphs[paraIndex];

        // ── First paragraph: bold first sentence ──
        if (paraIndex == 0) {
          final (first, rest) = _splitFirstSentence(text);
          return Padding(
            padding: EdgeInsets.only(bottom: _typo.fontSize * 1.2),
            child: RichText(
              text: TextSpan(
                style: _typo.resolvedTextStyle(TextStyle(
                  color: theme.text,
                  fontSize: _typo.fontSize,
                  height: _typo.lineSpacing,
                  letterSpacing: _typo.letterSpacing,
                )),
                children: [
                  TextSpan(
                    text: first,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (rest.isNotEmpty)
                    TextSpan(
                      text: ' $rest',
                      style: const TextStyle(fontWeight: FontWeight.w400),
                    ),
                ],
              ),
            ),
          );
        }

        // ── Regular paragraph ──
        return Padding(
          padding: EdgeInsets.only(bottom: _typo.fontSize * 1.2),
          child: Text(
            text,
            style: _typo.resolvedTextStyle(TextStyle(
              color: theme.text,
              fontSize: _typo.fontSize,
              height: _typo.lineSpacing,
              fontWeight: FontWeight.w400,
              letterSpacing: _typo.letterSpacing,
            )),
          ),
        );
      },
    );
  }

  // ── Page-flip mode ───────────────────────────────────────────────────────

  Widget _buildPageFlipContent(ReaderTheme theme, double bottomPadding) {
    final topBarHeight = MediaQuery.of(context).padding.top + kToolbarHeight;
    const navBarHeight = 60.0;

    return PageView.builder(
      controller: _pageController,
      itemCount: widget.allChapters.length,
      onPageChanged: _onPageChanged,
      itemBuilder: (context, pageIndex) {
        final chapter = widget.allChapters[pageIndex];
        final paragraphs = _allParagraphs[pageIndex];

        if (paragraphs == null) {
          // Trigger parsing for this page if not started yet.
          _ensurePageParsed(pageIndex);
          return Center(
            child: CircularProgressIndicator(color: theme.accent),
          );
        }

        if (paragraphs.isEmpty) {
          return Center(
            child: Text(
              'This chapter appears to be empty.',
              style: TextStyle(color: theme.mutedText),
            ),
          );
        }

        return _FadeIn(
          key: ValueKey('page-$pageIndex'),
          child: ListView.builder(
          padding: EdgeInsets.fromLTRB(
            24,
            topBarHeight + 24,
            24,
            navBarHeight + bottomPadding + 24,
          ),
          itemCount: paragraphs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Text(
                  chapter.title.isNotEmpty
                      ? chapter.title
                      : 'Chapter ${pageIndex + 1}',
                  style: _typo.resolvedTextStyle(TextStyle(
                    color: theme.text,
                    fontSize: _typo.fontSize + 6,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    letterSpacing: _typo.letterSpacing,
                  )),
                ),
              );
            }

            final paraIndex = index - 1;
            final text = paragraphs[paraIndex];

            if (paraIndex == 0) {
              final (first, rest) = _splitFirstSentence(text);
              return Padding(
                padding: EdgeInsets.only(bottom: _typo.fontSize * 1.2),
                child: RichText(
                  text: TextSpan(
                    style: _typo.resolvedTextStyle(TextStyle(
                      color: theme.text,
                      fontSize: _typo.fontSize,
                      height: _typo.lineSpacing,
                      letterSpacing: _typo.letterSpacing,
                    )),
                    children: [
                      TextSpan(
                        text: first,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (rest.isNotEmpty)
                        TextSpan(
                          text: ' $rest',
                          style: const TextStyle(fontWeight: FontWeight.w400),
                        ),
                    ],
                  ),
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.only(bottom: _typo.fontSize * 1.2),
              child: Text(
                text,
                style: _typo.resolvedTextStyle(TextStyle(
                  color: theme.text,
                  fontSize: _typo.fontSize,
                  height: _typo.lineSpacing,
                  fontWeight: FontWeight.w400,
                  letterSpacing: _typo.letterSpacing,
                )),
              ),
            );
          },
          ),
        );
      },
    );
  }
}

// ── Fade-in wrapper ─────────────────────────────────────────────────────────

/// Wraps [child] and fades it in from 0 to 1 opacity once, the first time
/// it's built (e.g. when chapter content finishes parsing). Subsequent
/// rebuilds with the same key do not re-trigger the fade.
class _FadeIn extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const _FadeIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 400),
  });

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> {
  double _opacity = 0.0;

  @override
  void initState() {
    super.initState();
    // Defer to next frame so the initial 0-opacity frame actually renders
    // before animating to 1, producing a visible fade.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = 1.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _opacity,
      duration: widget.duration,
      curve: Curves.easeIn,
      child: widget.child,
    );
  }
}

// ── Reading progress bar ───────────────────────────────────────────────────

class _ProgressBar extends StatelessWidget {
  final double fraction;
  final ReaderTheme theme;

  const _ProgressBar({required this.fraction, required this.theme});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    return SizedBox(
      height: topInset + 3,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: 2.5,
          width: double.infinity,
          child: Stack(
            children: [
              Container(color: theme.barBorder.withOpacity(0.3)),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: fraction.clamp(0.0, 1.0),
                child: Container(color: theme.accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Top bar ────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final String bookTitle;
  final ReaderTheme theme;

  const _TopBar({required this.bookTitle, required this.theme});

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Container(
      color: theme.barBackground.withOpacity(0.95),
      padding: EdgeInsets.fromLTRB(4, topPadding, 16, 0),
      height: topPadding + kToolbarHeight,
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back, color: theme.text, size: 22),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Text(
              bookTitle,
              style: TextStyle(
                color: theme.mutedText,
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Navigation bar ─────────────────────────────────────────────────────────

class _NavBar extends StatelessWidget {
  final bool hasPrev;
  final bool hasNext;
  final int currentIndex;
  final int totalChapters;
  final double bottomPadding;
  final ReaderTheme theme;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onOpenSettings;
  final String sessionLabel;

  const _NavBar({
    required this.hasPrev,
    required this.hasNext,
    required this.currentIndex,
    required this.totalChapters,
    required this.bottomPadding,
    required this.theme,
    required this.onPrev,
    required this.onNext,
    required this.onOpenSettings,
    required this.sessionLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: theme.barBackground,
        border: Border(top: BorderSide(color: theme.barBorder, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + bottomPadding),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Previous
          _NavButton(
            icon: Icons.arrow_back_ios_rounded,
            label: 'Previous',
            onTap: onPrev,
            enabled: hasPrev,
            theme: theme,
          ),

          // Centre: chapter counter + session time
          Expanded(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${currentIndex + 1} / $totalChapters',
                    style: TextStyle(
                      color: theme.mutedText,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    sessionLabel,
                    style: TextStyle(
                      color: theme.dimText,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Settings
          GestureDetector(
            onTap: onOpenSettings,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(Icons.tune_rounded, color: theme.text, size: 20),
            ),
          ),

          const SizedBox(width: 4),

          // Next
          _NavButton(
            icon: Icons.arrow_forward_ios_rounded,
            label: 'Next',
            onTap: onNext,
            enabled: hasNext,
            theme: theme,
            iconOnRight: true,
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final ReaderTheme theme;
  final bool iconOnRight;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.enabled,
    required this.theme,
    this.iconOnRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = enabled ? theme.text : theme.dimText;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: iconOnRight
          ? [
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: color)),
              const SizedBox(width: 4),
              Icon(icon, size: 14, color: color),
            ]
          : [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: color)),
            ],
    );
    if (!enabled) {
      return Padding(padding: const EdgeInsets.all(8), child: content);
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(padding: const EdgeInsets.all(8), child: content),
    );
  }
}

// ── Typography panel ───────────────────────────────────────────────────────

class _TypographyPanel extends StatefulWidget {
  final ReaderTheme theme;
  final ReaderTheme baseTheme;
  final TypographySettings settings;
  final Color? accentOverride;
  final ReadingTheme readingTheme;
  final ReadingMode readingMode;
  final int currentIndex;
  final int totalChapters;
  final String chapterTitle;
  final ValueChanged<TypographySettings> onChanged;
  final ValueChanged<Color?> onAccentChanged;
  final ValueChanged<ReadingTheme> onThemeChanged;
  final ValueChanged<ReadingMode> onReadingModeChanged;

  const _TypographyPanel({
    required this.theme,
    required this.baseTheme,
    required this.settings,
    required this.accentOverride,
    required this.readingTheme,
    required this.readingMode,
    required this.currentIndex,
    required this.totalChapters,
    required this.chapterTitle,
    required this.onChanged,
    required this.onAccentChanged,
    required this.onThemeChanged,
    required this.onReadingModeChanged,
  });

  @override
  State<_TypographyPanel> createState() => _TypographyPanelState();
}

class _TypographyPanelState extends State<_TypographyPanel> {
  late TypographySettings _current;
  late Color? _accent;
  late ReadingTheme _readingTheme;
  late ReadingMode _readingMode;

  @override
  void initState() {
    super.initState();
    _current = widget.settings;
    _accent = widget.accentOverride;
    _readingTheme = widget.readingTheme;
    _readingMode = widget.readingMode;
  }

  void _update(TypographySettings updated) {
    setState(() => _current = updated);
    widget.onChanged(updated);
  }

  void _updateTheme(ReadingTheme t) {
    setState(() => _readingTheme = t);
    widget.onThemeChanged(t);
  }

  void _updateReadingMode(ReadingMode m) {
    setState(() => _readingMode = m);
    widget.onReadingModeChanged(m);
  }

  String _themeLabelFor(ReadingTheme t) {
    switch (t) {
      case ReadingTheme.light:
        return 'Light';
      case ReadingTheme.sepia:
        return 'Sepia';
      case ReadingTheme.dark:
        return 'Dark';
    }
  }

  void _updateAccent(Color? color) {
    setState(() => _accent = color);
    widget.onAccentChanged(color);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme.withAccent(_accent);
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
      decoration: BoxDecoration(
        color: theme.barBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: theme.barBorder, width: 0.5)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).padding.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: theme.barBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Chapter info
          Text(
            widget.chapterTitle.isNotEmpty
                ? widget.chapterTitle
                : 'Chapter ${widget.currentIndex + 1}',
            style: TextStyle(
              color: theme.text,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.currentIndex + 1} / ${widget.totalChapters}',
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),

          // Reading theme
          Text(
            'Theme',
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: ReadingTheme.values.map((t) {
              final selected = t == _readingTheme;
              return GestureDetector(
                onTap: () => _updateTheme(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? theme.accent.withOpacity(0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? theme.accent : theme.barBorder,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Text(
                    _themeLabelFor(t),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? theme.accent : theme.mutedText,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),

          // Reading mode
          Text(
            'Reading Mode',
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: ReadingMode.values.map((m) {
              final selected = m == _readingMode;
              return GestureDetector(
                onTap: () => _updateReadingMode(m),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? theme.accent.withOpacity(0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? theme.accent : theme.barBorder,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Text(
                    m.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? theme.accent : theme.mutedText,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          Text(
            'Typography',
            style: TextStyle(
              color: theme.text,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 24),

          // Font size
          _SliderRow(
            label: 'Font Size',
            value: '${_current.fontSize.round()}pt',
            theme: theme,
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: theme.accent,
              inactiveTrackColor: theme.barBorder,
              thumbColor: theme.accent,
              overlayColor: theme.accent.withOpacity(0.15),
            ),
            child: Slider(
              value: _current.fontSize,
              min: 14,
              max: 26,
              divisions: 12,
              onChanged: (v) => _update(_current.copyWith(fontSize: v)),
            ),
          ),
          const SizedBox(height: 8),

          // Line spacing
          _SliderRow(
            label: 'Line Spacing',
            value: _current.lineSpacing.toStringAsFixed(1),
            theme: theme,
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: theme.accent,
              inactiveTrackColor: theme.barBorder,
              thumbColor: theme.accent,
              overlayColor: theme.accent.withOpacity(0.15),
            ),
            child: Slider(
              value: _current.lineSpacing,
              min: 1.2,
              max: 2.4,
              divisions: 12,
              onChanged: (v) => _update(_current.copyWith(lineSpacing: v)),
            ),
          ),
          const SizedBox(height: 8),

          // Letter spacing
          _SliderRow(
            label: 'Letter Spacing',
            value: _current.letterSpacing.toStringAsFixed(1),
            theme: theme,
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: theme.accent,
              inactiveTrackColor: theme.barBorder,
              thumbColor: theme.accent,
              overlayColor: theme.accent.withOpacity(0.15),
            ),
            child: Slider(
              value: _current.letterSpacing,
              min: 0.0,
              max: 2.0,
              divisions: 10,
              onChanged: (v) => _update(_current.copyWith(letterSpacing: v)),
            ),
          ),
          const SizedBox(height: 20),

          // Font family
          Text(
            'Font',
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _FontChip(
                label: 'Serif',
                sampleFamily: null,
                selected: _current.fontFamily == 'serif',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'serif')),
              ),
              _FontChip(
                label: 'Sans',
                sampleFamily: 'sans-serif',
                selected: _current.fontFamily == 'sans',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'sans')),
              ),
              _FontChip(
                label: 'Mono',
                sampleFamily: 'monospace',
                selected: _current.fontFamily == 'mono',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'mono')),
              ),
              _FontChip(
                label: 'Dyslexic',
                sampleFamily: 'OpenDyslexic',
                selected: _current.fontFamily == 'dyslexic',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'dyslexic')),
              ),
              _FontChip(
                label: 'Lora',
                sampleFamily: GoogleFonts.lora().fontFamily,
                selected: _current.fontFamily == 'lora',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'lora')),
              ),
              _FontChip(
                label: 'Merriweather',
                sampleFamily: GoogleFonts.merriweather().fontFamily,
                selected: _current.fontFamily == 'merriweather',
                theme: theme,
                onTap: () =>
                    _update(_current.copyWith(fontFamily: 'merriweather')),
              ),
              _FontChip(
                label: 'Georgia',
                sampleFamily: GoogleFonts.gelasio().fontFamily,
                selected: _current.fontFamily == 'georgia',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'georgia')),
              ),
              _FontChip(
                label: 'Atkinson',
                sampleFamily: GoogleFonts.atkinsonHyperlegible().fontFamily,
                selected: _current.fontFamily == 'atkinson',
                theme: theme,
                onTap: () => _update(_current.copyWith(fontFamily: 'atkinson')),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Accent color
          Text(
            'Accent Color',
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: kAccentSwatches.map((swatch) {
              final isDefault = swatch.key == 'default';
              final swatchColor = isDefault ? widget.baseTheme.accent : swatch.color;
              final selected = isDefault
                  ? _accent == null
                  : _accent?.value == swatch.color.value;
              return GestureDetector(
                onTap: () => _updateAccent(isDefault ? null : swatch.color),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: swatchColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? theme.text : theme.barBorder,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                  child: isDefault
                      ? Icon(Icons.refresh,
                          size: 16,
                          color: selected ? theme.text : theme.mutedText)
                      : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
        ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final String value;
  final ReaderTheme theme;

  const _SliderRow({
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                color: theme.mutedText,
                fontSize: 13,
                fontWeight: FontWeight.w600)),
        Text(value,
            style: TextStyle(
                color: theme.accent,
                fontSize: 13,
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _FontChip extends StatelessWidget {
  final String label;
  final String? sampleFamily;
  final bool selected;
  final ReaderTheme theme;
  final VoidCallback onTap;

  const _FontChip({
    required this.label,
    required this.sampleFamily,
    required this.selected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? theme.accent.withOpacity(0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? theme.accent : theme.barBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: sampleFamily,
            fontSize: 15,
            fontWeight:
                selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? theme.accent : theme.mutedText,
          ),
        ),
      ),
    );
  }
}