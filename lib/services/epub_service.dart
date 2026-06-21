import 'dart:io';
import 'dart:typed_data';
import 'package:epubx/epubx.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class EpubParseResult {
  final String title;
  final String author;
  final Uint8List? coverBytes;

  const EpubParseResult({
    required this.title,
    required this.author,
    this.coverBytes,
  });
}

class EpubImportResult {
  final String title;
  final String author;
  final String savedEpubPath;
  final String? savedCoverPath;
  final bool wasDuplicate;

  const EpubImportResult({
    required this.title,
    required this.author,
    required this.savedEpubPath,
    this.savedCoverPath,
    this.wasDuplicate = false,
  });
}

/// A single chapter extracted from the EPUB spine.
class EpubChapter {
  /// Display title — from the EPUB heading, empty string if none.
  final String title;

  /// Raw HTML content of this chapter.
  final String htmlContent;

  /// Zero-based position in spine order.
  final int index;

  const EpubChapter({
    required this.title,
    required this.htmlContent,
    required this.index,
  });
}

class EpubService {
  // ── Folders ───────────────────────────────────────────────────────────────

  static Future<Directory> _epubDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'epubs'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<Directory> _coverDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'covers'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// Full import: parse + copy EPUB + save cover.
  /// Returns null on hard failure.
  /// Returns result with wasDuplicate=true if the book already exists.
  static Future<EpubImportResult?> importEpub(String pickedPath) async {
    try {
      final bytes = await File(pickedPath).readAsBytes();
      final book = await EpubReader.readBook(bytes);

      final title = book.Title?.trim().isNotEmpty == true
          ? book.Title!.trim()
          : _titleFromPath(pickedPath);

      final author = book.Author?.trim().isNotEmpty == true
          ? book.Author!.trim()
          : 'Unknown Author';

      final safeTitle = _safeFilename(title);
      final epubDir = await _epubDir();
      final epubDest = p.join(epubDir.path, '$safeTitle.epub');

      // ── Duplicate check ──────────────────────────────────────────────────
      if (await File(epubDest).exists()) {
        debugPrint('NARRATIQ: Duplicate detected — $epubDest already exists');
        final coverDir = await _coverDir();
        final coverDest = p.join(coverDir.path, '$safeTitle.jpg');
        return EpubImportResult(
          title: title,
          author: author,
          savedEpubPath: epubDest,
          savedCoverPath:
              await File(coverDest).exists() ? coverDest : null,
          wasDuplicate: true,
        );
      }

      // ── Copy EPUB ────────────────────────────────────────────────────────
      await File(pickedPath).copy(epubDest);
      debugPrint('NARRATIQ: EPUB saved to $epubDest');

      // ── Save cover ───────────────────────────────────────────────────────
      String? coverPath;
      final coverBytes = _extractCoverBytes(book);
      if (coverBytes != null) {
        final coverDir = await _coverDir();
        final coverDest = p.join(coverDir.path, '$safeTitle.jpg');
        await File(coverDest).writeAsBytes(coverBytes);
        coverPath = coverDest;
        debugPrint('NARRATIQ: Cover saved to $coverDest');
      } else {
        debugPrint('NARRATIQ: No cover found in EPUB');
      }

      return EpubImportResult(
        title: title,
        author: author,
        savedEpubPath: epubDest,
        savedCoverPath: coverPath,
      );
    } catch (e) {
      debugPrint('NARRATIQ: EpubService.importEpub error: $e');
      return null;
    }
  }

