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
  ScrewAudio._(this._playerFactory);
  static final ScrewAudio instance = ScrewAudio._(AudioPlayer.new);

  /// Creates the platform player on first audible use. Injectable so tests
  /// (and other plugin-free environments) never trigger platform channels:
  /// constructing [AudioPlayer] starts asynchronous platform initialization
  /// whose failure would otherwise surface as an unhandled async error.
  final AudioPlayer Function() _playerFactory;
  AudioPlayer? _player;
  bool _unlocked = false;

  /// Cached cue sources so repeated plays reuse one asset reference instead
  /// of allocating/loading a new source per cue.
  static const Map<String, AssetSource> _cueSources = {
    'deal': AssetSource('audio/deal.wav'),
    'draw': AssetSource('audio/draw.wav'),
    'discard': AssetSource('audio/discard.wav'),
    'reveal': AssetSource('audio/reveal.wav'),
    'transfer': AssetSource('audio/transfer.wav'),
    'round': AssetSource('audio/round.wav'),
  };
  static const String _mutedKey = 'screw_audio_muted_v1';
  static const String _volumeKey = 'screw_audio_volume_v1';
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

  /// Initialize/resume the platform player from a user gesture (pointer
  /// down) or on app resume. iOS Safari keeps web audio suspended until a
  /// gesture creates/resumes the audio context; calling this from the
  /// first interaction means later cues (draw/discard/...) start unlocked.
  /// Idempotent and never throws: audio must never interrupt gameplay.
  Future<void> unlock() async {
    try {
      final player = _player ??= _playerFactory();
      if (!_unlocked) {
        _unlocked = true;
        await player.resume();
      }
    } catch (_) {
      // Best effort only (e.g. no plugin in tests): gameplay continues.
    }
  }

  /// Re-resume after backgrounding (also re-arms after lifecycle resume).
  Future<void> resume() async {
    _unlocked = false;
    await unlock();
  }

  Future<void> play(String cue) async {
    if (muted || volume <= 0) return;
    try {
      // Create the player lazily inside the try block: production behavior
      // is unchanged (first cue initializes the platform player), but no
      // platform work happens at construction/settings time, so unit tests
      // exercising only persistence never touch a missing plugin.
      final player = _player ??= _playerFactory();
      await player.stop();
      await player.play(_cueSources[cue] ?? AssetSource('audio/$cue.wav'),
          volume: volume);
    } catch (_) {
      // Audio is optional: a platform/device playback failure must not affect play.
    }
  }

  @override
  void dispose() {
    final player = _player;
    _player = null;
    if (player != null) unawaited(player.dispose());
    super.dispose();
  }
}
