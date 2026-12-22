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
        child: FolioPageFrame(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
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
                                const SizedBox(height: 2),
                                Text(
                                  store.quotes.isEmpty
                                      ? 'Quotes, highlights, and private notes'
                                      : '${store.quotes.length} saved ${store.quotes.length == 1 ? 'entry' : 'entries'}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontFeatures: FolioTheme.tabular,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const ProfileAvatarButton(),
                        ],
                      ),
                      if (store.quotes.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'Search quotes or notes',
                              prefixIcon: Icon(Icons.search_rounded, size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            ChoiceChip(
                              label: const Text('All'),
                              selected: !_privateOnly,
                              onSelected: (_) => setState(() => _privateOnly = false),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              avatar: Icon(
                                Icons.lock_outline_rounded,
                                size: 16,
                                color: _privateOnly ? c.forest : c.inkMuted,
                              ),
                              label: const Text('Private'),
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
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.format_quote_rounded, size: 28, color: c.inkMuted),
                        const SizedBox(height: 16),
                        Text(
                          'No highlights yet',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Save passages, reflections, or private notes from any book in your library.',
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
                      'No highlights match your filter',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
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
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'journal_quote_fab',
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('New quote'),
        onPressed: () => _showNewQuoteSheet(context),
      ),
    );
  }

  Future<void> _showNewQuoteSheet(BuildContext context) async {
    final store = FolioScope.of(context);
    if (store.libraryBooks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a book to your library first'),
        ),
      );
      return;
    }
    String selectedBookId = store.libraryBooks.first.id;
    final textCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool isPrivate = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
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
                  Text('New highlight', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 16),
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
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    maxLines: 3,
                    onChanged: (_) {
                      if (error != null) setModal(() => error = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Quote',
                      hintText: 'Write a line to keep',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      hintText: 'p. 88 or 1:12',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isPrivate,
                    title: const Text('Private reflection'),
                    onChanged: (v) => setModal(() => isPrivate = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (textCtrl.text.trim().isEmpty) {
                          setModal(() => error = 'Enter a quote or note');
                          return;
                        }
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
                      child: const Text('Save'),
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
                BookmarkTick(
                  color: book != null ? Color(book!.coverPrimaryHex) : c.forest,
                  height: 28,
                ),
                const SizedBox(width: 12),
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
                          book?.title ?? 'Unknown book',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${book?.author ?? ''} · ${quote.locationLabel}',
                          style: FolioTheme.figureStyle(
                            color: c.inkMuted,
                            size: 12,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (quote.isPrivate)
                  Tooltip(
                    message: 'Private note',
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: 16,
                      color: c.inkMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '“${quote.text}”',
              style: FolioTheme.editorialSerif.copyWith(
                fontSize: 16,
                height: 1.5,
                color: c.ink,
                fontWeight: FontWeight.w400,
              ),
            ),
            if (quote.personalNote.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.surfaceMuted,
                  borderRadius: BorderRadius.circular(FolioRadius.control),
                ),
                child: Text(
                  quote.personalNote,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.ink),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                if (quote.tags.isNotEmpty)
                  Text(
                    quote.tags.take(2).join(' · '),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                const Spacer(),
                if (book != null)
                  IconButton(
                    tooltip: 'Share quote card',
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
