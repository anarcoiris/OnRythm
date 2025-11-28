import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'playback_viewmodel.dart';
import '../../engine/beat_scheduler.dart';

class PlaybackScreen extends StatelessWidget {
  final BeatScheduler scheduler;

  const PlaybackScreen({
    super.key,
    required this.scheduler,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PlaybackViewModel(scheduler: scheduler),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reproducción'),
        ),
        body: Consumer<PlaybackViewModel>(
          builder: (context, viewModel, child) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _BeatIndicator(
                    beat: viewModel.currentBeat,
                    isAccent: viewModel.isAccent,
                    progress: viewModel.animationProgress,
                  ),
                  const SizedBox(height: 48),
                  Text(
                    'Beat ${viewModel.currentBeat}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (viewModel.isAccent)
                    const Padding(
                      padding: EdgeInsets.only(top: 8.0),
                      child: Text(
                        'ACENTO',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BeatIndicator extends StatefulWidget {
  final int beat;
  final bool isAccent;
  final double progress;

  const _BeatIndicator({
    required this.beat,
    required this.isAccent,
    required this.progress,
  });

  @override
  State<_BeatIndicator> createState() => _BeatIndicatorState();
}

class _BeatIndicatorState extends State<_BeatIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void didUpdateWidget(_BeatIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress > 0 && oldWidget.progress == 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scale = 1.0 + (_controller.value * 0.3);
        final opacity = 1.0 - (_controller.value * 0.5);

        return Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.isAccent
                    ? Colors.amber
                    : Theme.of(context).colorScheme.primary,
                boxShadow: [
                  BoxShadow(
                    color: (widget.isAccent ? Colors.amber : Theme.of(context).colorScheme.primary)
                        .withOpacity(0.5),
                    blurRadius: 20 * _controller.value,
                    spreadRadius: 10 * _controller.value,
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  '${widget.beat % 4 + 1}',
                  style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

