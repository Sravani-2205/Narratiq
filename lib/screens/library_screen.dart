import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/storage_service.dart';
import '../services/epub_service.dart';
import '../models/book.dart';
import 'reader_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<Book> _books = [];
  bool _loading = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  Future<void> _loadBooks() async {
    final books = await StorageService.getAllBooks();
    setState(() {
      _books = books;
      _loading = false;
    });
  }

  Future<void> _pickAndImport() async {
    if (_importing) return;

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['epub'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) return;
      final path = result.files.first.path;
      if (path == null) return;

      setState(() => _importing = true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Importing book...'),
            duration: Duration(seconds: 30),
          ),
        );
      }

      final imported = await EpubService.importEpub(path);

      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (imported == null) {
        setState(() => _importing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not import that EPUB.')),
        );
        return;
      }

      // ── Duplicate ──────────────────────────────────────────────────────
      if (imported.wasDuplicate) {
        setState(() => _importing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${imported.title}" is already in your library.'),
          ),
        );
        return;
      }

      // ── Save to DB ─────────────────────────────────────────────────────
      final book = Book(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: imported.title,
        author: imported.author,
        filePath: imported.savedEpubPath,
        coverPath: imported.savedCoverPath,
        dateAdded: DateTime.now(),
      );

      await StorageService.saveBook(book);

      final books = await StorageService.getAllBooks();
      setState(() {
        _books = books;
        _importing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${imported.title}" added to your library.'),
            backgroundColor: Colors.green[700],
          ),
        );
      }
    } catch (e) {
      debugPrint('NARRATIQ: _pickAndImport error: $e');
      setState(() => _importing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _openBook(Book book) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ReaderScreen(book: book),
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Library'),
        centerTitle: false,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _books.isEmpty
              ? _EmptyState(onAdd: _pickAndImport)
              : _BookGrid(books: _books, onTap: _openBook),
      floatingActionButton: _books.isEmpty
          ? null // empty state has its own button
          : FloatingActionButton(
              onPressed: _importing ? null : _pickAndImport,
              tooltip: 'Import EPUB',
              child: _importing
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add),
            ),
    );
  }
}

// ── Empty state ────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.library_books_outlined,
                size: 80, color: Colors.grey[300]),
            const SizedBox(height: 20),
            Text(
              'Your library is empty',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add a book to begin',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[400],
                  ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Import an EPUB'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Book grid ──────────────────────────────────────────────────────────────

class _BookGrid extends StatelessWidget {
  final List<Book> books;
  final void Function(Book) onTap;

  const _BookGrid({required this.books, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 16,
        childAspectRatio: 0.58,
      ),
      itemCount: books.length,
      itemBuilder: (context, index) {
        return _BookCard(
          book: books[index],
          onTap: () => onTap(books[index]),
        );
      },
    );
  }
}

// ── Book card ──────────────────────────────────────────────────────────────

class _BookCard extends StatelessWidget {
  final Book book;
  final VoidCallback onTap;

  const _BookCard({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cover — takes up most of the card height
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _CoverImage(coverPath: book.coverPath),
            ),
          ),
          const SizedBox(height: 6),
          // Title — max 2 lines, ellipsis
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
          ),
          const SizedBox(height: 2),
          // Author — max 1 line, ellipsis
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                ),
          ),
        ],
      ),
    );
  }
}

// ── Cover image ────────────────────────────────────────────────────────────

class _CoverImage extends StatelessWidget {
  final String? coverPath;
  const _CoverImage({this.coverPath});

  @override
  Widget build(BuildContext context) {
    if (coverPath != null) {
      return Image.file(
        File(coverPath!),
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (_, __, ___) => const _CoverPlaceholder(),
      );
    }
    return const _CoverPlaceholder();
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    // Warm parchment tone — looks intentional, not broken
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF5ECD7),
        border: Border.all(color: const Color(0xFFE0CCB0), width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book_outlined,
              size: 40, color: Colors.brown[200]),
          const SizedBox(height: 8),
          Text(
            'No cover',
            style: TextStyle(
              fontSize: 11,
              color: Colors.brown[200],
            ),
          ),
        ],
      ),
    );
  }
}
