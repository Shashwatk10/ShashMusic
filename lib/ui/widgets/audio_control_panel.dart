// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/settings_service.dart';

/// Audio control panel popup (`reference/13-audio-panel.png`):
/// Speed, Pitch, Volume boost, Crossfade, ReplayGain, Pre-amp, Exclusive audio,
/// Equalizer & Sleep timer.
class AudioControlPanel extends StatefulWidget {
  const AudioControlPanel({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AudioControlPanel(),
    );
  }

  @override
  State<AudioControlPanel> createState() => _AudioControlPanelState();
}

class _AudioControlPanelState extends State<AudioControlPanel> {
  @override
  Widget build(BuildContext context) {
    final audio = context.read<AudioService>();
    final playback = context.watch<PlaybackService>();
    final settings = context.watch<SettingsService>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      backgroundColor: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Audio control panel',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              _SliderRow(
                icon: Icons.speed,
                label: 'Speed',
                value: audio.speed,
                min: 0.5,
                max: 2.0,
                display: audio.speed.toStringAsFixed(2),
                onChanged: (v) async {
                  settings.audioSpeed = v;
                  await audio.setSpeed(v);
                  if (mounted) setState(() {});
                },
              ),
              _SliderRow(
                icon: Icons.graphic_eq,
                label: 'Pitch',
                value: audio.pitch,
                min: 0.5,
                max: 2.0,
                display: audio.pitch.toStringAsFixed(2),
                onChanged: (v) async {
                  settings.audioPitch = v;
                  await audio.setPitch(v);
                  if (mounted) setState(() {});
                },
              ),
              _SliderRow(
                icon: Icons.speaker,
                label: 'Volume boost',
                value: audio.volumeBoost,
                min: 100,
                max: 200,
                display: audio.volumeBoost.round().toString(),
                onChanged: (v) async {
                  settings.volumeBoost = v;
                  await audio.setVolumeBoost(v);
                  if (mounted) setState(() {});
                },
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Crossfade'),
                value: settings.crossfadeEnabled,
                onChanged: (v) {
                  settings.crossfadeEnabled = v;
                  audio.setCrossfade(
                    enabled: v,
                    seconds: settings.crossfadeSeconds,
                  );
                },
              ),
              if (settings.crossfadeEnabled)
                Slider(
                  value: settings.crossfadeSeconds.toDouble(),
                  min: 2,
                  max: 30,
                  divisions: 28,
                  label: '${settings.crossfadeSeconds}s',
                  onChanged: (v) {
                    settings.crossfadeSeconds = v.round();
                    audio.setCrossfade(
                      enabled: settings.crossfadeEnabled,
                      seconds: settings.crossfadeSeconds,
                    );
                  },
                ),
              const Divider(),
              Row(
                children: [
                  const Text('ReplayGain'),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () {
                      final next = switch (settings.replayGainMode) {
                        'off' => 'track',
                        'track' => 'album',
                        _ => 'off',
                      };
                      settings.replayGainMode = next;
                      audio.setReplayGain(next, settings.preAmpGain);
                    },
                    child: Text(settings.replayGainMode.toUpperCase()),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _SliderRow(
                icon: Icons.tune,
                label: 'Pre-amp gain',
                value: settings.preAmpGain,
                min: -15,
                max: 15,
                display: '${settings.preAmpGain.toStringAsFixed(1)} dB',
                onChanged: (v) async {
                  settings.preAmpGain = v;
                  await audio.setReplayGain(settings.replayGainMode, v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Exclusive audio'),
                value: settings.exclusiveAudio,
                onChanged: (v) async {
                  final ok = await audio.setExclusiveAudio(v);
                  if (ok) {
                    settings.exclusiveAudio = v;
                  } else if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Exclusive audio mode not supported by output device'),
                      ),
                    );
                  }
                },
              ),
              const Divider(),
              Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.equalizer, size: 18),
                    label: const Text('10-band EQ'),
                    onPressed: () => EqualizerDialog.show(context),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.bedtime_outlined, size: 18),
                    label: Text(
                      playback.sleepTimerRemaining == null
                          ? 'Sleep timer'
                          : '${playback.sleepTimerRemaining!.inMinutes + 1}m',
                    ),
                    onPressed: () => _showSleepTimerDialog(context, playback),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSleepTimerDialog(BuildContext context, PlaybackService playback) {
    showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Sleep timer'),
        children: [
          for (final mins in [0, 15, 30, 45, 60])
            SimpleDialogOption(
              onPressed: () {
                playback.setSleepTimer(
                    mins == 0 ? null : Duration(minutes: mins));
                Navigator.of(ctx).pop();
              },
              child: Text(mins == 0 ? 'Off' : '$mins minutes'),
            ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Row(
          children: [
            Icon(icon, size: 18),
            Expanded(
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
            SizedBox(
              width: 56,
              child: Text(display, textAlign: TextAlign.right),
            ),
          ],
        ),
      ],
    );
  }
}

/// 10-band Equalizer dialog.
class EqualizerDialog extends StatefulWidget {
  const EqualizerDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const EqualizerDialog(),
    );
  }

  @override
  State<EqualizerDialog> createState() => _EqualizerDialogState();
}

class _EqualizerDialogState extends State<EqualizerDialog> {
  static const _labels = [
    '31', '62', '125', '250', '500', '1k', '2k', '4k', '8k', '16k'
  ];
  final List<double> _gains = List.filled(10, 0.0);

  @override
  Widget build(BuildContext context) {
    final audio = context.read<AudioService>();

    return AlertDialog(
      title: const Text('10-Band Equalizer'),
      content: SizedBox(
        width: 520,
        height: 240,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < 10; i++)
              Column(
                children: [
                  Text('${_gains[i].toStringAsFixed(0)}dB',
                      style: const TextStyle(fontSize: 10)),
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Slider(
                        value: _gains[i],
                        min: -12,
                        max: 12,
                        onChanged: (v) {
                          setState(() => _gains[i] = v);
                          audio.setEqualizer(_gains);
                        },
                      ),
                    ),
                  ),
                  Text(_labels[i], style: const TextStyle(fontSize: 10)),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            setState(() {
              for (var i = 0; i < 10; i++) {
                _gains[i] = 0.0;
              }
            });
            audio.setEqualizer(_gains);
          },
          child: const Text('Reset'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
