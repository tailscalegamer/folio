import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/android_native_service.dart';
import '../services/readest_import_service.dart';
import '../services/update_service.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import 'bulk_isbn_import_sheet.dart';

/// Modular Profile/Settings sections for Readest backup import, Obsidian
/// folder sync, KoSync server config placeholder, and Android app updates.
class IntegrationsSettingsSection extends StatefulWidget {
  const IntegrationsSettingsSection({super.key});

  @override
  State<IntegrationsSettingsSection> createState() =>
      _IntegrationsSettingsSectionState();
}

class _IntegrationsSettingsSectionState
    extends State<IntegrationsSettingsSection> {
  bool _importing = false;
  bool _syncingObsidian = false;
  bool _enriching = false;
  String? _enrichProgress;
  bool _checkingUpdate = false;
  bool _downloadingUpdate = false;
  String? _versionLabel;
  AppUpdateInfo? _updateInfo;
  String? _updateMessage;

  @override
  void initState() {
    super.initState();
    _loadCurrentVersion();
  }

  Future<void> _loadCurrentVersion() async {
    final info = await AndroidNativeService.getAppVersionInfo();
    final name = info['versionName'] as String?;
    final rawCode = (info['versionCode'] as int?) ?? 1;
    final build = UpdateService.normalizeBuildNumber(rawCode);
    if (!mounted) return;
    setState(() {
      _versionLabel = name != null ? 'v$name (build $build)' : 'v1.0.0';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: FolioSpace.s6),
        Text(
          'Readest and Obsidian',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: FolioSpace.s2),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.archive_outlined,
                  size: 20,
                  color: c.inkSecondary,
                ),
                title: const Text('Import Readest backup'),
                subtitle: const Text(
                  'One-time import of .zip, library.json, statistics.json, or .md notes',
                ),
                trailing: _importing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: c.inkMuted,
                      ),
                onTap: _importing ? null : () => _importReadestFile(store),
              ),
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.playlist_add_outlined,
                  size: 20,
                  color: c.inkSecondary,
                ),
                title: const Text('Bulk add by ISBN'),
                subtitle: const Text(
                  'Import .csv or .txt lists with ISBNs, status, and collections',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: c.inkMuted,
                ),
                onTap: () => showBulkIsbnImportSheet(context),
              ),
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.folder_outlined,
                  size: 20,
                  color: store.hasObsidianFolder ? c.forest : c.inkSecondary,
                ),
                title: const Text('Obsidian vault folder'),
                subtitle: Text(
                  store.hasObsidianFolder
                      ? '${store.obsidianFolderLabel}${store.lastObsidianSyncAt != null ? ' · Synced ${store.lastObsidianSyncAt!.toLocal().toString().substring(0, 16)}' : ''}'
                      : 'Sync Readest Markdown highlights into your Journal offline',
                  style: FolioTheme.figureStyle(
                    color: c.inkMuted,
                    size: 12.5,
                    weight: FontWeight.w400,
                  ),
                ),
                trailing: _syncingObsidian
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: c.inkMuted,
                      ),
                onTap: () => _showObsidianSheet(context, store),
              ),
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.auto_fix_high_outlined,
                  size: 20,
                  color: store.booksNeedingMetadataCount > 0
                      ? c.forest
                      : c.inkSecondary,
                ),
                title: const Text('Fetch missing covers and info'),
                subtitle: Text(
                  _enriching
                      ? (_enrichProgress ?? 'Searching catalogs...')
                      : (store.booksNeedingMetadataCount > 0
                          ? '${store.booksNeedingMetadataCount} ${store.booksNeedingMetadataCount == 1 ? 'book' : 'books'} missing cover or synopsis'
                          : 'All saved books have covers and synopses'),
                  style: FolioTheme.figureStyle(
                    color: c.inkMuted,
                    size: 12.5,
                    weight: FontWeight.w400,
                  ),
                ),
                trailing: _enriching
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: c.inkMuted,
                      ),
                onTap: _enriching || store.booksNeedingMetadataCount == 0
                    ? null
                    : () => _runEnrichMetadata(store),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(FolioSpace.cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Auto-finish threshold',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '${store.autoFinishThreshold}%',
                          style: FolioTheme.figureStyle(
                            color: c.forest,
                            size: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FolioSpace.s1),
                    Text(
                      'Books below this stay in Reading while highlights still sync. Reach it to mark Finished without manual tagging.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: c.inkMuted,
                            fontSize: 12.5,
                          ),
                    ),
                    const SizedBox(height: FolioSpace.s2),
                    Wrap(
                      spacing: FolioSpace.s2,
                      runSpacing: FolioSpace.s2,
                      children: [90, 95, 98, 100].map((pct) {
                        return ChoiceChip(
                          label: Text(
                            '$pct%',
                            style: const TextStyle(
                              fontFeatures: FolioTheme.tabular,
                            ),
                          ),
                          selected: store.autoFinishThreshold == pct,
                          onSelected: (_) => store.setAutoFinishThreshold(pct),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.sync_outlined,
                  size: 20,
                  color: store.kosyncEnabled ? c.forest : c.inkSecondary,
                ),
                title: const Text('KoSync server'),
                subtitle: Text(
                  store.kosyncEnabled && store.kosyncServerUrl.isNotEmpty
                      ? 'Saved locally · Waiting for server'
                      : 'Planned for laptop server sync (settings ready)',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: c.inkMuted,
                ),
                onTap: () => _showKosyncSheet(context, store),
              ),
            ],
          ),
        ),
        const SizedBox(height: FolioSpace.s6),
        Text(
          'Updates',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: FolioSpace.s2),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.system_update_outlined,
                  size: 20,
                  color: (_updateInfo?.hasUpdate ?? false)
                      ? c.forest
                      : c.inkSecondary,
                ),
                title: const Text('Check for updates'),
                subtitle: Text(
                  _updateMessage ??
                      'Installed ${_versionLabel ?? 'v1.0.0'} · GitHub Releases',
                  style: FolioTheme.figureStyle(
                    color: c.inkMuted,
                    size: 12.5,
                    weight: FontWeight.w400,
                  ),
                ),
                trailing: _checkingUpdate
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: c.inkMuted,
                      ),
                onTap: _checkingUpdate ? null : _checkForUpdates,
              ),
              if (_updateInfo != null && _updateInfo!.hasUpdate) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(FolioSpace.cardPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Version ${_updateInfo!.latestVersion} is ready',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: FolioSpace.s1),
                      Text(
                        _updateInfo!.sizeBytes != null
                            ? '${_updateInfo!.apkFileName ?? 'APK'} · ${(_updateInfo!.sizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB'
                            : (_updateInfo!.apkFileName ?? 'Android APK'),
                        style: FolioTheme.figureStyle(
                          color: c.inkMuted,
                          size: 12.5,
                          weight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: FolioSpace.s3),
                      Row(
                        children: [
                          if (AndroidNativeService.isAndroid &&
                              _updateInfo!.downloadUrl != null)
                            Expanded(
                              child: FilledButton(
                                onPressed: _downloadingUpdate
                                    ? null
                                    : _installUpdate,
                                child: Text(
                                  _downloadingUpdate
                                      ? 'Downloading...'
                                      : 'Download and install',
                                ),
                              ),
                            ),
                          if (AndroidNativeService.isAndroid &&
                              _updateInfo!.downloadUrl != null)
                            const SizedBox(width: FolioSpace.s2),
                          OutlinedButton(
                            onPressed: () => _openUrl(
                              _updateInfo!.downloadUrl ??
                                  _updateInfo!.releaseUrl,
                            ),
                            child: const Text('Browser'),
                          ),
                        ],
                      ),
                      if (!_updateInfo!.signedWithReleaseKey) ...[
                        const SizedBox(height: FolioSpace.s2),
                        Text(
                          'Debug-signed CI build: Android may block installing over a previous build until persistent release signing secrets are added on GitHub. Back up JSON before reinstalling.',
                          style: TextStyle(
                            color: c.inkMuted,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _importReadestFile(FolioStore store) async {
    setState(() => _importing = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Select Readest backup (.zip, .json, or .md)',
        type: FileType.custom,
        allowedExtensions: const ['zip', 'json', 'md'],
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final name = picked.name.toLowerCase();
      ReadestParseBundle bundle;
      String sourceLabel = 'Readest';

      if (name.endsWith('.zip')) {
        bundle = ReadestImportService.parseReadestZip(bytes);
        sourceLabel = 'Readest backup';
      } else if (name.endsWith('.md')) {
        final content = utf8.decode(bytes, allowMalformed: true);
        final book = ReadestImportService.parseObsidianMarkdown(
          content,
          fallbackTitle: picked.name,
        );
        bundle = book != null
            ? ReadestParseBundle(
                books: [book],
                notices: book.quotes.isEmpty
                    ? const [
                        'This .md file had 0 highlights under # Highlights — in Readest, push notes or check excluded highlight styles.',
                      ]
                    : const [],
              )
            : const ReadestParseBundle(
                notices: ['No Readest metadata found in that Markdown file.'],
              );
        sourceLabel = 'Obsidian note';
      } else {
        final content = utf8.decode(bytes, allowMalformed: true);
        if (name.contains('stat')) {
          bundle = ReadestImportService.parseReadestStatisticsJson(content);
          sourceLabel = 'Readest statistics';
        } else {
          bundle = ReadestImportService.parseReadestLibraryJson(content);
          if (bundle.books.isEmpty) {
            final statsAttempt =
                ReadestImportService.parseReadestStatisticsJson(content);
            if (statsAttempt.sessions.isNotEmpty ||
                statsAttempt.bookStats.isNotEmpty) {
              bundle = statsAttempt;
              sourceLabel = 'Readest statistics';
            }
          }
        }
      }

      if (bundle.books.isEmpty &&
          bundle.sessions.isEmpty &&
          bundle.bookStats.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                bundle.notices.isNotEmpty
                    ? bundle.notices.first
                    : 'No books, highlights, or statistics found in that file.',
              ),
            ),
          );
        }
        return;
      }

      final res = await store.importReadestBundle(
        bundle,
        sourceLabel: sourceLabel,
      );
      if (mounted) {
        final autoEnrich = res.success && store.booksNeedingMetadataCount > 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              autoEnrich
                  ? '${res.message} Fetching best-fit covers automatically...'
                  : res.message,
            ),
          ),
        );
        if (autoEnrich) {
          setState(() => _importing = false);
          // Run automatically so imported books get title+author covers right away.
          await _runEnrichMetadata(store);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not read file: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _showObsidianSheet(
    BuildContext context,
    FolioStore store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            FolioSpace.pageX,
            FolioSpace.s1,
            FolioSpace.pageX,
            FolioSpace.s6,
          ),
          child: FolioPageFrame(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Obsidian vault sync',
                  style: Theme.of(ctx).textTheme.headlineSmall,
                ),
                const SizedBox(height: FolioSpace.s2),
                Text(
                  'Pick the same folder Readest writes to on this device. Every sync pulls progress, covers, and highlights into your Journal without duplicating quotes.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: FolioSpace.s2),
                Text(
                  'Note: Readest only writes Markdown files on-device (not cross-device), and only for books with at least one highlight. Export your Awraqio JSON backup to move imported notes to another device.',
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                        color: c.inkMuted,
                        fontSize: 12.5,
                      ),
                ),
                const SizedBox(height: FolioSpace.s4),
                if (store.hasObsidianFolder) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(FolioSpace.s3),
                    decoration: BoxDecoration(
                      color: c.surfaceMuted,
                      borderRadius: BorderRadius.circular(FolioRadius.control),
                      border: Border.all(color: c.divider),
                    ),
                    child: Text(
                      store.obsidianFolderLabel,
                      style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                            color: c.ink,
                          ),
                    ),
                  ),
                  const SizedBox(height: FolioSpace.s3),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: Text(
                      store.hasObsidianFolder
                          ? 'Choose different folder'
                          : 'Choose Obsidian folder',
                    ),
                    onPressed: kIsWeb
                        ? null
                        : () async {
                            final uri = await FilePicker.pickDirectory(
                              dialogTitle: 'Select Readest Obsidian folder',
                            );
                            if (uri == null) return;
                            final segs = uri.pathSegments
                                .where((s) => s.isNotEmpty)
                                .toList();
                            final label = segs.isNotEmpty
                                ? segs.last
                                : uri.toString();
                            await store.setObsidianFolder(
                              uri: uri.toString(),
                              label: label,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            await _syncObsidianNow(store);
                          },
                  ),
                ),
                if (store.hasObsidianFolder) ...[
                  const SizedBox(height: FolioSpace.s2),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.sync_rounded, size: 18),
                          label: const Text('Sync now'),
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            await _syncObsidianNow(store);
                          },
                        ),
                      ),
                      const SizedBox(width: FolioSpace.s2),
                      TextButton(
                        onPressed: () async {
                          await store.clearObsidianFolder();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: Text(
                          'Disconnect',
                          style: TextStyle(color: c.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _syncObsidianNow(FolioStore store) async {
    setState(() => _syncingObsidian = true);
    try {
      final res = await store.syncObsidianFolder();
      if (mounted) {
        final autoEnrich = res.success && store.booksNeedingMetadataCount > 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              autoEnrich
                  ? '${res.message} Fetching best-fit covers automatically...'
                  : res.message,
            ),
          ),
        );
        if (autoEnrich) {
          setState(() => _syncingObsidian = false);
          await _runEnrichMetadata(store);
        }
      }
    } finally {
      if (mounted) setState(() => _syncingObsidian = false);
    }
  }

  Future<void> _showKosyncSheet(
    BuildContext context,
    FolioStore store,
  ) async {
    bool enabled = store.kosyncEnabled;
    final urlCtrl = TextEditingController(text: store.kosyncServerUrl);
    final userCtrl = TextEditingController(text: store.kosyncUsername);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        return StatefulBuilder(
          builder: (ctx, setModal) => Padding(
            padding: EdgeInsets.fromLTRB(
              FolioSpace.pageX,
              FolioSpace.s1,
              FolioSpace.pageX,
              MediaQuery.of(ctx).viewInsets.bottom + FolioSpace.s6,
            ),
            child: FolioPageFrame(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'KoSync server (upcoming)',
                      style: Theme.of(ctx).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: FolioSpace.s2),
                    Text(
                      'Save your endpoint details now so Awraqio is ready once your laptop server is online. KoSync syncs cross-device progress automatically — enable "Send Document Metadata" in Readest so title and author travel with updates.',
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: FolioSpace.s3),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable KoSync config'),
                      subtitle: Text(
                        'Config saved locally · server receiver not active yet',
                        style: TextStyle(color: c.inkMuted, fontSize: 12.5),
                      ),
                      value: enabled,
                      onChanged: (v) => setModal(() => enabled = v),
                    ),
                    const SizedBox(height: FolioSpace.s2),
                    TextField(
                      controller: urlCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Server URL',
                        hintText: 'https://your-server.example.com',
                      ),
                    ),
                    const SizedBox(height: FolioSpace.s3),
                    TextField(
                      controller: userCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        hintText: 'reader',
                      ),
                    ),
                    const SizedBox(height: FolioSpace.s2),
                    Text(
                      'Credentials stay on this device and are excluded from JSON backups.',
                      style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                            color: c.inkMuted,
                            fontSize: 12,
                          ),
                    ),
                    const SizedBox(height: FolioSpace.s4),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          store.saveKosyncConfig(
                            enabled: enabled,
                            serverUrl: urlCtrl.text,
                            username: userCtrl.text,
                          );
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'KoSync settings saved locally. Sync activates once your server is connected.',
                              ),
                            ),
                          );
                        },
                        child: const Text('Save config'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    urlCtrl.dispose();
    userCtrl.dispose();
  }

  Future<void> _checkForUpdates() async {
    setState(() {
      _checkingUpdate = true;
      _updateMessage = 'Checking GitHub Releases...';
    });
    final result = await UpdateService.checkForUpdates();
    if (!mounted) return;
    final info = result.info;
    setState(() {
      _checkingUpdate = false;
      _updateInfo = info;
      if (info == null) {
        _updateMessage =
            result.error ?? 'Could not reach GitHub Releases. Try again later.';
      } else if (info.hasUpdate) {
        _updateMessage =
            'Update available: v${info.latestVersion} (build ${info.latestBuild})';
      } else {
        _updateMessage =
            'Up to date · v${info.installedVersion} (build ${info.installedBuild})';
      }
    });
  }

  Future<void> _installUpdate() async {
    final info = _updateInfo;
    if (info == null || info.downloadUrl == null) return;
    setState(() => _downloadingUpdate = true);
    final msg = await AndroidNativeService.downloadAndInstallApk(
      url: info.downloadUrl!,
      fileName: info.apkFileName ?? 'awraqio-update.apk',
    );
    if (!mounted) return;
    setState(() => _downloadingUpdate = false);
    if (msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  Future<void> _runEnrichMetadata(FolioStore store) async {
    setState(() {
      _enriching = true;
      _enrichProgress = 'Checking catalogs...';
    });
    try {
      final res = await store.enrichLibraryMetadata(
        onProgress: (done, total) {
          if (mounted) {
            setState(() => _enrichProgress = 'Updating $done of $total');
          }
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Updated ${res.updated} of ${res.checked} ${res.checked == 1 ? 'book' : 'books'} with covers and info.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _enriching = false;
          _enrichProgress = null;
        });
      }
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
