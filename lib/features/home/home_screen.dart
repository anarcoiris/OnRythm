import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'home_viewmodel.dart';
import '../room/room_screen.dart';
import '../../core/services/user_service.dart';
import '../../core/models/playback_config.dart';
import '../../core/models/click_sound.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _roomCodeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  QRViewController? _qrController;
  bool _showQRScanner = false;
  RoomPlaybackConfig _roomConfig = RoomPlaybackConfig.defaults();

  @override
  void initState() {
    super.initState();
    _loadUserName();
  }

  /// Carga el nombre del usuario guardado
  Future<void> _loadUserName() async {
    final userService = context.read<UserService>();
    if (userService.hasUserName()) {
      _nameController.text = userService.getUserName() ?? '';
    }
  }

  @override
  void dispose() {
    _roomCodeController.dispose();
    _nameController.dispose();
    _qrController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Metrónomo Compartido'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: _showQRScanner ? _buildQRScanner() : _buildMainContent(),
    );
  }

  Widget _buildMainContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 40),
          Icon(
            Icons.music_note,
            size: 80,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 24),
          const Text(
            'Sincroniza tu metrónomo',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Crea o únete a una sala para comenzar',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 48),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Tu nombre (opcional)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person),
            ),
          ),
          const SizedBox(height: 16),
          _buildConfigSummaryCard(),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _createRoom,
            icon: const Icon(Icons.add),
            label: const Text('Crear Sala'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'O únete a una sala existente',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _roomCodeController,
            decoration: const InputDecoration(
              labelText: 'Código de sala',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.meeting_room),
              helperText: 'Ingresa el código de 6 caracteres',
            ),
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _joinRoom,
                  icon: const Icon(Icons.login),
                  label: const Text('Unirse'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _toggleQRScanner,
                icon: const Icon(Icons.qr_code_scanner),
                style: IconButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Consumer<HomeViewModel>(
            builder: (context, viewModel, child) {
              if (viewModel.isLoading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (viewModel.error != null) {
                return Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        const Icon(Icons.error, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            viewModel.error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => viewModel.clearError(),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (viewModel.createdRoom != null) {
                return Card(
                  color: Colors.green.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        const Text(
                          'Sala creada',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Código: ${viewModel.createdRoom!.code}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 16),
                        QrImageView(
                          data: viewModel.createdRoom!.code,
                          size: 200,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RoomScreen(
                                  room: viewModel.createdRoom!,
                                ),
                              ),
                            );
                          },
                          child: const Text('Entrar a la sala'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildConfigSummaryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.settings_suggest),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Configuración avanzada',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: _openAdvancedConfig,
                  child: const Text('Editar'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Timer: ${_roomConfig.timingMode.name} · Audio: ${_roomConfig.audioMode.name}',
            ),
            const SizedBox(height: 4),
            Text(
              'Acento: ${_roomConfig.accentSound.timbre.name} (${(_roomConfig.accentSound.volume * 100).round()}%)',
            ),
            Text(
              'Pulso: ${_roomConfig.pulseSound.timbre.name} (${(_roomConfig.pulseSound.volume * 100).round()}%)',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQRScanner() {
    return Column(
      children: [
        Expanded(
          child: QRView(
            key: GlobalKey(debugLabel: 'QR'),
            onQRViewCreated: _onQRViewCreated,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton(
            onPressed: _toggleQRScanner,
            child: const Text('Cancelar'),
          ),
        ),
      ],
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    _qrController = controller;
    controller.scannedDataStream.listen((scanData) {
      if (scanData.code != null) {
        _roomCodeController.text = scanData.code!;
        _toggleQRScanner();
        _joinRoom();
      }
    });
  }

  void _toggleQRScanner() {
    setState(() {
      _showQRScanner = !_showQRScanner;
    });
  }

  void _createRoom() {
    final viewModel = context.read<HomeViewModel>();
    viewModel.createRoom(
      name: _nameController.text.isEmpty ? null : _nameController.text,
      playbackConfig: _roomConfig,
    );
  }

  void _joinRoom() {
    final code = _roomCodeController.text.trim().toUpperCase();
    
    // Validar código de sala
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor ingresa un código de sala')),
      );
      return;
    }
    
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El código de sala debe tener 6 caracteres')),
      );
      return;
    }
    
    // Validar que solo contenga letras y números
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El código solo puede contener letras y números')),
      );
      return;
    }

    final viewModel = context.read<HomeViewModel>();
    viewModel.joinRoom(code, participantName: _nameController.text.isEmpty ? null : _nameController.text.trim()).then((room) {
      if (room != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => RoomScreen(room: room),
          ),
        );
      }
    });
  }

  void _openAdvancedConfig() async {
    final updated = await showModalBottomSheet<RoomPlaybackConfig>(
      context: context,
      showDragHandle: true,
      builder: (context) => _AdvancedConfigSheet(initialConfig: _roomConfig),
    );
    if (updated != null) {
      setState(() {
        _roomConfig = updated;
      });
    }
  }
}

