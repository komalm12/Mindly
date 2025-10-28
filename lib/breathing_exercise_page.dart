// breathing_exercise_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class BreathingExercisePage extends StatefulWidget {
  const BreathingExercisePage({super.key});

  @override
  _BreathingExercisePageState createState() => _BreathingExercisePageState();
}

class _BreathingExercisePageState extends State<BreathingExercisePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  Timer? _timer;
  int _seconds = 0;
  bool _isRunning = false;
  final FlutterTts _tts = FlutterTts();

  // Breathing phases: inhale 4s, hold 4s, exhale 6s
  final List<Map<String, dynamic>> _phases = [
    {'name': 'Inhale', 'duration': 4},
    {'name': 'Hold', 'duration': 4},
    {'name': 'Exhale', 'duration': 6},
  ];
  int _currentPhaseIndex = 0;
  int _phaseSecondsLeft = 0;

  @override
  void initState() {
    super.initState();
    _phaseSecondsLeft = _phases[0]['duration'];
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4), // default inhale duration
    );
    _animation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _timer?.cancel();
    _tts.stop();
    super.dispose();
  }

  void _startBreathing() {
    if (_isRunning) return;

    _isRunning = true;
    _seconds = 0;
    _currentPhaseIndex = 0;
    _phaseSecondsLeft = _phases[0]['duration'];
    _speakPhase(_phases[0]['name']);

    _controller.duration =
        Duration(seconds: _phases[_currentPhaseIndex]['duration']);
    _controller.forward(from: 0);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _seconds++;
        _phaseSecondsLeft--;

        if (_phaseSecondsLeft <= 0) {
          _currentPhaseIndex = (_currentPhaseIndex + 1) % _phases.length;
          _phaseSecondsLeft = _phases[_currentPhaseIndex]['duration'];
          _controller.duration =
              Duration(seconds: _phases[_currentPhaseIndex]['duration']);
          _controller.forward(from: 0);
          _speakPhase(_phases[_currentPhaseIndex]['name']);
        }
      });
    });
  }

  void _stopBreathing() {
    _timer?.cancel();
    _isRunning = false;
    _controller.stop();
    _tts.stop();
    setState(() {
      _seconds = 0;
      _currentPhaseIndex = 0;
      _phaseSecondsLeft = _phases[0]['duration'];
    });
  }

  Future<void> _speakPhase(String text) async {
    await _tts.speak(text);
  }

  @override
  Widget build(BuildContext context) {
    final phaseName = _phases[_currentPhaseIndex]['name'];
    return Scaffold(
      appBar: AppBar(title: const Text('Breathing Exercise')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Container(
                  width: 150 * _animation.value,
                  height: 150 * _animation.value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blueAccent.withOpacity(0.5),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),
            Text(
              phaseName,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '$_phaseSecondsLeft s',
              style: const TextStyle(fontSize: 22, color: Colors.grey),
            ),
            const SizedBox(height: 40),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: _isRunning ? null : _startBreathing,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                  child: const Text('Start'),
                ),
                const SizedBox(width: 20),
                ElevatedButton(
                  onPressed: _isRunning ? _stopBreathing : null,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                  child: const Text('Stop'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
