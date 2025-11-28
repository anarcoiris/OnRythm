import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../core/utils/logger.dart';
import '../core/models/click_sound.dart';
import '../core/models/playback_config.dart';

class AudioEngine {
  AudioPlayer? _player;
  final AudioPlayer _accentPlayer = AudioPlayer();
  final AudioPlayer _normalPlayer = AudioPlayer();
  double _volume = 0.8;
  ClickSound _currentSound = ClickSound.tick;
  final Map<ClickSound, Uint8List> _clickSamples = {};
  final Map<String, String> _tempAudioFiles = {}; // Cache de archivos temporales
  bool _initialized = false;
  String? _tempDir;
  final Logger _logger = Logger('AudioEngine');
  AudioPlaybackMode _playbackMode = AudioPlaybackMode.classic;
  SoundProfile _accentProfile = SoundProfile.defaultAccent();
  SoundProfile _pulseProfile = SoundProfile.defaultPulse();

  /// Inicializa el motor de audio
  Future<void> initialize() async {
    if (_initialized) return;

    // Obtener directorio temporal
    final dir = await getTemporaryDirectory();
    _tempDir = dir.path;

    _player = AudioPlayer();
    await preloadSamples();
    await _applyPlayerMode(_accentPlayer);
    await _applyPlayerMode(_normalPlayer);
    _initialized = true;
  }

  /// Pre-carga los samples de click
  Future<void> preloadSamples() async {
    // Generar y guardar archivos WAV temporales para cada tipo de click
    for (final sound in ClickSound.values) {
      // Generar sample normal
      final normalSample = _generateClickSample(sound, isAccent: false);
      final normalWav = _pcmToWav(normalSample, sampleRate: 44100);
      final normalFile = await _saveTempWavFile('${sound.name}_normal.wav', normalWav);
      _tempAudioFiles['${sound.name}_normal'] = normalFile;

      // Generar sample acentuado
      final accentSample = _generateClickSample(sound, isAccent: true);
      final accentWav = _pcmToWav(accentSample, sampleRate: 44100);
      final accentFile = await _saveTempWavFile('${sound.name}_accent.wav', accentWav);
      _tempAudioFiles['${sound.name}_accent'] = accentFile;

      // Guardar también en mapa para compatibilidad
      _clickSamples[sound] = normalSample;
    }
  }

  /// Reproduce un click
  Future<void> playClick(int beatIndex, bool isAccent) async {
    if (!_initialized || _player == null) return;

    try {
      final profile = isAccent ? _accentProfile : _pulseProfile;
      final targetVolume = (profile.volume * _volume).clamp(0.0, 1.2);
      final playbackRate = _pitchRatio(profile.pitchShift);
      await _playClickSound(
        sound: profile.timbre,
        isAccent: isAccent,
        targetVolume: targetVolume,
        playbackRate: playbackRate,
        layered: profile.layered,
      );
    } catch (e, stackTrace) {
      _logger.error('Error al reproducir click', e, stackTrace);
    }
  }

