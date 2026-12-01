// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/data/database.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/font_service.dart';
import 'package:shash_music/services/lrclib_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/settings/about_page.dart';

/// Settings screen with collapsing header, Media library, Stats, Display,
/// Lyrics, Now playing, Playback & extras, and Miscellaneous sections.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const List<Color> _accentSwatches = [
    ShashMusicTheme.defaultAccent, // purple (default)
    Color(0xFF90CAF9), // blue
    Color(0xFF80DEEA), // cyan
    Color(0xFF80CBC4), // teal
    Color(0xFFA5D6A7), // green
    Color(0xFFC5E1A5), // olive
    Color(0xFFFFE082), // amber
    Color(0xFFFFB74D), // orange
    Color(0xFFEF9A9A), // red
    Color(0xFFF48FB1), // pink
    Color(0xFFCE93D8), // dusty rose
  ];

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final scanner = context.watch<ScannerService>();
    final db = context.read<AppDatabase>();
    final stats = db.getStats();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: const Text('Settings'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 44),
                child: Center(
                  child: _PhysicalInfoButton(
                    tooltip: 'About',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const AboutPage()),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            sliver: SliverList.list(
              children: [
                _SectionHeader('Media library', colorScheme),
                ...settings.libraryFolders.map(
                  (folder) => ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(folder),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      tooltip: 'Remove folder',
                      onPressed: () => settings.removeLibraryFolder(folder),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        icon: const Icon(Icons.create_new_folder_outlined,
                            size: 18),
                        label: const Text('Add folder'),
                        onPressed: () async {
                          final folder =
                              await PlatformBridge.instance.pickFolder();
                          if (folder != null && context.mounted) {
                            settings.addLibraryFolder(folder);
                            await scanner.scan();
                          }
                        },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Refresh'),
                        onPressed: scanner.isScanning ? null : scanner.scan,
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.sync, size: 18),
                        label: const Text('Reindex'),
                        onPressed: scanner.isScanning
                            ? null
                            : () async {
                                db.clearLibrary();
                                await scanner.scan();
                              },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.audio_file_outlined, size: 18),
                        label: const Text('Open audio file'),
                        onPressed: () async {
                          final path =
                              await PlatformBridge.instance.pickAudioFile();
                          if (path == null || !context.mounted) return;
                          final track = await scanner.readTrackMetadata(path);
                          if (track != null && context.mounted) {
                            await context.read<PlaybackService>().play(track);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  title: const Text('Refresh on launch'),
                  value: settings.refreshOnLaunch,
                  onChanged: (v) => settings.refreshOnLaunch = v,
                ),

                const SizedBox(height: 16),
                _SectionHeader('Stats', colorScheme),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Table(
                    border: TableBorder.symmetric(
                      inside: BorderSide(
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                    ),
                    children: [
                      _statRow('Tracks', '${stats['tracks'] ?? 0}'),
                      _statRow('Albums', '${stats['albums'] ?? 0}'),
                      _statRow('Artists', '${stats['artists'] ?? 0}'),
                      _statRow('Playlists', '${stats['playlists'] ?? 0}'),
                      _statRow(
                          'Folders', '${settings.libraryFolders.length}'),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                _SectionHeader('Display', colorScheme),
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: const Text('Theme'),
                  subtitle: Text(settings.brightnessMode.toUpperCase()),
                  onTap: () => _showThemeDialog(context, settings),
                ),
                SwitchListTile(
                  title: const Text('AMOLED black'),
                  value: settings.amoledBlack,
                  onChanged: (v) => settings.amoledBlack = v,
                ),
                ListTile(
                  leading: CircleAvatar(
                    radius: 12,
                    backgroundColor: settings.accentColor,
                  ),
                  title: const Text('Accent color'),
                  subtitle: Text(settings.accentColor.toHex()),
                  onTap: () => _showAccentDialog(context, settings),
                ),
                SwitchListTile(
                  title: const Text('Enable animations'),
                  value: settings.enableAnimations,
                  onChanged: (v) => settings.enableAnimations = v,
                ),
                ListTile(
                  title: const Text('Animation speed'),
                  subtitle: Slider(
                    value: settings.animationSpeedMs.toDouble(),
                    min: 50,
                    max: 1000,
                    divisions: 19,
                    label: '${settings.animationSpeedMs} ms',
                    onChanged: (v) => settings.animationSpeedMs = v.round(),
                  ),
                  trailing: Text('${settings.animationSpeedMs} ms'),
                ),

                const SizedBox(height: 16),
                _SectionHeader('Lyrics', colorScheme),
                SwitchListTile(
                  secondary: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(Icons.lyrics_outlined,
                        color: colorScheme.onPrimaryContainer, size: 18),
                  ),
                  title: const Text('Lyrics'),
                  value: settings.lyricsEnabled,
                  onChanged: (v) => settings.lyricsEnabled = v,
                ),
                SwitchListTile(
                  secondary: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(Icons.translate,
                        color: colorScheme.onPrimaryContainer, size: 18),
                  ),
                  title: const Text('Find missing lyrics online'),
                  subtitle: const Text(
                    'Queries lrclib.net with track title, artist, album and duration.',
                  ),
                  value: settings.onlineLyricsEnabled,
                  onChanged: (v) => settings.onlineLyricsEnabled = v,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lyrics size: ${settings.lyricsFontSizeMin.round()}/${settings.lyricsFontSizeMax.round()}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      RangeSlider(
                        values: RangeValues(
                          settings.lyricsFontSizeMin.clamp(12, 128),
                          settings.lyricsFontSizeMax.clamp(12, 128),
                        ),
                        min: 12,
                        max: 128,
                        divisions: 116,
                        labels: RangeLabels(
                          '${settings.lyricsFontSizeMin.round()}',
                          '${settings.lyricsFontSizeMax.round()}',
                        ),
                        onChanged: (v) {
                          settings.lyricsFontSizeMin = v.start;
                          settings.lyricsFontSizeMax = v.end;
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('12',
                              style: Theme.of(context).textTheme.labelSmall),
                          Text(
                            '${settings.lyricsFontSizeMin.round()} – ${settings.lyricsFontSizeMax.round()}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text('128',
                              style: Theme.of(context).textTheme.labelSmall),
                        ],
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(Icons.format_align_left,
                        color: colorScheme.onPrimaryContainer, size: 18),
                  ),
                  title: const Text('Lyrics alignment'),
                  subtitle: Text(switch (settings.lyricsAlignment) {
                    'center' => 'Middle',
                    'end' => 'Right',
                    _ => 'Left',
                  }),
                  onTap: () => _showLyricsAlignmentDialog(context, settings),
                ),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(Icons.font_download_outlined,
                        color: colorScheme.onPrimaryContainer, size: 18),
                  ),
                  title: const Text('Lyrics font family'),
                  subtitle: Text(settings.lyricsFontFamily),
                  onTap: () => _showFontPickerDialog(context, settings),
                ),
                ListTile(
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: Color(settings.lyricsTextColor),
                  ),
                  title: const Text('Lyrics color'),
                  subtitle: Text(Color(settings.lyricsTextColor).toHex()),
                  onTap: () => _showColorDialog(
                    context,
                    title: 'Lyrics color',
                    initial: Color(settings.lyricsTextColor),
                    defaultColor: Colors.white,
                    onSelected: (c) =>
                        settings.lyricsTextColor = c.toARGB32(),
                  ),
                ),
                ListTile(
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: Color(settings.lyricsBorderColor),
                  ),
                  title: const Text('Lyrics border color'),
                  subtitle: Text(Color(settings.lyricsBorderColor).toHex()),
                  onTap: () => _showColorDialog(
                    context,
                    title: 'Lyrics border color',
                    initial: Color(settings.lyricsBorderColor),
                    defaultColor: Colors.white,
                    onSelected: (c) =>
                        settings.lyricsBorderColor = c.toARGB32(),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('Clear downloaded lyrics'),
                  onTap: () {
                    context.read<LrclibService>().clearCache();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Cleared downloaded lyrics cache')),
                    );
                  },
                ),

                const SizedBox(height: 16),
                _SectionHeader('Now playing', colorScheme),
                SwitchListTile(
                  title: const Text('Display upon playback'),
                  value: settings.displayOnPlayback,
                  onChanged: (v) => settings.displayOnPlayback = v,
                ),
                SwitchListTile(
                  title: const Text('Display audio format'),
                  value: settings.displayAudioFormat,
                  onChanged: (v) => settings.displayAudioFormat = v,
                ),
                ListTile(
                  title: const Text('Background image'),
                  subtitle: Text(
                    settings.nowPlayingBgImagePath == null ||
                            settings.nowPlayingBgImagePath!.isEmpty
                        ? 'None (arrows cycle Fluid and Gradient)'
                        : settings.nowPlayingBgImagePath!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (settings.nowPlayingBgImagePath != null &&
                          settings.nowPlayingBgImagePath!.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear background image',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            settings.nowPlayingBgImagePath = null;
                            if (settings.nowPlayingBgMode == 'image') {
                              settings.nowPlayingBgMode = 'fluid';
                            }
                          },
                        ),
                      OutlinedButton(
                        onPressed: () async {
                          final picked =
                              await PlatformBridge.instance.pickImageFile();
                          if (picked != null) {
                            settings.nowPlayingBgImagePath = picked;
                            settings.nowPlayingBgMode = 'image';
                          }
                        },
                        child: const Text('Choose'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                _SectionHeader('Playback & extras', colorScheme),
                SwitchListTile(
                  title: const Text('Gapless playback'),
                  value: settings.gaplessEnabled,
                  onChanged: (v) => settings.gaplessEnabled = v,
                ),
                SwitchListTile(
                  title: const Text('Crossfade'),
                  value: settings.crossfadeEnabled,
                  onChanged: (v) => settings.crossfadeEnabled = v,
                ),
                if (settings.crossfadeEnabled)
                  ListTile(
                    title: const Text('Crossfade duration'),
                    subtitle: Slider(
                      value: settings.crossfadeSeconds.toDouble(),
                      min: 2,
                      max: 30,
                      divisions: 28,
                      label: '${settings.crossfadeSeconds}s',
                      onChanged: (v) => settings.crossfadeSeconds = v.round(),
                    ),
                    trailing: Text('${settings.crossfadeSeconds}s'),
                  ),

                const SizedBox(height: 16),
                _SectionHeader('Miscellaneous', colorScheme),
                SwitchListTile(
                  title: const Text('Hide secondary artists'),
                  value: settings.hideSecondaryArtists,
                  onChanged: (v) => settings.hideSecondaryArtists = v,
                ),
                SwitchListTile(
                  title: const Text('Display progress on taskbar'),
                  value: settings.showTaskbarProgress,
                  onChanged: (v) => settings.showTaskbarProgress = v,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TableRow _statRow(String label, String value) {
    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(label),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(value, textAlign: TextAlign.right),
        ),
      ],
    );
  }

  void _showThemeDialog(BuildContext context, SettingsService settings) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Theme'),
        content: RadioGroup<String>(
          groupValue: settings.brightnessMode,
          onChanged: (v) {
            if (v != null) settings.brightnessMode = v;
            Navigator.of(ctx).pop();
          },
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile(value: 'system', title: Text('System')),
              RadioListTile(value: 'light', title: Text('Light')),
              RadioListTile(value: 'dark', title: Text('Dark')),
            ],
          ),
        ),
      ),
    );
  }

  void _showAccentDialog(BuildContext context, SettingsService settings) {
    final hexController =
        TextEditingController(text: settings.accentColor.toHex());
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Accent color'),
        content: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: [
                  // First tile: reset to default / system
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      settings.accentColor = ShashMusicTheme.defaultAccent;
                      Navigator.of(ctx).pop();
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(ctx).colorScheme.outline,
                        ),
                      ),
                      child: const Icon(Icons.computer),
                    ),
                  ),
                  for (final c in _accentSwatches)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        settings.accentColor = c;
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: hexController,
                decoration: const InputDecoration(
                  labelText: 'Custom hex (#RRGGBB)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onSubmitted: (val) {
                  final cleaned = val.trim().replaceAll('#', '');
                  if (cleaned.length == 6) {
                    final parsed = int.tryParse('FF$cleaned', radix: 16);
                    if (parsed != null) {
                      settings.accentColor = Color(parsed);
                      Navigator.of(ctx).pop();
                    }
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, this.colorScheme);

  final String title;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

Future<void> _showLyricsAlignmentDialog(
  BuildContext context,
  SettingsService settings,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Lyrics alignment'),
      content: RadioGroup<String>(
        groupValue: settings.lyricsAlignment,
        onChanged: (v) {
          if (v != null) settings.lyricsAlignment = v;
          Navigator.of(ctx).pop();
        },
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(value: 'start', title: Text('Left')),
            RadioListTile(value: 'center', title: Text('Middle')),
            RadioListTile(value: 'end', title: Text('Right')),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showColorDialog(
  BuildContext context, {
  required String title,
  required Color initial,
  required Color defaultColor,
  required ValueChanged<Color> onSelected,
}) {
  final hexController = TextEditingController(text: initial.toHex());
  const swatches = [
    Colors.white,
    Color(0xFFE0E0E0),
    Color(0xFF7FBF8A),
    Color(0xFFC2C1FF),
    Color(0xFF64B5F6),
    Color(0xFFF06292),
    Color(0xFFFFB74D),
    Colors.black,
  ];
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (final c in swatches)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      onSelected(c);
                      Navigator.of(ctx).pop();
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(ctx).colorScheme.outline,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: hexController,
              decoration: const InputDecoration(
                labelText: 'Custom hex (#RRGGBB)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onSubmitted: (val) {
                final cleaned = val.trim().replaceAll('#', '');
                if (cleaned.length == 6) {
                  final parsed = int.tryParse('FF$cleaned', radix: 16);
                  if (parsed != null) {
                    onSelected(Color(parsed));
                    Navigator.of(ctx).pop();
                  }
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            onSelected(defaultColor);
            Navigator.of(ctx).pop();
          },
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> _showFontPickerDialog(
  BuildContext context,
  SettingsService settings,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FontPickerDialog(
      initial: settings.lyricsFontFamily,
      onSelected: (font) => settings.lyricsFontFamily = font,
    ),
  );
}

class _FontPickerDialog extends StatefulWidget {
  const _FontPickerDialog({
    required this.initial,
    required this.onSelected,
  });

  final String initial;
  final ValueChanged<String> onSelected;

  @override
  State<_FontPickerDialog> createState() => _FontPickerDialogState();
}

class _FontPickerDialogState extends State<_FontPickerDialog> {
  late String _selected;
  String _query = '';
  List<InstalledFontEntry> _entries = [];
  bool _loading = true;
  String? _previewLoaded;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
    _loadFonts();
  }

  Future<void> _loadFonts() async {
    final entries = await SystemFontService.discoverFonts();
    final loaded = await SystemFontService.ensureFontLoaded(_selected);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _previewLoaded = loaded;
      _loading = false;
    });
  }

  Future<void> _selectFont(String name) async {
    setState(() => _selected = name);
    final loaded = await SystemFontService.ensureFontLoaded(name);
    if (!mounted || _selected != name) return;
    setState(() => _previewLoaded = loaded);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _entries
        : _entries
            .where((e) =>
                e.name.toLowerCase().contains(q) ||
                e.familyGroup.toLowerCase().contains(q))
            .toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 580),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lyrics font family',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Do you think I have forgotten?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFamily: _previewLoaded,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search installed fonts…',
                  prefixIcon: Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : RadioGroup<String>(
                        groupValue: _selected,
                        onChanged: (v) {
                          if (v != null) _selectFont(v);
                        },
                        child: ListView.builder(
                          itemCount: filtered.length + (q.isEmpty ? 1 : 0),
                          itemExtent: 52,
                          itemBuilder: (_, i) {
                            if (q.isEmpty && i == 0) {
                              return const RadioListTile<String>(
                                value: 'Default',
                                dense: true,
                                title: Text('Default'),
                              );
                            }
                            final entry = filtered[q.isEmpty ? i - 1 : i];
                            return RadioListTile<String>(
                              value: entry.name,
                              dense: true,
                              title: Text(
                                entry.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                entry.familyGroup,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          },
                        ),
                      ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      widget.onSelected(_selected);
                      Navigator.of(context).pop();
                    },
                    child: const Text('Okay'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhysicalInfoButton extends StatefulWidget {
  const _PhysicalInfoButton({
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback onPressed;

  @override
  State<_PhysicalInfoButton> createState() => _PhysicalInfoButtonState();
}

class _PhysicalInfoButtonState extends State<_PhysicalInfoButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHigh;
    final topColor = Color.lerp(
      base,
      Colors.white,
      _pressed ? 0.04 : (_hovered ? 0.16 : 0.09),
    )!;
    final bottomColor = Color.lerp(
      base,
      Colors.black,
      _pressed ? 0.14 : (_hovered ? 0.04 : 0.10),
    )!;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) {
            setState(() => _pressed = false);
            widget.onPressed();
          },
          onTapCancel: () => setState(() => _pressed = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            width: 44,
            height: 44,
            transform: Matrix4.translationValues(0, _pressed ? 2.0 : 0.0, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [topColor, bottomColor],
              ),
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: _pressed ? 0.08 : (_hovered ? 0.28 : 0.16),
                ),
                width: 1,
              ),
              boxShadow: _pressed
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.38),
                        blurRadius: _hovered ? 10 : 7,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Icon(
              Icons.info_outline,
              size: 20,
              color: cs.onSurface.withValues(alpha: _hovered ? 1.0 : 0.88),
            ),
          ),
        ),
      ),
    );
  }
}
