import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/star_rating.dart';
import 'book_detail_screen.dart';

class SocialScreen extends StatefulWidget {
  const SocialScreen({super.key});

  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Friends & Clubs', style: Theme.of(context).textTheme.displaySmall),
                  Text(
                    'Lightweight updates, spoiler-safe reviews & buddy reads',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      segments: [
                        const ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.dynamic_feed_rounded, size: 17),
                          label: Text('Friend Feed'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: const Icon(Icons.groups_2_outlined, size: 18),
                          label: Text('Buddy Reads (${store.buddyReads.length})'),
                        ),
                      ],
                      selected: {_tab},
                      onSelectionChanged: (s) => setState(() => _tab = s.first),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? _ActivityFeedList(activity: store.activity)
                  : _BuddyReadsList(buddyReads: store.buddyReads),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityFeedList extends StatelessWidget {
  const _ActivityFeedList({required this.activity});

  final List<FriendActivity> activity;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: activity.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final item = activity[i];
        final book = store.bookById(item.bookId);
        final hideSpoiler =
            item.containsSpoilers && !store.isSpoilerRevealed(item.id);

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(item.avatarHex),
                      child: Text(
                        item.userInitials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: TextStyle(color: c.ink, fontSize: 13.5),
                          children: [
                            TextSpan(
                              text: '${item.userName} ',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text: item.actionLabel,
                              style: TextStyle(color: c.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      item.timestampLabel,
                      style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                    ),
                  ],
                ),
                if (book != null) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => BookDetailScreen(bookId: book.id),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          BookCover(book: book, width: 46, height: 68, showFormatBadge: false),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  book.title,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                Text(
                                  book.author,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                                ),
                                if (item.rating != null) ...[
                                  const SizedBox(height: 4),
                                  StarRatingDisplay(rating: item.rating!, size: 14),
                                ],
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: c.inkMuted),
                        ],
                      ),
                    ),
                  ),
                ],
                if (item.comment.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  if (hideSpoiler)
                    InkWell(
                      onTap: () => store.toggleSpoilerReveal(item.id),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.terracotta.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: c.terracotta.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.visibility_off_outlined, size: 15, color: c.terracotta),
                            const SizedBox(width: 6),
                            Text(
                              'Spoiler hidden — tap to reveal',
                              style: TextStyle(
                                color: c.terracotta,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Text(item.comment, style: Theme.of(context).textTheme.bodyLarge),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: item.likedByMe ? c.terracotta : c.inkMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => store.toggleLikeActivity(item.id),
                      icon: Icon(
                        item.likedByMe
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 17,
                      ),
                      label: Text('${item.likes}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BuddyReadsList extends StatelessWidget {
  const _BuddyReadsList({required this.buddyReads});

  final List<BuddyRead> buddyReads;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: buddyReads.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) {
        final br = buddyReads[i];
        final book = store.bookById(br.bookId);
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _BuddyReadDetailScreen(buddyReadId: br.id),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  if (book != null)
                    BookCover(book: book, width: 66, height: 98, showFormatBadge: false),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          br.groupName,
                          style: TextStyle(
                            color: c.forest,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          book?.title ?? 'Buddy Read',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          br.members.join(', '),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: br.myProgressPercent / 100,
                            minHeight: 6,
                            backgroundColor: c.surfaceMuted,
                            color: c.forest,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'You: ${br.myProgressPercent}% · Next milestone: ${br.nextMilestonePercent}%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BuddyReadDetailScreen extends StatefulWidget {
  const _BuddyReadDetailScreen({required this.buddyReadId});

  final String buddyReadId;

  @override
  State<_BuddyReadDetailScreen> createState() => _BuddyReadDetailScreenState();
}

class _BuddyReadDetailScreenState extends State<_BuddyReadDetailScreen> {
  final _msgCtrl = TextEditingController();

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final br = store.buddyReads.firstWhere((b) => b.id == widget.buddyReadId);
    final book = store.bookById(br.bookId);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(br.groupName, style: Theme.of(context).textTheme.titleLarge),
            Text(
              '${book?.title ?? ''} · You’re at ${br.myProgressPercent}%',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: br.messages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final m = br.messages[i];
                final locked =
                    m.milestonePercent > br.myProgressPercent &&
                        !store.isSpoilerRevealed(m.id);

                return Align(
                  alignment: m.isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: m.isMe
                          ? c.forest.withValues(alpha: 0.14)
                          : c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: locked ? c.terracotta.withValues(alpha: 0.4) : c.divider,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              m.authorName,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: c.surfaceMuted,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${m.milestonePercent}% mark',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: locked ? c.terracotta : c.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (locked)
                          InkWell(
                            onTap: () => store.toggleSpoilerReveal(m.id),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lock_outline_rounded, size: 15, color: c.terracotta),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Ahead of your progress (${m.milestonePercent}%) — tap to peek',
                                    style: TextStyle(
                                      color: c.terracotta,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Text(m.text, style: Theme.of(context).textTheme.bodyLarge),
                        const SizedBox(height: 4),
                        Text(
                          m.timeLabel,
                          style: TextStyle(fontSize: 10.5, color: c.inkMuted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    decoration: InputDecoration(
                      hintText: 'Post note at ${br.myProgressPercent}% mark...',
                    ),
                    onSubmitted: (v) {
                      store.sendBuddyMessage(br.id, v);
                      _msgCtrl.clear();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: c.forest),
                  onPressed: () {
                    store.sendBuddyMessage(br.id, _msgCtrl.text);
                    _msgCtrl.clear();
                  },
                  icon: Icon(
                    Icons.send_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
