import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/integrations_settings_section.dart';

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
            tooltip: 'Edit profile',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _showEditProfileSheet(context, store),
          ),
        ],
      ),
      body: FolioPageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            // Profile header card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: Color(profile.avatarHex),
                        shape: BoxShape.circle,
                        border: Border.all(color: c.divider, width: 1),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        profile.initials,
                        style: FolioTheme.editorialSerif.copyWith(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.displayName,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.handle,
                      style: TextStyle(
                        color: c.inkSecondary,
                        fontWeight: FontWeight.w500,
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
                    const SizedBox(height: 20),
                    Divider(color: c.divider),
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

            const SizedBox(height: 24),
            Text('Reading preferences', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.flag_outlined, size: 20, color: c.inkSecondary),
                    title: const Text('Annual reading goal'),
                    subtitle: Text(
                      '${store.finishedCountThisYear} of ${store.annualGoal} books',
                      style: FolioTheme.figureStyle(
                        color: c.inkMuted,
                        size: 13,
                        weight: FontWeight.w400,
                      ),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
                    onTap: () => _showGoalSheet(context, store),
                  ),
                  const Divider(),
                  SwitchListTile(
                    secondary: Icon(
                      store.darkMode ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                      size: 20,
                      color: c.inkSecondary,
                    ),
                    title: const Text('Dark theme'),
                    subtitle: Text(store.darkMode ? 'Charcoal ink' : 'Paper'),
                    value: store.darkMode,
                    onChanged: (_) => store.toggleDarkMode(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Text('Preferred formats', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: BookFormat.values.map((f) {
                final active = profile.preferredFormats.contains(f);
                return FilterChip(
                  avatar: Icon(f.icon, size: 16, color: active ? c.forest : c.inkMuted),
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

            const SizedBox(height: 20),
            Text('Excluded content warnings', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SeedData.allContentWarnings.map((w) {
                final excluded = store.excludedWarnings.contains(w);
                return FilterChip(
                  label: Text(w),
                  selected: excluded,
                  selectedColor: c.terracotta.withValues(alpha: 0.14),
                  onSelected: (_) => store.toggleExcludedWarning(w),
                );
              }).toList(),
            ),

            const SizedBox(height: 24),
            Text('Local JSON backup', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.save_alt_rounded, size: 20, color: c.inkSecondary),
                    title: const Text('Save local backup'),
                    subtitle: Text(
                      store.lastBackupAt != null
                          ? 'Last saved ${store.lastBackupAt!.toLocal().toString().substring(0, 16)}'
                          : 'Writes folio_backup.json on this device',
                      style: FolioTheme.figureStyle(
                        color: c.inkMuted,
                        size: 13,
                        weight: FontWeight.w400,
                      ),
                    ),
                    onTap: () async {
                      final path = await store.saveBackupToLocalFile();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              path != null
                                  ? 'Saved backup to $path'
                                  : 'Saved snapshot in app storage',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.code_rounded, size: 20, color: c.inkSecondary),
                    title: const Text('Export or copy JSON'),
                    subtitle: const Text('View or copy formatted backup data'),
                    trailing: Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
                    onTap: () => _showExportJsonSheet(context, store),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.restore_rounded, size: 20, color: c.inkSecondary),
                    title: const Text('Restore last backup'),
                    subtitle: const Text('Loads folio_backup.json or saved snapshot'),
                    trailing: Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
                    onTap: () async {
                      final res = await store.restoreFromLocalBackup(merge: false);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(res.message)),
                        );
                      }
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.upload_file_rounded, size: 20, color: c.inkSecondary),
                    title: const Text('Import JSON backup'),
                    subtitle: const Text('Paste a saved backup to replace or merge'),
                    trailing: Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
                    onTap: () => _showImportJsonSheet(context, store),
                  ),
                ],
              ),
            ),

            const IntegrationsSettingsSection(),

            const SizedBox(height: 24),
            Text('APIs and data', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.key_rounded,
                      size: 20,
                      color: store.hasGoogleBooksApiKey ? c.forest : c.inkSecondary,
                    ),
                    title: const Text('Google Books API key (optional)'),
                    subtitle: Text(
                      store.hasGoogleBooksApiKey
                          ? 'Saved locally on this device (excluded from backups)'
                          : 'Add a free key to improve Bangla and non-English search',
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
                    onTap: () => _showGoogleBooksKeySheet(context, store),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.public_rounded, size: 20, color: c.inkSecondary),
                    title: const Text('Active catalogs'),
                    subtitle: Text(store.metadataProviderName),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Default search language',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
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
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.cloud_off_outlined, size: 20, color: c.inkSecondary),
                    title: const Text('Social sync'),
                    subtitle: const Text('Local-only mode until a backend server is connected'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.replay_rounded, size: 20, color: c.inkSecondary),
                    title: const Text('Replay setup tour'),
                    onTap: () {
                      Navigator.of(context).pop();
                      store.reopenOnboarding();
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.delete_outline_rounded, size: 20, color: c.danger),
                    title: Text(
                      'Clear local data',
                      style: TextStyle(color: c.danger, fontWeight: FontWeight.w500),
                    ),
                    subtitle: const Text('Last JSON backup remains restorable'),
                    onTap: () => _confirmClear(context, store),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditProfileSheet(BuildContext context, FolioStore store) async {
    final nameCtrl = TextEditingController(text: store.profile.displayName);
    final handleCtrl = TextEditingController(text: store.profile.handle);
    final bioCtrl = TextEditingController(text: store.profile.bio);
    int avatarHex = store.profile.avatarHex;
    const palette = [
      0xFF234D3C,
      0xFF3E586B,
      0xFF61455A,
      0xFF8C4630,
      0xFF6E6254,
      0xFF2C3230,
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
                  Text('Edit profile', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: palette.map((hex) {
                      final sel = avatarHex == hex;
                      return GestureDetector(
                        onTap: () => setModal(() => avatarHex = hex),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(hex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: sel ? c.ink : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Display name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: handleCtrl,
                    decoration: const InputDecoration(labelText: 'Handle'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Bio'),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Annual reading goal', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 16),
                Text(
                  '${goal.round()} books',
                  style: FolioTheme.figureStyle(
                    color: c.ink,
                    size: 32,
                    weight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Slider(
                  value: goal.clamp(1, 150),
                  min: 1,
                  max: 150,
                  divisions: 149,
                  onChanged: (v) => setModal(() => goal = v),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      store.setAnnualGoal(goal.round());
                      Navigator.pop(ctx);
                    },
                    child: const Text('Save'),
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
    final c = context.folio;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear local data'),
        content: const Text(
          'This removes every book, reading session, quote, and review stored on this device. Your profile stays intact and the last backup remains restorable.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.clearAllData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Active data cleared. Tap Restore last backup to undo'),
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
                  'Reusable JSON backup',
                  style: Theme.of(ctx).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Copy or save this file anywhere, then import it later to restore or merge',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surfaceMuted,
                      borderRadius: BorderRadius.circular(FolioRadius.control),
                      border: Border.all(color: c.divider),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        jsonText,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: c.ink,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy JSON'),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: jsonText));
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Copied JSON backup to clipboard'),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('Save file'),
                      onPressed: () async {
                        final path = await store.saveBackupToLocalFile();
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text(
                                path != null
                                    ? 'Saved $path'
                                    : 'Saved snapshot in app storage',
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
                    'Import JSON backup',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paste an Awraqio JSON backup to restore or merge your library',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      avatar: const Icon(Icons.content_paste_rounded, size: 16),
                      label: const Text('Paste'),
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
                    decoration: InputDecoration(
                      labelText: 'Backup JSON',
                      hintText: '{ "app": "folio", "schemaVersion": 2 }',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: merge,
                    title: const Text('Merge with existing library'),
                    subtitle: Text(
                      merge
                          ? 'Keeps current items and updates matching IDs'
                          : 'Replaces current library with backup contents',
                    ),
                    onChanged: (v) => setModal(() => merge = v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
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
                      child: Text(merge ? 'Merge' : 'Restore'),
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
                    'Google Books API key',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Optional. Stored locally on this device and excluded from exported JSON backups.',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: keyCtrl,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      labelText: 'API key',
                      hintText: 'AIza',
                      suffixIcon: IconButton(
                        tooltip: obscure ? 'Show key' : 'Hide key',
                        icon: Icon(
                          obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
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
                                content: Text('Google Books API key removed'),
                              ),
                            );
                          },
                          child: const Text('Remove'),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () {
                          store.setGoogleBooksApiKey(keyCtrl.text);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                keyCtrl.text.trim().isEmpty
                                    ? 'Google Books API key cleared'
                                    : 'Google Books API key saved locally',
                              ),
                            ),
                          );
                        },
                        child: const Text('Save'),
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
          style: FolioTheme.figureStyle(
            color: c.ink,
            size: 20,
            weight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
