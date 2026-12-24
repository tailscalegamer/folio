import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import 'book_cover.dart';
import 'book_options_sheet.dart';
import 'bulk_isbn_import_sheet.dart';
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
  String? _titleError;
  String? _authorError;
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
        formats: const [
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upcA,
        ],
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
          ? 'Not found on ${store.metadataProviderName} (or offline). Select Fill manually to save it with ISBN $cleaned.'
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
              Text(
                'Add to library',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: FolioSpace.s3),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(Icons.qr_code_scanner_rounded, size: 17),
                      label: Text('Scan'),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.edit_note_rounded, size: 17),
                      label: Text('Manual'),
                    ),
                    ButtonSegment(
                      value: 2,
                      icon: Icon(Icons.upload_file_outlined, size: 17),
                      label: Text('Bulk'),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: FolioSpace.s4),
              if (_tab == 0)
                _buildScannerTab(c)
              else if (_tab == 1)
                _buildManualTab(c)
              else
                const BulkIsbnImportForm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScannerTab(FolioColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(FolioRadius.card),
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
                          padding: const EdgeInsets.all(FolioSpace.s4),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_off_outlined,
                                color: Colors.white70,
                                size: 28,
                              ),
                              const SizedBox(height: FolioSpace.s2),
                              Text(
                                'Camera unavailable (${error.errorCode.name}).\nEnter an ISBN below or use Manual entry.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                  height: 1.4,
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
                    child: Padding(
                      padding: EdgeInsets.all(FolioSpace.s4),
                      child: Text(
                        'Live camera scanning runs on Android and iOS.\nEnter an ISBN-13 below on web.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 220,
                      height: 100,
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(FolioRadius.control),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.72),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_supportsLiveCamera && _scannerController != null)
                  Positioned(
                    top: FolioSpace.s2,
                    right: FolioSpace.s2,
                    child: IconButton.filledTonal(
                      tooltip: _torchOn ? 'Turn off flash' : 'Turn on flash',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(44, 44),
                      ),
                      icon: Icon(
                        _torchOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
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
        const SizedBox(height: FolioSpace.s3),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _isbnController,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontFeatures: FolioTheme.tabular),
                decoration: const InputDecoration(
                  labelText: 'ISBN-10 or ISBN-13',
                  hintText: '9781635575637',
                ),
                onSubmitted: _runLookup,
              ),
            ),
            const SizedBox(width: FolioSpace.s2),
            FilledButton(
              onPressed:
                  _isLookingUp ? null : () => _runLookup(_isbnController.text),
              child: _isLookingUp
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    )
                  : const Text('Lookup'),
            ),
          ],
        ),
        if (_lookupMessage != null) ...[
          const SizedBox(height: FolioSpace.s3),
          Text(
            _lookupMessage!,
            style: TextStyle(color: c.danger, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: FolioSpace.s1),
          TextButton.icon(
            onPressed: () => setState(() => _tab = 1),
            icon: const Icon(Icons.edit_note_rounded, size: 17),
            label: const Text('Fill manually'),
          ),
        ],
        if (_matchedBook != null) ...[
          const SizedBox(height: FolioSpace.s4),
          Container(
            padding: const EdgeInsets.all(FolioSpace.s3),
            decoration: BoxDecoration(
              color: c.surfaceMuted,
              borderRadius: BorderRadius.circular(FolioRadius.card),
              border: Border.all(color: c.divider),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    BookCover(book: _matchedBook!, width: 58, height: 86),
                    const SizedBox(width: FolioSpace.s3),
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
                          const SizedBox(height: 2),
                          Text(
                            _matchedBook!.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: FolioSpace.s1),
                          Text(
                            '${_matchedBook!.lengthSummary} · ${_matchedBook!.publicationYear}',
                            style: FolioTheme.figureStyle(
                              color: c.inkMuted,
                              size: 12,
                              weight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: FolioSpace.s2),
                    FilledButton(
                      onPressed: () {
                        final matched = _matchedBook!;
                        Navigator.of(context).pop();
                        showAddToLibrarySheet(context, matched);
                      },
                      child: const Text('Choose'),
                    ),
                  ],
                ),
                const SizedBox(height: FolioSpace.s1),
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
          decoration: InputDecoration(
            labelText: 'Title',
            hintText: 'Circe',
            errorText: _titleError,
          ),
          onChanged: (_) {
            if (_titleError != null) setState(() => _titleError = null);
          },
        ),
        const SizedBox(height: FolioSpace.s3),
        TextField(
          controller: _authorController,
          decoration: InputDecoration(
            labelText: 'Author',
            hintText: 'Madeline Miller',
            errorText: _authorError,
          ),
          onChanged: (_) {
            if (_authorError != null) setState(() => _authorError = null);
          },
        ),
        const SizedBox(height: FolioSpace.s3),
        TextField(
          controller: _isbnController,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontFeatures: FolioTheme.tabular),
          decoration: const InputDecoration(
            labelText: 'ISBN (optional)',
            hintText: '9780316556347',
            helperText: 'Used to fetch a cover from Open Library',
          ),
        ),
        const SizedBox(height: FolioSpace.s3),
        CoverPickerField(
          previewBook: Book(
            id: '_preview',
            title: _titleController.text.trim().isEmpty
                ? 'New book'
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
              onSelected: (_) => setState(() => _format = f),
            );
          }).toList(),
        ),
        const SizedBox(height: FolioSpace.s3),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _unitsController,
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
        const SizedBox(height: FolioSpace.s3),
        TextField(
          controller: _synopsisController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Notes or synopsis (optional)',
          ),
        ),
        const SizedBox(height: FolioSpace.s4),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _submitManualBook,
            child: const Text('Add book'),
          ),
        ),
      ],
    );
  }

  void _submitManualBook() {
    final title = _titleController.text.trim();
    final author = _authorController.text.trim();
    setState(() {
      _titleError = title.isEmpty ? 'Enter a title' : null;
      _authorError = author.isEmpty ? 'Enter an author' : null;
    });
    if (title.isEmpty || author.isEmpty) return;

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
  }
}
