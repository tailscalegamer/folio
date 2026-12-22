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
                  Icon(b.format.icon, color: c.inkSecondary, size: 18),
                  const SizedBox(width: FolioSpace.s2),
                  Expanded(
                    child: Text(
                      'Update progress',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: FolioTheme.figureStyle(
                      color: c.forest,
                      size: 14,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FolioSpace.s1),
              Text(
                '${b.title} · ${b.format.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: FolioSpace.s4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(FolioSpace.s3),
                decoration: BoxDecoration(
                  color: c.surfaceMuted,
                  borderRadius: BorderRadius.circular(FolioRadius.card),
                  border: Border.all(color: c.divider),
                ),
                child: Text(
                  _currentDisplay(),
                  textAlign: TextAlign.center,
                  style: FolioTheme.figureStyle(
                    color: c.ink,
                    size: 15,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: FolioSpace.s2),
              Slider(
                value: _value.clamp(0, b.totalUnits.toDouble()),
                min: 0,
                max: b.totalUnits.toDouble().clamp(1, double.infinity),
                onChanged: (v) => setState(() => _value = v),
              ),
              const SizedBox(height: FolioSpace.s1),
              Wrap(
                spacing: FolioSpace.s2,
                runSpacing: FolioSpace.s2,
                children: [
                  _StepButton(
                    label: b.format == BookFormat.audiobook
                        ? '+15m'
                        : (b.format == BookFormat.comic ? '+1 ch' : '+10 p'),
                    onTap: () => setState(() {
                      final delta = b.format == BookFormat.audiobook
                          ? 15
                          : (b.format == BookFormat.comic ? 1 : 10);
                      _value = (_value + delta).clamp(0, b.totalUnits.toDouble());
                    }),
                  ),
                  _StepButton(
                    label: b.format == BookFormat.audiobook
                        ? '+30m'
                        : (b.format == BookFormat.comic ? '+3 ch' : '+25 p'),
                    onTap: () => setState(() {
                      final delta = b.format == BookFormat.audiobook
                          ? 30
                          : (b.format == BookFormat.comic ? 3 : 25);
                      _value = (_value + delta).clamp(0, b.totalUnits.toDouble());
                    }),
                  ),
                  _StepButton(
                    label: 'Mark finished',
                    accent: true,
                    onTap: () =>
                        setState(() => _value = b.totalUnits.toDouble()),
                  ),
                ],
              ),
              if (b.format == BookFormat.audiobook) ...[
                const SizedBox(height: FolioSpace.s4),
                Text(
                  'Playback speed',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: FolioSpace.s2),
                Wrap(
                  spacing: FolioSpace.s2,
                  runSpacing: FolioSpace.s2,
                  children: [1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                    final selected = (_audioSpeed - speed).abs() < 0.01;
                    return ChoiceChip(
                      label: Text(
                        '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
                        style: const TextStyle(fontFeatures: FolioTheme.tabular),
                      ),
                      selected: selected,
                      onSelected: (_) => setState(() => _audioSpeed = speed),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: FolioSpace.s4),
              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Session note or quote (optional)',
                  hintText: 'Record a thought or passage at this point',
                ),
              ),
              const SizedBox(height: FolioSpace.s1),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _addAsQuote,
                activeColor: c.forest,
                onChanged: (v) => setState(() => _addAsQuote = v ?? false),
                title: Text(
                  'Save note as a book highlight',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: c.ink,
                      ),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
              ),
              const SizedBox(height: FolioSpace.s3),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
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
                        tags: _addAsQuote
                            ? const ['Highlight']
                            : const ['Session note'],
                      );
                    }
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          nextUnit >= b.totalUnits
                              ? 'Finished "${b.title}". Added to your stats.'
                              : 'Progress updated for "${b.title}".',
                        ),
                      ),
                    );
                  },
                  child: const Text('Save progress'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return ActionChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: accent ? c.forest : c.ink,
          fontFeatures: FolioTheme.tabular,
        ),
      ),
      side: BorderSide(color: accent ? c.forest.withValues(alpha: 0.45) : c.divider),
      backgroundColor: accent ? c.forest.withValues(alpha: 0.06) : c.surface,
      onPressed: onTap,
    );
  }
}
