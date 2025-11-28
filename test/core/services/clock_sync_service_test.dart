import 'package:flutter_test/flutter_test.dart';
import 'package:metronome/core/services/clock_sync_service.dart';

void main() {
  group('ClockSyncService', () {
    late ClockSyncService clockSyncService;

    setUp(() {
      clockSyncService = ClockSyncService();
    });

    tearDown(() {
      clockSyncService.dispose();
    });

    test('inicializa con offset 0', () {
      expect(clockSyncService.getOffset(), equals(0.0));
    });

    test('actualiza offset correctamente', () {
      clockSyncService.updateOffset(100.0);
      expect(clockSyncService.getOffset(), closeTo(100.0, 0.1));
    });

    test('calcula promedio móvil de offsets', () {
      clockSyncService.updateOffset(100.0);
      clockSyncService.updateOffset(110.0);
      clockSyncService.updateOffset(105.0);
      
      final offset = clockSyncService.getOffset();
      expect(offset, greaterThan(100.0));
      expect(offset, lessThan(110.0));
    });

    test('convierte entre tiempo local y servidor', () {
      clockSyncService.updateOffset(50.0);
      
      final localTime = 1000;
      final serverTime = clockSyncService.toServerTime(localTime);
      expect(serverTime, equals(localTime + 50));
      
      final convertedBack = clockSyncService.toLocalTime(serverTime);
      expect(convertedBack, equals(localTime));
    });

    test('no está sincronizado inicialmente', () {
      expect(clockSyncService.isSynced, isFalse);
    });

    test('está sincronizado después de actualizar offset pequeño', () {
      clockSyncService.updateOffset(50.0);
      expect(clockSyncService.isSynced, isTrue);
    });
  });
}

