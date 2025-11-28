import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/room.dart';
import '../../core/services/room_service.dart';
import '../../core/services/network_service.dart';
import '../../core/services/leader_service.dart';
import '../../core/services/clock_sync_service.dart';
import '../../core/services/audio_service.dart';
import '../../engine/sync_engine.dart';
import '../../engine/beat_scheduler.dart';
import 'room_viewmodel.dart';
import 'widgets/participant_list.dart';
import 'widgets/latency_indicator.dart';
import 'widgets/metronome_controls.dart';
import 'widgets/connection_indicator.dart';
import '../../features/home/home_screen.dart';
import '../../core/services/user_service.dart';
import '../../core/models/playback_config.dart';
import '../../core/models/click_sound.dart';

class RoomScreen extends StatelessWidget {
  final Room room;

  const RoomScreen({
    super.key,
    required this.room,
  });

  @override
  Widget build(BuildContext context) {
    // Obtener servicios del provider global
    final networkService = context.read<NetworkService>();
    final clockSyncService = context.read<ClockSyncService>();
    final beatScheduler = context.read<BeatScheduler>();
    final leaderService = context.read<LeaderService>();
    final syncEngine = context.read<SyncEngine>();
    final audioService = context.read<AudioService>();
    final roomService = context.read<RoomService>();
    final userService = context.read<UserService>();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) {
            try {
              return RoomViewModel(
                room: room,
                roomService: roomService,
                leaderService: leaderService,
                syncEngine: syncEngine,
                audioService: audioService,
                userService: userService,
              );
            } catch (e, stackTrace) {
              // Log error and create a viewModel that will show error
              debugPrint('Error creating RoomViewModel: $e');
              debugPrint('Stack trace: $stackTrace');
              // Return a viewModel anyway, it will handle the error
              return RoomViewModel(
                room: room,
                roomService: roomService,
                leaderService: leaderService,
                syncEngine: syncEngine,
                audioService: audioService,
                userService: userService,
              );
            }
          },
        ),
      ],
      child: Builder(
        builder: (context) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Sala: ${room.code}'),
              actions: [
                const ConnectionIndicator(),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.exit_to_app),
                  onPressed: () async {
                    try {
                      final viewModel = context.read<RoomViewModel>();
                      await viewModel.leaveRoom();
                    } catch (e) {
                      debugPrint('Error leaving room: $e');
                    }
                    
                    // Navegar de vuelta al HomeScreen
                    // Usar pushAndRemoveUntil para asegurar que volvemos al inicio
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const HomeScreen()),
                      (route) => false, // Eliminar todas las rutas anteriores
                    );
                  },
                  tooltip: 'Salir de la sala',
                ),
              ],
            ),
            body: Builder(
              builder: (context) {
                try {
                  return Consumer<RoomViewModel>(
                    builder: (context, viewModel, child) {
                      // Show loading or error state if needed
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LatencyIndicator(
                              latency: viewModel.averageLatency,
                              offset: viewModel.syncOffset,
                              precision: viewModel.syncPrecision,
                              isSynced: viewModel.isSynced,
                            ),
                            const SizedBox(height: 16),
                            // Indicador de estado del leader
                            if (viewModel.error != null)
                              Card(
                                color: Colors.red.shade50,
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Text(
                                    viewModel.error!,
                                    style: TextStyle(color: Colors.red.shade900),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            if (viewModel.error == null && !viewModel.isLeader)
                              Card(
                                color: Colors.orange.shade50,
                                child: const Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: Text(
                                    'Esperando configuración del leader...',
                                    style: TextStyle(color: Colors.orange),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            MetronomeControls(
                              bpm: viewModel.bpm,
                              meter: viewModel.meter,
                              isPlaying: viewModel.isPlaying,
                              isLeader: viewModel.isLeader,
                              onBpmChanged: (bpm) => viewModel.updateBpm(bpm),
                              onMeterChanged: (meter) => viewModel.updateMeter(meter),
                              onStart: () => viewModel.startMetronome(),
                              onStop: () => viewModel.stopMetronome(),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: viewModel.playbackConfig
                                      .allowPersonalPreferences
                                  ? () => _openPersonalPreferences(context)
                                  : null,
                              icon: const Icon(Icons.headphones),
                              label: const Text('Mis sonidos'),
                            ),
                            if (!viewModel.playbackConfig
                                .allowPersonalPreferences)
                              const Padding(
                                padding: EdgeInsets.only(top: 8.0),
                                child: Text(
                                  'El leader ha bloqueado los ajustes personales.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            const SizedBox(height: 16),
                            const Text(
                              'Participantes',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ParticipantList(participants: viewModel.participants),
                          ],
                        ),
                      );
                    },
                  );
                } catch (e, stackTrace) {
                  debugPrint('Error building RoomScreen body: $e');
                  debugPrint('Stack trace: $stackTrace');
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 64, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(
                            'Error al cargar la sala',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            e.toString(),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(builder: (context) => const HomeScreen()),
                                (route) => false,
                              );
                            },
                            child: const Text('Volver al inicio'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
              },
            ),
          );
        },
      ),
    );
  }

  void _openPersonalPreferences(BuildContext context) {
    final viewModel = context.read<RoomViewModel>();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _PersonalPreferencesSheet(viewModel: viewModel),
    );
  }
}

