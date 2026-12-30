import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_downloads.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../audiobooks/audiobook_details_screen.dart';

/// The books whose chapters are on this device, in Downloads beside episodes.
///
/// A book here opens with no network: the chapters come from the folder they
/// were written to, and the player walks them in order.
class SavedBooksTab extends StatefulWidget {
  const SavedBooksTab({super.key});

  @override
  State<SavedBooksTab> createState() => _SavedBooksTabState();
}

class _SavedBooksTabState extends State<SavedBooksTab> {
  final _downloads = AudiobookDownloads.instance;

  @override
  void initState() {
    super.initState();
    _downloads.changed.addListener(_refresh);
    _downloads.initialize().then((_) => _refresh());
  }

  @override
  void dispose() {
    _downloads.changed.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final books = _downloads.savedBooks();
    if (books.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Download a book and its chapters appear here, ready to play with '
            'no connection.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ),
      );
    }
    final ids = books.keys.toList()..sort();
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: ids.length,
      itemBuilder: (context, i) {
        final saved = books[ids[i]]!;
        final book = _downloads.bookOf(saved.first);
        final here = saved.where((c) => c.done).length;
        final bytes = saved.fold<int>(0, (a, c) => a + c.bytes);
        return ListTile(
          leading: SizedBox(
            width: 40,
            height: 56,
            child: book != null && book.coverImage.isNotEmpty
                ? Image.network(
                    book.coverImage,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.textTertiary,
                    ),
                  )
                : const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.textTertiary,
                  ),
          ),
          title: Text(
            book?.title ?? ids[i],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body.copyWith(color: AppColors.textPrimary),
          ),
          subtitle: Text(
            '$here of ${saved.length} chapters · ${_size(bytes)}',
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
          trailing: IconButton(
            tooltip: 'Remove from this device',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _remove(book?.title ?? ids[i], ids[i]),
          ),
          onTap: book == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AudiobookDetailsScreen(book),
                  ),
                ),
        );
      },
    );
  }

  Future<void> _remove(String title, String bookId) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this book?'),
        content: Text(
          '"$title" and its chapters will be deleted from this '
          'device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await _downloads.removeBook(bookId);
  }

  static String _size(int bytes) {
    if (bytes <= 0) return '0 MB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Whether any chapter at all is on disk, for a tab badge.
int savedBookCount() => AudiobookDownloads.instance.savedBooks().length;

/// Files a book left on this device, for tests and for the remove dialog.
List<String> savedBookPaths(String bookId) => [
  for (final c in AudiobookDownloads.instance.savedBooks()[bookId] ?? const [])
    if (c.path.isNotEmpty && File(c.path).existsSync()) c.path,
];
