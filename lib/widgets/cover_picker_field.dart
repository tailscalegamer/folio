import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../services/book_api_service.dart';
import '../services/cover_image_service.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import 'book_cover.dart';

/// Reusable cover editor with live preview, gallery/camera photo pickers,
/// automatic title+author best-fit cover match, Open Library ISBN lookup,
/// URL input, and fallback reset.
class CoverPickerField extends StatefulWidget {
  const CoverPickerField({
    super.key,
    required this.previewBook,
    required this.coverValue,
    required this.isbnProvider,
    required this.onChanged,
  });

  final Book previewBook;
  final String? coverValue;
  final String Function() isbnProvider;
  final ValueChanged<String?> onChanged;

  @override
  State<CoverPickerField> createState() => _CoverPickerFieldState();
}

class _CoverPickerFieldState extends State<CoverPickerField> {
  bool _matching = false;

  bool get _isLocalDataUri =>
      widget.coverValue != null &&
      widget.coverValue!.startsWith('data:image/');

  Future<void> _matchByTitleAuthor() async {
    final title = widget.previewBook.title.trim();
    if (title.isEmpty || title.toLowerCase() == 'new book') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a book title first.'),
        ),
      );
      return;
    }

    setState(() => _matching = true);
    try {
      final store = FolioScope.of(context);
      final match = await store.findBestCoverAndMetadata(
        title: title,
        author: widget.previewBook.author,
        isbn: widget.isbnProvider(),
      );
      if (!mounted) return;
      final url = match?.coverUrl?.trim();
      if (url != null && url.isNotEmpty) {
        widget.onChanged(url);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Matched cover from "${match!.title}".'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No cover found for that title and author.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _matching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final coverValue = widget.coverValue;

    return Card(
      color: c.surfaceMuted,
      child: Padding(
        padding: const EdgeInsets.all(FolioSpace.s3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(
              book: widget.previewBook.copyWith(
                coverUrl: coverValue,
                clearCoverUrl: coverValue == null || coverValue.trim().isEmpty,
              ),
              width: 68,
              height: 102,
              showFormatBadge: false,
            ),
            const SizedBox(width: FolioSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Book cover',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: FolioSpace.s2),
                  Wrap(
                    spacing: FolioSpace.s2,
                    runSpacing: FolioSpace.s2,
                    children: [
                      ActionChip(
                        avatar: _matching
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                ),
                              )
                            : const Icon(
                                Icons.auto_fix_high_outlined,
                                size: 16,
                              ),
                        label: Text(_matching ? 'Matching...' : 'Match cover'),
                        onPressed: _matching ? null : _matchByTitleAuthor,
                      ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.photo_library_outlined,
                          size: 16,
                        ),
                        label: const Text('Gallery'),
                        onPressed: () async {
                          final picked =
                              await CoverImageService.pickFromGallery();
                          if (picked != null) widget.onChanged(picked);
                        },
                      ),
                      if (CoverImageService.supportsCamera)
                        ActionChip(
                          avatar: const Icon(
                            Icons.photo_camera_outlined,
                            size: 16,
                          ),
                          label: const Text('Camera'),
                          onPressed: () async {
                            final picked =
                                await CoverImageService.pickFromCamera();
                            if (picked != null) widget.onChanged(picked);
                          },
                        ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.image_search_outlined,
                          size: 16,
                        ),
                        label: const Text('ISBN'),
                        onPressed: () {
                          final url = OpenLibraryService.coverUrlFromIsbn(
                            widget.isbnProvider(),
                          );
                          if (url != null) {
                            widget.onChanged(url);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Enter a valid 10- or 13-digit ISBN first.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                      if (coverValue != null && coverValue.trim().isNotEmpty)
                        ActionChip(
                          avatar: const Icon(
                            Icons.hide_image_outlined,
                            size: 16,
                          ),
                          label: const Text('Reset'),
                          onPressed: () => widget.onChanged(null),
                        ),
                    ],
                  ),
                  const SizedBox(height: FolioSpace.s2),
                  if (_isLocalDataUri)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FolioSpace.s2,
                        vertical: FolioSpace.s1,
                      ),
                      decoration: BoxDecoration(
                        color: c.forest.withValues(alpha: 0.08),
                        borderRadius:
                            BorderRadius.circular(FolioRadius.control),
                        border: Border.all(
                          color: c.forest.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 15,
                            color: c.forest,
                          ),
                          const SizedBox(width: FolioSpace.s2),
                          Flexible(
                            child: Text(
                              'Saved offline and included in JSON backup',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: c.forest,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    TextFormField(
                      initialValue: coverValue ?? '',
                      key: ValueKey('cover_url_${coverValue ?? ''}'),
                      keyboardType: TextInputType.url,
                      style: const TextStyle(fontSize: 13),
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Or paste image URL',
                        hintText: 'https://...',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: FolioSpace.s3,
                          vertical: 10,
                        ),
                      ),
                      onChanged: (v) =>
                          widget.onChanged(v.trim().isEmpty ? null : v.trim()),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
