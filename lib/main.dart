import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/services/room_service.dart';
import 'core/services/network_service.dart';
import 'core/services/network_config_service.dart';
import 'core/services/leader_service.dart';
import 'core/services/clock_sync_service.dart';
import 'core/services/audio_service.dart';
import 'core/services/foreground_service.dart';
import 'core/services/user_service.dart';
import 'engine/sync_engine.dart';
import 'engine/beat_scheduler.dart';
import 'features/home/home_screen.dart';
import 'features/home/home_viewmodel.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Inicializar UserService al inicio de la app
  final userService = UserService();
  await userService.initialize();
  
  // NO iniciar foreground service al inicio
  // Se iniciará solo cuando se necesite (al reproducir metrónomo)
  
  runApp(MyApp(userService: userService));
}

class MyApp extends StatelessWidget {
  final UserService userService;

  const MyApp({super.key, required this.userService});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<UserService>.value(value: userService),
        Provider<NetworkConfigService>(
          create: (_) => NetworkConfigService()..initialize(),
        ),
        Provider<NetworkService>(
          create: (_) => NetworkService(),
        ),
        Provider<ClockSyncService>(
          create: (_) => ClockSyncService(),
        ),
        Provider<BeatScheduler>(
          create: (_) => BeatScheduler(),
        ),
        Provider<LeaderService>(
          create: (context) => LeaderService(context.read<NetworkService>()),
        ),
        Provider<SyncEngine>(
          create: (context) => SyncEngine(
            clockSync: context.read<ClockSyncService>(),
            scheduler: context.read<BeatScheduler>(),
            network: context.read<NetworkService>(),
            leader: context.read<LeaderService>(),
          ),
        ),
        Provider<AudioService>(
          create: (_) => AudioService(),
        ),
        Provider<RoomService>(
          create: (context) => RoomService(
            context.read<NetworkService>(),
            context.read<UserService>(),
          ),
        ),
        ChangeNotifierProvider<HomeViewModel>(
          create: (context) => HomeViewModel(
            roomService: context.read<RoomService>(),
            networkService: context.read<NetworkService>(),
            networkConfigService: context.read<NetworkConfigService>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Metrónomo Compartido',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
