import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'dart:async'; // For Timer

import '../main.dart';

class BreathingExercisePage extends StatefulWidget {
  final BreathingTechnique technique;
  final String backgroundAudioPath;

  const BreathingExercisePage({
    super.key,
    required this.technique,
    required this.backgroundAudioPath,
  });

  @override
  State<BreathingExercisePage> createState() => _BreathingExercisePageState();
}

class _BreathingExercisePageState extends State<BreathingExercisePage>
    with SingleTickerProviderStateMixin {
  // ------------------- State Variables (Fields) -------------------
  late Timer _timer;
  int _currentPhaseIndex = 0;
  int _currentCountdown = 0;
  List<Map<String, dynamic>> _phases = [];
  bool _isSessionActive = false;
  int _sessionRepetitions = 0;

  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  final AudioPlayer _backgroundMusicPlayer = AudioPlayer();
  bool _isMusicPlaying = false;

  final FlutterTts _flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _initializeTts();
    _initializePhases();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(_animationController);

    if (_phases.isNotEmpty && _phases[0]['duration'] is int) {
      _currentCountdown = _phases[0]['duration'] as int;
    }
  }

  void _initializeTts() async {
    // Customize voice settings
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(
      0.5,
    ); // Slow down speech rate for instruction
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);

    // 💡 FIX: Handle setCompletionHandler based on flutter_tts API changes
    // The setCompletionHandler now expects a FutureOr<dynamic> Function(dynamic)
    _flutterTts.setCompletionHandler(() {
      // You can add logic here if you need to react to speech completion
      // For now, it's just to satisfy the type.
    });
  }

  void _initializePhases() {
    _phases = [];
    if (widget.technique.inhaleDuration > 0) {
      _phases.add({
        'name': 'Inhale',
        'duration': widget.technique.inhaleDuration,
        'color': Colors.blueAccent,
        'cueText': 'Inhale',
      });
    }
    if (widget.technique.holdDuration > 0) {
      _phases.add({
        'name': 'Hold',
        'duration': widget.technique.holdDuration,
        'color': Colors.lightGreen,
        'cueText': 'Hold',
      });
    }
    if (widget.technique.exhaleDuration > 0) {
      _phases.add({
        'name': 'Exhale',
        'duration': widget.technique.exhaleDuration,
        'color': Colors.orangeAccent,
        'cueText': 'Exhale',
      });
    }
  }

  Future<void> _speakCue(String text) async {
    // Stop any ongoing TTS before starting the new cue
    await _flutterTts.stop();
    await _flutterTts.speak(text);
  }

  void _startSession() {
    if (_phases.isEmpty) return;

    setState(() {
      _isSessionActive = true;
      _currentPhaseIndex = 0;
      _sessionRepetitions = 0;
      _currentCountdown = _phases[_currentPhaseIndex]['duration'] as int;
    });

    _playBackgroundMusic();
    _startTimer();
    _startPhaseAnimation();
    _speakCue(_phases[_currentPhaseIndex]['cueText'] as String);
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_currentCountdown > 1) {
          _currentCountdown--;
        } else {
          _moveToNextPhase();
        }
      });
    });
  }

  void _startPhaseAnimation() {
    if (_phases.isEmpty) return;
    _animationController.duration = Duration(
      seconds: _phases[_currentPhaseIndex]['duration'] as int,
    );
    if (_phases[_currentPhaseIndex]['name'] == 'Inhale') {
      _animationController.forward(from: 0.0);
    } else if (_phases[_currentPhaseIndex]['name'] == 'Exhale') {
      _animationController.reverse(from: 1.0);
    } else {
      _animationController
          .forward(from: 0.0)
          .then((_) => _animationController.reverse());
    }
  }

  void _moveToNextPhase() {
    _currentPhaseIndex++;
    if (_currentPhaseIndex >= _phases.length) {
      _currentPhaseIndex = 0;
      _sessionRepetitions++;
    }
    _currentCountdown = _phases[_currentPhaseIndex]['duration'] as int;
    _startPhaseAnimation();
    _speakCue(_phases[_currentPhaseIndex]['cueText'] as String);
  }

  void _pauseSession() {
    _timer.cancel();
    _animationController.stop();
    _pauseBackgroundMusic();
    _flutterTts.stop();
    setState(() {
      _isSessionActive = false;
    });
  }

  void _resetSession() {
    _timer.cancel();
    _animationController.stop();
    _stopBackgroundMusic();
    _flutterTts.stop();
    setState(() {
      _isSessionActive = false;
      _currentPhaseIndex = 0;
      _currentCountdown =
          widget.technique.inhaleDuration > 0
              ? widget.technique.inhaleDuration
              : 0;
      _sessionRepetitions = 0;
    });
  }

  // ------------------- Background Music Methods -------------------

  Future<void> _playBackgroundMusic() async {
    if (widget.backgroundAudioPath.isEmpty || !mounted) return;

    final pathForPlayer = widget.backgroundAudioPath.replaceFirst(
      'assets/',
      '',
    );

    print('Attempting to play background music from: $pathForPlayer');

    try {
      await _backgroundMusicPlayer.setReleaseMode(ReleaseMode.loop);
      await _backgroundMusicPlayer.setVolume(0.3);
      await _backgroundMusicPlayer.play(AssetSource(pathForPlayer));

      setState(() {
        _isMusicPlaying = true;
      });
      print('Background music started successfully: $_isMusicPlaying');
    } catch (e) {
      print('Error playing background music: $e');
    }
  }

  Future<void> _pauseBackgroundMusic() async {
    if (!mounted) return;
    await _backgroundMusicPlayer.pause();
    setState(() {
      _isMusicPlaying = false;
    });
  }

  Future<void> _stopBackgroundMusic() async {
    if (!mounted) return;
    await _backgroundMusicPlayer.stop();
    setState(() {
      _isMusicPlaying = false;
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _animationController.dispose();
    _backgroundMusicPlayer.dispose();
    _flutterTts.stop();
    _flutterTts.setCompletionHandler(() {});
    _flutterTts.setStartHandler(() {});
    _flutterTts.setErrorHandler((dynamic msg) {}); // Clean up handlers
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentPhase =
        _phases.isNotEmpty ? _phases[_currentPhaseIndex] : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.technique.title),
        backgroundColor:
            currentPhase != null
                ? (currentPhase['color'] as Color).withOpacity(0.7)
                : Colors.blueGrey,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              currentPhase != null
                  ? (currentPhase['color'] as Color).withOpacity(0.2)
                  : Colors.grey.shade200,
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Visual Breathing Animation
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    color:
                        currentPhase != null
                            ? currentPhase['color'] as Color
                            : Colors.blueGrey,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (currentPhase != null
                                ? currentPhase['color'] as Color
                                : Colors.blueGrey)
                            .withOpacity(0.6),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child:
                      currentPhase != null
                          ? Text(
                            currentPhase['name'] as String,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          )
                          : const CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                ),
              ),
              const SizedBox(height: 40),

              // Countdown Timer
              Text(
                '${_currentCountdown}s',
                style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onBackground,
                ),
              ),
              const SizedBox(height: 20),

              // Repetitions Counter
              Text(
                'Repetitions: ${_sessionRepetitions}',
                style: TextStyle(
                  fontSize: 20,
                  color: Theme.of(
                    context,
                  ).colorScheme.onBackground.withOpacity(0.7),
                ),
              ),
              const SizedBox(height: 40),

              // Control Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _isSessionActive
                      ? ElevatedButton.icon(
                        onPressed: _pauseSession,
                        icon: const Icon(Icons.pause),
                        label: const Text('Pause'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          textStyle: const TextStyle(fontSize: 18),
                        ),
                      )
                      : ElevatedButton.icon(
                        onPressed: _startSession,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start Session'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          textStyle: const TextStyle(fontSize: 18),
                        ),
                      ),
                  const SizedBox(width: 20),
                  ElevatedButton.icon(
                    onPressed: _resetSession,
                    icon: const Icon(Icons.stop),
                    label: const Text('Reset'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
