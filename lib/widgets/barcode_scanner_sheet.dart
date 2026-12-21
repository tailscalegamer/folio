import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import 'book_cover.dart';

Future<void> showAddBookOrScanSheet(
  BuildContext context, {
  int initialTab = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddBookOrScanSheet(initialTab: initialTab),
  );
}

class _AddBookOrScanSheet extends StatefulWidget {
  const _AddBookOrScanSheet({required this.initialTab});

  final int initialTab;

  @override
  State<_AddBookOrScanSheet> createState() => _AddBookOrScanSheetState();
}

class _AddBookOrScanSheetState extends State<_AddBookOrScanSheet> {
  late int _tab;
  final _isbnController = TextEditingController();
  Book? _matchedBook;
  String? _lookupMessage;
  bool _isLookingUp = false;

  // Manual add fields
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _unitsController = TextEditingController(text: '320');
  BookFormat _format = BookFormat.physical;
  ShelfStatus _shelf = ShelfStatus.tbr;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  void dispose() {
    _isbnController.dispose();
    _titleController.dispose();
    _authorController.dispose();
    _unitsController.dispose();
    super.dispose();
  }

  Future<void> _runLookup(String isbn) async {
    final store = FolioScope.of(context);
    setState(() {
      _isbnController.text = isbn;
      _isLookingUp = true;
      _lookupMessage = null;
    });
    final match = await store.lookupByIsbnOnline(isbn);
    if (!mounted) return;
    setState(() {
      _isLookingUp = false;
      _matchedBook = match;
      _lookupMessage = match == null
          ? 'No match locally or on ${store.metadataProviderName}. Switch to Manual Entry to log it.'
          : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add to Library',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: Text('ISBN Scanner'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.edit_note_rounded, size: 18),
                  label: Text('Manual Entry'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 18),
            if (_tab == 0) _buildScannerTab(c) else _buildManualTab(c),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerTab(FolioColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Stylized camera viewfinder placeholder (ready for mobile_scanner on device)
        Container(
          width: double.infinity,
          height: 158,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1917),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.forest.withValues(alpha: 0.7), width: 1.5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Viewfinder corners
              Container(
                width: 210,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFE5B55C).withValues(alpha: 0.9),
                    width: 2,
                  ),
                ),
              ),
              Container(
                width: 192,
                height: 2,
                color: c.terracotta,
              ),
              Positioned(
                bottom: 12,
                child: Text(
                  'Camera preview ready · tap a sample ISBN to simulate scan',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.qr_code_rounded, size: 15),
              label: const Text('Scan "Babel"'),
              onPressed: () => _runLookup('9780063021426'),
            ),
            ActionChip(
              avatar: const Icon(Icons.qr_code_rounded, size: 15),
              label: const Text('Scan "Frieren"'),
              onPressed: () => _runLookup('9781974725762'),
            ),
            ActionChip(
              avatar: const Icon(Icons.qr_code_rounded, size: 15),
              label: const Text('Scan "Coffee..."'),
              onPressed: () => _runLookup('9781335430991'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _isbnController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Or type ISBN-13',
                  hintText: '9780063021426',
                ),
                onSubmitted: _runLookup,
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.forest,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _isLookingUp ? null : () => _runLookup(_isbnController.text),
              child: _isLookingUp
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Lookup'),
            ),
          ],
        ),
        if (_lookupMessage != null) ...[
          const SizedBox(height: 12),
          Text(_lookupMessage!, style: TextStyle(color: c.terracotta, fontSize: 13)),
        ],
        if (_matchedBook != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surfaceMuted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                BookCover(book: _matchedBook!, width: 58, height: 86),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _matchedBook!.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        _matchedBook!.author,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_matchedBook!.format.label} · ${_matchedBook!.lengthSummary}',
                        style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: c.forest),
                  onPressed: () {
                    FolioScope.of(context).addToLibrary(_matchedBook!.id);
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Added "${_matchedBook!.title}" to Want to Read.'),
                      ),
                    );
                  },
                  child: Text(_matchedBook!.inLibrary ? 'In Library' : 'Add'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildManualTab(FolioColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _titleController,
          decoration: const InputDecoration(
            labelText: 'Title',
            hintText: 'e.g., Circe',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _authorController,
          decoration: const InputDecoration(
            labelText: 'Author',
            hintText: 'e.g., Madeline Miller',
          ),
        ),
        const SizedBox(height: 14),
        Text('Format', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BookFormat.values.map((f) {
            return ChoiceChip(
              avatar: Icon(f.icon, size: 15),
              label: Text(f.label),
              selected: _format == f,
              onSelected: (_) => setState(() => _format = f),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _unitsController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Total ${_format.unitLabel}',
                ),
              ),
            ),
            const SizedBox(width: 12),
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
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.forest,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              final title = _titleController.text.trim();
              final author = _authorController.text.trim();
              if (title.isEmpty || author.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter both a title and author.')),
                );
                return;
              }
              final total = int.tryParse(_unitsController.text.trim()) ?? 300;
              FolioScope.of(context).addCustomBook(
                title: title,
                author: author,
                isbn: _isbnController.text,
                format: _format,
                totalUnits: total,
                shelf: _shelf,
              );
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Added "$title" to ${_shelf.label}.')),
              );
            },
            child: const Text('Add Book'),
          ),
        ),
      ],
    );
  }
}
