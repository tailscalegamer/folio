import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/awraqio_logo.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/book_cover.dart';
import '../widgets/bulk_isbn_import_sheet.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/progress_ring.dart';
import '../widgets/star_rating.dart';
import '../widgets/update_progress_sheet.dart';
import 'book_detail_screen.dart';
import 'wrapped_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  ShelfStatus? _selectedShelf;
  BookFormat? _selectedFormat;
  String? _selectedCollection;
  bool _selectionMode = false;
  bool _searching = false;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  final Set<String> _selectedIds = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
      _searching = true;
    });
  }

  void _closeSearch() {
    _searchCtrl.clear();
    setState(() {
      _searching = false;
      _searchQuery = '';
    });
  }

  void _enterSelectionWith(String bookId) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(bookId);
    });
  }

  void _toggleSelection(String bookId) {
    setState(() {
      if (!_selectedIds.add(bookId)) {
        _selectedIds.remove(bookId);
      }
      if (_selectedIds.isEmpty) {
        _selectionMode = false;
      }
    });
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelectAll(List<Book> visible) {
    final visibleIds = visible.map((b) => b.id).toSet();
    final allSelected = visibleIds.isNotEmpty &&
        visibleIds.every((id) => _selectedIds.contains(id));
    setState(() {
      if (allSelected) {
        _selectedIds.removeAll(visibleIds);
      } else {
        _selectedIds.addAll(visibleIds);
      }
    });
  }

  Future<String?> _showCreateShelfDialog(FolioStore store) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New shelf'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Collection name',
            hintText: 'e.g. Islamic Classics, Favorites',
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
    if (name == null || name.isEmpty) return null;
    final created = store.createShelf(name);
    if (mounted && created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Created shelf "$created".')),
      );
    }
    return created;
  }

  Future<void> _showManageShelfSheet(FolioStore store, String shelfName) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        final count = store.bookCountInShelf(shelfName);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: FolioPageFrame(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shelfName,
                  style: Theme.of(ctx).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '$count ${count == 1 ? 'book' : 'books'} in this collection',
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                        fontFeatures: FolioTheme.tabular,
                      ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.drive_file_rename_outline_rounded, color: c.inkSecondary),
                  title: const Text('Rename shelf'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final ctrl = TextEditingController(text: shelfName);
                    final next = await showDialog<String>(
                      context: context,
                      builder: (dCtx) => AlertDialog(
                        title: const Text('Rename shelf'),
                        content: TextField(
                          controller: ctrl,
                          autofocus: true,
                          decoration: const InputDecoration(labelText: 'New name'),
                          onSubmitted: (v) => Navigator.of(dCtx).pop(v.trim()),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(dCtx).pop(),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(dCtx).pop(ctrl.text.trim()),
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    );
                    ctrl.dispose();
                    if (next != null && next.isNotEmpty && next != shelfName) {
                      final ok = store.renameShelf(shelfName, next);
                      if (mounted && ok && _selectedCollection == shelfName) {
                        setState(() => _selectedCollection = next);
                      } else if (mounted && !ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('A shelf with that name already exists.')),
                        );
                      }
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline_rounded, color: c.danger),
                  title: Text('Delete shelf', style: TextStyle(color: c.danger)),
                  subtitle: const Text('Books stay in your library'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    store.deleteShelf(shelfName);
                    if (_selectedCollection == shelfName) {
                      setState(() => _selectedCollection = null);
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Removed shelf "$shelfName".')),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showShelvesSheet(FolioStore store) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.folio;
          final shelves = store.userDefinedShelves;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: FolioPageFrame(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Shelves',
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                        const Spacer(),
                        Text(
                          '${shelves.length}',
                          style: FolioTheme.figureStyle(
                            color: c.inkMuted,
                            size: 13,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Only shelves you create appear here.',
                      style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                            color: c.inkMuted,
                            fontSize: 12.5,
                          ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FolioRadius.control),
                      ),
                      tileColor:
                          _selectedCollection == null ? c.forestWash : null,
                      leading: Icon(
                        Icons.auto_stories_outlined,
                        color: _selectedCollection == null
                            ? c.forest
                            : c.inkSecondary,
                      ),
                      title: Text(
                        'All books',
                        style: TextStyle(
                          fontWeight: _selectedCollection == null
                              ? FontWeight.w500
                              : FontWeight.w400,
                          color: _selectedCollection == null
                              ? c.forest
                              : c.ink,
                        ),
                      ),
                      trailing: Text(
                        '${store.libraryBooks.length}',
                        style: FolioTheme.figureStyle(
                          color: _selectedCollection == null
                              ? c.forest
                              : c.inkMuted,
                          size: 13,
                        ),
                      ),
                      onTap: () {
                        setState(() => _selectedCollection = null);
                        Navigator.of(ctx).pop();
                      },
                    ),
                    const SizedBox(height: 4),
                    if (shelves.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 18,
                          horizontal: 8,
                        ),
                        child: Text(
                          'No custom shelves yet. Create one to group books into collections.',
                          style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                color: c.inkMuted,
                              ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: shelves.length,
                          itemBuilder: (_, i) {
                            final name = shelves[i];
                            final active = _selectedCollection?.toLowerCase() ==
                                name.toLowerCase();
                            final count = store.bookCountInShelf(name);
                            return ListTile(
                              contentPadding: const EdgeInsets.only(
                                left: 8,
                                right: 0,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FolioRadius.control),
                              ),
                              tileColor: active ? c.forestWash : null,
                              leading: Icon(
                                Icons.collections_bookmark_outlined,
                                color: active ? c.forest : c.inkSecondary,
                              ),
                              title: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: active
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                  color: active ? c.forest : c.ink,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$count',
                                    style: FolioTheme.figureStyle(
                                      color: active ? c.forest : c.inkMuted,
                                      size: 13,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Manage $name',
                                    icon: Icon(
                                      Icons.more_horiz_rounded,
                                      color: c.inkMuted,
                                    ),
                                    onPressed: () async {
                                      Navigator.of(ctx).pop();
                                      await _showManageShelfSheet(store, name);
                                    },
                                  ),
                                ],
                              ),
                              onTap: () {
                                setState(() {
                                  _selectedCollection = active ? null : name;
                                });
                                Navigator.of(ctx).pop();
                              },
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New shelf'),
                        onPressed: () async {
                          final created = await _showCreateShelfDialog(store);
                          if (created != null && ctx.mounted) {
                            setModal(() {});
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _bulkMoveStatus(FolioStore store) async {
    final chosen = await showModalBottomSheet<ShelfStatus>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: FolioPageFrame(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Move ${_selectedIds.length} ${_selectedIds.length == 1 ? 'book' : 'books'} to',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              for (final s in ShelfStatus.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(s.icon, color: ctx.folio.forest),
                  title: Text(s.label),
                  onTap: () => Navigator.of(ctx).pop(s),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    final count = store.moveBooksToStatus(_selectedIds, chosen);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? 'Moved $count ${count == 1 ? 'book' : 'books'} to ${chosen.label}.'
                : 'Selected books were already in ${chosen.label}.',
          ),
        ),
      );
      _exitSelection();
    }
  }

  Future<void> _bulkAddToCollection(FolioStore store) async {
    final selectedShelves = <String>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final shelves = store.userDefinedShelves;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: FolioPageFrame(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add ${_selectedIds.length} ${_selectedIds.length == 1 ? 'book' : 'books'} to shelves',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  if (shelves.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No custom shelves yet. Create one below.',
                        style: Theme.of(ctx).textTheme.bodyMedium,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: shelves.map((name) {
                        final checked = selectedShelves.contains(name);
                        return FilterChip(
                          label: Text(name),
                          selected: checked,
                          onSelected: (_) => setModal(() {
                            if (!selectedShelves.add(name)) {
                              selectedShelves.remove(name);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New shelf'),
                        onPressed: () async {
                          final created = await _showCreateShelfDialog(store);
                          if (created != null) {
                            setModal(() => selectedShelves.add(created));
                          }
                        },
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: selectedShelves.isEmpty
                            ? null
                            : () {
                                for (final shelf in selectedShelves) {
                                  store.addBooksToShelf(_selectedIds, shelf);
                                }
                                Navigator.of(ctx).pop();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Added ${_selectedIds.length} ${_selectedIds.length == 1 ? 'book' : 'books'} to ${selectedShelves.join(', ')}.',
                                      ),
                                    ),
                                  );
                                  _exitSelection();
                                }
                              },
                        child: const Text('Apply'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _bulkDelete(FolioStore store) async {
    final count = _selectedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $count ${count == 1 ? 'book' : 'books'}?'),
        content: const Text(
          'This removes the selected books along with their linked quotes, reviews, and sessions from your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.folio.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final removed = store.removeBooksFromLibrary(_selectedIds);
    if (mounted) {
      _exitSelection();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted $removed ${removed == 1 ? 'book' : 'books'}.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    // Drop any IDs that no longer exist in the library.
    final liveIds = store.libraryBooks.map((b) => b.id).toSet();
    _selectedIds.removeWhere((id) => !liveIds.contains(id));
    final collections = store.userDefinedShelves;
    if (_selectedCollection != null &&
        !collections.any(
          (s) => s.toLowerCase() == _selectedCollection!.toLowerCase(),
        )) {
      _selectedCollection = null;
    }

    final currentlyReading = store.libraryBooks
        .where((b) => b.shelf == ShelfStatus.reading)
        .toList();

    final query = _searchQuery.trim().toLowerCase();
    final userShelfSet = collections.map((s) => s.toLowerCase()).toSet();
    final filtered = store.libraryBooks.where((b) {
      if (_selectedShelf != null && b.shelf != _selectedShelf) return false;
      if (_selectedFormat != null && b.format != _selectedFormat) return false;
      if (_selectedCollection != null &&
          !b.customLists.any(
            (s) => s.trim().toLowerCase() == _selectedCollection!.toLowerCase(),
          )) {
        return false;
      }
      if (query.isNotEmpty) {
        final inTitle = b.title.toLowerCase().contains(query);
        final inOriginal =
            (b.originalTitle ?? '').toLowerCase().contains(query);
        final inAlt =
            b.alternateTitles.any((t) => t.toLowerCase().contains(query));
        final inAuthor = b.author.toLowerCase().contains(query);
        final inIsbn = b.isbn.toLowerCase().contains(query);
        final inGenres = b.genres.any((g) => g.toLowerCase().contains(query));
        final inShelves = b.customLists.any(
          (s) =>
              userShelfSet.contains(s.trim().toLowerCase()) &&
              s.toLowerCase().contains(query),
        );
        if (!inTitle &&
            !inOriginal &&
            !inAlt &&
            !inAuthor &&
            !inIsbn &&
            !inGenres &&
            !inShelves) {
          return false;
        }
      }
      return true;
    }).toList();

    final goalProgress = store.annualGoal == 0
        ? 0.0
        : (store.finishedCountThisYear / store.annualGoal).clamp(0.0, 1.0);

    return Scaffold(
      body: SafeArea(
        child: FolioPageFrame(
          child: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                      child: AnimatedSwitcher(
                        duration: FolioMotion.duration(context, FolioMotion.fast),
                        child: _selectionMode
                            ? Row(
                                key: const ValueKey('selection_header'),
                                children: [
                                  IconButton(
                                    tooltip: 'Exit selection',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: _exitSelection,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${_selectedIds.length} selected',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontFeatures: FolioTheme.tabular,
                                          ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: filtered.isEmpty
                                        ? null
                                        : () => _toggleSelectAll(filtered),
                                    child: Text(
                                      filtered.isNotEmpty &&
                                              filtered.every(
                                                (b) => _selectedIds.contains(b.id),
                                              )
                                          ? 'Clear'
                                          : 'Select all',
                                    ),
                                  ),
                                ],
                              )
                            : _searching
                                ? Row(
                                    key: const ValueKey('search_header'),
                                    children: [
                                      IconButton(
                                        tooltip: 'Close search',
                                        icon: const Icon(Icons.arrow_back_rounded),
                                        onPressed: _closeSearch,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: TextField(
                                          controller: _searchCtrl,
                                          autofocus: true,
                                          textInputAction: TextInputAction.search,
                                          onChanged: (v) =>
                                              setState(() => _searchQuery = v),
                                          decoration: InputDecoration(
                                            hintText:
                                                'Search title, author, or ISBN',
                                            isDense: true,
                                            suffixIcon: _searchQuery.isNotEmpty
                                                ? IconButton(
                                                    tooltip: 'Clear search',
                                                    icon: const Icon(
                                                      Icons.close_rounded,
                                                      size: 18,
                                                    ),
                                                    onPressed: () {
                                                      _searchCtrl.clear();
                                                      setState(
                                                        () => _searchQuery = '',
                                                      );
                                                    },
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                  )
                                : Row(
                                    key: const ValueKey('default_header'),
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                AwraqioLogo(
                                                  size: 26,
                                                  backgroundColor:
                                                      AwraqioBrand.iconBg,
                                                  borderRadius: FolioRadius.sm,
                                                ),
                                                const SizedBox(
                                                  width: FolioSpace.s2,
                                                ),
                                                Flexible(
                                                  child: Text(
                                                    'Awraqio',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .displaySmall,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              store.libraryBooks.isEmpty
                                                  ? 'A quiet place for your reading'
                                                  : '${store.libraryBooks.length} ${store.libraryBooks.length == 1 ? 'book' : 'books'} on your shelf',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                    fontFeatures:
                                                        FolioTheme.tabular,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (store.libraryBooks.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Search library',
                                          icon: const Icon(Icons.search_rounded),
                                          onPressed: _openSearch,
                                        ),
                                      if (store.libraryBooks.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Select books',
                                          icon: const Icon(
                                            Icons.checklist_rounded,
                                          ),
                                          onPressed: () => setState(
                                            () => _selectionMode = true,
                                          ),
                                        ),
                                      IconButton(
                                        tooltip: 'Shelves',
                                        icon: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Icon(
                                              _selectedCollection != null
                                                  ? Icons
                                                      .collections_bookmark_rounded
                                                  : Icons
                                                      .collections_bookmark_outlined,
                                              color: _selectedCollection != null
                                                  ? c.forest
                                                  : c.inkSecondary,
                                            ),
                                            if (_selectedCollection != null)
                                              Positioned(
                                                right: -2,
                                                top: -2,
                                                child: Container(
                                                  width: 7,
                                                  height: 7,
                                                  decoration: BoxDecoration(
                                                    color: c.forest,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        onPressed: () =>
                                            _showShelvesSheet(store),
                                      ),
                                      const ProfileAvatarButton(),
                                    ],
                                  ),
                      ),
                    ),
                  ),

                  // Soft sage-tinted annual reading goal card + Wrapped entry
                  if (!_selectionMode && !_searching)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: c.forestWash,
                            borderRadius: BorderRadius.circular(FolioRadius.card),
                            border: Border.all(color: c.forestBorder, width: 0.9),
                          ),
                          child: Row(
                            children: [
                              ProgressRing(
                                progress: goalProgress,
                                color: c.forest,
                                size: 58,
                                strokeWidth: 5,
                                child: Text(
                                  '${(goalProgress * 100).round()}%',
                                  style: FolioTheme.figureStyle(
                                    color: c.forest,
                                    size: 12.5,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${DateTime.now().year} reading goal',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${store.finishedCountThisYear} of ${store.annualGoal} books finished'
                                      '${store.streakDays > 0 ? ' · ${store.streakDays}d streak' : ''}',
                                      style: FolioTheme.figureStyle(
                                        color: c.inkSecondary,
                                        size: 13,
                                        weight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  backgroundColor: c.surface.withValues(alpha: 0.72),
                                  foregroundColor: c.forest,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(FolioRadius.pill),
                                  ),
                                ),
                                icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                                label: const Text('Wrapped'),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const WrappedScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Empty library state
                  if (store.libraryBooks.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 16, 28, 108),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: c.forestWash,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.menu_book_outlined,
                                size: 26,
                                color: c.forest,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Your bookshelf is empty',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Scan an ISBN barcode, import a CSV/TXT list of ISBNs, or add a book manually.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 24),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.icon(
                                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                                  label: const Text('Scan barcode'),
                                  onPressed: () =>
                                      showAddBookOrScanSheet(context, initialTab: 0),
                                ),
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.upload_file_outlined, size: 18),
                                  label: const Text('Bulk ISBNs'),
                                  onPressed: () => showBulkIsbnImportSheet(context),
                                ),
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                                  label: const Text('Add manually'),
                                  onPressed: () =>
                                      showAddBookOrScanSheet(context, initialTab: 1),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    if (currentlyReading.isNotEmpty &&
                        !_selectionMode &&
                        !_searching) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                          child: Row(
                            children: [
                              const BookmarkTick(width: 3, height: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Currently reading',
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const Spacer(),
                              Text(
                                '${currentlyReading.length}',
                                style: FolioTheme.figureStyle(
                                  color: c.inkMuted,
                                  size: 13,
                                  weight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 182,
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            scrollDirection: Axis.horizontal,
                            itemCount: currentlyReading.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 14),
                            itemBuilder: (context, index) =>
                                _CurrentlyReadingCard(book: currentlyReading[index]),
                          ),
                        ),
                      ),
                    ],
                    if (!_searching)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            _selectionMode ? 4 : 28,
                            20,
                            10,
                          ),
                          child: Row(
                            children: [
                              Text(
                                'Reading status',
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const Spacer(),
                              if (!_selectionMode)
                                Text(
                                  'Hold a book to select',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.inkMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    // Reading status shelves + optional active custom shelf chip
                    SliverToBoxAdapter(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.fromLTRB(
                          20,
                          _searching ? 4 : 0,
                          20,
                          0,
                        ),
                        child: Row(
                          children: [
                            if (_selectedCollection != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: InputChip(
                                  avatar: Icon(
                                    Icons.collections_bookmark_rounded,
                                    size: 15,
                                    color: c.forest,
                                  ),
                                  label: Text(_selectedCollection!),
                                  selected: true,
                                  deleteIcon: const Icon(Icons.close_rounded, size: 16),
                                  onDeleted: () =>
                                      setState(() => _selectedCollection = null),
                                  onPressed: () => _showShelvesSheet(store),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  'All  ${store.libraryBooks.length}',
                                  style: const TextStyle(fontFeatures: FolioTheme.tabular),
                                ),
                                selected: _selectedShelf == null,
                                onSelected: (_) =>
                                    setState(() => _selectedShelf = null),
                              ),
                            ),
                            ...ShelfStatus.values.map((s) {
                              final count = store.libraryBooks
                                  .where((b) => b.shelf == s)
                                  .length;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    '${s.shortLabel}  $count',
                                    style: const TextStyle(
                                        fontFeatures: FolioTheme.tabular),
                                  ),
                                  selected: _selectedShelf == s,
                                  onSelected: (_) => setState(
                                    () => _selectedShelf =
                                        _selectedShelf == s ? null : s,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    // Format filter row
                    SliverToBoxAdapter(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                        child: Row(
                          children: BookFormat.values.map((f) {
                            final active = _selectedFormat == f;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                avatar: Icon(
                                  f.icon,
                                  size: 15,
                                  color: active ? c.forest : c.inkMuted,
                                ),
                                label: Text(f.shortLabel),
                                selected: active,
                                onSelected: (_) => setState(
                                  () => _selectedFormat = active ? null : f,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(36),
                          child: Center(
                            child: Column(
                              children: [
                                Text(
                                  query.isNotEmpty
                                      ? 'No saved books match "$_searchQuery"'
                                      : (_selectedCollection != null
                                          ? 'No books in "$_selectedCollection" yet'
                                          : 'No books on this shelf'),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                if (_selectedCollection != null &&
                                    query.isEmpty) ...[
                                  const SizedBox(height: 12),
                                  TextButton.icon(
                                    icon: const Icon(Icons.edit_outlined, size: 16),
                                    label: const Text('Manage shelf'),
                                    onPressed: () => _showManageShelfSheet(
                                      store,
                                      _selectedCollection!,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          0,
                          20,
                          _selectionMode ? 120 : 104,
                        ),
                        sliver: SliverList.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final book = filtered[i];
                            final selected = _selectedIds.contains(book.id);
                            return _LibraryBookTile(
                              book: book,
                              userShelfSet: userShelfSet,
                              selectionMode: _selectionMode,
                              selected: selected,
                              onTap: () {
                                if (_selectionMode) {
                                  _toggleSelection(book.id);
                                } else {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          BookDetailScreen(bookId: book.id),
                                    ),
                                  );
                                }
                              },
                              onLongPress: () => _enterSelectionWith(book.id),
                            );
                          },
                        ),
                      ),
                  ],
                ],
              ),

              // Floating multi-select action bar
              if (_selectionMode)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(FolioRadius.card),
                        border: Border.all(color: c.forestBorder),
                        boxShadow: FolioTheme.softCardShadow(context),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton.icon(
                              icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
                              label: const Text('Status'),
                              onPressed: _selectedIds.isEmpty
                                  ? null
                                  : () => _bulkMoveStatus(store),
                            ),
                          ),
                          Expanded(
                            child: TextButton.icon(
                              icon: const Icon(Icons.collections_bookmark_outlined, size: 18),
                              label: const Text('Shelf'),
                              onPressed: _selectedIds.isEmpty
                                  ? null
                                  : () => _bulkAddToCollection(store),
                            ),
                          ),
                          Expanded(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: c.danger,
                              ),
                              icon: const Icon(Icons.delete_outline_rounded, size: 18),
                              label: const Text('Delete'),
                              onPressed: _selectedIds.isEmpty
                                  ? null
                                  : () => _bulkDelete(store),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton.extended(
              heroTag: 'library_add_fab',
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add book'),
              onPressed: () => showAddBookOrScanSheet(context),
            ),
    );
  }
}

class _CurrentlyReadingCard extends StatelessWidget {
  const _CurrentlyReadingCard({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return SizedBox(
      width: 294,
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(FolioRadius.card),
          border: Border.all(
            color: c.ink.withValues(alpha: 0.045),
            width: 0.8,
          ),
          boxShadow: FolioTheme.softCardShadow(context),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(FolioRadius.card),
          child: InkWell(
            borderRadius: BorderRadius.circular(FolioRadius.card),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BookDetailScreen(bookId: book.id),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  BookCover(book: book, width: 92, height: 142),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.format.shortLabel,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          book.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const Spacer(),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: book.progress,
                            minHeight: 4.5,
                            backgroundColor: c.surfaceMuted,
                            color: c.forest,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${book.progressPercent}%',
                                style: FolioTheme.figureStyle(
                                  color: c.inkSecondary,
                                  size: 12.5,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Semantics(
                              button: true,
                              label: 'Log progress for ${book.title}',
                              child: InkWell(
                                borderRadius:
                                    BorderRadius.circular(FolioRadius.control),
                                onTap: () =>
                                    showUpdateProgressSheet(context, book),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 36,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      'Log',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: c.forest,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryBookTile extends StatelessWidget {
  const _LibraryBookTile({
    required this.book,
    required this.userShelfSet,
    required this.selectionMode,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final Book book;
  final Set<String> userShelfSet;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    String? displayShelf;
    for (final s in book.customLists) {
      if (userShelfSet.contains(s.trim().toLowerCase())) {
        displayShelf = s.trim();
        break;
      }
    }
    return AnimatedContainer(
      duration: FolioMotion.duration(context, FolioMotion.fast),
      curve: FolioMotion.curve,
      decoration: BoxDecoration(
        color: selected ? c.forestWash : c.surface,
        borderRadius: BorderRadius.circular(FolioRadius.card),
        border: Border.all(
          color: selected
              ? c.forestBorder
              : c.ink.withValues(alpha: 0.045),
          width: selected ? 1.2 : 0.8,
        ),
        boxShadow: selected ? const [] : FolioTheme.softCardShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(FolioRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(FolioRadius.card),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                if (selectionMode) ...[
                  AnimatedContainer(
                    duration: FolioMotion.duration(context, FolioMotion.fast),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? c.forest : Colors.transparent,
                      border: Border.all(
                        color: selected ? c.forest : c.inkMuted,
                        width: 1.5,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: c.surface,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                ],
                BookCover(
                  book: book,
                  width: 60,
                  height: 92,
                  showFormatBadge: false,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${book.format.shortLabel} · ${book.shelf.shortLabel}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const Spacer(),
                          if (book.userRating != null)
                            StarRatingDisplay(
                              rating: book.userRating!,
                              size: 13,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        book.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      if (book.shelf == ShelfStatus.reading ||
                          book.shelf == ShelfStatus.dnf)
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: book.progress,
                                  minHeight: 4,
                                  backgroundColor: c.surfaceMuted,
                                  color: book.shelf == ShelfStatus.dnf
                                      ? c.inkMuted
                                      : c.forest,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${book.progressPercent}%',
                              style: FolioTheme.figureStyle(
                                color: c.inkMuted,
                                size: 12,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Text(
                              book.lengthSummary,
                              style: FolioTheme.figureStyle(
                                color: c.inkMuted,
                                size: 12.5,
                                weight: FontWeight.w400,
                              ),
                            ),
                            if (displayShelf != null) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '· $displayShelf',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.forest,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
