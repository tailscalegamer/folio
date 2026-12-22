import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../theme/folio_theme.dart';

Future<void> showQuoteCardSheet(
  BuildContext context, {
  required QuoteNote quote,
  required Book book,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _QuoteCardSheet(quote: quote, book: book),
  );
}

class _QuoteCardSheet extends StatefulWidget {
  const _QuoteCardSheet({required this.quote, required this.book});

  final QuoteNote quote;
  final Book book;

  @override
  State<_QuoteCardSheet> createState() => _QuoteCardSheetState();
}

class _QuoteCardSheetState extends State<_QuoteCardSheet> {
  int _styleIdx = 0;

  static const _styles = [
    (
      name: 'Paper',
      bg: Color(0xFFF6F5F1),
      fg: Color(0xFF1A1917),
      muted: Color(0xFF5D5952),
      accent: Color(0xFF234D3C),
      border: Color(0x1F1A1917),
    ),
    (
      name: 'Forest',
      bg: Color(0xFF1F3B30),
      fg: Color(0xFFF4F1EA),
      muted: Color(0xFFB9C6BF),
      accent: Color(0xFFDAB468),
      border: Color(0x26FFFFFF),
    ),
    (
      name: 'Linen',
      bg: Color(0xFFEAE5DC),
      fg: Color(0xFF1F1B17),
      muted: Color(0xFF5C554C),
      accent: Color(0xFF9F472B),
      border: Color(0x1F1F1B17),
    ),
    (
      name: 'Charcoal',
      bg: Color(0xFF1A1917),
      fg: Color(0xFFEFEDE7),
      muted: Color(0xFFA29C92),
      accent: Color(0xFF79B39B),
      border: Color(0x1FEFEDE7),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final preset = _styles[_styleIdx];
    final c = context.folio;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        FolioSpace.pageX,
        FolioSpace.s1,
        FolioSpace.pageX,
        FolioSpace.s6,
      ),
      child: FolioPageFrame(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Share quote card',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: FolioSpace.s4),
              AnimatedContainer(
                duration: FolioMotion.duration(context, FolioMotion.normal),
                curve: FolioMotion.curve,
                width: double.infinity,
                padding: const EdgeInsets.all(FolioSpace.s6),
                decoration: BoxDecoration(
                  color: preset.bg,
                  borderRadius: BorderRadius.circular(FolioRadius.card),
                  border: Border.all(color: preset.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BookmarkTick(
                          color: preset.accent,
                          width: 3,
                          height: 28,
                        ),
                        const SizedBox(width: FolioSpace.s3),
                        Expanded(
                          child: Text(
                            widget.quote.text,
                            style: FolioTheme.editorialSerif.copyWith(
                              color: preset.fg,
                              fontSize: 19,
                              fontWeight: FontWeight.w400,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FolioSpace.s5),
                    Container(height: 1, color: preset.border),
                    const SizedBox(height: FolioSpace.s3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.book.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: preset.fg,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.book.author} · ${widget.quote.locationLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: preset.muted,
                                  fontSize: 12,
                                  fontFeatures: FolioTheme.tabular,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: FolioSpace.s3),
                        Text(
                          'Awraqio',
                          style: FolioTheme.editorialSerif.copyWith(
                            color: preset.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FolioSpace.s4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(_styles.length, (i) {
                  final s = _styles[i];
                  final selected = i == _styleIdx;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: '${s.name} card theme',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(FolioRadius.control),
                      onTap: () => setState(() => _styleIdx = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: FolioSpace.s2,
                          vertical: FolioSpace.s1,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: s.bg,
                                borderRadius:
                                    BorderRadius.circular(FolioRadius.control),
                                border: Border.all(
                                  color: selected ? c.forest : c.divider,
                                  width: selected ? 2 : 1,
                                ),
                              ),
                            ),
                            const SizedBox(height: FolioSpace.s1),
                            Text(
                              s.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                                color: selected ? c.ink : c.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: FolioSpace.s4),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('Save and share card'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Quote card saved in preview mode.'),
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
