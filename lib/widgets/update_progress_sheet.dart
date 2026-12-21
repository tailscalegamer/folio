import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';

Future<void> showUpdateProgressSheet(BuildContext context, Book book) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _UpdateProgressSheet(book: book),
  );
}

class _UpdateProgressSheet extends StatefulWidget {
  const _UpdateProgressSheet({required this.book});

  final Book book;

  @override
  State<_UpdateProgressSheet> createState() => _UpdateProgressSheetState();
}

class _UpdateProgressSheetState extends State<_UpdateProgressSheet> {
  late double _value;
  late double _audioSpeed;
  final _noteController = TextEditingController();
  bool _addAsQuote = false;

  @override
  void initState() {
    super.initState();
    _value = widget.book.currentUnit.toDouble();
    _audioSpeed = widget.book.audioSpeed;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  String _fmtDuration(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String _currentDisplay() {
    final intVal = _value.round();
    final total = widget.book.totalUnits;
    switch (widget.book.format) {
      case BookFormat.audiobook:
        final rem = (total - intVal).clamp(0, total);
        final adj = (rem / _audioSpeed).round();
        return '${_fmtDuration(intVal)} of ${_fmtDuration(total)} · ${_fmtDuration(adj)} left';
      case BookFormat.comic:
        return 'Chapter $intVal of $total';
      case BookFormat.ebook:
        final pct = total == 0 ? 0 : (intVal / total * 100).round();
        return '$pct% · Page $intVal of $total';
      case BookFormat.physical:
        return 'Page $intVal of $total';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final b = widget.book;
    final pct = b.totalUnits == 0 ? 0 : (_value / b.totalUnits * 100).round();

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
            Row(
              children: [
                Icon(b.format.icon, color: c.forest, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Update Progress',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.forest.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$pct%',
                    style: TextStyle(
                      color: c.forest,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${b.title} · ${b.format.label}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _currentDisplay(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Slider(
              value: _value.clamp(0, b.totalUnits.toDouble()),
              min: 0,
              max: b.totalUnits.toDouble(),
              activeColor: c.forest,
              onChanged: (v) => setState(() => _value = v),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _StepPill(
                  label: b.format == BookFormat.audiobook ? '+15m' : (b.format == BookFormat.comic ? '+1 ch' : '+10 p'),
                  onTap: () => setState(() {
                    final delta = b.format == BookFormat.audiobook ? 15 : (b.format == BookFormat.comic ? 1 : 10);
                    _value = (_value + delta).clamp(0, b.totalUnits.toDouble());
                  }),
                ),
                _StepPill(
                  label: b.format == BookFormat.audiobook ? '+30m' : (b.format == BookFormat.comic ? '+3 ch' : '+25 p'),
                  onTap: () => setState(() {
                    final delta = b.format == BookFormat.audiobook ? 30 : (b.format == BookFormat.comic ? 3 : 25);
                    _value = (_value + delta).clamp(0, b.totalUnits.toDouble());
                  }),
                ),
                _StepPill(
                  label: 'Mark finished',
                  highlight: true,
                  onTap: () => setState(() => _value = b.totalUnits.toDouble()),
                ),
              ],
            ),
            if (b.format == BookFormat.audiobook) ...[
              const SizedBox(height: 18),
              Text('Playback speed', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                  final selected = (_audioSpeed - speed).abs() < 0.01;
                  return ChoiceChip(
                    label: Text('${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x'),
                    selected: selected,
                    onSelected: (_) => setState(() => _audioSpeed = speed),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 18),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Session note or quote (optional)',
                hintText: 'Save a thought or highlight at this spot...',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _addAsQuote,
              activeColor: c.forest,
              onChanged: (v) => setState(() => _addAsQuote = v ?? false),
              title: const Text('Save note as a book highlight'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 10),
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
                  final store = FolioScope.of(context);
                  final nextUnit = _value.round();
                  store.updateProgress(
                    b.id,
                    currentUnit: nextUnit,
                    audioSpeed: _audioSpeed,
                  );
                  if (_noteController.text.trim().isNotEmpty) {
                    final loc = b.format == BookFormat.audiobook
                        ? 'Audio · ${_fmtDuration(nextUnit)}'
                        : (b.format == BookFormat.comic
                            ? 'Ch. $nextUnit'
                            : 'p. $nextUnit');
                    store.addQuote(
                      bookId: b.id,
                      text: _noteController.text.trim(),
                      locationLabel: loc,
                      isPrivate: !_addAsQuote,
                      tags: _addAsQuote ? const ['Highlight'] : const ['Session Note'],
                    );
                  }
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        nextUnit >= b.totalUnits
                            ? 'Finished "${b.title}"! Added to your stats.'
                            : 'Progress updated for "${b.title}".',
                      ),
                    ),
                  );
                },
                child: const Text('Save Progress'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return ActionChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: highlight ? c.terracotta : c.ink,
        ),
      ),
      side: BorderSide(color: highlight ? c.terracotta : c.divider),
      onPressed: onTap,
    );
  }
}
