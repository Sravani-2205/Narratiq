class Book {
  final String id;
  final String title;
  final String author;
  final String filePath;
  final String? coverPath;
  final int lastReadPosition;
  final double scrollOffset;
  final DateTime dateAdded;

  Book({
    required this.id,
    required this.title,
    required this.author,
    required this.filePath,
    this.coverPath,
    this.lastReadPosition = 0,
    this.scrollOffset = 0.0,
    DateTime? dateAdded,
  }) : dateAdded = dateAdded ?? DateTime.now();

  /// Last-read chapter index (zero-based).
  int get lastChapterIndex => lastReadPosition;

  /// Returns a copy of this book with the given chapter index saved.
  Book withChapterIndex(int index) {
    return Book(
      id: id,
      title: title,
      author: author,
      filePath: filePath,
      coverPath: coverPath,
      lastReadPosition: index,
      scrollOffset: scrollOffset,
      dateAdded: dateAdded,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'filePath': filePath,
      'coverPath': coverPath,
      'lastReadPosition': lastReadPosition,
      'scrollOffset': scrollOffset,
      'dateAdded': dateAdded.toIso8601String(),
    };
  }

  factory Book.fromMap(Map<String, dynamic> map) {
    return Book(
      id: map['id'],
      title: map['title'],
      author: map['author'],
      filePath: map['filePath'],
      coverPath: map['coverPath'],
      lastReadPosition: map['lastReadPosition'] ?? 0,
      scrollOffset: (map['scrollOffset'] as num?)?.toDouble() ?? 0.0,
      dateAdded: DateTime.parse(map['dateAdded']),
    );
  }
}