class _AdvancedConfigSheet extends StatefulWidget {
  final RoomPlaybackConfig initialConfig;

  const _AdvancedConfigSheet({required this.initialConfig});

  @override
  State<_AdvancedConfigSheet> createState() => _AdvancedConfigSheetState();
}

class _AdvancedConfigSheetState extends State<_AdvancedConfigSheet> {
  late RoomPlaybackConfig _workingConfig;

  @override
  void initState() {
    super.initState();
    _workingConfig = widget.initialConfig;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Configurar sala',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            _buildTimingModeSelector(),
            const SizedBox(height: 12),
            _buildAudioModeSelector(),
            const SizedBox(height: 12),
            SwitchListTile(
              value: _workingConfig.allowPersonalPreferences,
              title: const Text('Permitir preferencias personales'),
              onChanged: (value) {
                setState(() {
                  _workingConfig = _workingConfig.copyWith(
                    allowPersonalPreferences: value,
                  );
                });
              },
            ),
            const Divider(),
            _buildSoundSection(
              title: 'Sonido de acento (inicio de compás)',
              profile: _workingConfig.accentSound,
              onChanged: (profile) {
                setState(() {
                  _workingConfig =
                      _workingConfig.copyWith(accentSound: profile);
                });
              },
            ),
            const SizedBox(height: 12),
            _buildSoundSection(
              title: 'Sonido de pulso',
              profile: _workingConfig.pulseSound,
              onChanged: (profile) {
                setState(() {
                  _workingConfig = _workingConfig.copyWith(pulseSound: profile);
                });
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_workingConfig),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimingModeSelector() {
    return DropdownButtonFormField<TimingMode>(
      value: _workingConfig.timingMode,
      decoration: const InputDecoration(
        labelText: 'Modo de temporización',
      ),
      items: TimingMode.values
          .map(
            (mode) => DropdownMenuItem(
              value: mode,
              child: Text(_describeTimingMode(mode)),
            ),
          )
          .toList(),
      onChanged: (mode) {
        if (mode == null) return;
        setState(() {
          _workingConfig = _workingConfig.copyWith(timingMode: mode);
        });
      },
    );
  }

  Widget _buildAudioModeSelector() {
    return DropdownButtonFormField<AudioPlaybackMode>(
      value: _workingConfig.audioMode,
      decoration: const InputDecoration(
        labelText: 'Modo de audio',
      ),
      items: AudioPlaybackMode.values
          .map(
            (mode) => DropdownMenuItem(
              value: mode,
              child: Text(_describeAudioMode(mode)),
            ),
          )
          .toList(),
      onChanged: (mode) {
        if (mode == null) return;
        setState(() {
          _workingConfig = _workingConfig.copyWith(audioMode: mode);
        });
      },
    );
  }

  Widget _buildSoundSection({
    required String title,
    required SoundProfile profile,
    required ValueChanged<SoundProfile> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<ClickSound>(
          value: profile.timbre,
          decoration: const InputDecoration(labelText: 'Timbre'),
          items: ClickSound.values
              .map(
                (sound) => DropdownMenuItem(
                  value: sound,
                  child: Text(sound.name),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            onChanged(profile.copyWith(timbre: value));
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Volumen'),
                  Slider(
                    value: profile.volume,
                    min: 0.2,
                    max: 1.0,
                    onChanged: (value) {
                      onChanged(profile.copyWith(volume: value));
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tono (semitonos)'),
                  Slider(
                    value: profile.pitchShift,
                    min: -12,
                    max: 12,
                    divisions: 24,
                    label: profile.pitchShift.toStringAsFixed(1),
                    onChanged: (value) {
                      onChanged(profile.copyWith(pitchShift: value));
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        CheckboxListTile(
          value: profile.layered,
          title: const Text('Agregar capa adicional'),
          onChanged: (value) {
            onChanged(profile.copyWith(layered: value ?? false));
          },
        ),
      ],
    );
  }

  String _describeTimingMode(TimingMode mode) {
    switch (mode) {
      case TimingMode.legacyTimer:
        return 'Clásico (Timer de Dart)';
      case TimingMode.stopwatchHighRes:
        return 'Alta precisión (Stopwatch)';
      case TimingMode.batchedNative:
        return 'Agrupado nativo';
    }
  }

  String _describeAudioMode(AudioPlaybackMode mode) {
    switch (mode) {
      case AudioPlaybackMode.classic:
        return 'Estándar (compatibilidad)';
      case AudioPlaybackMode.lowLatency:
        return 'Baja latencia (memoria)';
      case AudioPlaybackMode.layered:
        return 'Capas combinadas';
    }
  }
}

