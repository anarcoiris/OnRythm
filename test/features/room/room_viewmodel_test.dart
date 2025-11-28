import 'package:flutter_test/flutter_test.dart';
import 'package:metronome/features/room/room_viewmodel.dart';
import 'package:metronome/core/models/room.dart';
import 'package:metronome/core/models/participant.dart';
import 'package:metronome/core/services/room_service.dart';
import 'package:metronome/core/services/leader_service.dart';
import 'package:metronome/core/services/network_service.dart';
import 'package:metronome/core/services/audio_service.dart';
import 'package:metronome/engine/sync_engine.dart';
import 'package:metronome/core/services/clock_sync_service.dart';
import 'package:metronome/core/services/user_service.dart';
import 'package:metronome/engine/beat_scheduler.dart';

void main() {
  group('RoomViewModel - Leader Detection', () {
    late NetworkService networkService;
    late UserService userService;
    late RoomService roomService;
    late LeaderService leaderService;
    late ClockSyncService clockSyncService;
    late BeatScheduler beatScheduler;
    late SyncEngine syncEngine;
    late AudioService audioService;
    late Room testRoom;
    late Participant creatorParticipant;

    setUp(() async {
      // Inicializar servicios
      userService = UserService();
      await userService.initialize();
      
      networkService = NetworkService(NetworkConfigService());
      roomService = RoomService(networkService, userService);
      leaderService = LeaderService(networkService);
      clockSyncService = ClockSyncService();
      beatScheduler = BeatScheduler();
      syncEngine = SyncEngine(
        clockSyncService,
        networkService,
        leaderService,
        beatScheduler,
      );
      audioService = AudioService();

      // Crear participante creador
      final userId = userService.getUserId();
      creatorParticipant = Participant(
        id: userId,
        name: 'Test Creator',
        status: ParticipantStatus.connected,
        joinedAt: DateTime.now(),
        isLeader: true,
        isAdmin: true,
      );

      // Crear sala de prueba
      testRoom = Room(
        id: 'test-room-123',
        code: 'TEST12',
        createdAt: DateTime.now(),
        participantIds: [userId],
        leaderId: userId,
        adminId: userId,
      );
    });

    tearDown(() {
      syncEngine.dispose();
      beatScheduler.dispose();
      clockSyncService.dispose();
    });

    test('debe configurar leader cuando el creador entra a la sala', () {
      // Agregar participante a roomService
      roomService.addParticipant(creatorParticipant);

      final viewModel = RoomViewModel(
        room: testRoom,
        roomService: roomService,
        leaderService: leaderService,
        syncEngine: syncEngine,
        audioService: audioService,
      );

      // Verificar que el leader está configurado
      expect(viewModel.isLeader, isTrue, reason: 'El creador debe ser leader');
    });

    test('debe permitir iniciar metrónomo cuando es leader', () {
      roomService.addParticipant(creatorParticipant);

      final viewModel = RoomViewModel(
        room: testRoom,
        roomService: roomService,
        leaderService: leaderService,
        syncEngine: syncEngine,
        audioService: audioService,
      );

      expect(viewModel.isLeader, isTrue);
      
      // No debe lanzar error al intentar iniciar
      expect(() => viewModel.startMetronome(), returnsNormally);
    });

    test('no debe permitir iniciar metrónomo cuando no es leader', () {
      // Crear participante no-leader
      final nonLeader = creatorParticipant.copyWith(
        isLeader: false,
        isAdmin: false,
      );
      roomService.addParticipant(nonLeader);

      final nonLeaderRoom = testRoom.copyWith(
        leaderId: 'other-leader-id',
        adminId: 'other-admin-id',
      );

      final viewModel = RoomViewModel(
        room: nonLeaderRoom,
        roomService: roomService,
        leaderService: leaderService,
        syncEngine: syncEngine,
        audioService: audioService,
      );

      expect(viewModel.isLeader, isFalse);
      
      // Intentar iniciar metrónomo
      viewModel.startMetronome();
      
      // Debe tener error
      expect(viewModel.error, isNotNull);
      expect(viewModel.error, contains('Solo el leader'));
    });
  });
}

