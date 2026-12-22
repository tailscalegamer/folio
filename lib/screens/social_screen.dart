import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/profile_avatar_button.dart';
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
    final c = context.folio;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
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
                            Text(
                              'Friends & Clubs',
                              style: Theme.of(context).textTheme.displaySmall,
                            ),
                            Text(
                              'Local-only until a backend server is connected',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      const ProfileAvatarButton(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Honest offline/server banner + opt-in UI preview switch
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Card(
                      color: c.surfaceMuted,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off_outlined, size: 18, color: c.slate),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'No server connected yet',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.ink,
                                    ),
                                  ),
                                  Text(
                                    'Preview sample social layout',
                                    style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: store.showSocialPreview,
                              activeThumbColor: c.forest,
                              onChanged: store.toggleShowSocialPreview,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(
                            value: 0,
                            icon: Icon(Icons.dynamic_feed_rounded, size: 17),
                            label: Text('Activity'),
                          ),
                          ButtonSegment(
                            value: 1,
                            icon: Icon(Icons.groups_2_outlined, size: 18),
                            label: Text('Buddy Reads'),
                          ),
                        ],
                        selected: {_tab},
                        onSelectionChanged: (s) => setState(() => _tab = s.first),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? _buildActivityView(context, store, c)
                  : _buildBuddyView(context, store, c),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityView(BuildContext context, FolioStore store, FolioColors c) {
    final myReviews = store.myReviews;
    final preview = store.activity;

    if (myReviews.isEmpty && preview.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.groups_outlined, size: 40, color: c.inkMuted),
              const SizedBox(height: 12),
              Text(
                'Waiting for a server',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Friend accounts, following, and shared reviews require a backend server. Reviews you write on your own books still appear right here locally—or toggle "Preview sample social layout" above.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        if (myReviews.isNotEmpty) ...[
          Text('Your Local Reviews', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...myReviews.map((r) {
            final book = store.bookById(r.bookId);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(r.reviewerName, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(width: 8),
                          StarRatingDisplay(rating: r.rating, size: 14),
                          const Spacer(),
                          Text('Local', style: TextStyle(fontSize: 11, color: c.forest)),
                        ],
                      ),
                      if (book != null) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BookDetailScreen(bookId: book.id),
                            ),
                          ),
                          child: Text(
                            book.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: c.forest,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(r.body, style: Theme.of(context).textTheme.bodyLarge),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
        if (preview.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Sample Feed Preview', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.gold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'PREVIEW',
                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: c.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...preview.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _PreviewActivityCard(item: item),
              )),
        ],
      ],
    );
  }

  Widget _buildBuddyView(BuildContext context, FolioStore store, FolioColors c) {
    final buddies = store.buddyReads;
    if (buddies.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forum_outlined, size: 40, color: c.inkMuted),
              const SizedBox(height: 12),
              Text(
                'Buddy Reads need a server',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Shared milestone chat threads across phones unlock once connected to a backend. Toggle "Preview sample social layout" above to inspect the milestone-lock UI.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: buddies.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final br = buddies[i];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            title: Row(
              children: [
                Text(br.groupName, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: c.gold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'PREVIEW',
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${br.members.join(', ')} · You: ${br.myProgressPercent}% · Next milestone: ${br.nextMilestonePercent}%',
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _BuddyReadDetailScreen(buddyReadId: br.id),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PreviewActivityCard extends StatelessWidget {
  const _PreviewActivityCard({required this.item});

  final FriendActivity item;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final book = item.bookId.isNotEmpty ? store.bookById(item.bookId) : null;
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
              const SizedBox(height: 10),
              Row(
                children: [
                  BookCover(book: book, width: 42, height: 62, showFormatBadge: false),
                  const SizedBox(width: 10),
                  Expanded(child: Text(book.title, style: Theme.of(context).textTheme.titleMedium)),
                ],
              ),
            ],
            if (item.rating != null) ...[
              const SizedBox(height: 8),
              StarRatingDisplay(rating: item.rating!, size: 15),
            ],
            if (item.comment.isNotEmpty) ...[
              const SizedBox(height: 8),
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
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: item.likedByMe ? c.terracotta : c.inkMuted,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => store.toggleLikeActivity(item.id),
              icon: Icon(
                item.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 17,
              ),
              label: Text('${item.likes}'),
            ),
          ],
        ),
      ),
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

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(br.groupName, style: Theme.of(context).textTheme.titleLarge),
            Text(
              'Preview mode · You’re at ${br.myProgressPercent}%',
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
                final locked = m.milestonePercent > br.myProgressPercent &&
                    !store.isSpoilerRevealed(m.id);

                return Align(
                  alignment: m.isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: m.isMe ? c.forest.withValues(alpha: 0.14) : c.surface,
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
                            Text(
                              '${m.milestonePercent}% mark',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: locked ? c.terracotta : c.inkMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (locked)
                          InkWell(
                            onTap: () => store.toggleSpoilerReveal(m.id),
                            child: Text(
                              'Ahead of your progress (${m.milestonePercent}%) — tap to peek',
                              style: TextStyle(
                                color: c.terracotta,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else
                          Text(m.text, style: Theme.of(context).textTheme.bodyLarge),
                        const SizedBox(height: 4),
                        Text(m.timeLabel, style: TextStyle(fontSize: 10.5, color: c.inkMuted)),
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
                      hintText: 'Test message at ${br.myProgressPercent}% mark...',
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
