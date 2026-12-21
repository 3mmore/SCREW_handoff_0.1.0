import 'package:audioplayers/audioplayers.dart';

/// Transient feedback only; audio never drives or delays authoritative game state.
class ScrewAudio {
  ScrewAudio._();
  static final ScrewAudio instance = ScrewAudio._();
  final AudioPlayer _player = AudioPlayer();
  double volume = .65;
  bool muted = false;

  Future<void> play(String cue) async {
    if (muted || volume <= 0) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('audio/$cue.wav'), volume: volume);
    } catch (_) {
      // Audio is optional: a platform/device playback failure must not affect play.
    }
  }

  Future<void> dispose() => _player.dispose();
}
