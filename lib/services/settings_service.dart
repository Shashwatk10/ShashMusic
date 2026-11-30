// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted user preferences backed by [SharedPreferences].
///
/// Extends [ChangeNotifier] so the UI rebuilds reactively.
class SettingsService extends ChangeNotifier {
  SettingsService._(this._prefs);

  final SharedPreferences _prefs;

  /// Async factory – call once at startup.
  static Future<SettingsService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return SettingsService._(prefs);
  }

  // ── Keys ──────────────────────────────────────────────────────────────
  static const _kAccentColor = 'accentColor';
  static const _kBrightness = 'brightness';
  static const _kAmoledBlack = 'amoledBlack';
  static const _kAnimationMs = 'animationMs';
  static const _kEnableAnimations = 'enableAnimations';
  static const _kLibraryFolders = 'libraryFolders';
  static const _kDisplayOnPlayback = 'displayOnPlayback';
  static const _kDisplayAudioFormat = 'displayAudioFormat';
  static const _kShowTaskbarProgress = 'showTaskbarProgress';
  static const _kOnlineLyricsEnabled = 'onlineLyricsEnabled';
  static const _kLyricsEnabled = 'lyricsEnabled';
  static const _kFirstLaunch = 'firstLaunch';

  // ── Accent colour ────────────────────────────────────────────────────
  static const int _defaultAccentHex = 0xFFC2C1FF;

  Color get accentColor =>
      Color(_prefs.getInt(_kAccentColor) ?? _defaultAccentHex);

  set accentColor(Color value) {
    _prefs.setInt(_kAccentColor, value.value);
    notifyListeners();
  }

  // ── Brightness ────────────────────────────────────────────────────────
  /// Stored as `"dark"`, `"light"`, or `"system"`.
  String get brightnessMode => _prefs.getString(_kBrightness) ?? 'dark';

  set brightnessMode(String value) {
    _prefs.setString(_kBrightness, value);
    notifyListeners();
  }

  /// Resolves the actual [Brightness] taking `system` into account.
  Brightness resolvedBrightness(BuildContext context) {
    switch (brightnessMode) {
      case 'light':
        return Brightness.light;
      case 'system':
        return MediaQuery.platformBrightnessOf(context);
      case 'dark':
      default:
        return Brightness.dark;
    }
  }

  // ── AMOLED black ──────────────────────────────────────────────────────
  bool get amoledBlack => _prefs.getBool(_kAmoledBlack) ?? false;

  set amoledBlack(bool value) {
    _prefs.setBool(_kAmoledBlack, value);
    notifyListeners();
  }

  // ── Animation speed ───────────────────────────────────────────────────
  int get animationSpeedMs => _prefs.getInt(_kAnimationMs) ?? 300;

  /// Scale factor relative to 300 ms base. A stored value of 300 → 1.0×.
  double get animationSpeed => animationSpeedMs / 300;

  set animationSpeedMs(int ms) {
    _prefs.setInt(_kAnimationMs, ms.clamp(50, 1000));
    notifyListeners();
  }

  bool get enableAnimations =>
      _prefs.getBool(_kEnableAnimations) ?? true;

  set enableAnimations(bool value) {
    _prefs.setBool(_kEnableAnimations, value);
    notifyListeners();
  }

  // ── Library folders ───────────────────────────────────────────────────
  List<String> get libraryFolders =>
      _prefs.getStringList(_kLibraryFolders) ?? [];

  void addLibraryFolder(String path) {
    final folders = libraryFolders;
    if (!folders.contains(path)) {
      folders.add(path);
      _prefs.setStringList(_kLibraryFolders, folders);
      notifyListeners();
    }
  }

  void removeLibraryFolder(String path) {
    final folders = libraryFolders;
    if (folders.remove(path)) {
      _prefs.setStringList(_kLibraryFolders, folders);
      notifyListeners();
    }
  }

  // ── Display flags ─────────────────────────────────────────────────────
  bool get displayOnPlayback =>
      _prefs.getBool(_kDisplayOnPlayback) ?? true;

  set displayOnPlayback(bool value) {
    _prefs.setBool(_kDisplayOnPlayback, value);
    notifyListeners();
  }

  bool get displayAudioFormat =>
      _prefs.getBool(_kDisplayAudioFormat) ?? false;

  set displayAudioFormat(bool value) {
    _prefs.setBool(_kDisplayAudioFormat, value);
    notifyListeners();
  }

  bool get showTaskbarProgress =>
      _prefs.getBool(_kShowTaskbarProgress) ?? true;

  set showTaskbarProgress(bool value) {
    _prefs.setBool(_kShowTaskbarProgress, value);
    notifyListeners();
  }

  // ── Lyrics ────────────────────────────────────────────────────────────
  bool get lyricsEnabled => _prefs.getBool(_kLyricsEnabled) ?? true;

  set lyricsEnabled(bool value) {
    _prefs.setBool(_kLyricsEnabled, value);
    notifyListeners();
  }

  bool get onlineLyricsEnabled =>
      _prefs.getBool(_kOnlineLyricsEnabled) ?? true;

  set onlineLyricsEnabled(bool value) {
    _prefs.setBool(_kOnlineLyricsEnabled, value);
    notifyListeners();
  }

  // ── First launch ──────────────────────────────────────────────────────
  bool get isFirstLaunch => _prefs.getBool(_kFirstLaunch) ?? true;

  Future<void> markFirstLaunchDone() async {
    await _prefs.setBool(_kFirstLaunch, false);
  }

  // ── Playback & Audio ──────────────────────────────────────────────────
  bool get gaplessEnabled => _prefs.getBool('gaplessEnabled') ?? true;
  set gaplessEnabled(bool v) {
    _prefs.setBool('gaplessEnabled', v);
    notifyListeners();
  }

  bool get crossfadeEnabled => _prefs.getBool('crossfadeEnabled') ?? false;
  set crossfadeEnabled(bool v) {
    _prefs.setBool('crossfadeEnabled', v);
    notifyListeners();
  }

  int get crossfadeSeconds => _prefs.getInt('crossfadeSeconds') ?? 4;
  set crossfadeSeconds(int v) {
    _prefs.setInt('crossfadeSeconds', v.clamp(2, 30));
    notifyListeners();
  }

  String get replayGainMode => _prefs.getString('replayGainMode') ?? 'off';
  set replayGainMode(String v) {
    _prefs.setString('replayGainMode', v);
    notifyListeners();
  }

  double get preAmpGain => _prefs.getDouble('preAmpGain') ?? 0.0;
  set preAmpGain(double v) {
    _prefs.setDouble('preAmpGain', v);
    notifyListeners();
  }

  bool get exclusiveAudio => _prefs.getBool('exclusiveAudio') ?? false;
  set exclusiveAudio(bool v) {
    _prefs.setBool('exclusiveAudio', v);
    notifyListeners();
  }

  bool get refreshOnLaunch => _prefs.getBool('refreshOnLaunch') ?? false;
  set refreshOnLaunch(bool v) {
    _prefs.setBool('refreshOnLaunch', v);
    notifyListeners();
  }

  bool get hideSecondaryArtists => _prefs.getBool('hideSecondaryArtists') ?? false;
  set hideSecondaryArtists(bool v) {
    _prefs.setBool('hideSecondaryArtists', v);
    notifyListeners();
  }

  List<String> get backgroundImages =>
      _prefs.getStringList('backgroundImages') ?? [];

  void addBackgroundImage(String path) {
    final list = backgroundImages;
    if (!list.contains(path)) {
      list.add(path);
      _prefs.setStringList('backgroundImages', list);
      notifyListeners();
    }
  }

  void removeBackgroundImage(String path) {
    final list = backgroundImages;
    if (list.remove(path)) {
      _prefs.setStringList('backgroundImages', list);
      notifyListeners();
    }
  }

  // Persisted playback state (queue/position/volume)
  double get savedVolume => _prefs.getDouble('savedVolume') ?? 1.0;
  set savedVolume(double v) => _prefs.setDouble('savedVolume', v);

  List<String> get savedQueuePaths =>
      _prefs.getStringList('savedQueuePaths') ?? [];
  set savedQueuePaths(List<String> v) => _prefs.setStringList('savedQueuePaths', v);

  int get savedQueueIndex => _prefs.getInt('savedQueueIndex') ?? 0;
  set savedQueueIndex(int v) => _prefs.setInt('savedQueueIndex', v);

  int get savedPositionMs => _prefs.getInt('savedPositionMs') ?? 0;
  set savedPositionMs(int v) => _prefs.setInt('savedPositionMs', v);
}

// ── Color hex extension ───────────────────────────────────────────────────
extension ColorHex on Color {
  /// Returns a hex string like `#C2C1FF` (without alpha).
  String toHex({bool withAlpha = false}) {
    if (withAlpha) {
      return '#${value.toRadixString(16).padLeft(8, '0').toUpperCase()}';
    }
    return '#${(value & 0x00FFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
