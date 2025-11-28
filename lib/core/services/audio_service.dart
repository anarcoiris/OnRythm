// Wrapper service para AudioEngine que puede ser usado por la UI
import '../../engine/audio_engine.dart';
import '../models/click_sound.dart';
import '../models/playback_config.dart';

class AudioService {
  final AudioEngine _audioEngine = AudioEngine();
  bool _isInitialized = false;
  SoundProfile _accentProfile = SoundProfile.defaultAccent();
  SoundProfile _pulseProfile = SoundProfile.defaultPulse();
  AudioPlaybackMode _audioMode = AudioPlaybackMode.classic;

  /// Inicializa el servicio de audio
  Future<void> initialize() async {
    if (_isInitialized) return;
    await _audioEngine.initialize();
    _audioEngine.setSoundProfiles(
      accent: _accentProfile,
      pulse: _pulseProfile,
    );
    await _audioEngine.setPlaybackMode(_audioMode);
    _isInitialized = true;
  }

  /// Reproduce un click
  Future<void> playClick(int beatIndex, bool isAccent) async {
    await _audioEngine.playClick(beatIndex, isAccent);
  }

  /// Establece el volumen
  void setVolume(double volume) {
    _audioEngine.setVolume(volume);
  }

  /// Obtiene el volumen
  double get volume => _audioEngine.volume;

  /// Establece el sonido de click
  void setClickSound(ClickSound sound) {
    _audioEngine.setClickSound(sound);
  }

  /// Obtiene el sonido de click
  ClickSound get clickSound => _audioEngine.clickSound;

  Future<void> setAudioMode(AudioPlaybackMode mode) async {
    _audioMode = mode;
    await _audioEngine.setPlaybackMode(mode);
  }

  void configureSoundProfiles({
    SoundProfile? accent,
    SoundProfile? pulse,
  }) {
    if (accent != null) {
      _accentProfile = accent;
    }
    if (pulse != null) {
      _pulseProfile = pulse;
    }
    _audioEngine.setSoundProfiles(
      accent: accent,
      pulse: pulse,
    );
  }

  /// Dispose
  Future<void> dispose() async {
    await _audioEngine.dispose();
    _isInitialized = false;
  }
}