  /// Lightweight parse only — no file copying.
  static Future<EpubParseResult?> parseEpub(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final book = await EpubReader.readBook(bytes);

      final title = book.Title?.trim().isNotEmpty == true
          ? book.Title!.trim()
          : _titleFromPath(filePath);

      final author = book.Author?.trim().isNotEmpty == true
          ? book.Author!.trim()
          : 'Unknown Author';

      return EpubParseResult(
        title: title,
        author: author,
        coverBytes: _extractCoverBytes(book),
      );
    } catch (e) {
      debugPrint('NARRATIQ: EpubService.parseEpub error: $e');
      return null;
    }
  }

  /// Extract all chapters in spine order.
  /// Title comes from the EPUB chapter heading — empty string if none.
  /// Skips chapters with no HTML content.
  static Future<List<EpubChapter>> getChapters(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final book = await EpubReader.readBook(bytes);

      final chapters = book.Chapters;
      if (chapters == null || chapters.isEmpty) {
        debugPrint('NARRATIQ: No chapters found in spine');
        return [];
      }

      final result = <EpubChapter>[];
      int spineIndex = 0;

      for (final chapter in chapters) {
        final html = chapter.HtmlContent;
        if (html == null || html.trim().isEmpty) continue;

        // Title: use chapter.Title if present, else empty string.
        // Do NOT fall back to numbering — design constraint.
        final title = chapter.Title?.trim() ?? '';
        print('NARRATIQ chapter[$spineIndex] title="$title" html_start="${html.substring(0, html.length.clamp(0, 500))}"');

        result.add(EpubChapter(
          title: title,
          htmlContent: html,
          index: spineIndex,
        ));

        spineIndex++;

        // Recurse into sub-chapters (some EPUBs nest them)
        if (chapter.SubChapters != null && chapter.SubChapters!.isNotEmpty) {
          for (final sub in chapter.SubChapters!) {
            final subHtml = sub.HtmlContent;
            if (subHtml == null || subHtml.trim().isEmpty) continue;
            result.add(EpubChapter(
              title: sub.Title?.trim() ?? '',
              htmlContent: subHtml,
              index: spineIndex,
            ));
            spineIndex++;
          }
        }
      }

      debugPrint('NARRATIQ: Extracted ${result.length} chapters from spine');
      return result;
    } catch (e) {
      debugPrint('NARRATIQ: EpubService.getChapters error: $e');
      return [];
    }
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  static Uint8List? _extractCoverBytes(EpubBook book) {
    try {
      final images = book.Content?.Images;
      if (images == null || images.isEmpty) return null;

      final coverKeys =
          images.keys.where((k) => k.toLowerCase().contains('cover'));
      if (coverKeys.isNotEmpty) {
        final data = images[coverKeys.first]?.Content;
        if (data != null) return Uint8List.fromList(data);
      }

      final data = images.values.first.Content;
      if (data != null) return Uint8List.fromList(data);

      return null;
    } catch (_) {
      return null;
    }
  }

  static String _titleFromPath(String filePath) {
    final name = p.basename(filePath);
    return name.endsWith('.epub') ? name.substring(0, name.length - 5) : name;
  }

  static String _safeFilename(String title) {
    return title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim()
        .substring(0, title.length.clamp(0, 80));
  }
}

/// Converts raw EPUB HTML into a clean list of paragraph strings.
/// No external dependencies — pure Dart string processing.
class HtmlStripper {
  static List<String> toParagraphs(String html) {
    // 1. Normalise line endings
    String s = html.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    // 2. Strip <head>...</head> entirely
    s = s.replaceAll(RegExp(r'<head[^>]*>.*?</head>', dotAll: true, caseSensitive: false), '');

    // 3. Remove heading elements entirely (tag + content) — they are rendered
    //    separately as the chapter title widget. Keeping them causes duplication.
    s = s.replaceAll(
      RegExp(r'<h[1-6][^>]*>.*?</h[1-6]>', dotAll: true, caseSensitive: false),
      '\n',
    );

    // Insert paragraph breaks at remaining block-level boundaries BEFORE stripping tags.
    const blockTags = r'p|div|br|li|tr|blockquote|section|article';
    // Opening block tags → newline before content
    s = s.replaceAllMapped(
      RegExp(r'<(' + blockTags + r')(\s[^>]*)?>',  caseSensitive: false),
      (_) => '\n',
    );
    // Closing block tags → newline after content
    s = s.replaceAllMapped(
      RegExp(r'</(' + blockTags + r')>', caseSensitive: false),
      (_) => '\n',
    );

    // 4. Strip all remaining tags
    s = s.replaceAll(RegExp(r'<[^>]+>'), '');

    // 5. Decode common HTML entities
    s = _decodeEntities(s);

    // 6. Split on newlines, trim each line, drop empties
    final lines = s
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    // 7. Merge lines that are clearly continuations (no sentence-ending punctuation)
    //    and split into proper paragraphs. This handles EPUBs that wrap long
    //    paragraphs across multiple <span> or <div> elements.
    final paragraphs = <String>[];
    final buffer = StringBuffer();

    for (final line in lines) {
      if (buffer.isEmpty) {
        buffer.write(line);
      } else {
        final last = buffer.toString();
        final endsWithSentence = last.endsWith('.') ||
            last.endsWith('!') ||
            last.endsWith('?') ||
            last.endsWith('"') ||
            last.endsWith('\u201d') || // right double quote "
            last.endsWith('\u2019') || // right single quote '
            last.endsWith('…') ||
            last.endsWith(':');

        // If previous buffer ends with sentence punctuation, flush it
        if (endsWithSentence) {
          paragraphs.add(buffer.toString());
          buffer.clear();
          buffer.write(line);
        } else {
          // Continuation — join with a space
          buffer.write(' $line');
        }
      }
    }
    if (buffer.isNotEmpty) paragraphs.add(buffer.toString());

    return paragraphs;
  }

  static String _decodeEntities(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('\u00a0', ' ')        // non-breaking space
        .replaceAll('&#160;', ' ')
        .replaceAll('&mdash;', '\u2014') // —
        .replaceAll('&ndash;', '\u2013') // –
        .replaceAll('&lsquo;', '\u2018') // '
        .replaceAll('&rsquo;', '\u2019') // '
        .replaceAll('&ldquo;', '\u201C') // "
        .replaceAll('&rdquo;', '\u201D') // "
        .replaceAll('&hellip;', '\u2026') // …
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
        final code = int.tryParse(m.group(1)!);
        return code != null ? String.fromCharCode(code) : '';
        })
        .replaceAll(RegExp(r'&[a-zA-Z]+;'), ''); // drop unknown entities
  }
}