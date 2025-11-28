import 'package:flutter/foundation.dart';
import '../../engine/beat_scheduler.dart';

class PlaybackViewModel extends ChangeNotifier {
  final BeatScheduler _scheduler;
  int _currentBeat = 0;
  bool _isAccent = false;
  double _animationProgress = 0.0;

  PlaybackViewModel({required BeatScheduler scheduler})
      : _scheduler = scheduler {
    _scheduler.beatEvents.listen((event) {
      _currentBeat = event.beatIndex;
      _isAccent = event.isAccent;
      _animationProgress = 1.0;
      notifyListeners();

      // Animar el progreso de vuelta a 0
      Future.delayed(const Duration(milliseconds: 50), () {
        _animationProgress = 0.0;
        notifyListeners();
      });
    });
  }

  int get currentBeat => _currentBeat;
  bool get isAccent => _isAccent;
  double get animationProgress => _animationProgress;
  bool get isPlaying => _scheduler.isRunning;
}

