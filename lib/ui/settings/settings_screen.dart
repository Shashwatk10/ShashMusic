// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/data/database.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/lrclib_service.dart';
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
              IconButton(
                icon: const Icon(Icons.info_outline),
                tooltip: 'About',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutPage()),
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
                  title: const Text('Enable lyrics'),
                  value: settings.lyricsEnabled,
                  onChanged: (v) => settings.lyricsEnabled = v,
                ),
                SwitchListTile(
                  title: const Text('Find missing lyrics online'),
                  subtitle: const Text(
                    'Queries lrclib.net with track title, artist, album and duration.',
                  ),
                  value: settings.onlineLyricsEnabled,
                  onChanged: (v) => settings.onlineLyricsEnabled = v,
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('Clear downloaded lyrics'),
                  onTap: () {
                    context.read<LrclibService>().clearCache();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Cleared downloaded lyrics cache')),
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
