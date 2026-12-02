// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/settings_service.dart';

/// Audio control panel popup for speed, pitch, crossfade, ReplayGain, and EQ.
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
                decimals: 2,
                onChanged: (v) async {
                  settings.audioSpeed = v;
                  await audio.setSpeed(v);
                },
              ),
              _SliderRow(
                icon: Icons.graphic_eq,
                label: 'Pitch',
                value: audio.pitch,
                min: 0.5,
                max: 2.0,
                decimals: 2,
                onChanged: (v) async {
                  settings.audioPitch = v;
                  await audio.setPitch(v);
                },
              ),
              _SliderRow(
                icon: Icons.speaker,
                label: 'Volume boost',
                value: audio.volumeBoost,
                min: 100,
                max: 200,
                decimals: 0,
                suffix: '%',
                onChanged: (v) async {
                  settings.volumeBoost = v;
                  await audio.setVolumeBoost(v);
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
                decimals: 1,
                suffix: ' dB',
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

class _SliderRow extends StatefulWidget {
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.decimals,
    this.suffix = '',
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final int decimals;
  final String suffix;
  final ValueChanged<double> onChanged;

  @override
  State<_SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<_SliderRow> {
  late double _draft;
  late final TextEditingController _ctrl;
  final FocusNode _focus = FocusNode();
  Timer? _throttle;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.value.clamp(widget.min, widget.max);
    _ctrl = TextEditingController(text: _format(_draft));
    _focus.addListener(() {
      if (!_focus.hasFocus) _commitText();
    });
  }

  @override
  void didUpdateWidget(covariant _SliderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging && !_focus.hasFocus && widget.value != oldWidget.value) {
      _draft = widget.value.clamp(widget.min, widget.max);
      _ctrl.text = _format(_draft);
    }
  }

  @override
  void dispose() {
    _throttle?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _format(double v) => v.toStringAsFixed(widget.decimals);

  void _emitThrottled(double v) {
    if (_throttle?.isActive ?? false) return;
    _throttle = Timer(const Duration(milliseconds: 40), () {
      if (mounted) widget.onChanged(_draft);
    });
  }

  void _commitText() {
    final parsed = double.tryParse(_ctrl.text.trim());
    if (parsed == null) {
      _ctrl.text = _format(_draft);
      return;
    }
    final clamped = parsed.clamp(widget.min, widget.max).toDouble();
    setState(() {
      _draft = clamped;
      _ctrl.text = _format(clamped);
    });
    widget.onChanged(clamped);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.bodySmall),
        Row(
          children: [
            Icon(widget.icon, size: 18),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 8),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 18),
                ),
                child: Slider(
                  value: _draft.clamp(widget.min, widget.max),
                  min: widget.min,
                  max: widget.max,
                  onChangeStart: (_) => _dragging = true,
                  onChanged: (v) {
                    setState(() {
                      _draft = v;
                      _ctrl.text = _format(v);
                    });
                    _emitThrottled(v);
                  },
                  onChangeEnd: (v) {
                    _dragging = false;
                    _throttle?.cancel();
                    widget.onChanged(v);
                  },
                ),
              ),
            ),
            SizedBox(
              width: 68,
              child: TextField(
                controller: _ctrl,
                focusNode: _focus,
                textAlign: TextAlign.right,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true, signed: true),
                style: Theme.of(context).textTheme.bodySmall,
                decoration: InputDecoration(
                  isDense: true,
                  suffixText: widget.suffix.isEmpty ? null : widget.suffix,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _commitText(),
              ),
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