  /// Reproduce el sonido de click
  Future<void> _playClickSound({
    required ClickSound sound,
    required bool isAccent,
    required double targetVolume,
    required double playbackRate,
    bool layered = false,
  }) async {
    if (!_initialized) return;

    final player = isAccent ? _accentPlayer : _normalPlayer;
    await player.setVolume(targetVolume.clamp(0.0, 1.0));
    await player.setPlaybackRate(playbackRate.clamp(0.5, 2.0));
    final key = '${sound.name}_${isAccent ? 'accent' : 'normal'}';
    final audioFile = _tempAudioFiles[key];

    if (audioFile == null || !File(audioFile).existsSync()) {
      // Si no existe el archivo, generarlo sobre la marcha
      final sample = _generateClickSample(sound, isAccent: isAccent);
      final wav = _pcmToWav(sample, sampleRate: 44100);
      final file = await _saveTempWavFile('${sound.name}_${isAccent ? 'accent' : 'normal'}.wav', wav);
      _tempAudioFiles[key] = file;
      
      try {
        await player.play(DeviceFileSource(file));
      } catch (e) {
        // Error al reproducir, intentar con el player principal
        try {
          final fallbackPlayer = _player;
          if (fallbackPlayer != null) {
            await fallbackPlayer.play(DeviceFileSource(file));
          }
        } catch (e2, stackTrace) {
          _logger.error('Error crítico al reproducir audio', e2, stackTrace);
        }
      }
      return;
    }

    try {
      // Reproducir desde archivo temporal
      await player.play(DeviceFileSource(audioFile));
      if (layered) {
        final overlayPlayer = _player;
        if (overlayPlayer != null) {
          await overlayPlayer.setVolume((targetVolume * 0.6).clamp(0.0, 1.0));
          await overlayPlayer
              .setPlaybackRate(playbackRate.clamp(0.5, 2.0));
          await overlayPlayer.play(DeviceFileSource(audioFile));
        }
      }
    } catch (e) {
      // Si falla, intentar con el player principal
      try {
        final fallbackPlayer = _player;
        if (fallbackPlayer != null) {
          await fallbackPlayer.play(DeviceFileSource(audioFile));
        }
      } catch (e2, stackTrace) {
        _logger.error('Error crítico al reproducir audio desde cache', e2, stackTrace);
      }
    }
  }

  /// Genera un sample de click PCM
  Uint8List _generateClickSample(ClickSound sound, {required bool isAccent}) {
    const sampleRate = 44100;
    const duration = 0.05; // 50ms
    final numSamples = (sampleRate * duration).round();
    final samples = Float32List(numSamples);

    double frequency;
    double amplitude;

    switch (sound) {
      case ClickSound.tick:
        frequency = isAccent ? 800.0 : 600.0;
        amplitude = isAccent ? 0.5 : 0.3;
        break;
      case ClickSound.tock:
        frequency = isAccent ? 400.0 : 300.0;
        amplitude = isAccent ? 0.5 : 0.3;
        break;
      case ClickSound.beep:
        frequency = isAccent ? 1000.0 : 800.0;
        amplitude = isAccent ? 0.6 : 0.4;
        break;
      case ClickSound.wood:
        frequency = isAccent ? 200.0 : 150.0;
        amplitude = isAccent ? 0.4 : 0.25;
        break;
    }

    // Generar onda senoidal con envolvente
    for (int i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final envelope = math.exp(-t * 20); // Decaimiento exponencial
      samples[i] = (math.sin(2 * math.pi * frequency * t) * amplitude * envelope)
          .toDouble();
    }

    // Convertir Float32 a Int16 PCM
    final pcmData = Int16List(numSamples);
    for (int i = 0; i < numSamples; i++) {
      final sample = (samples[i] * 32767).clamp(-32768, 32767).toInt();
      pcmData[i] = sample;
    }

    // Convertir a Uint8List (little-endian)
    final bytes = Uint8List(numSamples * 2);
    final byteData = ByteData.view(pcmData.buffer);
    for (int i = 0; i < numSamples; i++) {
      bytes[i * 2] = byteData.getUint8(i * 2);
      bytes[i * 2 + 1] = byteData.getUint8(i * 2 + 1);
    }

    return bytes;
  }

