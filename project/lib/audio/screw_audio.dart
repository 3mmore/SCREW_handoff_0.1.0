import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Transient feedback only; audio never drives or delays authoritative game state.
///
/// Mute/volume are user settings: they persist across app restarts via
/// [SharedPreferences] and listeners (sound icons/dialogs) rebuild through
/// [ChangeNotifier] whenever they change.
class ScrewAudio extends ChangeNotifier {
  ScrewAudio._();
  static final ScrewAudio instance = ScrewAudio._();
  static const String _mutedKey = 'screw_audio_muted_v1';
  static const String _volumeKey = 'screw_audio_volume_v1';

  final AudioPlayer _player = AudioPlayer();
  double _volume = .65;
  bool _muted = false;

  double get volume => _volume;
  bool get muted => _muted;

  set volume(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    if (clamped == _volume) return;
    _volume = clamped;
    notifyListeners();
    unawaited(persist());
  }

  set muted(bool value) {
    if (value == _muted) return;
    _muted = value;
    notifyListeners();
    unawaited(persist());
  }

  /// Load persisted settings. Safe to call more than once; missing or corrupt
  /// stored values keep the defaults (.65 volume, unmuted).
  Future<void> ensureLoaded() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedVolume = preferences.getDouble(_volumeKey);
      final storedMuted = preferences.getBool(_mutedKey);
      var changed = false;
      if (storedVolume != null && storedVolume.isFinite) {
        final clamped = storedVolume.clamp(0.0, 1.0).toDouble();
        if (clamped != _volume) {
          _volume = clamped;
          changed = true;
        }
      }
      if (storedMuted != null && storedMuted != _muted) {
        _muted = storedMuted;
        changed = true;
      }
      if (changed) notifyListeners();
    } catch (_) {
      // Settings are optional; a storage failure must not block startup/play.
    }
  }

  /// Write current settings. Setters call this fire-and-forget; tests and app
  /// lifecycle hooks may await it to make the write deterministic.
  Future<void> persist() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_mutedKey, _muted);
      await preferences.setDouble(_volumeKey, _volume);
    } catch (_) {
      // See ensureLoaded: persistence is best-effort only.
    }
  }

  Future<void> play(String cue) async {
    if (muted || volume <= 0) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('audio/$cue.wav'), volume: volume);
    } catch (_) {
      // Audio is optional: a platform/device playback failure must not affect play.
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }
}
