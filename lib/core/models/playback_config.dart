import 'dart:convert';
import 'click_sound.dart';

enum TimingMode {
  legacyTimer,
  stopwatchHighRes,
  batchedNative,
}

enum AudioPlaybackMode {
  classic,
  lowLatency,
  layered,
}

enum AccentProfileType {
  metronome,
  clave,
  custom,
}

class SoundProfile {
  final ClickSound timbre;
  final double volume; // 0.0 - 1.0
  final double pitchShift; // semitonos
  final AccentProfileType profileType;
  final bool layered;

  const SoundProfile({
    required this.timbre,
    this.volume = 1.0,
    this.pitchShift = 0.0,
    this.profileType = AccentProfileType.metronome,
    this.layered = false,
  });

  SoundProfile copyWith({
    ClickSound? timbre,
    double? volume,
    double? pitchShift,
    AccentProfileType? profileType,
    bool? layered,
  }) {
    return SoundProfile(
      timbre: timbre ?? this.timbre,
      volume: volume ?? this.volume,
      pitchShift: pitchShift ?? this.pitchShift,
      profileType: profileType ?? this.profileType,
      layered: layered ?? this.layered,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'timbre': timbre.name,
      'volume': volume,
      'pitch_shift': pitchShift,
      'profile_type': profileType.name,
      'layered': layered,
    };
  }

  factory SoundProfile.fromJson(Map<String, dynamic> json) {
    return SoundProfile(
      timbre: ClickSound.values.firstWhere(
        (value) => value.name == json['timbre'],
        orElse: () => ClickSound.tick,
      ),
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      pitchShift: (json['pitch_shift'] as num?)?.toDouble() ?? 0.0,
      profileType: AccentProfileType.values.firstWhere(
        (value) => value.name == json['profile_type'],
        orElse: () => AccentProfileType.metronome,
      ),
      layered: json['layered'] as bool? ?? false,
    );
  }

  static SoundProfile defaultAccent() {
    return const SoundProfile(
      timbre: ClickSound.beep,
      volume: 1.0,
      pitchShift: 2.0,
      profileType: AccentProfileType.metronome,
      layered: true,
    );
  }

  static SoundProfile defaultPulse() {
    return const SoundProfile(
      timbre: ClickSound.tick,
      volume: 0.8,
      pitchShift: 0.0,
      profileType: AccentProfileType.metronome,
      layered: false,
    );
  }
}

class RoomPlaybackConfig {
  final TimingMode timingMode;
  final AudioPlaybackMode audioMode;
  final SoundProfile accentSound;
  final SoundProfile pulseSound;
  final bool allowPersonalPreferences;

  const RoomPlaybackConfig({
    this.timingMode = TimingMode.legacyTimer,
    this.audioMode = AudioPlaybackMode.classic,
    this.accentSound = const SoundProfile(
      timbre: ClickSound.beep,
      volume: 1.0,
      pitchShift: 2.0,
    ),
    this.pulseSound = const SoundProfile(
      timbre: ClickSound.tick,
      volume: 0.8,
    ),
    this.allowPersonalPreferences = true,
  });

  RoomPlaybackConfig copyWith({
    TimingMode? timingMode,
    AudioPlaybackMode? audioMode,
    SoundProfile? accentSound,
    SoundProfile? pulseSound,
    bool? allowPersonalPreferences,
  }) {
    return RoomPlaybackConfig(
      timingMode: timingMode ?? this.timingMode,
      audioMode: audioMode ?? this.audioMode,
      accentSound: accentSound ?? this.accentSound,
      pulseSound: pulseSound ?? this.pulseSound,
      allowPersonalPreferences:
          allowPersonalPreferences ?? this.allowPersonalPreferences,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'timing_mode': timingMode.name,
      'audio_mode': audioMode.name,
      'accent_sound': accentSound.toJson(),
      'pulse_sound': pulseSound.toJson(),
      'allow_personal_preferences': allowPersonalPreferences,
    };
  }

  factory RoomPlaybackConfig.fromJson(Map<String, dynamic> json) {
    return RoomPlaybackConfig(
      timingMode: TimingMode.values.firstWhere(
        (value) => value.name == json['timing_mode'],
        orElse: () => TimingMode.legacyTimer,
      ),
      audioMode: AudioPlaybackMode.values.firstWhere(
        (value) => value.name == json['audio_mode'],
        orElse: () => AudioPlaybackMode.classic,
      ),
      accentSound: json['accent_sound'] != null
          ? SoundProfile.fromJson(Map<String, dynamic>.from(json['accent_sound']))
          : SoundProfile.defaultAccent(),
      pulseSound: json['pulse_sound'] != null
          ? SoundProfile.fromJson(Map<String, dynamic>.from(json['pulse_sound']))
          : SoundProfile.defaultPulse(),
      allowPersonalPreferences:
          json['allow_personal_preferences'] as bool? ?? true,
    );
  }

  static RoomPlaybackConfig defaults() => const RoomPlaybackConfig();
}

class ParticipantPreferences {
  final SoundProfile? accentOverride;
  final SoundProfile? pulseOverride;
  final double? masterVolume;
  final AudioPlaybackMode? audioModeOverride;

  const ParticipantPreferences({
    this.accentOverride,
    this.pulseOverride,
    this.masterVolume,
    this.audioModeOverride,
  });

  ParticipantPreferences copyWith({
    SoundProfile? accentOverride,
    SoundProfile? pulseOverride,
    double? masterVolume,
    AudioPlaybackMode? audioModeOverride,
  }) {
    return ParticipantPreferences(
      accentOverride: accentOverride ?? this.accentOverride,
      pulseOverride: pulseOverride ?? this.pulseOverride,
      masterVolume: masterVolume ?? this.masterVolume,
      audioModeOverride: audioModeOverride ?? this.audioModeOverride,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accent_override': accentOverride?.toJson(),
      'pulse_override': pulseOverride?.toJson(),
      'master_volume': masterVolume,
      'audio_mode_override': audioModeOverride?.name,
    };
  }

  factory ParticipantPreferences.fromJson(Map<String, dynamic> json) {
    return ParticipantPreferences(
      accentOverride: json['accent_override'] != null
          ? SoundProfile.fromJson(
              Map<String, dynamic>.from(json['accent_override']),
            )
          : null,
      pulseOverride: json['pulse_override'] != null
          ? SoundProfile.fromJson(
              Map<String, dynamic>.from(json['pulse_override']),
            )
          : null,
      masterVolume: (json['master_volume'] as num?)?.toDouble(),
      audioModeOverride: json['audio_mode_override'] != null
          ? AudioPlaybackMode.values.firstWhere(
              (value) => value.name == json['audio_mode_override'],
              orElse: () => AudioPlaybackMode.classic,
            )
          : null,
    );
  }

  static ParticipantPreferences fromEncoded(String encoded) {
    return ParticipantPreferences.fromJson(
      Map<String, dynamic>.from(jsonDecode(encoded) as Map),
    );
  }

  String encode() => jsonEncode(toJson());

  static ParticipantPreferences empty() => const ParticipantPreferences();
}