class _PersonalPreferencesSheet extends StatefulWidget {
  final RoomViewModel viewModel;

  const _PersonalPreferencesSheet({required this.viewModel});

  @override
  State<_PersonalPreferencesSheet> createState() =>
      _PersonalPreferencesSheetState();
}

class _PersonalPreferencesSheetState extends State<_PersonalPreferencesSheet> {
  late bool _customAccent;
  late bool _customPulse;
  late SoundProfile _accentProfile;
  late SoundProfile _pulseProfile;
  late double _masterVolume;
  late AudioPlaybackMode _audioMode;

  @override
  void initState() {
    super.initState();
    final prefs = widget.viewModel.personalPreferences;
    final config = widget.viewModel.playbackConfig;
    _customAccent = prefs.accentOverride != null;
    _customPulse = prefs.pulseOverride != null;
    _accentProfile = prefs.accentOverride ?? config.accentSound;
    _pulseProfile = prefs.pulseOverride ?? config.pulseSound;
    _masterVolume = prefs.masterVolume ?? widget.viewModel.currentVolume;
    _audioMode = prefs.audioModeOverride ?? config.audioMode;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mis preferencias',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Volumen maestro'),
              subtitle: Slider(
                value: _masterVolume,
                min: 0.2,
                max: 1.2,
                onChanged: (value) {
                  setState(() => _masterVolume = value);
                },
              ),
            ),
            DropdownButtonFormField<AudioPlaybackMode>(
              value: _audioMode,
              decoration: const InputDecoration(
                labelText: 'Modo de audio preferido',
              ),
              items: AudioPlaybackMode.values
                  .map(
                    (mode) => DropdownMenuItem(
                      value: mode,
                      child: Text(mode.name),
                    ),
                  )
                  .toList(),
              onChanged: (mode) {
                if (mode == null) return;
                setState(() => _audioMode = mode);
              },
            ),
            const Divider(height: 32),
            _buildCustomizableSound(
              title: 'Acento (primer beat)',
              isCustom: _customAccent,
              onToggle: (value) =>
                  setState(() => _customAccent = value ?? false),
              profile: _accentProfile,
              onProfileChanged: (profile) =>
                  setState(() => _accentProfile = profile),
            ),
            const SizedBox(height: 16),
            _buildCustomizableSound(
              title: 'Pulso',
              isCustom: _customPulse,
              onToggle: (value) =>
                  setState(() => _customPulse = value ?? false),
              profile: _pulseProfile,
              onProfileChanged: (profile) =>
                  setState(() => _pulseProfile = profile),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _savePreferences,
              child: const Text('Guardar preferencias'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomizableSound({
    required String title,
    required bool isCustom,
    required ValueChanged<bool?> onToggle,
    required SoundProfile profile,
    required ValueChanged<SoundProfile> onProfileChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          value: isCustom,
          title: Text(title),
          subtitle: Text(isCustom
              ? 'Usando ajustes personales'
              : 'Hereda la configuración de la sala'),
          onChanged: onToggle,
        ),
        if (isCustom)
          Column(
            children: [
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
                  onProfileChanged(profile.copyWith(timbre: value));
                },
              ),
              const SizedBox(height: 8),
              Slider(
                value: profile.volume,
                min: 0.2,
                max: 1.2,
                label: 'Volumen ${(profile.volume * 100).round()}%',
                onChanged: (value) =>
                    onProfileChanged(profile.copyWith(volume: value)),
              ),
              Slider(
                value: profile.pitchShift,
                min: -12,
                max: 12,
                divisions: 24,
                label: 'Tono ${profile.pitchShift.toStringAsFixed(1)}',
                onChanged: (value) =>
                    onProfileChanged(profile.copyWith(pitchShift: value)),
              ),
              SwitchListTile(
                value: profile.layered,
                title: const Text('Capas adicionales'),
                onChanged: (value) =>
                    onProfileChanged(profile.copyWith(layered: value ?? false)),
              ),
            ],
          ),
      ],
    );
  }

  void _savePreferences() {
    final baseConfig = widget.viewModel.playbackConfig;
    final prefs = ParticipantPreferences(
      accentOverride: _customAccent ? _accentProfile : null,
      pulseOverride: _customPulse ? _pulseProfile : null,
      masterVolume: _masterVolume,
      audioModeOverride:
          _audioMode == baseConfig.audioMode ? null : _audioMode,
    );
    widget.viewModel.updatePersonalPreferences(prefs);
    Navigator.of(context).pop();
  }
}

