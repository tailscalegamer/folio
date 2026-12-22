import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import 'book_cover.dart';
import 'cover_picker_field.dart';

/// Prompts the user to pick format, length, shelf (and audio speed if needed)
/// before adding a Discover or ISBN-scanned book to their library.
Future<void> showAddToLibrarySheet(BuildContext context, Book book) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddToLibrarySheet(book: book),
  );
}

class _AddToLibrarySheet extends StatefulWidget {
  const _AddToLibrarySheet({required this.book});

  final Book book;

  @override
  State<_AddToLibrarySheet> createState() => _AddToLibrarySheetState();
}

class _AddToLibrarySheetState extends State<_AddToLibrarySheet> {
  late BookFormat _format;
  late ShelfStatus _shelf;
  late TextEditingController _unitsCtrl;
  late double _audioSpeed;

  @override
  void initState() {
    super.initState();
    _format = widget.book.format;
    _shelf = ShelfStatus.tbr;
    _unitsCtrl = TextEditingController(text: '${widget.book.totalUnits}');
    _audioSpeed = widget.book.audioSpeed;
  }

  @override
  void dispose() {
    _unitsCtrl.dispose();
    super.dispose();
  }

  void _selectFormat(BookFormat next) {
    if (next == _format) return;
    final previous = _format;
    setState(() {
      _format = next;
      if (next == BookFormat.audiobook && previous != BookFormat.audiobook) {
        final current =
            int.tryParse(_unitsCtrl.text.trim()) ?? widget.book.totalUnits;
        final estMins = (previous == BookFormat.comic
                ? current * 10
                : current * 1.7)
            .round();
        _unitsCtrl.text = '${estMins.clamp(30, 3600)}';
      } else if (next == BookFormat.comic && previous != BookFormat.comic) {
        _unitsCtrl.text = '12';
      } else if ((next == BookFormat.physical || next == BookFormat.ebook) &&
          (previous == BookFormat.audiobook || previous == BookFormat.comic)) {
        _unitsCtrl.text =
            '${widget.book.totalUnits > 0 ? widget.book.totalUnits : 250}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        FolioSpace.pageX,
        FolioSpace.s1,
        FolioSpace.pageX,
        MediaQuery.of(context).viewInsets.bottom + FolioSpace.s6,
      ),
      child: FolioPageFrame(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BookCover(
                    book: b,
                    width: 54,
                    height: 80,
                    showFormatBadge: false,
                  ),
                  const SizedBox(width: FolioSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add to library',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          b.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          b.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FolioSpace.s4),
              Text('Format', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: FolioSpace.s2),
              Wrap(
                spacing: FolioSpace.s2,
                runSpacing: FolioSpace.s2,
                children: BookFormat.values.map((f) {
                  return ChoiceChip(
                    avatar: Icon(f.icon, size: 16),
                    label: Text(f.label),
                    selected: _format == f,
                    onSelected: (_) => _selectFormat(f),
                  );
                }).toList(),
              ),
              const SizedBox(height: FolioSpace.s4),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _unitsCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontFeatures: FolioTheme.tabular),
                      decoration: InputDecoration(
                        labelText: 'Total ${_format.unitLabel}',
                        helperText: _format == BookFormat.audiobook
                            ? 'Minutes (e.g. 480 = 8h)'
                            : (_format == BookFormat.comic
                                ? 'Chapters or volumes'
                                : 'Estimated page count'),
                      ),
                    ),
                  ),
                  const SizedBox(width: FolioSpace.s3),
                  Expanded(
                    child: DropdownButtonFormField<ShelfStatus>(
                      initialValue: _shelf,
                      decoration: const InputDecoration(
                        labelText: 'Shelf',
                        helperText: ' ',
                      ),
                      items: ShelfStatus.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.shortLabel),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _shelf = v);
                      },
                    ),
                  ),
                ],
              ),
              if (_format == BookFormat.audiobook) ...[
                const SizedBox(height: FolioSpace.s3),
                Text(
                  'Default playback speed',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: [1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                    final sel = (_audioSpeed - speed).abs() < 0.01;
                    return ChoiceChip(
                      label: Text(
                        '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
                        style: const TextStyle(fontFeatures: FolioTheme.tabular),
                      ),
                      selected: sel,
                      onSelected: (_) => setState(() => _audioSpeed = speed),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: FolioSpace.s4),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(
                    'Add as ${_format.shortLabel} to ${_shelf.shortLabel}',
                  ),
                  onPressed: () {
                    final store = FolioScope.of(context);
                    store.upsertExternalBook(b, notify: false);
                    final total =
                        int.tryParse(_unitsCtrl.text.trim()) ?? b.totalUnits;
                    store.addToLibrary(
                      b.id,
                      shelf: _shelf,
                      format: _format,
                      totalUnits: total,
                      audioSpeed: _audioSpeed,
                    );
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Added "${b.title}" (${_format.label}) to ${_shelf.label}.',
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full property editor for any book in the user's library (or catalog preview).
Future<void> showEditBookSheet(BuildContext context, Book book) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _EditBookSheet(book: book),
  );
}

class _EditBookSheet extends StatefulWidget {
  const _EditBookSheet({required this.book});

  final Book book;

  @override
  State<_EditBookSheet> createState() => _EditBookSheetState();
}

class _EditBookSheetState extends State<_EditBookSheet> {
  late TextEditingController _titleCtrl;
  late TextEditingController _authorCtrl;
  late TextEditingController _isbnCtrl;
  late TextEditingController _coverCtrl;
  late TextEditingController _unitsCtrl;
  late TextEditingController _yearCtrl;
  late TextEditingController _synopsisCtrl;
  late TextEditingController _listsCtrl;

  String? _titleError;
  String? _authorError;

  late BookFormat _format;
  late ShelfStatus _shelf;
  late ReadingPace _pace;
  late double _audioSpeed;
  late Set<String> _genres;
  late Set<String> _moods;
  late Set<String> _tropes;
  late Set<String> _warnings;

  @override
  void initState() {
    super.initState();
    final b = widget.book;
    _titleCtrl = TextEditingController(text: b.title);
    _authorCtrl = TextEditingController(text: b.author);
    _isbnCtrl = TextEditingController(text: b.isbn);
    _coverCtrl = TextEditingController(text: b.coverUrl ?? '');
    _unitsCtrl = TextEditingController(text: '${b.totalUnits}');
    _yearCtrl = TextEditingController(text: '${b.publicationYear}');
    _synopsisCtrl = TextEditingController(text: b.synopsis);
    _listsCtrl = TextEditingController(text: b.customLists.join(', '));
    _format = b.format;
    _shelf = b.shelf;
    _pace = b.pace;
    _audioSpeed = b.audioSpeed;
    _genres = b.genres.toSet();
    _moods = b.moods.toSet();
    _tropes = b.tropes.toSet();
    _warnings = b.contentWarnings.toSet();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _authorCtrl.dispose();
    _isbnCtrl.dispose();
    _coverCtrl.dispose();
    _unitsCtrl.dispose();
    _yearCtrl.dispose();
    _synopsisCtrl.dispose();
    _listsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) {
        return FolioPageFrame(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(
                FolioSpace.pageX,
                FolioSpace.s1,
                FolioSpace.pageX,
                FolioSpace.s8,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Edit book details',
                        style: Theme.of(ctx).textTheme.headlineSmall,
                      ),
                    ),
                    FilledButton(
                      onPressed: _save,
                      child: const Text('Save'),
                    ),
                  ],
                ),
                const SizedBox(height: FolioSpace.s4),
                TextField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Title',
                    errorText: _titleError,
                  ),
                  onChanged: (_) {
                    if (_titleError != null) setState(() => _titleError = null);
                  },
                ),
                const SizedBox(height: FolioSpace.s3),
                TextField(
                  controller: _authorCtrl,
                  decoration: InputDecoration(
                    labelText: 'Author',
                    errorText: _authorError,
                  ),
                  onChanged: (_) {
                    if (_authorError != null) {
                      setState(() => _authorError = null);
                    }
                  },
                ),
                const SizedBox(height: FolioSpace.s3),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _isbnCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFeatures: FolioTheme.tabular),
                        decoration: const InputDecoration(labelText: 'ISBN'),
                      ),
                    ),
                    const SizedBox(width: FolioSpace.s3),
                    Expanded(
                      child: TextField(
                        controller: _yearCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFeatures: FolioTheme.tabular),
                        decoration: const InputDecoration(labelText: 'Year'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FolioSpace.s3),
                CoverPickerField(
                  previewBook: widget.book.copyWith(
                    title: _titleCtrl.text.trim().isEmpty
                        ? widget.book.title
                        : _titleCtrl.text.trim(),
                    author: _authorCtrl.text.trim().isEmpty
                        ? widget.book.author
                        : _authorCtrl.text.trim(),
                    coverUrl: _coverCtrl.text.trim().isEmpty
                        ? null
                        : _coverCtrl.text.trim(),
                    clearCoverUrl: _coverCtrl.text.trim().isEmpty,
                  ),
                  coverValue: _coverCtrl.text.trim().isEmpty
                      ? null
                      : _coverCtrl.text.trim(),
                  isbnProvider: () => _isbnCtrl.text,
                  onChanged: (next) => setState(() {
                    _coverCtrl.text = next ?? '';
                  }),
                ),
                const SizedBox(height: FolioSpace.s4),
                Text('Format', style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: BookFormat.values.map((f) {
                    return ChoiceChip(
                      avatar: Icon(f.icon, size: 16),
                      label: Text(f.label),
                      selected: _format == f,
                      onSelected: (_) => setState(() => _format = f),
                    );
                  }).toList(),
                ),
                const SizedBox(height: FolioSpace.s3),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _unitsCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFeatures: FolioTheme.tabular),
                        decoration: InputDecoration(
                          labelText: 'Total ${_format.unitLabel}',
                        ),
                      ),
                    ),
                    const SizedBox(width: FolioSpace.s3),
                    Expanded(
                      child: DropdownButtonFormField<ShelfStatus>(
                        initialValue: _shelf,
                        decoration: const InputDecoration(labelText: 'Shelf'),
                        items: ShelfStatus.values
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(s.shortLabel),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _shelf = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (_format == BookFormat.audiobook) ...[
                  const SizedBox(height: FolioSpace.s3),
                  Text(
                    'Playback speed',
                    style: Theme.of(ctx).textTheme.labelLarge,
                  ),
                  const SizedBox(height: FolioSpace.s2),
                  Wrap(
                    spacing: FolioSpace.s2,
                    runSpacing: FolioSpace.s2,
                    children: [1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                      final sel = (_audioSpeed - speed).abs() < 0.01;
                      return ChoiceChip(
                        label: Text(
                          '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
                          style: const TextStyle(
                            fontFeatures: FolioTheme.tabular,
                          ),
                        ),
                        selected: sel,
                        onSelected: (_) => setState(() => _audioSpeed = speed),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: FolioSpace.s4),
                Text('Pace', style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: ReadingPace.values.map((p) {
                    return ChoiceChip(
                      label: Text(p.label),
                      selected: _pace == p,
                      onSelected: (_) => setState(() => _pace = p),
                    );
                  }).toList(),
                ),
                const SizedBox(height: FolioSpace.s4),
                TextField(
                  controller: _synopsisCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Synopsis or description',
                  ),
                ),
                const SizedBox(height: FolioSpace.s3),
                TextField(
                  controller: _listsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Custom lists (comma-separated)',
                    hintText: 'Favorites, Cozy reads, Book club',
                  ),
                ),
                const SizedBox(height: FolioSpace.s4),
                Text('Genres', style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: {...SeedData.allGenres, ..._genres}.map((g) {
                    final sel = _genres.contains(g);
                    return FilterChip(
                      label: Text(g),
                      selected: sel,
                      onSelected: (_) => setState(
                        () => sel ? _genres.remove(g) : _genres.add(g),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: FolioSpace.s4),
                Text('Moods', style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: {...SeedData.allMoods, ..._moods}.map((m) {
                    final sel = _moods.contains(m);
                    return FilterChip(
                      label: Text(m),
                      selected: sel,
                      onSelected: (_) => setState(
                        () => sel ? _moods.remove(m) : _moods.add(m),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: FolioSpace.s4),
                Text('Tropes', style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: {...SeedData.allTropes, ..._tropes}.map((t) {
                    final sel = _tropes.contains(t);
                    return FilterChip(
                      label: Text(t),
                      selected: sel,
                      onSelected: (_) => setState(
                        () => sel ? _tropes.remove(t) : _tropes.add(t),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: FolioSpace.s4),
                Text(
                  'Content warnings',
                  style: Theme.of(ctx).textTheme.labelLarge,
                ),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children:
                      {...SeedData.allContentWarnings, ..._warnings}.map((w) {
                    final sel = _warnings.contains(w);
                    return FilterChip(
                      label: Text(w),
                      selected: sel,
                      selectedColor: c.terracotta.withValues(alpha: 0.14),
                      checkmarkColor: c.terracotta,
                      onSelected: (_) => setState(
                        () => sel ? _warnings.remove(w) : _warnings.add(w),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: FolioSpace.s6),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Save changes'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    final author = _authorCtrl.text.trim();
    setState(() {
      _titleError = title.isEmpty ? 'Title cannot be empty' : null;
      _authorError = author.isEmpty ? 'Author cannot be empty' : null;
    });
    if (title.isEmpty || author.isEmpty) return;

    final store = FolioScope.of(context);
    final total = int.tryParse(_unitsCtrl.text.trim()) ?? widget.book.totalUnits;
    final year =
        int.tryParse(_yearCtrl.text.trim()) ?? widget.book.publicationYear;
    final coverText = _coverCtrl.text.trim();
    final lists = _listsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final updated = widget.book.copyWith(
      title: title,
      author: author,
      isbn: _isbnCtrl.text.trim(),
      format: _format,
      shelf: _shelf,
      totalUnits: total.clamp(1, 10000),
      publicationYear: year,
      pace: _pace,
      audioSpeed: _audioSpeed,
      synopsis: _synopsisCtrl.text.trim(),
      coverUrl: coverText.isEmpty ? null : coverText,
      clearCoverUrl: coverText.isEmpty,
      genres: _genres.toList(),
      moods: _moods.toList(),
      tropes: _tropes.toList(),
      contentWarnings: _warnings.toList(),
      customLists: lists,
    );

    store.updateBook(updated);
    if (_shelf != widget.book.shelf &&
        store.libraryBooks.any((b) => b.id == widget.book.id)) {
      store.moveShelf(widget.book.id, _shelf);
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Updated "$title".')),
    );
  }
}