  /// Establece el volumen (0.0 a 1.0)
  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
    _player?.setVolume(_volume);
    _accentPlayer.setVolume(_volume);
    _normalPlayer.setVolume(_volume);
  }

  /// Obtiene el volumen actual
  double get volume => _volume;

  /// Establece el sonido de click
  void setClickSound(ClickSound sound) {
    _currentSound = sound;
    _accentProfile = _accentProfile.copyWith(timbre: sound);
    _pulseProfile = _pulseProfile.copyWith(timbre: sound);
  }

  /// Obtiene el sonido de click actual
  ClickSound get clickSound => _currentSound;

  /// Convierte datos PCM a formato WAV
  Uint8List _pcmToWav(Uint8List pcmData, {int sampleRate = 44100, int channels = 1, int bitsPerSample = 16}) {
    final numSamples = pcmData.length ~/ 2; // 16 bits = 2 bytes por sample
    final dataSize = numSamples * channels * (bitsPerSample ~/ 8);
    final fileSize = 36 + dataSize;

    final wav = ByteData(44 + dataSize);
    
    // RIFF header
    wav.setUint8(0, 0x52); // 'R'
    wav.setUint8(1, 0x49); // 'I'
    wav.setUint8(2, 0x46); // 'F'
    wav.setUint8(3, 0x46); // 'F' (correcto para RIFF)
    wav.setUint32(4, fileSize, Endian.little);
    
    // WAVE header
    wav.setUint8(8, 0x57);  // 'W'
    wav.setUint8(9, 0x41);  // 'A'
    wav.setUint8(10, 0x56); // 'V'
    wav.setUint8(11, 0x45); // 'E'
    
    // fmt chunk
    wav.setUint8(12, 0x66); // 'f'
    wav.setUint8(13, 0x6D); // 'm'
    wav.setUint8(14, 0x74); // 't'
    wav.setUint8(15, 0x20); // ' '
    wav.setUint32(16, 16, Endian.little); // fmt chunk size
    wav.setUint16(20, 1, Endian.little); // audio format (PCM)
    wav.setUint16(22, channels, Endian.little);
    wav.setUint32(24, sampleRate, Endian.little);
    wav.setUint32(28, sampleRate * channels * (bitsPerSample ~/ 8), Endian.little); // byte rate
    wav.setUint16(32, channels * (bitsPerSample ~/ 8), Endian.little); // block align
    wav.setUint16(34, bitsPerSample, Endian.little);
    
    // data chunk
    wav.setUint8(36, 0x64); // 'd'
    wav.setUint8(37, 0x61); // 'a'
    wav.setUint8(38, 0x74); // 't'
    wav.setUint8(39, 0x61); // 'a'
    wav.setUint32(40, dataSize, Endian.little);
    
    // Copiar datos PCM
    for (int i = 0; i < pcmData.length; i++) {
      wav.setUint8(44 + i, pcmData[i]);
    }
    
    return wav.buffer.asUint8List();
  }

  /// Guarda un archivo WAV temporal
  Future<String> _saveTempWavFile(String filename, Uint8List wavData) async {
    if (_tempDir == null) {
      final dir = await getTemporaryDirectory();
      _tempDir = dir.path;
    }
    
    final file = File(path.join(_tempDir!, filename));
    await file.writeAsBytes(wavData);
    return file.path;
  }

  /// Dispose
  Future<void> dispose() async {
    await _player?.dispose();
    await _accentPlayer.dispose();
    await _normalPlayer.dispose();
    
    // Limpiar archivos temporales
    for (final filePath in _tempAudioFiles.values) {
      try {
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        // Ignorar errores al eliminar archivos temporales
      }
    }
    _tempAudioFiles.clear();
    
    _initialized = false;
  }

  void setSoundProfiles({
    SoundProfile? accent,
    SoundProfile? pulse,
  }) {
    if (accent != null) {
      _accentProfile = accent;
    }
    if (pulse != null) {
      _pulseProfile = pulse;
    }
  }

  Future<void> setPlaybackMode(AudioPlaybackMode mode) async {
    if (_playbackMode == mode) return;
    _playbackMode = mode;
    await _applyPlayerMode(_accentPlayer);
    await _applyPlayerMode(_normalPlayer);
  }

  Future<void> _applyPlayerMode(AudioPlayer player) async {
    switch (_playbackMode) {
      case AudioPlaybackMode.classic:
        await player.setPlayerMode(PlayerMode.mediaPlayer);
        break;
      case AudioPlaybackMode.lowLatency:
        await player.setPlayerMode(PlayerMode.lowLatency);
        break;
      case AudioPlaybackMode.layered:
        await player.setPlayerMode(PlayerMode.mediaPlayer);
        break;
    }
  }

  double _pitchRatio(double semitones) {
    return math.pow(2, semitones / 12.0).toDouble();
  }
}

