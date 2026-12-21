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
    (name: 'Parchment', bg: Color(0xFFF5ECE0), fg: Color(0xFF1F1B17), accent: Color(0xFFC26242)),
    (name: 'Forest', bg: Color(0xFF234236), fg: Color(0xFFFFF8EC), accent: Color(0xFFE5B55C)),
    (name: 'Terracotta', bg: Color(0xFFA84C32), fg: Color(0xFFFFF8EC), accent: Color(0xFFF4D9B0)),
    (name: 'Midnight', bg: Color(0xFF1A1D24), fg: Color(0xFFF2ECE0), accent: Color(0xFF83A7BE)),
  ];

  @override
  Widget build(BuildContext context) {
    final preset = _styles[_styleIdx];
    final c = context.folio;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Share Quote Card', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 14),
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: double.infinity,
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: preset.bg,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“',
                  style: FolioTheme.editorialSerif.copyWith(
                    color: preset.accent,
                    fontSize: 48,
                    height: 0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.quote.text,
                  style: FolioTheme.editorialSerif.copyWith(
                    color: preset.fg,
                    fontSize: 20,
                    height: 1.4,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  width: 36,
                  height: 2,
                  color: preset.accent,
                ),
                const SizedBox(height: 12),
                Text(
                  widget.book.title,
                  style: TextStyle(
                    color: preset.fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.book.author} · ${widget.quote.locationLabel}',
                  style: TextStyle(
                    color: preset.fg.withValues(alpha: 0.72),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'FOLIO',
                  style: TextStyle(
                    color: preset.accent,
                    fontSize: 10,
                    letterSpacing: 2.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(_styles.length, (i) {
              final s = _styles[i];
              final selected = i == _styleIdx;
              return GestureDetector(
                onTap: () => setState(() => _styleIdx = i),
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: s.bg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? c.forest : c.divider,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.name,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? c.ink : c.inkMuted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.forest,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: const Text('Save & Share Card'),
              onPressed: () {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Quote card ready to share (saved in preview).'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
