import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/quote_card_sheet.dart';
import 'book_detail_screen.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final _searchCtrl = TextEditingController();
  bool _privateOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final query = _searchCtrl.text.trim().toLowerCase();

    final items = store.quotes.where((q) {
      if (_privateOnly && !q.isPrivate) return false;
      if (query.isNotEmpty) {
        final book = store.bookById(q.bookId);
        final hay =
            '${q.text} ${q.personalNote} ${q.tags.join(' ')} ${book?.title ?? ''} ${book?.author ?? ''}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Journal', style: Theme.of(context).textTheme.displaySmall),
                              Text(
                                store.quotes.isEmpty
                                    ? 'Your quotes, highlights & private notes'
                                    : '${store.quotes.length} saved entries',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        const ProfileAvatarButton(),
                      ],
                    ),
                    if (store.quotes.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search passages, notes, tags, or books...',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          ChoiceChip(
                            label: const Text('All Entries'),
                            selected: !_privateOnly,
                            onSelected: (_) => setState(() => _privateOnly = false),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            avatar: const Icon(Icons.lock_outline_rounded, size: 15),
                            label: const Text('Private Notes'),
                            selected: _privateOnly,
                            onSelected: (_) => setState(() => _privateOnly = true),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (store.quotes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 12, 28, 96),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: c.surfaceMuted,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.format_quote_rounded, size: 32, color: c.forest),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No highlights yet',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Save favorite quotes, chapter reflections, or private reading notes from any book in your library.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              )
            else if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'No highlights match your filter.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 96),
                sliver: SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final quote = items[i];
                    final book = store.bookById(quote.bookId);
                    return _QuoteJournalCard(quote: quote, book: book);
                  },
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'journal_quote_fab',
        icon: const Icon(Icons.format_quote_rounded),
        label: const Text('New Quote'),
        onPressed: () => _showNewQuoteSheet(context),
      ),
    );
  }

  Future<void> _showNewQuoteSheet(BuildContext context) async {
    final store = FolioScope.of(context);
    if (store.libraryBooks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a book to your library first to attach quotes.'),
        ),
      );
      return;
    }
    String selectedBookId = store.libraryBooks.first.id;
    final textCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool isPrivate = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        return StatefulBuilder(
          builder: (ctx, setModal) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('New Highlight', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedBookId,
                    decoration: const InputDecoration(labelText: 'Book'),
                    items: store.libraryBooks
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.title, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModal(() => selectedBookId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: textCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Quote / Highlight',
                      hintText: 'Write down a line you want to keep...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Page, chapter, or timestamp',
                      hintText: 'e.g., p. 88 or Audio 1:12',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Personal note (optional)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isPrivate,
                    activeThumbColor: c.forest,
                    title: const Text('Private reflection'),
                    onChanged: (v) => setModal(() => isPrivate = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c.forest),
                      onPressed: () {
                        if (textCtrl.text.trim().isEmpty) return;
                        store.addQuote(
                          bookId: selectedBookId,
                          text: textCtrl.text,
                          locationLabel: locCtrl.text,
                          personalNote: noteCtrl.text,
                          tags: const ['Favorite'],
                          isPrivate: isPrivate,
                        );
                        Navigator.pop(ctx);
                      },
                      child: const Text('Save to Journal'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    textCtrl.dispose();
    locCtrl.dispose();
    noteCtrl.dispose();
  }
}

class _QuoteJournalCard extends StatelessWidget {
  const _QuoteJournalCard({required this.quote, required this.book});

  final QuoteNote quote;
  final Book? book;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final store = FolioScope.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (book != null)
                  Container(
                    width: 4,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Color(book!.coverPrimaryHex),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: book == null
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => BookDetailScreen(bookId: book!.id),
                              ),
                            ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book?.title ?? 'Unknown Book',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${book?.author ?? ''} · ${quote.locationLabel}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
                if (quote.isPrivate)
                  Tooltip(
                    message: 'Private note',
                    child: Icon(Icons.lock_outline_rounded, size: 16, color: c.inkMuted),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '“${quote.text}”',
              style: FolioTheme.editorialSerif.copyWith(
                fontSize: 16,
                height: 1.45,
                fontStyle: FontStyle.italic,
                color: c.ink,
              ),
            ),
            if (quote.personalNote.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  quote.personalNote,
                  style: TextStyle(fontSize: 13, color: c.ink, height: 1.38),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                ...quote.tags.take(2).map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.forest.withValues(alpha: 0.11),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            t,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: c.forest,
                            ),
                          ),
                        ),
                      ),
                    ),
                const Spacer(),
                if (book != null)
                  IconButton(
                    tooltip: 'Create shareable card',
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    onPressed: () => showQuoteCardSheet(
                      context,
                      quote: quote,
                      book: book!,
                    ),
                  ),
                IconButton(
                  tooltip: 'Delete quote',
                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.inkMuted),
                  onPressed: () => store.deleteQuote(quote.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
