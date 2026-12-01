// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/core/constants.dart';
import 'package:shash_music/core/motion.dart';
import 'package:shash_music/data/models/lyric_line.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/lrclib_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/now_playing/lyrics_panel.dart';
import 'package:shash_music/ui/now_playing/lyrics_view.dart';
import 'package:shash_music/ui/now_playing/now_playing_background.dart';
import 'package:shash_music/ui/widgets/audio_control_panel.dart';
import 'package:shash_music/ui/widgets/queue_dialog.dart';
import 'package:shash_music/ui/widgets/wave_seek_bar.dart';

/// Full-screen Now Playing view with fluid shader background, embedded lyrics,
/// shared [WaveSeekBar], background switcher, and fullscreen mode.
class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  /// Pushes [NowPlayingScreen] with a rising slide-up + Hero cover transition.
  static Route<void> route(BuildContext context) {
    final duration = AppMotion.duration(context, baseMs: 360);
    return PageRouteBuilder<void>(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (_, _, _) => const NowPlayingScreen(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.decelerate,
          reverseCurve: AppMotion.accelerate,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.14),
            end: Offset.zero,
          ).animate(curved),
          child: FadeTransition(
            opacity: curved,
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  NowPlayingBgMode _bgMode = NowPlayingBgMode.fluid;
  String? _userBgImage;
  bool _isFullscreen = false;

  String? _loadedLyricsPath;
  int _loadedCacheVersion = -1;
  TrackLyrics? _lyrics;
  final Map<String, TrackLyricsMode> _perTrackMode = {};
  final Map<String, double> _perTrackOffset = {};

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _userBgImage = settings.nowPlayingBgImagePath;
    final modes = _availableBgModes(_userBgImage);
    final savedMode = settings.nowPlayingBgMode;
    final parsed = NowPlayingBgMode.values.firstWhere(
      (m) => m.name == savedMode,
      orElse: () => NowPlayingBgMode.fluid,
    );
    _bgMode = modes.contains(parsed) ? parsed : NowPlayingBgMode.fluid;
  }

  Timer? _lyricsDebounce;

  @override
  void dispose() {
    _lyricsDebounce?.cancel();
    if (_isFullscreen) {
      PlatformBridge.instance.setBorderlessFullscreen(false);
    }
    super.dispose();
  }

  Future<void> _ensureLyricsLoaded(Track? track) async {
    if (track == null) return;
    final lrclib = context.read<LrclibService>();
    if (_loadedLyricsPath == track.filePath &&
        _loadedCacheVersion == lrclib.cacheVersion) {
      return;
    }
    _loadedLyricsPath = track.filePath;
    _loadedCacheVersion = lrclib.cacheVersion;
    _lyrics = null;

    _lyricsDebounce?.cancel();
    final path = track.filePath;
    final onlineEnabled = context.read<SettingsService>().onlineLyricsEnabled;
    _lyricsDebounce = Timer(const Duration(milliseconds: 150), () async {
      if (!mounted || _loadedLyricsPath != path) return;
      final parsed = await lrclib.resolveLyrics(
        track,
        onlineEnabled: onlineEnabled,
      );
      if (!mounted || _loadedLyricsPath != path) return;
      setState(() => _lyrics = parsed);
    });
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    await PlatformBridge.instance.setBorderlessFullscreen(next);
  }

  List<NowPlayingBgMode> _availableBgModes(String? imagePath) {
    final hasValidImage = imagePath != null &&
        imagePath.isNotEmpty &&
        File(imagePath).existsSync();
    return [
      NowPlayingBgMode.fluid,
      NowPlayingBgMode.gradient,
      if (hasValidImage) NowPlayingBgMode.image,
    ];
  }

  void _cycleBg(int delta) {
    final settings = context.read<SettingsService>();
    final modes = _availableBgModes(settings.nowPlayingBgImagePath);
    final curIdx = modes.indexOf(_bgMode);
    final nextIdx =
        curIdx < 0 ? 0 : (curIdx + delta + modes.length) % modes.length;
    final nextMode = modes[nextIdx];
    settings.nowPlayingBgMode = nextMode.name;
    setState(() {
      _userBgImage = settings.nowPlayingBgImagePath;
      _bgMode = nextMode;
    });
  }

  Future<void> _handleBack() async {
    if (_isFullscreen) {
      await _toggleFullscreen();
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackService>();
    final settings = context.watch<SettingsService>();
    final track = playback.currentTrack;
    _userBgImage = settings.nowPlayingBgImagePath;
    final modes = _availableBgModes(_userBgImage);
    final effectiveBgMode =
        modes.contains(_bgMode) ? _bgMode : NowPlayingBgMode.fluid;
    _ensureLyricsLoaded(track);

    final trackKey = track?.filePath ?? '';
    final trackMode = _perTrackMode[trackKey] ?? TrackLyricsMode.global;
    final showLyrics = switch (trackMode) {
      TrackLyricsMode.global => settings.lyricsEnabled,
      TrackLyricsMode.on => true,
      TrackLyricsMode.off => false,
    };
    final offsetSeconds = _perTrackOffset[trackKey] ?? 0.0;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _handleBack,
        const SingleActivator(LogicalKeyboardKey.f11): _toggleFullscreen,
        const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullscreen,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFF141318),
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Animated background
              NowPlayingBackground(
                coverPath: track?.coverPath,
                mode: effectiveBgMode,
                userImagePath: _userBgImage,
              ),

              // Foreground layout
              SafeArea(
                child: Column(
                  children: [
                    if (!_isFullscreen) _NowPlayingTopBar(onBack: _handleBack),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Bounded lyrics area — isolated from full-screen rebuilds
                            Expanded(
                              child: showLyrics
                                  ? RepaintBoundary(
                                      child: ValueListenableBuilder<Duration>(
                                        valueListenable:
                                            playback.positionNotifier,
                                        builder: (_, pos, _) => LyricsView(
                                          lyrics: _lyrics,
                                          position: pos,
                                          offset: Duration(
                                            milliseconds:
                                                (offsetSeconds * 1000).round(),
                                          ),
                                          onSeek: playback.seekTo,
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            const SizedBox(height: 16),

                            // Cover + track metadata + Queue button
                            if (track != null)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(child: _TrackHeader(track: track)),
                                  const SizedBox(width: 12),
                                  Material(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => QueueDialog.show(context),
                                      child: const Tooltip(
                                        message: 'Playlist',
                                        child: SizedBox(
                                          width: 44,
                                          height: 44,
                                          child: Icon(
                                            Icons.queue_music,
                                            color: Colors.white,
                                            size: 22,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 20),

                            // Shared WaveSeekBar
                            RepaintBoundary(
                              child: ValueListenableBuilder<Duration>(
                                valueListenable: playback.positionNotifier,
                                builder: (_, pos, _) => WaveSeekBar(
                                  position: pos,
                                  duration: playback.duration,
                                  isPlaying: playback.isPlaying,
                                  onSeek: playback.seekTo,
                                  activeColor: Colors.white,
                                  inactiveColor:
                                      Colors.white.withValues(alpha: 0.28),
                                  textStyle: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Controls row
                            _ControlsRow(
                              playback: playback,
                              isFullscreen: _isFullscreen,
                              onPrevBg: () => _cycleBg(-1),
                              onNextBg: () => _cycleBg(1),
                              onToggleFullscreen: _toggleFullscreen,
                              onOpenLyricsPanel: track == null
                                  ? null
                                  : () => _openLyricsPanel(
                                        context,
                                        trackKey,
                                        trackMode,
                                        settings.lyricsEnabled,
                                        offsetSeconds,
                                      ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLyricsPanel(
    BuildContext context,
    String trackKey,
    TrackLyricsMode currentMode,
    bool globalEnabled,
    double currentOffset,
  ) {
    showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final mode = _perTrackMode[trackKey] ?? TrackLyricsMode.global;
          final offset = _perTrackOffset[trackKey] ?? 0.0;
          return LyricsControlPanel(
            mode: mode,
            globalEnabled: globalEnabled,
            offsetSeconds: offset,
            onModeChanged: (m) {
              setState(() => _perTrackMode[trackKey] = m);
              setDialogState(() {});
            },
            onOffsetChanged: (v) {
              setState(() => _perTrackOffset[trackKey] = v);
              setDialogState(() {});
            },
            onReset: () {
              setState(() {
                _perTrackMode.remove(trackKey);
                _perTrackOffset.remove(trackKey);
              });
              setDialogState(() {});
            },
          );
        },
      ),
    );
  }
}

class _NowPlayingTopBar extends StatelessWidget {
  const _NowPlayingTopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 36,
          child: Row(
            children: [
              const SizedBox(width: 14),
              const Text(
                AppConstants.appName,
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => windowManager.startDragging(),
                  onDoubleTap: () async {
                    if (await windowManager.isMaximized()) {
                      await windowManager.unmaximize();
                    } else {
                      await windowManager.maximize();
                    }
                  },
                  child: const SizedBox.expand(),
                ),
              ),
              IconButton(
                  icon: const Icon(Icons.remove, size: 16, color: Colors.white70),
                  tooltip: 'Minimize',
                  onPressed: windowManager.minimize,
                ),
                IconButton(
                  icon: const Icon(Icons.crop_square, size: 15, color: Colors.white70),
                  tooltip: 'Maximize',
                  onPressed: () async {
                    if (await windowManager.isMaximized()) {
                      await windowManager.unmaximize();
                    } else {
                      await windowManager.maximize();
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16, color: Colors.white70),
                  tooltip: 'Close',
                  onPressed: windowManager.destroy,
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, top: 4),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              tooltip: 'Back',
              onPressed: onBack,
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final formatParts = <String>[
      if (track.codec != null && track.codec!.isNotEmpty)
        track.codec!.toUpperCase(),
      if (track.bitrate != null && track.bitrate! > 0) '${track.bitrate} kb/s',
      if (track.sampleRate != null && track.sampleRate! > 0)
        '${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz',
      if (track.channels != null && track.channels! > 0)
        track.channels == 1
            ? 'Mono'
            : track.channels == 2
                ? 'Stereo'
                : '${track.channels} ch',
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Hero(
          tag: 'now_playing_cover',
          child: Container(
            width: AppConstants.nowPlayingCoverSize,
            height: AppConstants.nowPlayingCoverSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: track.coverPath != null && track.coverPath!.isNotEmpty
                  ? Image.file(
                      File(track.coverPath!),
                      fit: BoxFit.cover,
                      cacheWidth: 500,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => _coverPlaceholder(),
                    )
                  : _coverPlaceholder(),
            ),
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ArtistLinks(
                      artists: track.artist,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 15,
                      ),
                    ),
                    if (track.album != null && track.album!.isNotEmpty)
                      Text(
                        ' • ${track.album!}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 15,
                        ),
                      ),
                    if (track.year != null && track.year! > 0)
                      Text(
                        ' • ${track.year}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 15,
                        ),
                      ),
                  ],
                ),
                if (formatParts.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    formatParts.join(' • '),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _coverPlaceholder() {
    return Container(
      color: const Color(0xFF23212B),
      child: const Icon(Icons.music_note, size: 72, color: Colors.white38),
    );
  }
}

class _ControlsRow extends StatelessWidget {
  const _ControlsRow({
    required this.playback,
    required this.isFullscreen,
    required this.onPrevBg,
    required this.onNextBg,
    required this.onToggleFullscreen,
    required this.onOpenLyricsPanel,
  });

  final PlaybackService playback;
  final bool isFullscreen;
  final VoidCallback onPrevBg;
  final VoidCallback onNextBg;
  final VoidCallback onToggleFullscreen;
  final VoidCallback? onOpenLyricsPanel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.skip_previous, color: Colors.white),
          tooltip: 'Previous',
          onPressed: playback.previous,
        ),
        IconButton(
          icon: Icon(
            playback.isPlaying ? Icons.pause : Icons.play_arrow,
            color: Colors.white,
            size: 28,
          ),
          tooltip: playback.isPlaying ? 'Pause' : 'Play',
          onPressed: playback.togglePlayPause,
        ),
        IconButton(
          icon: const Icon(Icons.skip_next, color: Colors.white),
          tooltip: 'Next',
          onPressed: playback.next,
        ),
        IconButton(
          icon: Icon(
            Icons.shuffle,
            color: playback.isShuffle ? Colors.white : Colors.white54,
            size: 20,
          ),
          tooltip: 'Shuffle',
          onPressed: playback.toggleShuffle,
        ),
        IconButton(
          icon: Icon(
            playback.repeatMode == RepeatMode.one
                ? Icons.repeat_one
                : Icons.repeat,
            color: playback.repeatMode != RepeatMode.none
                ? Colors.white
                : Colors.white54,
            size: 20,
          ),
          tooltip: 'Repeat',
          onPressed: playback.cycleRepeatMode,
        ),
        if (playback.currentTrack != null && playback.currentTrack!.id > 0)
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white, size: 22),
            tooltip: 'Add to playlist',
            onPressed: () => PlaylistPickerDialog.show(
              context,
              trackId: playback.currentTrack!.id,
            ),
          ),
        const SizedBox(width: 8),
        Icon(
          playback.volume == 0
              ? Icons.volume_off
              : playback.volume < 0.5
                  ? Icons.volume_down
                  : Icons.volume_up,
          color: Colors.white,
          size: 20,
        ),
        SizedBox(
          width: 110,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Colors.white,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: playback.volume,
              onChanged: playback.setVolume,
            ),
          ),
        ),
        IconButton(
          icon: const Text(
            'A',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: Colors.white,
            ),
          ),
          tooltip: 'Lyrics control panel',
          onPressed: onOpenLyricsPanel,
        ),
        IconButton(
          icon: const Icon(Icons.speaker_outlined, color: Colors.white, size: 20),
          tooltip: 'Audio control panel',
          onPressed: () => AudioControlPanel.show(context),
        ),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.white),
          tooltip: 'Previous background style',
          onPressed: onPrevBg,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right, color: Colors.white),
          tooltip: 'Next background style',
          onPressed: onNextBg,
        ),
        IconButton(
          icon: Icon(
            isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
            color: Colors.white,
          ),
          tooltip: isFullscreen ? 'Exit fullscreen' : 'Fullscreen',
          onPressed: onToggleFullscreen,
        ),
      ],
    );
  }
}
