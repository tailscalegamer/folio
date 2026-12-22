import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import 'book_cover.dart';
import 'book_options_sheet.dart';
import 'cover_picker_field.dart';

Future<void> showAddBookOrScanSheet(
  BuildContext context, {
  int initialTab = 0,
  String? initialIsbn,
  String? initialTitle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddBookOrScanSheet(
      initialTab: initialTab,
      initialIsbn: initialIsbn,
      initialTitle: initialTitle,
    ),
  );
}

class _AddBookOrScanSheet extends StatefulWidget {
  const _AddBookOrScanSheet({
    required this.initialTab,
    this.initialIsbn,
    this.initialTitle,
  });

  final int initialTab;
  final String? initialIsbn;
  final String? initialTitle;

  @override
  State<_AddBookOrScanSheet> createState() => _AddBookOrScanSheetState();
}

class _AddBookOrScanSheetState extends State<_AddBookOrScanSheet> {
  late int _tab;
  final _isbnController = TextEditingController();
  MobileScannerController? _scannerController;
  Book? _matchedBook;
  String? _lookupMessage;
  bool _isLookingUp = false;
  bool _torchOn = false;
  String? _lastScannedIsbn;

  // Manual entry fields
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _unitsController = TextEditingController(text: '300');
  final _coverUrlController = TextEditingController();
  final _synopsisController = TextEditingController();
  BookFormat _format = BookFormat.physical;
  ShelfStatus _shelf = ShelfStatus.tbr;

  bool get _supportsLiveCamera => !kIsWeb;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    if (widget.initialIsbn != null && widget.initialIsbn!.trim().isNotEmpty) {
      _isbnController.text = widget.initialIsbn!.trim();
    }
    if (widget.initialTitle != null && widget.initialTitle!.trim().isNotEmpty) {
      _titleController.text = widget.initialTitle!.trim();
    }
    if (_supportsLiveCamera) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA],
      );
    }
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _isbnController.dispose();
    _titleController.dispose();
    _authorController.dispose();
    _unitsController.dispose();
    _coverUrlController.dispose();
    _synopsisController.dispose();
    super.dispose();
  }

  Future<void> _runLookup(String rawIsbn) async {
    final cleaned = rawIsbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (cleaned.length < 10) {
      setState(() {
        _lookupMessage = 'Enter a valid 10- or 13-digit ISBN barcode.';
      });
      return;
    }
    final store = FolioScope.of(context);
    setState(() {
      _isbnController.text = cleaned;
      _isLookingUp = true;
      _lookupMessage = null;
      _matchedBook = null;
    });
    final match = await store.lookupByIsbnOnline(cleaned);
    if (!mounted) return;
    setState(() {
      _isLookingUp = false;
      _matchedBook = match;
      _lookupMessage = match == null
          ? 'Not found on ${store.metadataProviderName} (or offline). Tap "Fill Manually" to save it with ISBN $cleaned.'
          : null;
    });
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (_isLookingUp) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue ?? '';
      final cleaned = raw.replaceAll(RegExp(r'[^0-9Xx]'), '');
      if (cleaned.length >= 10 && cleaned != _lastScannedIsbn) {
        _lastScannedIsbn = cleaned;
        _runLookup(cleaned);
        break;
      }
    }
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
                  label: Text('Scan ISBN'),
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
            const SizedBox(height: 16),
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
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: double.infinity,
            height: 196,
            color: const Color(0xFF1A1917),
            child: Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                if (_supportsLiveCamera && _scannerController != null)
                  MobileScanner(
                    controller: _scannerController!,
                    onDetect: _onBarcodeDetect,
                    errorBuilder: (context, error) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_off_outlined,
                                color: Colors.white70,
                                size: 30,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Camera unavailable (${error.errorCode.name}).\nType an ISBN below or use Manual Entry.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                else
                  const Center(
                    child: Text(
                      'Live camera scanner works on Android & iOS.\nEnter an ISBN-13 below on Web.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                  ),
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 220,
                      height: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFE5B55C).withValues(alpha: 0.9),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_supportsLiveCamera && _scannerController != null)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      icon: Icon(
                        _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                        size: 19,
                      ),
                      onPressed: () async {
                        await _scannerController!.toggleTorch();
                        if (mounted) setState(() => _torchOn = !_torchOn);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _isbnController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Or type ISBN-10 / ISBN-13',
                  hintText: '9781635575637',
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
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => setState(() => _tab = 1),
            icon: const Icon(Icons.edit_note_rounded, size: 17),
            label: const Text('Fill Manually'),
          ),
        ],
        if (_matchedBook != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surfaceMuted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    BookCover(book: _matchedBook!, width: 58, height: 86),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _matchedBook!.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            _matchedBook!.author,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_matchedBook!.lengthSummary} · ${_matchedBook!.publicationYear}',
                            style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c.forest),
                      onPressed: () {
                        final matched = _matchedBook!;
                        Navigator.of(context).pop();
                        showAddToLibrarySheet(context, matched);
                      },
                      child: const Text('Choose'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _tab = 1),
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text('Not the right edition? Enter manually'),
                  ),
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
            labelText: 'Title *',
            hintText: 'e.g., Circe',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _authorController,
          decoration: const InputDecoration(
            labelText: 'Author *',
            hintText: 'e.g., Madeline Miller',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _isbnController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'ISBN (optional — auto-fetches cover from Open Library)',
            hintText: '9780316556347',
          ),
        ),
        const SizedBox(height: 12),
        CoverPickerField(
          previewBook: Book(
            id: '_preview',
            title: _titleController.text.trim().isEmpty
                ? 'New Book'
                : _titleController.text.trim(),
            author: _authorController.text.trim().isEmpty
                ? 'Author'
                : _authorController.text.trim(),
            isbn: _isbnController.text.trim(),
            format: _format,
            shelf: _shelf,
            totalUnits: int.tryParse(_unitsController.text.trim()) ?? 300,
            currentUnit: 0,
            genres: const [],
            moods: const [],
            tropes: const [],
            contentWarnings: const [],
            pace: ReadingPace.medium,
            publicationYear: DateTime.now().year,
            synopsis: '',
            coverPrimaryHex: 0xFF2B5243,
            coverAccentHex: 0xFFE5C896,
            coverMotif: CoverMotif.arch,
            coverUrl: _coverUrlController.text.trim().isEmpty
                ? null
                : _coverUrlController.text.trim(),
          ),
          coverValue: _coverUrlController.text.trim().isEmpty
              ? null
              : _coverUrlController.text.trim(),
          isbnProvider: () => _isbnController.text,
          onChanged: (next) => setState(() {
            _coverUrlController.text = next ?? '';
          }),
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 10),
        TextField(
          controller: _synopsisController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Notes or synopsis (optional)',
          ),
        ),
        const SizedBox(height: 16),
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
                  const SnackBar(
                    content: Text('Please enter both a title and author.'),
                  ),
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
                coverUrl: _coverUrlController.text.trim().isEmpty
                    ? null
                    : _coverUrlController.text.trim(),
                synopsis: _synopsisController.text,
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
