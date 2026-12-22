import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final profile = store.profile;
    final c = context.folio;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Edit Profile',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _showEditProfileSheet(context, store),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          // Profile Hero Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: Color(profile.avatarHex),
                    child: Text(
                      profile.initials,
                      style: FolioTheme.editorialSerif.copyWith(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    profile.displayName,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text(
                    profile.handle,
                    style: TextStyle(
                      color: c.forest,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  if (profile.bio.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      profile.bio,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _StatChip(label: 'Books', value: '${store.libraryBooks.length}'),
                      _StatChip(label: 'Finished', value: '${store.finishedCountThisYear}'),
                      _StatChip(label: 'Quotes', value: '${store.quotes.length}'),
                      _StatChip(label: 'Streak', value: '${store.streakDays}d'),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Text('Reading Preferences', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.flag_outlined, color: c.forest),
                  title: const Text('Annual Reading Goal'),
                  subtitle: Text('${store.finishedCountThisYear} of ${store.annualGoal} books'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showGoalSheet(context, store),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(
                    store.darkMode ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                    color: c.terracotta,
                  ),
                  title: const Text('Midnight Theme'),
                  subtitle: Text(store.darkMode ? 'Dark reading mode on' : 'Paper light mode on'),
                  value: store.darkMode,
                  activeThumbColor: c.forest,
                  onChanged: (_) => store.toggleDarkMode(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          Text('Preferred Formats', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: BookFormat.values.map((f) {
              final active = profile.preferredFormats.contains(f);
              return FilterChip(
                avatar: Icon(f.icon, size: 15),
                label: Text(f.label),
                selected: active,
                onSelected: (_) {
                  final next = Set<BookFormat>.from(profile.preferredFormats);
                  active ? next.remove(f) : next.add(f);
                  store.updateProfile(
                    profile.copyWith(preferredFormats: next.toList()),
                  );
                },
              );
            }).toList(),
          ),

          const SizedBox(height: 16),
          Text('Excluded Content Warnings', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: SeedData.allContentWarnings.map((w) {
              final excluded = store.excludedWarnings.contains(w);
              return FilterChip(
                label: Text(w),
                selected: excluded,
                selectedColor: c.terracotta.withValues(alpha: 0.18),
                onSelected: (_) => store.toggleExcludedWarning(w),
              );
            }).toList(),
          ),

          const SizedBox(height: 22),
          Text('Local JSON Backup', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.save_alt_rounded, color: c.forest),
                  title: const Text('Save Local Backup (.json)'),
                  subtitle: Text(
                    store.lastBackupAt != null
                        ? 'Auto-saved ${store.lastBackupAt!.toLocal().toString().substring(0, 16)} · reusable JSON'
                        : 'Saves folio_backup.json on this device',
                  ),
                  onTap: () async {
                    final path = await store.saveBackupToLocalFile();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            path != null
                                ? 'Saved backup to $path'
                                : 'Saved JSON snapshot inside app storage.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.code_rounded, color: c.slate),
                  title: const Text('Export / Copy JSON Backup'),
                  subtitle: const Text('View or copy pretty JSON to save anywhere'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showExportJsonSheet(context, store),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.restore_rounded, color: c.terracotta),
                  title: const Text('Restore Last Local Backup'),
                  subtitle: const Text('Loads folio_backup.json or safety snapshot'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    final res = await store.restoreFromLocalBackup(merge: false);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res.message)),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.upload_file_rounded, color: c.gold),
                  title: const Text('Import / Reuse JSON Backup'),
                  subtitle: const Text('Paste a saved JSON backup (Replace or Merge)'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showImportJsonSheet(context, store),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          Text('APIs & Data', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.key_rounded, color: store.hasGoogleBooksApiKey ? c.forest : c.gold),
                  title: const Text('Google Books API Key (Optional)'),
                  subtitle: Text(
                    store.hasGoogleBooksApiKey
                        ? 'Configured locally on this device (not in backups)'
                        : 'Add a free key for better Bangla & non-English results',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showGoogleBooksKeySheet(context, store),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.public_rounded, color: c.forest),
                  title: const Text('Active Catalogs & Covers'),
                  subtitle: Text(
                    '${store.metadataProviderName}. AniList powers Light Novels & Manga with no key needed.',
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Default Search Language',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: SeedData.supportedLanguages.map((lang) {
                          final active = store.preferredLanguage == lang.code;
                          return ChoiceChip(
                            label: Text(lang.label),
                            selected: active,
                            onSelected: (_) => store.setPreferredLanguage(lang.code),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.cloud_off_outlined, color: c.slate),
                  title: const Text('Social Sync Status'),
                  subtitle: const Text(
                    'Local-only mode. Connect a backend server later for real friend feeds, following & buddy reads.',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.replay_rounded, color: c.inkMuted),
                  title: const Text('Replay Welcome & Setup Tour'),
                  onTap: () {
                    Navigator.of(context).pop();
                    store.reopenOnboarding();
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB33A3A)),
                  title: const Text(
                    'Clear All Local Data',
                    style: TextStyle(color: Color(0xFFB33A3A), fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Removes active data (last JSON backup stays restorable)'),
                  onTap: () => _confirmClear(context, store),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditProfileSheet(BuildContext context, FolioStore store) async {
    final nameCtrl = TextEditingController(text: store.profile.displayName);
    final handleCtrl = TextEditingController(text: store.profile.handle);
    final bioCtrl = TextEditingController(text: store.profile.bio);
    int avatarHex = store.profile.avatarHex;
    const palette = [
      0xFF2B5243,
      0xFFC26242,
      0xFF476478,
      0xFF6E4C63,
      0xFFB38632,
      0xFF3A4F41,
    ];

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
                  Text('Edit Profile', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: palette.map((hex) {
                      final sel = avatarHex == hex;
                      return GestureDetector(
                        onTap: () => setModal(() => avatarHex = hex),
                        child: Container(
                          width: 30,
                          height: 30,
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                            color: Color(hex),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: sel ? c.ink : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Display name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: handleCtrl,
                    decoration: const InputDecoration(labelText: 'Handle'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Bio'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c.forest),
                      onPressed: () {
                        final n = nameCtrl.text.trim();
                        final h = handleCtrl.text.trim();
                        store.updateProfile(
                          store.profile.copyWith(
                            displayName: n.isEmpty ? 'Reader' : n,
                            handle: h.isEmpty
                                ? '@reader'
                                : (h.startsWith('@') ? h : '@$h'),
                            bio: bioCtrl.text.trim(),
                            avatarHex: avatarHex,
                          ),
                        );
                        Navigator.pop(ctx);
                      },
                      child: const Text('Save Profile'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    nameCtrl.dispose();
    handleCtrl.dispose();
    bioCtrl.dispose();
  }

  Future<void> _showGoalSheet(BuildContext context, FolioStore store) async {
    double goal = store.annualGoal.toDouble();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        return StatefulBuilder(
          builder: (ctx, setModal) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Annual Reading Goal', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 10),
                Text(
                  '${goal.round()} books',
                  style: FolioTheme.editorialSerif.copyWith(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: c.forest,
                  ),
                ),
                Slider(
                  value: goal.clamp(1, 150),
                  min: 1,
                  max: 150,
                  divisions: 149,
                  activeColor: c.forest,
                  onChanged: (v) => setModal(() => goal = v),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: c.forest),
                    onPressed: () {
                      store.setAnnualGoal(goal.round());
                      Navigator.pop(ctx);
                    },
                    child: const Text('Save Goal'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmClear(BuildContext context, FolioStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all local data?'),
        content: const Text(
          'This removes every book, reading session, quote, and review stored on this device. Your profile stays intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB33A3A)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear Data'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.clearAllData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Active data cleared. Tap "Restore Last Local Backup" anytime to undo.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showExportJsonSheet(
    BuildContext context,
    FolioStore store,
  ) async {
    final jsonText = store.exportBackupJson();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.68,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reusable JSON Backup',
                  style: Theme.of(ctx).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Save this JSON to Files, Notes, or Drive. Import it anytime in Folio to restore or merge your library.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.divider),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        jsonText,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: c.ink,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: c.forest),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Copy JSON'),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: jsonText));
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Copied JSON backup to clipboard!'),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.save_alt_rounded, size: 17),
                      label: const Text('Save File'),
                      onPressed: () async {
                        final path = await store.saveBackupToLocalFile();
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text(
                                path != null
                                    ? 'Saved $path'
                                    : 'Saved snapshot in app storage.',
                              ),
                            ),
                          );
                        }
                      },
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

  Future<void> _showImportJsonSheet(
    BuildContext context,
    FolioStore store,
  ) async {
    final jsonCtrl = TextEditingController();
    bool merge = false;
    String? error;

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
                  Text(
                    'Import JSON Backup',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Paste a previously exported Folio JSON backup to restore or merge your books, quotes, reviews, and sessions.',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      avatar: const Icon(Icons.content_paste_rounded, size: 15),
                      label: const Text('Paste from clipboard'),
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          setModal(() {
                            jsonCtrl.text = data!.text!;
                            error = null;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 6,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: const InputDecoration(
                      labelText: 'Backup JSON',
                      hintText: '{ "app": "folio", "schemaVersion": 2, ... }',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: merge,
                    activeThumbColor: c.forest,
                    title: const Text('Merge with existing library'),
                    subtitle: Text(
                      merge
                          ? 'Keeps current items and updates matching IDs'
                          : 'Replaces current library with backup contents',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onChanged: (v) => setModal(() => merge = v),
                  ),
                  if (error != null) ...[
                    Text(
                      error!,
                      style: const TextStyle(
                        color: Color(0xFFB33A3A),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c.forest),
                      onPressed: () async {
                        final res = await store.importBackupJson(
                          jsonCtrl.text,
                          merge: merge,
                        );
                        if (!res.success) {
                          setModal(() => error = res.message);
                          return;
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res.message)),
                          );
                        }
                      },
                      child: Text(merge ? 'Merge Backup' : 'Restore Backup'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    jsonCtrl.dispose();
  }

  Future<void> _showGoogleBooksKeySheet(
    BuildContext context,
    FolioStore store,
  ) async {
    final keyCtrl = TextEditingController(text: store.googleBooksApiKey);
    bool obscure = true;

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
                  Text(
                    'Google Books API Key',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Optional — improves Bangla (bn) and non-English book search & covers. Stored only on this device and never included in exported JSON backups.',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: keyCtrl,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      hintText: 'AIza...',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                        onPressed: () => setModal(() => obscure = !obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (store.hasGoogleBooksApiKey)
                        TextButton(
                          onPressed: () {
                            store.setGoogleBooksApiKey('');
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Google Books API key removed.'),
                              ),
                            );
                          },
                          child: const Text('Remove'),
                        ),
                      const Spacer(),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: c.forest),
                        onPressed: () {
                          store.setGoogleBooksApiKey(keyCtrl.text);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                keyCtrl.text.trim().isEmpty
                                    ? 'Google Books API key cleared.'
                                    : 'Google Books API key saved locally.',
                              ),
                            ),
                          );
                        },
                        child: const Text('Save Key'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    keyCtrl.dispose();
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Column(
      children: [
        Text(
          value,
          style: FolioTheme.editorialSerif.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: c.ink,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 11.5, color: c.inkMuted)),
      ],
    );
  }
}
