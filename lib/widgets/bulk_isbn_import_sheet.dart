import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../services/bulk_isbn_import_service.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';

/// Opens the standalone CSV/TXT bulk ISBN import bottom sheet.
Future<void> showBulkIsbnImportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        FolioSpace.pageX,
        FolioSpace.s1,
        FolioSpace.pageX,
        MediaQuery.of(ctx).viewInsets.bottom + FolioSpace.s6,
      ),
      child: FolioPageFrame(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bulk add by ISBN',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: FolioSpace.s2),
              const BulkIsbnImportForm(),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Reusable bulk ISBN importer form accepting `.csv` / `.txt` files or pasted
/// ISBN lists, optional reading status, and optional target collection.
class BulkIsbnImportForm extends StatefulWidget {
  const BulkIsbnImportForm({super.key, this.onFinished});

  final VoidCallback? onFinished;

  @override
  State<BulkIsbnImportForm> createState() => _BulkIsbnImportFormState();
}

class _BulkIsbnImportFormState extends State<BulkIsbnImportForm> {
  final _textCtrl = TextEditingController();
  ShelfStatus _defaultStatus = ShelfStatus.tbr;
  String? _targetCollection;
  bool _updateExistingStatus = false;
  bool _importing = false;
  String? _fileName;
  String? _error;
  int _done = 0;
  int _total = 0;
  String _currentIsbn = '';
  BulkIsbnParseResult _preview = const BulkIsbnParseResult();
  BulkIsbnImportSummary? _summary;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _reparse(String raw) {
    setState(() {
      _error = null;
      _summary = null;
      _preview = BulkIsbnImportService.parseText(raw);
    });
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Select CSV or TXT ISBN list',
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt'],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      if (!mounted) return;
      _textCtrl.text = text;
      setState(() {
        _fileName = picked.name;
        _error = null;
        _summary = null;
        _preview = BulkIsbnImportService.parseText(text);
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not read file: $e');
      }
    }
  }

  Future<void> _promptNewCollection(FolioStore store) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New collection'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Shelf name',
            hintText: 'e.g. Islamic Classics',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (created != null && created.isNotEmpty) {
      final saved = store.createShelf(created);
      if (mounted && saved != null) {
        setState(() => _targetCollection = saved);
      }
    }
  }

  Future<void> _runImport() async {
    if (_preview.entries.isEmpty) {
      setState(() => _error = 'Pick a CSV/TXT file or paste at least one valid ISBN.');
      return;
    }
    final store = FolioScope.of(context);
    setState(() {
      _importing = true;
      _error = null;
      _summary = null;
      _done = 0;
      _total = _preview.entries.length;
      _currentIsbn = '';
    });

    try {
      final summary = await store.bulkAddByIsbn(
        _preview.entries,
        defaultStatus: _defaultStatus,
        targetCollection: _targetCollection,
        updateExistingStatus: _updateExistingStatus,
        onProgress: (done, total, isbn) {
          if (!mounted) return;
          setState(() {
            _done = done;
            _total = total;
            _currentIsbn = isbn;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _importing = false;
        _summary = BulkIsbnImportSummary(
          added: summary.added,
          updatedExisting: summary.updatedExisting,
          notFoundIsbns: summary.notFoundIsbns,
          skipped: _preview.skippedCount,
        );
      });
      widget.onFinished?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _error = 'Bulk import failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final collections = store.userDefinedShelves;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Supports plain ISBN lists (.txt), CSV rows like "ISBN, status", and Goodreads CSV exports. Status values: tbr, reading, finished, dnf.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: c.inkMuted,
                fontSize: 12.5,
              ),
        ),
        const SizedBox(height: FolioSpace.s3),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.upload_file_outlined, size: 18),
                label: Text(
                  _fileName ?? 'Pick CSV or TXT',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: _importing ? null : _pickFile,
              ),
            ),
            if (_textCtrl.text.isNotEmpty && !_importing) ...[
              const SizedBox(width: FolioSpace.s2),
              TextButton(
                onPressed: () {
                  _textCtrl.clear();
                  setState(() {
                    _fileName = null;
                    _preview = const BulkIsbnParseResult();
                    _summary = null;
                    _error = null;
                  });
                },
                child: const Text('Clear'),
              ),
            ],
          ],
        ),
        const SizedBox(height: FolioSpace.s3),
        TextField(
          controller: _textCtrl,
          minLines: 3,
          maxLines: 5,
          enabled: !_importing,
          onChanged: _reparse,
          style: const TextStyle(
            fontSize: 13,
            fontFeatures: FolioTheme.tabular,
          ),
          decoration: const InputDecoration(
            labelText: 'Or paste ISBNs',
            hintText: '9780141439518, finished\n9780307951335, reading',
            alignLabelWithHint: true,
          ),
        ),
        if (_preview.entries.isNotEmpty || _preview.skippedCount > 0) ...[
          const SizedBox(height: FolioSpace.s2),
          Text(
            '${_preview.entries.length} valid ${_preview.entries.length == 1 ? 'ISBN' : 'ISBNs'}'
            '${_preview.duplicateCount > 0 ? ' · ${_preview.duplicateCount} duplicates ignored' : ''}'
            '${_preview.skippedCount > 0 ? ' · ${_preview.skippedCount} skipped' : ''}',
            style: FolioTheme.figureStyle(
              color: _preview.entries.isNotEmpty ? c.forest : c.inkMuted,
              size: 12.5,
            ),
          ),
        ],
        const SizedBox(height: FolioSpace.s4),
        Text(
          'Default status (when row has none)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: FolioSpace.s2),
        Wrap(
          spacing: FolioSpace.s2,
          runSpacing: FolioSpace.s2,
          children: ShelfStatus.values.map((s) {
            return ChoiceChip(
              label: Text(s.shortLabel),
              selected: _defaultStatus == s,
              onSelected: _importing
                  ? null
                  : (_) => setState(() => _defaultStatus = s),
            );
          }).toList(),
        ),
        const SizedBox(height: FolioSpace.s4),
        Text(
          'Also add to collection (optional)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: FolioSpace.s2),
        Wrap(
          spacing: FolioSpace.s2,
          runSpacing: FolioSpace.s2,
          children: [
            ChoiceChip(
              label: const Text('None'),
              selected: _targetCollection == null,
              onSelected: _importing
                  ? null
                  : (_) => setState(() => _targetCollection = null),
            ),
            ...collections.map((name) {
              return ChoiceChip(
                label: Text(name),
                selected: _targetCollection == name,
                onSelected: _importing
                    ? null
                    : (_) => setState(
                          () => _targetCollection =
                              _targetCollection == name ? null : name,
                        ),
              );
            }),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 16),
              label: const Text('New shelf'),
              onPressed: _importing ? null : () => _promptNewCollection(store),
            ),
          ],
        ),
        const SizedBox(height: FolioSpace.s2),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: _updateExistingStatus,
          onChanged: _importing
              ? null
              : (v) => setState(() => _updateExistingStatus = v ?? false),
          title: const Text(
            'Update reading status for books already in library',
            style: TextStyle(fontSize: 13),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: FolioSpace.s2),
          Text(
            _error!,
            style: TextStyle(color: c.danger, fontSize: 12.5),
          ),
        ],
        if (_importing) ...[
          const SizedBox(height: FolioSpace.s3),
          LinearProgressIndicator(
            value: _total > 0 ? (_done / _total).clamp(0.0, 1.0) : null,
          ),
          const SizedBox(height: FolioSpace.s2),
          Text(
            'Looking up $_done of $_total${_currentIsbn.isNotEmpty ? ' · $_currentIsbn' : ''}',
            style: FolioTheme.figureStyle(color: c.inkMuted, size: 12.5),
          ),
        ],
        if (_summary != null) ...[
          const SizedBox(height: FolioSpace.s3),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(FolioSpace.s3),
            decoration: BoxDecoration(
              color: c.forestWash,
              borderRadius: BorderRadius.circular(FolioRadius.control),
              border: Border.all(color: c.forestBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Added ${_summary!.added} · Updated ${_summary!.updatedExisting}'
                  '${_summary!.notFoundIsbns.isNotEmpty ? ' · Not found ${_summary!.notFoundIsbns.length}' : ''}',
                  style: FolioTheme.figureStyle(
                    color: c.forest,
                    size: 13,
                    weight: FontWeight.w500,
                  ),
                ),
                if (_summary!.notFoundIsbns.isNotEmpty) ...[
                  const SizedBox(height: FolioSpace.s1),
                  Text(
                    'Unmatched ISBNs: ${_summary!.notFoundIsbns.take(6).join(', ')}'
                    '${_summary!.notFoundIsbns.length > 6 ? ' (+${_summary!.notFoundIsbns.length - 6} more)' : ''}',
                    style: TextStyle(
                      color: c.inkSecondary,
                      fontSize: 12,
                      fontFeatures: FolioTheme.tabular,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: FolioSpace.s4),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _importing ? null : _runImport,
            child: Text(
              _importing
                  ? 'Importing...'
                  : 'Import ${_preview.entries.isNotEmpty ? '${_preview.entries.length} ' : ''}books',
            ),
          ),
        ),
      ],
    );
  }
}
