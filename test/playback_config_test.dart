import 'package:flutter_test/flutter_test.dart';
import 'package:metronome/core/models/playback_config.dart';
import 'package:metronome/core/models/click_sound.dart';

void main() {
  group('RoomPlaybackConfig', () {
    test('serializes and deserializes custom profiles', () {
      final config = RoomPlaybackConfig(
        timingMode: TimingMode.stopwatchHighRes,
        audioMode: AudioPlaybackMode.lowLatency,
        accentSound: const SoundProfile(
          timbre: ClickSound.beep,
          volume: 0.9,
          pitchShift: 3,
          layered: true,
        ),
        pulseSound: const SoundProfile(
          timbre: ClickSound.wood,
          volume: 0.6,
          pitchShift: -2,
        ),
        allowPersonalPreferences: false,
      );

      final json = config.toJson();
      final restored = RoomPlaybackConfig.fromJson(json);

      expect(restored.timingMode, TimingMode.stopwatchHighRes);
      expect(restored.audioMode, AudioPlaybackMode.lowLatency);
      expect(restored.accentSound.timbre, ClickSound.beep);
      expect(restored.accentSound.layered, isTrue);
      expect(restored.pulseSound.timbre, ClickSound.wood);
      expect(restored.pulseSound.pitchShift, equals(-2));
      expect(restored.allowPersonalPreferences, isFalse);
    });
  });

  group('ParticipantPreferences', () {
    test('encodes and decodes overrides', () {
      final prefs = ParticipantPreferences(
        accentOverride: const SoundProfile(
          timbre: ClickSound.tock,
          volume: 0.7,
          pitchShift: 1.5,
        ),
        pulseOverride: const SoundProfile(
          timbre: ClickSound.tick,
          volume: 0.5,
        ),
        masterVolume: 1.1,
        audioModeOverride: AudioPlaybackMode.layered,
      );

      final encoded = prefs.encode();
      final restored = ParticipantPreferences.fromEncoded(encoded);

      expect(restored.accentOverride?.timbre, ClickSound.tock);
      expect(restored.accentOverride?.pitchShift, 1.5);
      expect(restored.pulseOverride?.volume, 0.5);
      expect(restored.masterVolume, 1.1);
      expect(restored.audioModeOverride, AudioPlaybackMode.layered);
    });
  });
}

