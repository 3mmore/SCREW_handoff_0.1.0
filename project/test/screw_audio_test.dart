import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:screw/audio/screw_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    // The audio service is a process-wide singleton; always leave defaults
    // behind so other test files are not affected by these settings.
    ScrewAudio.instance.muted = false;
    ScrewAudio.instance.volume = .65;
    await ScrewAudio.instance.persist();
  });

  test('persisted mute/volume are restored by ensureLoaded', () async {
    SharedPreferences.setMockInitialValues({
      'screw_audio_muted_v1': true,
      'screw_audio_volume_v1': 0.25,
    });
    await ScrewAudio.instance.ensureLoaded();
    expect(ScrewAudio.instance.muted, isTrue);
    expect(ScrewAudio.instance.volume, 0.25);
  });

  test('missing stored settings keep defaults', () async {
    SharedPreferences.setMockInitialValues({});
    // tearDown (and the field defaults) leave the singleton at .65/unmuted.
    await ScrewAudio.instance.ensureLoaded();
    expect(ScrewAudio.instance.muted, isFalse);
    expect(ScrewAudio.instance.volume, .65);
  });

  test('setters clamp volume and persist to the underlying store', () async {
    SharedPreferences.setMockInitialValues({});
    final audio = ScrewAudio.instance;
    audio.volume = 1.5;
    expect(audio.volume, 1.0);
    audio.volume = -0.25;
    expect(audio.volume, 0.0);
    audio.volume = .4;
    audio.muted = true;
    await audio.persist();
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('screw_audio_muted_v1'), isTrue);
    expect(preferences.getDouble('screw_audio_volume_v1'), .4);
  });

  test('muted playback is a no-op rather than an error', () async {
    SharedPreferences.setMockInitialValues({});
    ScrewAudio.instance.muted = true;
    await ScrewAudio.instance.play('draw');
    ScrewAudio.instance.muted = false;
    ScrewAudio.instance.volume = 0;
    await ScrewAudio.instance.play('draw');
  });
}
