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
        child: FolioPageFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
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
                              Text(
                                'Social',
                                style: Theme.of(context).textTheme.displaySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Local-only until a server is connected',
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
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Card(
                        color: c.surfaceMuted,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                          child: Row(
                            children: [
                              Icon(Icons.cloud_off_outlined, size: 18, color: c.inkSecondary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'No server connected yet',
                                      style: Theme.of(context).textTheme.labelLarge,
                                    ),
                                    Text(
                                      'Preview sample social layout',
                                      style: Theme.of(context).textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: store.showSocialPreview,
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
                              icon: Icon(Icons.dynamic_feed_rounded, size: 16),
                              label: Text('Activity'),
                            ),
                            ButtonSegment(
                              value: 1,
                              icon: Icon(Icons.groups_2_outlined, size: 16),
                              label: Text('Buddy reads'),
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
      ),
    );
  }

  Widget _buildActivityView(BuildContext context, FolioStore store, FolioColors c) {
    final myReviews = store.myReviews;
    final preview = store.activity;

    if (myReviews.isEmpty && preview.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.groups_outlined, size: 28, color: c.inkMuted),
              const SizedBox(height: 16),
              Text(
                'Waiting for a server',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Shared friend feeds and buddy reads require a backend server. Reviews you save locally appear here.',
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
          Text('Your local reviews', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          ...myReviews.map((r) {
            final book = store.bookById(r.bookId);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(r.reviewerName, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(width: 8),
                          StarRatingDisplay(rating: r.rating, size: 14),
                          const Spacer(),
                          Text('Local', style: Theme.of(context).textTheme.labelSmall),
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
                              fontWeight: FontWeight.w500,
                              color: c.forest,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(r.body, style: Theme.of(context).textTheme.bodyLarge),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
        if (preview.isNotEmpty) ...[
          Row(
            children: [
              Text('Sample feed preview', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(width: 8),
              Text(
                'Preview',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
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
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forum_outlined, size: 28, color: c.inkMuted),
              const SizedBox(height: 16),
              Text(
                'Buddy reads need a server',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Shared milestone threads unlock once connected to a backend. Toggle preview above to inspect the layout.',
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
            contentPadding: const EdgeInsets.all(16),
            title: Row(
              children: [
                Text(br.groupName, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 8),
                Text('Preview', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${br.members.join(', ')} · You ${br.myProgressPercent}% · Next ${br.nextMilestonePercent}%',
                style: FolioTheme.figureStyle(
                  color: c.inkMuted,
                  size: 13,
                  weight: FontWeight.w400,
                ),
              ),
            ),
            trailing: Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(item.avatarHex),
                  child: Text(
                    item.userInitials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(color: c.ink, fontSize: 13.5),
                      children: [
                        TextSpan(
                          text: '${item.userName} ',
                          style: const TextStyle(fontWeight: FontWeight.w500),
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
                  style: FolioTheme.figureStyle(
                    color: c.inkMuted,
                    size: 12,
                    weight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            if (book != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  BookCover(book: book, width: 40, height: 60, showFormatBadge: false),
                  const SizedBox(width: 12),
                  Expanded(child: Text(book.title, style: Theme.of(context).textTheme.titleMedium)),
                ],
              ),
            ],
            if (item.rating != null) ...[
              const SizedBox(height: 8),
              StarRatingDisplay(rating: item.rating!, size: 14),
            ],
            if (item.comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              if (hideSpoiler)
                InkWell(
                  borderRadius: BorderRadius.circular(FolioRadius.control),
                  onTap: () => store.toggleSpoilerReveal(item.id),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surfaceMuted,
                      borderRadius: BorderRadius.circular(FolioRadius.control),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.visibility_off_outlined, size: 16, color: c.inkSecondary),
                        const SizedBox(width: 8),
                        Text(
                          'Spoiler hidden — tap to reveal',
                          style: TextStyle(
                            color: c.inkSecondary,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Text(item.comment, style: Theme.of(context).textTheme.bodyLarge),
            ],
            const SizedBox(height: 4),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: item.likedByMe ? c.forest : c.inkMuted,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => store.toggleLikeActivity(item.id),
              icon: Icon(
                item.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 18,
              ),
              label: Text(
                '${item.likes}',
                style: const TextStyle(fontFeatures: FolioTheme.tabular),
              ),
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
              'Preview · ${br.myProgressPercent}% progress',
              style: FolioTheme.figureStyle(
                color: c.inkMuted,
                size: 12,
                weight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: FolioPageFrame(
        child: Column(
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
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: m.isMe ? c.surfaceMuted : c.surface,
                        borderRadius: BorderRadius.circular(FolioRadius.card),
                        border: Border.all(
                          color: locked
                              ? c.terracotta.withValues(alpha: 0.4)
                              : c.divider,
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
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${m.milestonePercent}%',
                                style: FolioTheme.figureStyle(
                                  color: locked ? c.terracotta : c.inkMuted,
                                  size: 12,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (locked)
                            InkWell(
                              onTap: () => store.toggleSpoilerReveal(m.id),
                              child: Text(
                                'Ahead of your progress — tap to reveal',
                                style: TextStyle(
                                  color: c.terracotta,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            )
                          else
                            Text(m.text, style: Theme.of(context).textTheme.bodyLarge),
                          const SizedBox(height: 4),
                          Text(
                            m.timeLabel,
                            style: FolioTheme.figureStyle(
                              color: c.inkMuted,
                              size: 12,
                              weight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                        hintText: 'Note at ${br.myProgressPercent}%',
                      ),
                      onSubmitted: (v) {
                        store.sendBuddyMessage(br.id, v);
                        _msgCtrl.clear();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send note',
                    style: IconButton.styleFrom(
                      backgroundColor: c.forest,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                    onPressed: () {
                      store.sendBuddyMessage(br.id, _msgCtrl.text);
                      _msgCtrl.clear();
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
